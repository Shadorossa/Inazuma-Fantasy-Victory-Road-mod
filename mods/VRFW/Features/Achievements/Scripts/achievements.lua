-- vrfw: order = 10
-- VRFW's scripts of Modes Achievements: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Achievements: the declared VRFW.Achievement conditions counted from events, kept per save slot (docs/framework/achievements.md).

--- Internal: The declared achievements of the script VM and their saved progress, answered by CMND_VRFW_ACHIEVEMENT_*.
VRFW.achievements = VRFW.achievements or {}

local D = VRFW.declarations
local MatchResults = require "lib/match/results"
local ChainProgress = require "lib/teams/chain_progress"
local Showroom = require "lib/showroom"
local Sources = VRFW.achievement_sources

local info, warn = VRFW.logger("achievements")

-- The save document of the progress (one per save slot) and its format version.
local DOCUMENT, DOCUMENT_VERSION = "achievements.json", 1
-- The signal of a finished match: its result filters (outcome, goal difference, conceded) apply.
local MATCH_RESULT = "script:signal:VRFW.match_result"
-- The signal of a finished competition run (lib/competition/results): its filters (competition, champion, lost_at_most) apply.
local COMPETITION_END = "script:signal:VRFW.competition_end"
-- The signal of a ranked win (the menu side, VRFW.match_rank_signal): sent after the match's result, with the won
-- rank's Order in the rule flag VRFW.match.rank.ORDER_FLAG; the result filters still read that match.
local MATCH_RANK = "script:signal:VRFW.match_rank"
local SIDE_DEFAULT, SIDE_ANY = "user", "any"
-- Where an achievement's progress comes from (`source`): events counted after the achievement was added, a measure
-- (a shared state another script publishes, or a chain board's won tiles in the save: `measured`), or the Chronicle
-- board's clears the save slot holds (docs/framework/achievements.md §1b).
local SOURCE_EVENTS, SOURCE_MEASURED, SOURCE_CHRONICLE_BOARD = "events", "measured", "chronicle_board"
local SAVE_SOURCES = { [SOURCE_CHRONICLE_BOARD] = true }
local SOURCES = { [SOURCE_EVENTS] = true, [SOURCE_MEASURED] = true, [SOURCE_CHRONICLE_BOARD] = true }
-- The filters only an event can tell: a source read from the save refuses them.
local EVENT_ONLY_FILTERS = { "option", "day_of", "technique", "final_seconds", "item", "sum", "arg", "goal_difference",
  "conceded_at_most", "out_of_position_at_least", "competition", "champion", "lost_at_most" }
-- The trigger that re-reads every save-derived achievement once the game has loaded a slot.
local SLOT_LOAD = "save:slot_load"
-- The flag block of the save (Features/MatchResults/Code/match_exp.toml [[VRFW.Global]]): the Chronicle clear status bytes live in it.
local FLAGS_GLOBAL = "MatchExpFlags"
-- The save keys (owner VRFW) of the own-clear masks and the ranked rows of the Chronicle board (route-board.md §4).
local OWN_CLEAR_KEY, ROUTE_RANK_KEY = "route_clear.", "route_rank."
local OUTCOMES = { win = true, draw = true, loss = true }
-- The game table whose rows name the matches a per-match achievement picks with `games`.
local GAMES_TABLE_DEFAULT = "soccer/soccer_game_info"
-- The signal sent once per achievement earned (docs/framework/achievements.md §2c): the plain one for every
-- achievement, and the one named after the achievement's key (`VRFW.achievement_earned.<key>`).
local EARNED_SIGNAL = "VRFW.achievement_earned"

local LIST = {}       -- the achievements in screen order: { key, title, description, figure, pedestal, top, letter, rank, hidden, count, on, side, outcome, goal_difference, conceded_at_most }
local BY_TRIGGER = {} -- trigger -> { achievement, … }
local SILHOUETTES = {} -- mod -> { filter, key }: how its figures show while locked ([[silhouette]], {name} = the figure's name)
local CATEGORIES = {}  -- category id -> { name = text key, icon = { atlas, sprite } | nil, order = n | nil } ([[category]])
local COLLECTOR = { ranks = {}, colours = {} } -- [[collector_rank]] { letter, min_percent } and grade letter -> colour
local RANK_ORDERS = nil -- rank Id -> Order of the declared match ranks, read once in a handler
local DERIVED = {}     -- the achievements whose progress is re-read from the save or a measured state, in LIST order
local BOARD = nil      -- the Chronicle board pieces (Sources.board_pieces), read once in a handler

-- True when trigger `on` is sent after a finished match, so the result filters (lib/match/results) apply.
local function reads_result(on)
  return on == MATCH_RESULT or on == MATCH_RANK
end

-- A new progress document.
local function new_document()
  return { version = DOCUMENT_VERSION, progress = {}, earned = {}, games = {}, rewarded = {}, unclaimed = {}, news = {} }
end

local store = VRFW.save.doc.new(DOCUMENT, {
  version = DOCUMENT_VERSION,
  stage = true,
  log = "achievements",
  default = new_document,
})

-- The slot load's re-read of the save-derived achievements runs as a job in the frames after the load (it read the
-- save in the load's own call before); every reader of the progress document runs its rest first.
local REFRESH_JOB = "achievements.slot_refresh"
local IN_REFRESH_JOB = false   -- true while the refresh job's own code runs (never across its yields)

-- VRFW.job.step() for the refresh job's code: the job is not on the stack while it waits for its next slice
local function refresh_step()
  local was = IN_REFRESH_JOB
  IN_REFRESH_JOB = false
  VRFW.job.step()
  IN_REFRESH_JOB = was
end

-- The progress document of the active slot, its tables always present.
local function progress_doc()
  if not IN_REFRESH_JOB and VRFW.job.running(REFRESH_JOB) then VRFW.job.finish(REFRESH_JOB) end
  local doc = store:get()
  if type(doc) ~= "table" then doc = new_document() end
  doc.version = DOCUMENT_VERSION
  doc.progress = type(doc.progress) == "table" and doc.progress or {}
  doc.earned = type(doc.earned) == "table" and doc.earned or {}
  doc.games = type(doc.games) == "table" and doc.games or {}
  doc.rewarded = type(doc.rewarded) == "table" and doc.rewarded or {}   -- key -> { [id text of the item or card] = true }: paid once (paid_ids)
  doc.unclaimed = type(doc.unclaimed) == "table" and doc.unclaimed or {} -- key -> true: earned by a save scan, rewards wait for a claim
  doc.news = type(doc.news) == "table" and doc.news or {}                -- key -> true: earned, its notice not shown yet
  return doc
end

-- The letter a grade or a collector rank shows: its id in capitals (`ss` shows SS).
local function letter_of(d)
  return string.upper(tostring(d.v.id or ""))
end

-- The declared grades by key `<mod>.<id>`: { letter, rank, pedestal, top, reward, colour }.
local function grades_of(decls)
  local grades = {}
  for _, d in ipairs(decls) do
    if d.entry == "Grade" and d.key then
      grades[d.key] = { letter = letter_of(d), rank = d.v.rank, pedestal = d.v.pedestal, top = d.v.top, reward = d.v.reward,
        colour = d.v.colour }
    end
  end
  return grades
end

-- A grade an achievement names: its id in the declaring mod (`SSS`), or `<mod>.<id>` of another mod's (any case).
local function grade_of(grades, mod, ref)
  local owner, id = tostring(ref or ""):match("^(.+)%.([^.]+)$")
  if owner == nil then owner, id = tostring(mod), tostring(ref or "") end
  return grades[owner .. "." .. string.lower(id)]
end

-- The declared figures by key `<mod>.<id>` (what an achievement's `figure` names): the key of the figure's model,
-- `<mod>.<model>` (its sprite, menu body and silhouette go by that name).
local function figures_of(decls)
  local figures = {}
  for _, d in ipairs(decls) do
    if d.entry == "Figure" and d.key and type(d.v.model) == "string" then figures[d.key] = d.mod .. "." .. d.v.model end
  end
  return figures
end

-- What earning an achievement gives: its `reward` table ({ <item name> = amount }, else its grade's) as a list
-- { { item = <name>, id = <item id>, count = n } } by item name; amounts under 1 and unknown items are left out.
local function rewards_of(t)
  local list = {}
  for name, n in pairs(type(t) == "table" and t or {}) do
    local id = VRFW.ids.item(name)
    n = math.floor(tonumber(n) or 0)
    if id ~= nil and n > 0 then
      list[#list + 1] = { item = tostring(name), id = id, count = n }
    elseif n > 0 then
      warn(string.format("reward item %s is not an item of the game or of an active mod: left out", tostring(name)))
    end
  end
  table.sort(list, function(x, y) return x.item < y.item end)
  return list
end

-- The player cards earning an achievement signs (`reward_cards`: { <card name> = level }) as a list
-- { { card = <name>, id = <card id>, level = n } } by card name; unknown cards and levels under 1 are left out.
local function cards_of(t)
  local list = {}
  for name, level in pairs(type(t) == "table" and t or {}) do
    local id = VRFW.ids.parse(name, { hash_names = true })
    level = math.floor(tonumber(level) or 0)
    if id ~= nil and level > 0 then
      list[#list + 1] = { card = tostring(name), id = VRFW.ids.unsigned(id), level = level }
    else
      warn(string.format("reward card %s (level %s) is not a card name or id with a level of 1 or more: left out",
        tostring(name), tostring(level)))
    end
  end
  table.sort(list, function(x, y) return x.card < y.card end)
  return list
end

-- The global bit flags earning an achievement turns on (`unlock_flags`: flag names), as a list of names; empty names
-- are left out.
local function flags_of(t)
  local list = {}
  for _, name in ipairs(type(t) == "table" and t or {}) do
    if type(name) == "string" and name ~= "" then
      list[#list + 1] = name
    else
      warn(string.format("unlock flag %s is not a flag name: left out", tostring(name)))
    end
  end
  return list
end

-- The checked achievement of declaration `d`; nil and the reason when it cannot be counted.
local function achievement_of(d, grades, figures)
  local v = d.v
  local grade = grade_of(grades, d.mod, v.grade)
  if grade == nil then return nil, "grade " .. tostring(v.grade) .. " is not declared" end
  local figure = figures[tostring(v.figure)]
  if figure == nil then return nil, "figure " .. tostring(v.figure) .. " is not declared" end
  if v.outcome ~= nil and not OUTCOMES[v.outcome] then return nil, "outcome must be win, draw or loss" end
  local result_only = v.outcome ~= nil or v.goal_difference ~= nil or v.conceded_at_most ~= nil or v.out_of_position_at_least ~= nil
    or v.match_difficulties ~= nil
  if result_only and not reads_result(v.on) then
    return nil, "outcome / goal_difference / conceded_at_most / out_of_position_at_least / match_difficulties need on = \""
      .. MATCH_RESULT .. "\" or \"" .. MATCH_RANK .. "\""
  end
  if v.rank_at_least ~= nil and v.on ~= MATCH_RANK and v.chains == nil then
    return nil, "rank_at_least needs on = \"" .. MATCH_RANK .. "\" or chains"
  end
  if v.chains ~= nil and not (type(v.chains) == "table" and #v.chains > 0) then
    return nil, "chains needs a list of chain keys or key prefixes ending in *"
  end
  if v.chains ~= nil and (v.progress_state ~= nil or v.sum ~= nil or v.games ~= nil or v.item ~= nil or v.count ~= nil) then
    return nil, "chains measures the progress from the save: leave progress_state, sum, games, item and count out"
  end
  if v.games_group ~= nil and not (type(v.games) == "table" and #v.games > 0) then return nil, "games_group needs games" end
  if v.games_exclude ~= nil and not (type(v.games) == "table" and #v.games > 0) then return nil, "games_exclude needs games" end
  if v.games_exclude ~= nil and not (type(v.games_exclude) == "table" and #v.games_exclude > 0) then
    return nil, "games_exclude needs a list of Lua patterns"
  end
  if v.final_seconds ~= nil and v.final_seconds < 1 then return nil, "final_seconds must be 1 or more" end
  if v.day_of ~= nil and not (type(v.day_of) == "table" and type(v.day_of.type) == "string") then
    return nil, "day_of needs a table with the declaration type: { type = \"<Mod>.<Type>\", <field> = <value> }"
  end
  local count = math.floor(tonumber(v.count) or 1)
  if count < 1 then return nil, "count must be 1 or more" end
  local games = type(v.games) == "table" and #v.games > 0 and v.games or nil
  if games and not reads_result(v.on) then
    return nil, "games needs on = \"" .. MATCH_RESULT .. "\" or \"" .. MATCH_RANK .. "\""
  end
  if games and v.count ~= nil then return nil, "games counts each picked match once: leave count out" end
  if v.option ~= nil and (v.option_value == nil) == (v.option_at_least == nil) then
    return nil, "option needs one of option_value / option_at_least"
  end
  if v.option == nil and (v.option_value ~= nil or v.option_at_least ~= nil) then
    return nil, "option_value / option_at_least need option"
  end
  local competition_only = v.competition ~= nil or v.champion ~= nil or v.lost_at_most ~= nil
  if competition_only and v.on ~= COMPETITION_END then
    return nil, "competition / champion / lost_at_most need on = \"" .. COMPETITION_END .. "\""
  end
  local item = nil
  if v.item ~= nil then
    item = VRFW.ids.item(v.item)
    if item == nil then return nil, "item " .. tostring(v.item) .. " is not an item of the game or of an active mod" end
  end
  if v.sum ~= nil and (v.count ~= nil or games) then return nil, "sum replaces count: leave count and games out" end
  if v.sum ~= nil and v.sum < 1 then return nil, "sum must be 1 or more" end
  if v.sum ~= nil then count = v.sum end
  if v.goal_state ~= nil and v.progress_state == nil then return nil, "goal_state needs progress_state" end
  if v.progress_state ~= nil and (v.sum ~= nil or games or v.item ~= nil) then
    return nil, "progress_state replaces the counting: leave sum, games and item out"
  end
  if v.progress_state ~= nil and v.goal_state ~= nil and v.count ~= nil then return nil, "goal_state replaces count: leave count out" end
  local measure = v.progress_state ~= nil or v.chains ~= nil
  local source = v.source or (measure and SOURCE_MEASURED or SOURCE_EVENTS)
  if not SOURCES[source] then return nil, "source must be events, measured or chronicle_board" end
  if (source == SOURCE_MEASURED) ~= measure then return nil, "source = \"measured\" goes with progress_state or chains" end
  if SAVE_SOURCES[source] then
    for _, field in ipairs(EVENT_ONLY_FILTERS) do
      if v[field] ~= nil then return nil, field .. " is only known when the event happens: source " .. source .. " cannot read it" end
    end
  end
  if SAVE_SOURCES[source] and v.outcome ~= nil and v.outcome ~= "win" then
    return nil, "source " .. source .. " reads wins: outcome can only be win"
  end
  if source == SOURCE_CHRONICLE_BOARD and v.match_difficulties ~= nil and v.rank_at_least == nil then
    return nil, "source chronicle_board reads match_difficulties only with rank_at_least (else a win at any difficulty)"
  end
  return {
    key = d.key, mod = d.mod, category = v.category, order = math.floor(tonumber(v.order) or 100),
    title = v.title, description = v.description, progress = v.progress, rewards = rewards_of(v.reward or grade.reward),
    cards = cards_of(v.reward_cards), unlock_flags = flags_of(v.unlock_flags),
    figure = figure,
    hidden = v.hidden == true,
    pedestal = grade.pedestal, top = grade.top, letter = grade.letter, rank = grade.rank, colour = grade.colour,
    on = v.on, side = v.side or SIDE_DEFAULT, count = count,
    outcome = v.outcome, goal_difference = v.goal_difference, conceded_at_most = v.conceded_at_most,
    out_of_position_at_least = v.out_of_position_at_least, progress_state = v.progress_state, goal_state = v.goal_state,
    item = item, sum = v.sum ~= nil, arg = v.arg,
    games = games, games_tables = v.games_tables or { GAMES_TABLE_DEFAULT }, option = v.option, option_value = v.option_value,
    option_at_least = v.option_at_least, competition = v.competition and VRFW.crc32(v.competition) or nil,
    champion = v.champion, lost_at_most = v.lost_at_most,
    games_group = v.games_group, games_exclude = v.games_exclude, match_difficulties = v.match_difficulties, rank_at_least = v.rank_at_least,
    technique = v.technique, final_seconds = v.final_seconds, day_of = v.day_of, chains = v.chains,
    source = source,
  }
end

-- The game ids (unsigned) of the rows of `a.games_tables` whose name matches one of the Lua patterns `a.games`, read
-- once: id -> the key its win is kept under (the game id in hex, or with `games_group` the pattern's capture of its
-- name, so the games of one group count once); the achievement's count becomes the number of keys. Call: in a handler.
-- Whether match `name` is one of the achievement's `games_exclude` (never picked, whatever `games` says).
local function excluded(a, name)
  for _, pattern in ipairs(a.games_exclude or {}) do
    if name:find(pattern) then return true end
  end
  return false
end

local function picked_games(a)
  if a.picked ~= nil then return a.picked end
  local picked, keys, total = {}, {}, 0
  for _, table_key in ipairs(a.games_tables) do
    local ok, rows = pcall(VRFW.table.rows, table_key)
    if not ok or type(rows) ~= "table" then
      warn(string.format("%s: game table %s not read: %s", a.key, tostring(table_key), tostring(rows)))
      rows = {}
    end
    for _, row in ipairs(rows) do
      local name, id = row.name, tonumber(row.id)
      if type(name) == "string" and id ~= nil and picked[VRFW.ids.unsigned(id)] == nil and not excluded(a, name) then
        for _, pattern in ipairs(a.games) do
          if name:find(pattern) then
            local unsigned = VRFW.ids.unsigned(id)
            local key = a.games_group and name:match(a.games_group) or string.format("%08X", unsigned)
            picked[unsigned] = key
            if not keys[key] then
              keys[key] = true
              total = total + 1
            end
            break
          end
        end
      end
    end
  end
  a.picked, a.count = picked, math.max(total, 1)
  info(string.format("%s: %d %s picked from the game tables", a.key, total, a.games_group and "match groups" or "matches"))
  return picked
end

-- True when the option `a` names holds its value (always true without one).
local function option_holds(a)
  if a.option == nil then return true end
  local ok, value = pcall(VRFW.option, a.option)
  value = ok and tonumber(value) or nil
  if value == nil then return false end
  if a.option_at_least ~= nil then return value >= a.option_at_least end
  return value == a.option_value
end

-- True when the finished competition run meets the filters of `a`.
local function competition_holds(a)
  local r = VRFW.competition.results.last()
  if r == nil then return false end
  if a.competition ~= nil and VRFW.ids.unsigned(r.kind or 0) ~= VRFW.ids.unsigned(a.competition) then return false end
  if a.champion ~= nil and r.champion ~= a.champion then return false end
  if a.lost_at_most ~= nil and (r.lost or 0) > a.lost_at_most then return false end
  return true
end

-- True when the finished match meets the result filters of `a`.
local function result_holds(a)
  local r = MatchResults.last()
  if r == nil then return false end
  if a.outcome ~= nil and r.outcome ~= a.outcome then return false end
  if a.goal_difference ~= nil and (r.score_for or 0) - (r.score_against or 0) < a.goal_difference then return false end
  if a.conceded_at_most ~= nil and (r.score_against or 0) > a.conceded_at_most then return false end
  if a.out_of_position_at_least ~= nil and (r.out_of_position or 0) < a.out_of_position_at_least then return false end
  if a.games ~= nil and picked_games(a)[VRFW.ids.unsigned(r.game or 0)] == nil then return false end
  if a.match_difficulties ~= nil and not VRFW.lists.index_of(a.match_difficulties, r.difficulty) then return false end
  return true
end

-- The key of the finished match in an achievement's per-match record (its game id in hex, or its `games_group` key).
local function game_key(a)
  local r = MatchResults.last()
  local id = VRFW.ids.unsigned(r and r.game or 0)
  return picked_games(a)[id] or string.format("%08X", id)
end

-- Rank Id -> Order of the declared match ranks (every active mod's defaults match_rank.toml, merged by Id: a later
-- mod's keys win), read once.
local function rank_orders()
  if RANK_ORDERS ~= nil then return RANK_ORDERS end
  RANK_ORDERS = {}
  for _, f in ipairs(VRFW.declarations.defaults(VRFW.match.rank.DEFAULTS)) do
    local ranks = type(f.data) == "table" and f.data.MatchRank or nil
    for id, t in pairs(type(ranks) == "table" and ranks or {}) do
      if type(t) == "table" and tonumber(t.Order) ~= nil then RANK_ORDERS[id] = tonumber(t.Order) end
    end
  end
  return RANK_ORDERS
end

-- True when the ranked win just signalled is at least the rank `a.rank_at_least` (a rank no active mod declares never
-- counts, one warning).
local function rank_holds(a)
  if a.rank_at_least == nil then return true end
  local need = rank_orders()[a.rank_at_least]
  if need == nil then
    if not a.rank_warned then
      a.rank_warned = true
      warn(string.format("%s: rank_at_least %s is not a declared match rank: never counts", a.key, tostring(a.rank_at_least)))
    end
    return false
  end
  return (tonumber(VRFW.flag(VRFW.match.rank.ORDER_FLAG)) or 0) >= need
end

-- True when the event is a use of the move `a.technique` (resolved once with VRFW.technique).
local function technique_holds(a, ev)
  if a.technique == nil then return true end
  if a.technique_id == nil then a.technique_id = VRFW.ids.unsigned(VRFW.technique(a.technique) or 0) end
  return type(ev) == "table" and ev.skill ~= nil and VRFW.ids.unsigned(ev.skill) == a.technique_id
end

-- True when the event happens in the last `a.final_seconds` game seconds of the match's last regular half or in its
-- added time (VRFW.match.period(): `halves` regular halves; extra time is not regular time).
local function final_seconds_hold(a)
  if a.final_seconds == nil then return true end
  local p = VRFW.match.period()
  if type(p) ~= "table" or p.half ~= p.halves then return false end
  return (tonumber(p.clock) or 0) >= (tonumber(p.length) or 0) - a.final_seconds
end

-- The keys of a day_of spec that say where the row and its date are, not values a row must hold.
local DAY_OF_PLACE = { type = true, rows = true, date = true }

-- The day (VRFW.time.month_day) of the declared row `a.day_of` names: { type = <declaration type>, rows = <list key>,
-- date = <field>, <field> = <value>… }: the first row of that type (every active mod and part) in the file's list
-- `rows` (default: the list the type's own name makes, `[[A.B]]`) whose fields hold those values, its `date` table's
-- `month` and `day` (default: the row's own); nil when no such row is read now.
local function declared_day(spec)
  local rows_path = {}
  for word in tostring(spec.rows or spec.type):gmatch("[^.]+") do rows_path[#rows_path + 1] = word end
  for _, file in ipairs(VRFW.files.declarations(spec.type)) do
    local rows = type(file.data) == "table" and file.data or nil
    for _, word in ipairs(rows_path) do rows = type(rows) == "table" and rows[word] or nil end
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      local match = type(row) == "table"
      for field, value in pairs(spec) do
        if match and not DAY_OF_PLACE[field] and row[field] ~= value then match = false end
      end
      local date = match and (spec.date == nil and row or row[spec.date]) or nil
      if type(date) == "table" then
        local day = VRFW.time.month_day(math.floor(tonumber(date.month) or 0), math.floor(tonumber(date.day) or 0))
        if day ~= nil then return day end
      end
    end
  end
  return nil
end

-- True when today (the PC's local date, VRFW.time.local_date) is the day of the declared row `a.day_of` (e.g. a
-- character's birthday row); no such row read now never counts (one warning).
local function day_holds(a)
  if a.day_of == nil then return true end
  if a.day_want == nil then a.day_want = declared_day(a.day_of) end
  local want = a.day_want
  if want == nil then
    if not a.day_warned then
      a.day_warned = true
      warn(string.format("%s: no %s row with a month and a day matches day_of: never counts", a.key, tostring(a.day_of.type)))
    end
    return false
  end
  local _, m, d = VRFW.time.local_date()
  return VRFW.time.month_day(m, d) == want
end

-- The arguments of a hook bus event (ev.args) an item filter and a sum read: the item:added payload
-- { out, item_id, count, source } (docs/framework/catalog.md); `out` receives the inventory handle of a real grant.
local ARG_OUT, ARG_ITEM, ARG_COUNT = 1, 2, 3

-- The item, the count and whether the grant really gave something (a post event whose `out` holds no handle gave
-- nothing: a full inventory) of an event.
local function grant_of(ev)
  if type(ev) ~= "table" then return 0, 0, false end
  local args = type(ev.args) == "table" and ev.args or {}
  local item = tonumber(ev.item_id or args[ARG_ITEM]) or 0
  local count = tonumber(ev.count or args[ARG_COUNT]) or 0
  local given = true
  local out = tonumber(args[ARG_OUT]) or 0
  if ev.phase == "post" and out ~= 0 then given = (tonumber(VRFW.memory.read("u32", out)) or 0) ~= 0 end
  return VRFW.ids.unsigned(item), count, given
end

-- How much one event adds to `a`: the event's count for a summing achievement (0 when it is not a real gain), else 1;
-- 0 when the event names another item than `a.item` or carries another argument than `a.arg`.
local function amount_of(a, ev)
  if a.arg ~= nil and (type(ev) ~= "table" or ev.arg ~= a.arg) then return 0 end
  if a.item == nil and not a.sum then return 1 end
  local item, count, given = grant_of(ev)
  if a.item ~= nil and item ~= a.item then return 0 end
  if not a.sum then return 1 end
  return (given and count > 0) and math.floor(count) or 0
end

-- A shared state as a whole number of 0 or more (0 when unset).
local function state_number(key)
  local ok, v = pcall(VRFW.state.get, key)
  v = ok and tonumber(v) or 0
  return math.max(math.floor(v), 0)
end

-- True when the achievement's progress is measured from the save or a shared state instead of counted from events.
local function is_measured(a)
  return a.progress_state ~= nil or a.chains ~= nil
end

-- Warns once that achievement `a`'s chain boards are not measurable, and why.
local function warn_chains_unmeasurable(a, why)
  if a.chain_warned then return end
  a.chain_warned = true
  warn(string.format("%s: chains %s with rank %s not measurable: %s", a.key, table.concat(a.chains, ", "),
    tostring(a.rank_at_least), why))
end

-- The match tiles of chain board `key` won with rank Order `need` or better, and their number; nil and why when the
-- board is not declared.
local function chain_tiles_at_rank(key, need, orders)
  local ranks, total = ChainProgress.match_ranks(key)
  if ranks == nil then return nil, total end
  local n = 0
  for i = 1, total do
    local id = ranks[i]
    if id ~= nil and (orders[id] or 0) >= need then n = n + 1 end
  end
  return n, total
end

-- The match tiles of every chain board `a.chains` picks won with rank `a.rank_at_least` or better (any win without it)
-- in the active save slot, and their number as the goal; the goal is nil while a selector picks no declared board or
-- the rank is not declared (one warning).
local function chain_measured(a)
  local orders = rank_orders()
  local need = 0
  if a.rank_at_least ~= nil then need = orders[a.rank_at_least] end
  if need == nil then
    warn_chains_unmeasurable(a, "undeclared rank")
    return 0, nil
  end
  local keys, unmatched = ChainProgress.select_keys(a.chains)
  if #unmatched > 0 then
    warn_chains_unmeasurable(a, "no active mod declares a chain board for " .. table.concat(unmatched, ", "))
    return 0, nil
  end
  local won, goal = 0, 0
  for _, key in ipairs(keys) do
    local n, total = chain_tiles_at_rank(key, need, orders)
    if n == nil then
      warn_chains_unmeasurable(a, tostring(total))
      return 0, nil
    end
    won, goal = won + n, goal + total
  end
  if goal < 1 then
    warn_chains_unmeasurable(a, "no match tile")
    return 0, nil
  end
  return won, goal
end

-- The progress and the goal of a measured achievement (progress_state / goal_state, or chains); the goal is nil while
-- the measuring script has not published it.
local function measured(a)
  if a.chains ~= nil then return chain_measured(a) end
  local goal = a.goal_state ~= nil and state_number(a.goal_state) or a.count
  if goal < 1 then return state_number(a.progress_state), nil end
  return math.min(state_number(a.progress_state), goal), goal
end

-- The Chronicle board pieces that have a save slot, with their games (Sources.board_pieces), read once; an empty list
-- (not kept) while the board's tables are not readable yet.
local board_warned = false
local function board()
  if BOARD ~= nil then return BOARD end
  local okP, pieces = pcall(VRFW.table.rows, "vsroute/vs_route_piece")
  local okE, events = pcall(VRFW.table.rows, "vsroute/vs_route_piece_event")
  if not okP or not okE or type(pieces) ~= "table" or type(events) ~= "table" then
    if not board_warned then
      board_warned = true
      warn("the Chronicle board's tables are not readable yet (" .. tostring(okP and events or pieces) .. "): retried on the next read")
    end
    return {}
  end
  BOARD = Sources.board_pieces(pieces, events)
  info(string.format("%d Chronicle board piece slot(s) read for the save-derived achievements", #BOARD))
  return BOARD
end

-- A value of the framework's save service in the active slot (owner VRFW), nil when unset or not readable.
local function save_value(key)
  local ok, v = pcall(VRFW.save.get, key, nil)
  return ok and v or nil
end

-- The readers of the board's clears in the active slot (Sources.piece_won): the retail clear status bytes of the flag
-- block, the own-clear masks and the best ranks of the ranked rows in the save service (route-board.md §4).
local function board_reader()
  local flags = VRFW.game.global(FLAGS_GLOBAL)
  return {
    status = function(slot)
      if flags == nil or slot >= Sources.CHRONICLE_STATUS_SIZE then return nil end
      return VRFW.memory.read("u8", flags + Sources.CHRONICLE_STATUS_OFFSET + slot)
    end,
    own_mask = function(slot) return tonumber(save_value(OWN_CLEAR_KEY .. slot)) or 0 end,
    rank_order = function(slot, difficulty)
      local id = save_value(ROUTE_RANK_KEY .. slot .. "." .. difficulty)
      return type(id) == "string" and rank_orders()[id] or nil
    end,
  }
end

-- The progress the active slot proves for `a` from the Chronicle board, its goal and whether its won-game record grew
-- (the keys merge into the same record the events fill); nil while the board or the rank cannot be read.
local function board_progress(a, doc)
  local pieces = board()
  if #pieces == 0 then return nil end
  local filter = nil
  if a.rank_at_least ~= nil then
    local need = rank_orders()[a.rank_at_least]
    if need == nil then return nil end
    filter = { rank_need = need, difficulties = a.match_difficulties }
  end
  local picked = a.games ~= nil and picked_games(a) or nil
  if picked ~= nil and not a.board_checked then
    a.board_checked = true
    -- A board achievement counts the board's matches: a picked match no square plays could never be won for it.
    local off = Sources.keys_off_board(pieces, picked)
    if #off > 0 then
      a.count = math.max(a.count - Sources.drop_keys(picked, off), 1)
      a.off_board = off
      info(string.format("%s: %d of its matches are on no board piece, left out of it: %s", a.key, #off,
        table.concat(off, " ")))
    end
  end
  local keys, total = Sources.chronicle_keys(pieces, picked, board_reader(), filter)
  if picked == nil then return total, a.count, false end
  doc.games[a.key] = type(doc.games[a.key]) == "table" and doc.games[a.key] or {}
  -- A key left out of the achievement leaves its record too, so the record never passes the count.
  for _, key in ipairs(a.off_board or {}) do doc.games[a.key][key] = nil end
  local merged, grew = Sources.merge(doc.games[a.key], keys)
  return merged, a.count, grew
end

-- The progress `a` has now by its source (never from events), its goal and whether its record grew; nil when it
-- cannot be read now.
local function proven(a, doc)
  if a.source == SOURCE_MEASURED then
    if not option_holds(a) then return nil end
    local n, goal = measured(a)
    if goal == nil then return nil end
    return n, goal, false
  elseif a.source == SOURCE_CHRONICLE_BOARD then
    return board_progress(a, doc)
  end
  return nil
end

-- The achievements earned since the document was last written, in earn order and each once, whose signals wait until
-- it is (a handler of the signal reads the saved document: sending it before the write would let it count on a stale
-- one).
local EARNED_NOW, EARNED_QUEUED = {}, {}

-- Achievement `a` is earned now: its date, its notice waiting for the next listed menu, its signals queued; earned by a
-- save scan (`scan`) its rewards wait for the player's claim. `progress` is the count shown in the log.
local function earn(a, doc, scan, progress)
  doc.earned[a.key] = VRFW.time.stamp()
  doc.news[a.key] = true
  if scan then doc.unclaimed[a.key] = true end
  if not EARNED_QUEUED[a.key] then
    EARNED_QUEUED[a.key] = true
    EARNED_NOW[#EARNED_NOW + 1] = a.key
  end
  info(string.format("earned %s (%s, %d/%d, from %s%s)", a.key, a.letter, progress, progress, a.source,
    scan and ", rewards wait for a claim" or ""))
end

-- Writes `doc`, then sends the signals of the achievements it earned (only once it is saved). A failed write keeps
-- the queue: the store keeps the document with its earns, so the next write that succeeds saves them and signals them.
local function save(doc, what)
  local ok, where = store:put(doc)
  if not ok then
    warn(what .. " not saved: " .. tostring(where))
    return
  end
  local earned = EARNED_NOW
  EARNED_NOW, EARNED_QUEUED = {}, {}
  for _, key in ipairs(earned) do
    for _, name in ipairs({ EARNED_SIGNAL, EARNED_SIGNAL .. "." .. key }) do
      local sent, why = pcall(VRFW.signal, name)
      if not sent then warn(string.format("signal %s not sent: %s", name, tostring(why))) end
    end
  end
end

-- Sets the progress of `a` to what its source proves (a measured state as it is now, a save count never below the
-- saved progress) and earns it at its goal, once. Earned by a scan (`scan`: slot load, screen, rewards list, not an
-- event) its rewards wait until the player claims them (doc.unclaimed, owner 2026-11-23); either way they are paid
-- once (doc.rewarded). True when the document moved.
local function derive(a, doc, scan)
  if doc.earned[a.key] ~= nil then return false end
  local n, goal, moved = proven(a, doc)
  if n == nil then return false end
  local saved = tonumber(doc.progress[a.key])
  local progress, reached = Sources.settle(a.source == SOURCE_MEASURED, saved, n, goal)
  if progress ~= saved then
    doc.progress[a.key] = progress
    moved = true
  end
  if reached then
    earn(a, doc, scan, goal)
    moved = true
  end
  return moved
end

-- True when the event's actor is on the side `a` counts (an event without an actor always counts).
local function side_holds(a, ev)
  if a.side == SIDE_ANY or type(ev) ~= "table" or type(ev.actor) ~= "table" then return true end
  return ev.actor.side == a.side
end

-- Counts one event for every achievement of `trigger`; writes the document when something moved.
local function count_event(trigger, ev)
  local doc, moved = nil, false
  for _, a in ipairs(BY_TRIGGER[trigger] or {}) do
    doc = doc or progress_doc()
    local amount = amount_of(a, ev)
    if a.source == SOURCE_MEASURED then
      if derive(a, doc) then moved = true end
    elseif amount > 0 and doc.earned[a.key] == nil and side_holds(a, ev) and option_holds(a)
        and (not reads_result(a.on) or result_holds(a)) and (a.on ~= COMPETITION_END or competition_holds(a))
        and rank_holds(a) and technique_holds(a, ev) and final_seconds_hold(a) and day_holds(a) then
      local n = (tonumber(doc.progress[a.key]) or 0) + amount
      if a.games ~= nil then
        doc.games[a.key] = type(doc.games[a.key]) == "table" and doc.games[a.key] or {}
        doc.games[a.key][game_key(a)] = true
        n = 0
        for _ in pairs(doc.games[a.key]) do n = n + 1 end
      end
      doc.progress[a.key] = math.min(n, a.count)
      if n >= a.count then earn(a, doc, false, a.count) end
      moved = true
    end
    if SAVE_SOURCES[a.source] and derive(a, doc) then moved = true end
  end
  if moved then save(doc, "progress") end
end

-- Re-reads every achievement whose progress the save slot or a measured state proves (on slot load, when a screen
-- opens, before the rewards are listed); writes the document when something moved. Answers how many it earned now.
local function refresh_derived()
  if #DERIVED == 0 then return 0 end
  local doc, moved, earned = progress_doc(), false, 0
  for _, a in ipairs(DERIVED) do
    local before = doc.earned[a.key]
    if derive(a, doc, true) then moved = true end
    if before == nil and doc.earned[a.key] ~= nil then earned = earned + 1 end
    refresh_step()
  end
  if moved then save(doc, "derived progress") end
  return earned
end

-- the slot load's refresh, as a job (a reader of the document before it ends runs the rest first)
local function refresh_after_load()
  VRFW.job.start(REFRESH_JOB, function()
    IN_REFRESH_JOB = true
    local ok, err = pcall(refresh_derived)
    IN_REFRESH_JOB = false
    if not ok then error(err, 0) end
  end)
end

local function start()
  local schema, why = D.schema("VRFW.Achievement")
  if not schema then
    warn(why .. ": no achievements")
    return
  end
  local decls = D.load(schema, warn)
  local grades, figures = grades_of(decls), figures_of(decls)
  for _, g in pairs(grades) do
    if g.colour ~= nil and COLLECTOR.colours[g.letter] == nil then COLLECTOR.colours[g.letter] = g.colour end
  end
  for _, d in ipairs(decls) do
    if d.entry == "Silhouette" and d.mod and SILHOUETTES[d.mod] == nil then
      SILHOUETTES[d.mod] = { filter = d.v.filter, key = d.v.key }
    end
    if d.entry == "Category" and type(d.v.id) == "string" and CATEGORIES[d.v.id] == nil then
      local icon = d.v.icon
      CATEGORIES[d.v.id] = {
        name = d.v.name,
        icon = type(icon) == "table" and type(icon[1]) == "string" and type(icon[2]) == "string" and icon or nil,
        order = d.v.order,
      }
    end
    if d.entry == "CollectorRank" then
      COLLECTOR.ranks[#COLLECTOR.ranks + 1] = { letter = letter_of(d), min_percent = d.v.min_percent }
    end
    if d.entry == "Achievement" then
      local a, reason = achievement_of(d, grades, figures)
      if a == nil then
        warn(string.format("%s: %s: left out", tostring(d.key or d.where), reason))
      else
        LIST[#LIST + 1] = a
      end
    end
  end
  table.sort(LIST, function(x, y)
    if x.order ~= y.order then return x.order < y.order end
    return x.key < y.key
  end)
  for _, a in ipairs(LIST) do
    if BY_TRIGGER[a.on] == nil then
      BY_TRIGGER[a.on] = {}
      local trigger = a.on
      -- A trigger the framework does not know leaves out its achievements, never the whole screen.
      local ok, err = pcall(VRFW.on, trigger, function(ev) count_event(trigger, ev) end)
      if not ok then
        warn(string.format("%s: %s: its achievements do not count", tostring(trigger), tostring(err)))
      end
    end
    local list = BY_TRIGGER[a.on]
    list[#list + 1] = a
    if a.source ~= SOURCE_EVENTS then DERIVED[#DERIVED + 1] = a end
  end
  if #DERIVED > 0 then
    local ok, err = pcall(VRFW.on, SLOT_LOAD, refresh_after_load)
    if not ok then warn(string.format("%s: %s: the save-derived achievements wait for a screen", SLOT_LOAD, tostring(err))) end
  end
  if #LIST == 0 then
    info("off: no mod declares an achievement")
  else
    info(string.format("on: %d achievements (%d read from the save or a measured state, the others counted from events since the achievement was added)",
      #LIST, #DERIVED))
  end
end

--- Internal: CMND_VRFW_ACHIEVEMENT_COUNT() -> the number of declared achievements.
function VRFW.achievements.count()
  return #LIST
end

--- Internal: CMND_VRFW_ACHIEVEMENT_INFO(index) -> key, title, description, figure model, pedestal model, pedestal top,
--- grade letter, grade rank, hidden of achievement `index` (1-based, screen order); 0 when there is none.
function VRFW.achievements.info(index)
  local a = LIST[math.floor(tonumber(index) or 0)]
  if a == nil then return 0 end
  return a.key, a.title, a.description, a.figure, a.pedestal, a.top, a.letter, a.rank, a.hidden
end

--- Internal: CMND_VRFW_ACHIEVEMENT_STATE(index) -> progress, count, earned (true / false) and the date it was earned
--- of achievement `index` in the active save slot; 0 when there is none.
function VRFW.achievements.state(index)
  local a = LIST[math.floor(tonumber(index) or 0)]
  if a == nil then return 0 end
  if a.games ~= nil then picked_games(a) end
  local doc = progress_doc()
  local earned = doc.earned[a.key]
  local count = a.count
  if is_measured(a) then
    local _, goal = measured(a)
    count = goal or count
  end
  return math.floor(tonumber(doc.progress[a.key]) or 0), count, earned ~= nil, earned or ""
end

-- The showcase is a shelf: one pose row entry per row of at most SHELF achievements of one category (categories in
-- screen order), one place each (the pose row's model places, docs/framework/pose-row.md §2); the list title of a hidden
-- achievement not earned yet.
local SHELF = 5
local HIDDEN_TITLE = "???"
-- The progress line's label of an achievement that declares no `progress` text of its own.
local PROGRESS_TEXT = "vrfw_achievement_progress"
local NO_CATEGORY = ""
local shelf_rows = nil  -- { { label, first, last } … } over LIST, made once (LIST is fixed after start)

-- The label of category `category` on the screen: the crc of its name's text key ([[category]] `name`); none for the
-- achievements with no category.
local function category_label(category)
  local name = (CATEGORIES[category] or {}).name
  return type(name) == "string" and VRFW.crc32(name) or ""
end

-- `pattern` with {name} replaced by `name`.
local function named(pattern, name)
  return (tostring(pattern):gsub("{name}", function() return name end))
end

-- Shows figure `model` dark (locked) or as it is: its mod's silhouette redirects the figure's texture to the mod's
-- dark copy, set before the figure loads (VRFW.files.redirect; a mod without [[silhouette]] shows it as it is).
local function silhouette(model, dark)
  local mod, name = tostring(model or ""):match("^([^.]+)%.(.+)$")
  local s = mod and SILHOUETTES[mod]
  if s == nil then return end
  local ok, why = VRFW.files.redirect(named(s.filter, name), dark and named(s.key, name) or nil)
  if not ok then warn(string.format("%s: silhouette not set: %s", tostring(model), tostring(why))) end
end

-- The shelf rows: the achievements grouped by category (first seen first), cut every SHELF places.
local function rows_of_shelf()
  if shelf_rows ~= nil then return shelf_rows end
  local order, by = {}, {}
  for i, a in ipairs(LIST) do
    local c = a.category or NO_CATEGORY
    if by[c] == nil then
      by[c] = {}
      order[#order + 1] = c
    end
    by[c][#by[c] + 1] = i
  end
  shelf_rows = {}
  for _, c in ipairs(order) do
    local list = by[c]
    for first = 1, #list, SHELF do
      local places = {}
      for k = first, math.min(#list, first + SHELF - 1) do places[#places + 1] = list[k] end
      shelf_rows[#shelf_rows + 1] = { category = c, places = places }
    end
  end
  return shelf_rows
end

--- Internal: CMND_VRFW_ACHIEVEMENT_SHOWCASE(context, i) -> the achievements as a pose row shelf (docs/framework/pose-row.md §2):
--- i = 0 the header (rows, earned / total), i = 1..n shelf row i: its category and earned count, one place per
--- achievement (name, text, grade and progress) with its pedestal and its figure on top, dark until earned (a hidden
--- one not earned shows its pedestal only); 0 when there is none.
function VRFW.achievements.showcase(_, i)
  i = math.floor(tonumber(i) or 0)
  local shelf = rows_of_shelf()
  if i == 0 then
    refresh_derived()
    local earned = 0
    for k = 1, #LIST do
      local _, _, done = VRFW.achievements.state(k)
      if done then earned = earned + 1 end
    end
    return { count = #shelf, info = string.format("%d / %d", earned, #LIST) }
  end
  local row = shelf[i]
  if row == nil then return 0 end
  local places, models, earned_here = {}, {}, 0
  for p, k in ipairs(row.places) do
    local a = LIST[k]
    local progress, count, earned = VRFW.achievements.state(k)
    local secret = a.hidden and not earned
    if earned then earned_here = earned_here + 1 end
    places[p] = {
      title = secret and HIDDEN_TITLE or VRFW.crc32(a.title),
      info = secret and "" or VRFW.crc32(a.description),
      sub = string.format("%s   %d / %d", a.letter, progress, count),
      -- what the counter counts, how far it is and its goal (a hidden one not earned shows none)
      progress = (not secret) and { label = VRFW.crc32(a.progress or PROGRESS_TEXT), done = progress, goal = count } or nil,
      locked = not earned,
    }
    models[#models + 1] = { chara = VRFW.ids.model_body(a.pedestal), slot = p }
  end
  -- the figures after the pedestals: the pedestals take the first slots (their floor shadows)
  for p, k in ipairs(row.places) do
    local a = LIST[k]
    local _, _, earned = VRFW.achievements.state(k)
    if earned or not a.hidden then
      silhouette(a.figure, not earned)
      models[#models + 1] = { chara = VRFW.ids.model_body(a.figure), slot = p, lift = a.top }
    end
  end
  return {
    label = category_label(row.category),
    sub = string.format("%d / %d", earned_here, #row.places),
    locked = true,
    places = places,
    models = models,
  }
end

-- The carousel (CMND_VRFW_ACHIEVEMENT_CATEGORIES): the label of the rewards; the line of an earned one ({1}: the
-- day of its save stamp, «YYYY-MM-DD»).
local REWARD_LABEL = "vrfw_achievement_reward"
local EARNED_ON_TEXT = "vrfw_achievement_earned_on"
-- The claim of rewards a save scan earned (docs/framework/achievements.md §2b, pose-row.md §3.3 `action`): the
-- commands the screen sends, the Accept prompt, the Y prompt and the mark of a place whose rewards wait.
local CLAIM_COMMAND = "CMND_VRFW_ACHIEVEMENT_CLAIM"
local CLAIM_ALL_COMMAND = "CMND_VRFW_ACHIEVEMENT_CLAIM_ALL"
local CLAIM_TEXT = "vrfw_achievement_claim"
local CLAIM_ALL_TEXT = "vrfw_achievement_claim_all"
local CLAIMABLE_TEXT = "vrfw_achievement_claimable"
local category_groups = nil  -- { { category, places = { LIST index … } } … } in screen order, made once (LIST is fixed after start)

-- The achievements grouped by category, each group's achievements in screen order. The groups' order: the
-- category's declared `order` ([[category]]), else the `order` of its first achievement; a tie keeps the first seen.
local function groups_of_categories()
  if category_groups ~= nil then return category_groups end
  local by, list = {}, {}
  for i, a in ipairs(LIST) do
    local c = a.category or NO_CATEGORY
    if by[c] == nil then
      local declared = (CATEGORIES[c] or {}).order
      by[c] = { category = c, places = {}, first = i, order = declared ~= nil and declared or a.order }
      list[#list + 1] = by[c]
    end
    local places = by[c].places
    places[#places + 1] = i
  end
  table.sort(list, function(x, y)
    if x.order ~= y.order then return x.order < y.order end
    return x.first < y.first
  end)
  category_groups = list
  return list
end

-- The rewards of achievement `a` as the screens list them: the label, each item (its id) and its amount, and `cards`: each
-- player card it gives (its card id, the chara param id the game's card fill draws, and the level it is signed at).
local function rewards_view(a)
  local view = { label = VRFW.crc32(REWARD_LABEL), cards = {} }
  for _, r in ipairs(a.rewards) do view[#view + 1] = { item = r.id, count = r.count } end
  for i, c in ipairs(a.cards) do view.cards[i] = { card = c.id, level = c.level } end
  return view
end

-- True when achievement `a` was earned by a save scan, gives something and its rewards wait for the player's claim.
local function claimable(a, doc)
  return doc.earned[a.key] ~= nil and doc.unclaimed[a.key] == true and #a.rewards + #a.cards > 0
end

-- The screen's claim of achievement `a` (pose-row.md §3.3 place `action`): Accept sends CMND_VRFW_ACHIEVEMENT_CLAIM(key).
local function claim_action(a)
  return { command = VRFW.crc32(CLAIM_COMMAND), arg = a.key, label = VRFW.crc32(CLAIM_TEXT),
    badge = VRFW.crc32(CLAIMABLE_TEXT) }
end

-- True when any achievement of the active slot waits for a claim.
local function any_claimable()
  local doc = progress_doc()
  for _, a in ipairs(LIST) do
    if claimable(a, doc) then return true end
  end
  return false
end

-- Achievement `k` (a LIST index) as a carousel place (docs/framework/pose-row.md §3.3): name (`???` while a hidden one
-- is not earned), text, grade, progress, what it gives and, once earned, when; also whether it is earned.
local function place_of(k)
  local a = LIST[k]
  local progress, count, earned, date = VRFW.achievements.state(k)
  local secret = a.hidden and not earned
  local day = earned and (tostring(date):match("^(%d+%-%d+%-%d+)") or tostring(date)) or nil
  return {
    title = secret and HIDDEN_TITLE or VRFW.crc32(a.title),
    info = secret and "" or VRFW.crc32(a.description),
    grade = a.letter,
    -- what the counter counts, how far it is and its goal (a hidden one not earned shows none)
    progress = (not secret) and { label = VRFW.crc32(a.progress or PROGRESS_TEXT), done = progress, goal = count } or nil,
    rewards = rewards_view(a),
    -- earned by a save scan: its rewards wait for the player's claim (Accept sends CMND_VRFW_ACHIEVEMENT_CLAIM)
    action = claimable(a, progress_doc()) and claim_action(a) or nil,
    earned_on = day and { id = VRFW.crc32(EARNED_ON_TEXT), args = { day } } or nil,
    locked = not earned,
  }, earned
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CATEGORIES(context, i) -> the achievements as a pose row carousel
--- (docs/framework/pose-row.md §3.3): i = 0 the header (categories, earned / total of all), i = 1..n category i: its
--- name, icon ([[category]] `icon`), earned / total and one place per achievement (name, text, grade, progress, reward,
--- the day it was earned); every place has its pedestal and its figure on top (slot = the place), the figure dark
--- until earned (the declaring mod's [[silhouette]]); 0 when there is none.
function VRFW.achievements.categories(_, i)
  i = math.floor(tonumber(i) or 0)
  local groups = groups_of_categories()
  if i == 0 then
    local header = VRFW.achievements.showcase(nil, 0)   -- earned / total of every achievement
    -- Y claims every waiting reward at once (pose-row.md §3.3 header `action_all`) while one waits
    local all = any_claimable() and { command = VRFW.crc32(CLAIM_ALL_COMMAND), label = VRFW.crc32(CLAIM_ALL_TEXT) } or nil
    return { count = #groups, info = header.info, action_all = all }
  end
  local g = groups[i]
  if g == nil then return 0 end
  local places, models, earned_here = {}, {}, 0
  for p, k in ipairs(g.places) do
    local place, earned = place_of(k)
    places[p] = place
    -- every place stands its figure on its grade's pedestal: in colour once earned, dark before (its mod's
    -- [[silhouette]], redirected before the figure loads)
    local a = LIST[k]
    if earned then earned_here = earned_here + 1 end
    silhouette(a.figure, not earned)
    models[#models + 1] = { chara = VRFW.ids.model_body(a.pedestal), slot = p }
    models[#models + 1] = { chara = VRFW.ids.model_body(a.figure), slot = p, lift = a.top }
  end
  local icon = (CATEGORIES[g.category] or {}).icon
  return {
    label = category_label(g.category),
    sub = string.format("%d / %d", earned_here, #g.places),
    earned = earned_here,
    total = #g.places,
    icon_atlas = icon and icon[1] or "",
    icon_sprite = icon and icon[2] or "",
    locked = true,
    places = places,
    models = models,
  }
end

--- Internal: CMND_VRFW_ACHIEVEMENT_ENTRIES() -> the achievements as a showroom source (docs/framework/showroom.md §3):
--- { entries, ranks } packed for CMND_VRFW_SHOWROOM_LOAD (group = the category's place, entry n = items[n]),
--- groups = { { label, icon_atlas, icon_sprite } … } in screen order, items = { { key, title, info, letter, colour,
--- figure, base, secret, earned, claimable, progress, rewards, earned_on } … } and colours = { [grade letter] = colour }
--- (the collector rank's letter is drawn in its grade's colour).
function VRFW.achievements.entries()
  refresh_derived()
  local doc = progress_doc()
  local groups, items, wire = {}, {}, {}
  for g, group in ipairs(groups_of_categories()) do
    local icon = (CATEGORIES[group.category] or {}).icon
    groups[g] = { label = category_label(group.category),
      icon_atlas = icon and icon[1] or "", icon_sprite = icon and icon[2] or "" }
    for _, k in ipairs(group.places) do
      local a = LIST[k]
      local place, earned = place_of(k)
      local progress, count = VRFW.achievements.state(k)
      local waits = claimable(a, doc)
      items[#items + 1] = {
        key = a.key, title = place.title, info = place.info, letter = a.letter, colour = a.colour,
        figure = a.figure, base = a.pedestal, secret = a.hidden and not earned, earned = earned, claimable = waits,
        progress = place.progress, rewards = place.rewards, earned_on = place.earned_on,
      }
      wire[#wire + 1] = { key = a.key, group = g, rank = a.rank, done = progress, goal = count, earned = earned,
        claimable = waits, hidden = a.hidden }
    end
  end
  return { entries = Showroom.pack_entries(wire), ranks = Showroom.pack_ranks(COLLECTOR.ranks), groups = groups,
    items = items, colours = COLLECTOR.colours }
end

-- The ids of the rewards an entry `saved` of `rewarded` holds, as a set: what was paid counts by its item or card id,
-- however it was written. New entries are id text (VRFW.ids.hex_text); older saves hold the item's or card's name as
-- its declaration said it then (`tk_bb000001`, `VR.Currency.Passion_Points`, a mod's `<mod>.<name>`).
local function paid_ids(saved)
  local paid = {}
  for name in pairs(type(saved) == "table" and saved or {}) do
    local item, card = VRFW.ids.item(name), VRFW.ids.parse(name, { hash_names = true })
    if item ~= nil then paid[item] = true end
    if card ~= nil then paid[card] = true end
  end
  return paid
end

--- Internal: CMND_VRFW_ACHIEVEMENT_REWARDS() -> the rewards earned and not paid yet in the active save slot:
--- { { key, item = <item id>, count, name = <item name> } | { key, card = <card id>, level, name = <card name> } … }
--- (the menu side pays them, docs/framework/achievements.md §2b).
function VRFW.achievements.rewards()
  refresh_derived()
  local doc, out = progress_doc(), {}
  for _, a in ipairs(LIST) do
    if doc.earned[a.key] ~= nil and not doc.unclaimed[a.key] then
      local paid = paid_ids(doc.rewarded[a.key])
      for _, r in ipairs(a.rewards) do
        if not paid[r.id] then out[#out + 1] = { key = a.key, item = r.id, count = r.count, name = r.item } end
      end
      for _, c in ipairs(a.cards) do
        if not paid[c.id] then out[#out + 1] = { key = a.key, card = c.id, level = c.level, name = c.card } end
      end
    end
  end
  return out
end

--- Internal: CMND_VRFW_ACHIEVEMENT_RECHECK() -> how many achievements the save already proves were earned now (the save
--- check «Revisar errores», docs/framework/save-check.md); their rewards wait for the player's claim, as any save scan's.
function VRFW.achievements.recheck()
  return refresh_derived()
end

--- Internal: CMND_VRFW_ACHIEVEMENT_NEWS() -> the achievements earned whose notice was not shown yet in the active save
--- slot: { { key, title = <text key> } … } in screen order (the menu side shows them, docs/framework/achievements.md §2c).
--- Reads the document as it is: the menu side asks CMND_VRFW_ACHIEVEMENT_REWARDS first, which settles it.
function VRFW.achievements.news()
  local doc, out = progress_doc(), {}
  for _, a in ipairs(LIST) do
    if doc.news[a.key] and doc.earned[a.key] ~= nil then out[#out + 1] = { key = a.key, title = a.title } end
  end
  return out
end

--- Internal: CMND_VRFW_ACHIEVEMENT_NOTICED(key) -> true: the notice of achievement `key` was shown; it is never shown
--- again in the slot (false when the slot's document could not be written: it shows again on the next visit).
function VRFW.achievements.noticed(key)
  local doc = progress_doc()
  key = tostring(key)
  if not doc.news[key] then return true end
  doc.news[key] = nil
  local ok, where = store:put(doc)
  if not ok then
    warn("notice not saved: " .. tostring(where))
    return false
  end
  return true
end

--- Internal: CMND_VRFW_ACHIEVEMENT_UNLOCKS() -> the global bit flag names of every achievement earned in the active
--- save slot (`unlock_flags`), each once: the menu side turns each one on (docs/framework/achievements.md §2c).
--- Reads the document as it is: the menu side asks CMND_VRFW_ACHIEVEMENT_REWARDS first, which settles it.
function VRFW.achievements.unlocks()
  local doc, out, seen = progress_doc(), {}, {}
  for _, a in ipairs(LIST) do
    if doc.earned[a.key] ~= nil then
      for _, name in ipairs(a.unlock_flags) do
        if not seen[name] then
          seen[name] = true
          out[#out + 1] = name
        end
      end
    end
  end
  return out
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CLAIM(key) -> true when achievement `key` was earned by a save scan and its rewards
--- waited for a claim: they join the rewards list (paid on the next listed menu, once); false otherwise.
function VRFW.achievements.claim(key)
  local doc = progress_doc()
  key = tostring(key)
  if doc.earned[key] == nil or not doc.unclaimed[key] then return false end
  doc.unclaimed[key] = nil
  local ok, where = store:put(doc)
  if not ok then
    doc.unclaimed[key] = true   -- not saved: the rewards keep waiting, never listed from an unsaved claim
    warn("claim not saved: " .. tostring(where))
    return false
  end
  info("rewards claimed: " .. key)
  return true
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CLAIM_ALL() -> how many achievements had rewards waiting for a claim: they all join
--- the rewards list (paid on the next listed menu, once each); 0 when none waited or the claim was not saved.
function VRFW.achievements.claim_all()
  local doc, claimed = progress_doc(), {}
  for _, a in ipairs(LIST) do
    if claimable(a, doc) then claimed[#claimed + 1] = a.key end
  end
  if #claimed == 0 then return 0 end
  for _, key in ipairs(claimed) do doc.unclaimed[key] = nil end
  local ok, where = store:put(doc)
  if not ok then
    for _, key in ipairs(claimed) do doc.unclaimed[key] = true end
    warn("claim not saved: " .. tostring(where))
    return 0
  end
  info(string.format("rewards claimed: %d (%s)", #claimed, table.concat(claimed, ", ")))
  return #claimed
end

--- Internal: CMND_VRFW_ACHIEVEMENT_REWARDED(key, id) -> true: that reward of that achievement (its item or card id) was
--- given; it is kept in the slot's document by its id and never paid again, whatever name its declaration gives it later.
function VRFW.achievements.rewarded(key, id)
  local doc = progress_doc()
  key = tostring(key)
  local paid = VRFW.ids.hex_text(id)
  doc.rewarded[key] = type(doc.rewarded[key]) == "table" and doc.rewarded[key] or {}
  doc.rewarded[key][paid] = true
  local ok, where = store:put(doc)
  if not ok then warn("reward not saved: " .. tostring(where)) end
  info(string.format("reward paid: %s %s", key, paid))
  return true
end

start()
