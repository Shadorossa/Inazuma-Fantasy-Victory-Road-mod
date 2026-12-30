-- vrfw: order = 10
-- VRFW's scripts of Modes Achievements: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Achievements: the declared VRFW.Achievement conditions counted from events, kept per save slot (docs/framework/achievements.md).

--- Internal: The declared achievements of the script VM and their saved progress, answered by CMND_VRFW_ACHIEVEMENT_*.
VRFW.achievements = VRFW.achievements or {}

local D = VRFW.declarations
local EventFilter = require "lib/match/event_filter"
local MatchResults = require "lib/match/results"
local ChainProgress = require "lib/teams/chain_progress"
local Showroom = require "lib/showroom"
local GameAchievements = require "lib/game_achievements"
local Sources = VRFW.achievement_sources

local info, warn = VRFW.logger("achievements")

-- The save document of the progress (one per save slot) and its format version.
local DOCUMENT, DOCUMENT_VERSION = "achievements.json", 1
-- Where an achievement's progress comes from (`source`): events counted after the achievement was added, a measure
-- (a shared state another script publishes, or a chain board's won tiles in the save: `measured`), or the Chronicle
-- board's clears the save slot holds (docs/framework/achievements.md §1b).
local SOURCE_EVENTS, SOURCE_MEASURED, SOURCE_CHRONICLE_BOARD = "events", "measured", "chronicle_board"
-- An achievement of the game (`game`): the game counts it, keeps it and pays it.
local SOURCE_GAME = "game"
local SAVE_SOURCES = { [SOURCE_CHRONICLE_BOARD] = true }
local SOURCES = { [SOURCE_EVENTS] = true, [SOURCE_MEASURED] = true, [SOURCE_CHRONICLE_BOARD] = true }
-- The filters only an event can tell: a source read from the save refuses them.
local EVENT_ONLY_FILTERS = { "option", "day_of", "technique", "final_seconds", "item", "sum", "arg", "goal_difference",
  "conceded_at_most", "out_of_position_at_least", "competition", "champion", "lost_at_most" }
-- The trigger that re-reads every save-derived achievement: the game has applied a slot's save. Not `save:slot_load`: a
-- switch of slot fires it while the other slot's game is still in memory.
local SAVE_APPLIED = "save:loaded:post"
-- The flag block of the save (Features/MatchResults/Code/match_exp.toml [[VRFW.Global]]): the Chronicle clear status bytes live in it.
local FLAGS_GLOBAL = "MatchExpFlags"
-- The save keys (owner VRFW) of the own-clear masks and the ranked rows of the Chronicle board (route-board.md §4).
local OWN_CLEAR_KEY, ROUTE_RANK_KEY = "route_clear.", "route_rank."
-- The signal sent once per achievement earned (docs/framework/achievements.md §2c): the plain one for every
-- achievement, and the one named after the achievement's key (`VRFW.achievement_earned.<key>`).
local EARNED_SIGNAL = "VRFW.achievement_earned"
-- What an achievement with `levels` writes in each of them, never at its top.
local LEVEL_ONLY_FIELDS = { "grade", "count", "reward", "reward_cards" }

local LIST = {}       -- the achievements in screen order (achievement_of)
local BY_KEY = {}     -- key -> achievement
local BY_TRIGGER = {} -- trigger -> { achievement, … }
local CATEGORIES = {}  -- category id -> { name = text key, icon = { atlas, sprite } | nil, order = n | nil } ([[category]])
local COLLECTOR = { ranks = {}, colours = {} } -- [[collector_rank]] { letter, min_percent } and grade letter -> colour
local DERIVED = {}     -- the achievements whose progress is re-read from the save or a measured state, in LIST order
local BOARD = nil      -- the Chronicle board pieces (Sources.board_pieces), read once in a handler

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

-- The declared grades by key `<mod>.<id>`: { letter, rank, pedestal, reward, colour }.
local function grades_of(decls)
  local grades = {}
  for _, d in ipairs(decls) do
    if d.entry == "Grade" and d.key then
      grades[d.key] = { letter = letter_of(d), rank = d.v.rank, pedestal = d.v.pedestal, reward = d.v.reward,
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
-- `<mod>.<model>` (its sprite and menu body go by that name).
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

-- The levels of achievement `v` of mod `mod`, easiest first: { { count | percent, letter, rank, colour, pedestal, rewards,
-- cards } … }. Without `levels` the achievement is one level, the fields at its top; nil and the reason when one is wrong.
local function levels_of(v, mod, grades)
  local declared = v.levels
  if declared == nil then
    declared = { { percent = 100, grade = v.grade, reward = v.reward, reward_cards = v.reward_cards } }
  elseif #declared == 0 then
    return nil, "levels is empty"
  else
    for _, field in ipairs(LEVEL_ONLY_FIELDS) do
      if v[field] ~= nil then return nil, field .. " belongs to each of its levels" end
    end
  end
  local levels = {}
  for i, l in ipairs(declared) do
    local grade = grade_of(grades, mod, l.grade)
    if grade == nil then return nil, "grade " .. tostring(l.grade) .. " is not declared" end
    local count, percent = tonumber(l.count), tonumber(l.percent)
    if (count == nil) == (percent == nil) then return nil, string.format("level %d needs one of count / percent", i) end
    local before = levels[i - 1]
    if (count or percent) < 1 or (percent or 0) > 100 or before and (count or percent) <= (before.count or before.percent) then
      return nil, string.format("level %d must ask for more than the level before", i)
    end
    if before and (before.count == nil) ~= (count == nil) then return nil, "its levels mix count and percent" end
    levels[i] = {
      count = count and math.floor(count), percent = percent, letter = grade.letter, rank = grade.rank, colour = grade.colour,
      pedestal = grade.pedestal, rewards = rewards_of(l.reward or grade.reward), cards = cards_of(l.reward_cards),
    }
  end
  return levels
end

-- The grades of the game's own achievements ([[game_family]]) by family and by achievement id: { <grade> … }, tier by tier.
local function game_grades_of(decls, grades)
  local by = {}
  for _, d in ipairs(decls) do
    if d.entry == "GameFamily" then
      local list = {}
      for i, ref in ipairs(d.v.grades or {}) do list[i] = grade_of(grades, d.mod, ref) end
      for _, family in ipairs(d.v.families or {}) do by[family] = list end
      for _, name in ipairs(d.v.achievements or {}) do
        local id = VRFW.ids.parse(name, { hash_names = true })
        if id ~= nil then by[id] = list end
      end
    end
  end
  return by
end

-- What every achievement shows, whatever counts it: put on `a` from declaration `d`, with its `levels` and `figure`.
local function shown_as(a, d, levels, figure)
  local v = d.v
  a.levels, a.figure = levels, figure
  a.mod, a.category, a.order = d.mod, v.category, math.floor(tonumber(v.order) or 100)
  a.title, a.description, a.progress, a.hidden = v.title, v.description, v.progress, v.hidden == true
  a.unlock_flags = flags_of(v.unlock_flags)
  return a
end

-- The achievement of declaration `d` that shows achievements of the game: its levels are their tiers, with the game's goals
-- and rewards and the grades of their family; nil and the reason when it cannot be shown.
local function game_achievement_of(d, game_grades, figures)
  local v = d.v
  local figure = figures[tostring(v.figure)]
  if figure == nil then return nil, "figure " .. tostring(v.figure) .. " is not declared" end
  local game, why = GameAchievements.joined(v.game)
  if game == nil then return nil, why end
  local family = game_grades[game.trophies[1]] or game_grades[game.family]
  if family == nil or #family == 0 then return nil, "no [[game_family]] gives the grades of " .. tostring(game.family) end
  local levels = {}
  for i, level in ipairs(game.levels) do
    local grade = family[i] or family[#family]
    levels[i] = { count = level.goal, letter = grade.letter, rank = grade.rank, colour = grade.colour,
      pedestal = grade.pedestal, rewards = level.rewards, cards = {} }
  end
  return shown_as({ key = d.key, game = game, source = SOURCE_GAME, count = levels[#levels].count }, d, levels, figure)
end

-- The checked achievement of declaration `d`; nil and the reason when it cannot be counted.
local function achievement_of(d, grades, figures, game_grades)
  local v = d.v
  if v.game ~= nil then return game_achievement_of(d, game_grades, figures) end
  if v.title == nil or v.description == nil then return nil, "it needs a title and a description" end
  local levels, wrong = levels_of(v, d.mod, grades)
  if levels == nil then return nil, wrong end
  local figure = figures[tostring(v.figure)]
  if figure == nil then return nil, "figure " .. tostring(v.figure) .. " is not declared" end
  if v.coming ~= nil then
    return shown_as({ key = d.key, coming = tostring(v.coming), source = SOURCE_EVENTS, count = levels[#levels].count or 1 }, d, levels, figure)
  end
  if v.on == nil then return nil, "it needs `on`, what counts for it (or `coming`)" end
  local a, why = EventFilter.parse(d.key, v, v.chains ~= nil)
  if a == nil then return nil, why end
  if v.chains ~= nil and not (type(v.chains) == "table" and #v.chains > 0) then
    return nil, "chains needs a list of chain keys or key prefixes ending in *"
  end
  if v.chains ~= nil and (v.progress_state ~= nil or v.sum ~= nil or v.games ~= nil or v.item ~= nil or v.count ~= nil) then
    return nil, "chains measures the progress from the save: leave progress_state, sum, games, item and count out"
  end
  if v.goal_state ~= nil and v.progress_state == nil then return nil, "goal_state needs progress_state" end
  if v.progress_state ~= nil and (v.sum ~= nil or a.games or v.item ~= nil) then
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
  if levels[#levels].count ~= nil then a.count = levels[#levels].count end
  a.progress_state, a.goal_state, a.chains, a.source = v.progress_state, v.goal_state, v.chains, source
  return shown_as(a, d, levels, figure)
end

-- The key of the finished match in an achievement's per-match record (its game id in hex, or its `games_group` key).
local function game_key(a)
  local r = MatchResults.last()
  local id = VRFW.ids.unsigned(r and r.game or 0)
  return EventFilter.picked_games(a)[id] or string.format("%08X", id)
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
  local orders = EventFilter.rank_orders()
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
      return type(id) == "string" and EventFilter.rank_orders()[id] or nil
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
    local need = EventFilter.rank_orders()[a.rank_at_least]
    if need == nil then return nil end
    filter = { rank_need = need, difficulties = a.match_difficulties }
  end
  local picked = a.games ~= nil and EventFilter.picked_games(a) or nil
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
    if not EventFilter.option_holds(a) then return nil end
    local n, goal = measured(a)
    if goal == nil then return nil end
    return n, goal, false
  elseif a.source == SOURCE_CHRONICLE_BOARD then
    return board_progress(a, doc)
  end
  return nil
end

-- The name level `i` of `a` is kept under in the document: the last one is the achievement's own key, so an achievement that
-- gains levels keeps what a save earned of it.
local function level_key(a, i)
  return i == #a.levels and a.key or a.key .. "#" .. i
end

-- What level `i` of `a` asks for: its count, or its share of `total` (default: the achievement's whole count).
local function goal_of(a, i, total)
  local level = a.levels[i]
  if level.count ~= nil then return level.count end
  return math.max(math.ceil((total or a.count) * level.percent / 100), 1)
end

-- How many levels of `a` the slot reached (each one asks for more than the one before).
local function reached(a, doc)
  local n = 0
  for i = 1, #a.levels do
    if doc.earned[level_key(a, i)] ~= nil then n = i end
  end
  return n
end

-- The achievements earned since the document was last written, in earn order and each once, whose signals wait until
-- it is (a handler of the signal reads the saved document: sending it before the write would let it count on a stale
-- one).
local EARNED_NOW, EARNED_QUEUED = {}, {}

-- Earns every level of `a` that `progress` reaches and the slot had not: its date and its notice waiting for the next
-- listed menu, and with the last one the achievement's signals queued; earned by a save scan (`scan`) their rewards wait
-- for the player's claim. `total`: what a level's share is taken of (goal_of). True when one was earned.
local function earn(a, doc, scan, progress, total)
  local moved = false
  for i, level in ipairs(a.levels) do
    local key, goal = level_key(a, i), goal_of(a, i, total)
    if doc.earned[key] == nil and progress >= goal then
      moved = true
      doc.earned[key] = VRFW.time.stamp()
      doc.news[key] = true
      if scan then doc.unclaimed[key] = true end
      if key == a.key and not EARNED_QUEUED[key] then
        EARNED_QUEUED[key] = true
        EARNED_NOW[#EARNED_NOW + 1] = key
      end
      info(string.format("earned %s level %d/%d (%s, %d/%d, from %s%s)", a.key, i, #a.levels, level.letter, progress, goal,
        a.source, scan and ", rewards wait for a claim" or ""))
    end
  end
  return moved
end

-- Brings what the slot holds of `a` to its levels of now: one already earned stays earned whole, with its count full, also when
-- it asked for less then, and the levels under the last one are earned with it (their rewards wait for a claim). True when
-- the document moved.
local function fit_levels(a, doc)
  if #a.levels == 1 or doc.earned[a.key] == nil then return false end
  local moved = false
  if a.source ~= SOURCE_MEASURED and (tonumber(doc.progress[a.key]) or 0) < a.count then
    doc.progress[a.key], moved = a.count, true
  end
  for i = 1, #a.levels - 1 do
    local key = level_key(a, i)
    if doc.earned[key] == nil then
      doc.earned[key], doc.unclaimed[key], moved = VRFW.time.stamp(), true, true
    end
  end
  return moved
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

-- True while the active save is a mode's own game: its board and story are what the mode set, not what the player did.
local function in_mode_game()
  local ok, reserved = pcall(function() return VRFW.slots.ready() and VRFW.slots.reserved(VRFW.slots.active()) end)
  return ok and reserved == true
end

-- Sets the progress of `a` to what its source proves (a measured state as it is now, a save count never below the
-- saved progress) and earns it at its goal, once. Earned by a scan (`scan`: slot load, screen, rewards list, not an
-- event) its rewards wait until the player claims them (doc.unclaimed, owner 2026-11-23); either way they are paid
-- once (doc.rewarded). Nothing is proven by a mode's own game. True when the document moved.
local function derive(a, doc, scan)
  if doc.earned[a.key] ~= nil or in_mode_game() then return false end
  local n, goal, moved = proven(a, doc)
  if n == nil then return false end
  local saved = tonumber(doc.progress[a.key])
  local progress = Sources.settle(a.source == SOURCE_MEASURED, saved, n, goal)
  if progress ~= saved then
    doc.progress[a.key] = progress
    moved = true
  end
  if earn(a, doc, scan, progress, goal) then moved = true end
  return moved
end

-- Counts one event for every achievement of `trigger`; writes the document when something moved.
local function count_event(trigger, ev)
  local doc, moved = nil, false
  for _, a in ipairs(BY_TRIGGER[trigger] or {}) do
    doc = doc or progress_doc()
    if a.source == SOURCE_MEASURED then
      if derive(a, doc) then moved = true end
    elseif doc.earned[a.key] == nil then
      local amount = EventFilter.amount(a, ev)
      if amount > 0 then
        local n = (tonumber(doc.progress[a.key]) or 0) + amount
        if a.games ~= nil then
          doc.games[a.key] = type(doc.games[a.key]) == "table" and doc.games[a.key] or {}
          doc.games[a.key][game_key(a)] = true
          n = 0
          for _ in pairs(doc.games[a.key]) do n = n + 1 end
        end
        doc.progress[a.key] = math.min(n, a.count)
        earn(a, doc, false, doc.progress[a.key])
        moved = true
      end
    end
    if SAVE_SOURCES[a.source] and derive(a, doc) then moved = true end
  end
  if moved then save(doc, "progress") end
end

-- Re-reads every achievement whose progress the save slot or a measured state proves (on slot load, when a screen
-- opens, before the rewards are listed) and brings the slot to the levels of now; writes the document when something moved.
-- Answers how many levels it earned now.
local function refresh_derived()
  local doc, moved, earned = progress_doc(), false, 0
  for _, a in ipairs(LIST) do
    if fit_levels(a, doc) then moved = true end
  end
  for _, a in ipairs(DERIVED) do
    local before = reached(a, doc)
    if derive(a, doc, true) then moved = true end
    earned = earned + reached(a, doc) - before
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

-- The keys of the achievements another one stands in for (`replaces`: the locked one that announced it), as a set.
local function replaced_keys(decls)
  local out = {}
  for _, d in ipairs(decls) do
    if d.entry == "Achievement" and d.v.replaces ~= nil then out[d.mod .. "." .. tostring(d.v.replaces)] = true end
  end
  return out
end

-- Counts achievement `a` on its trigger.
local function listen(a)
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

local function start()
  local schema, why = D.schema("VRFW.Achievement")
  if not schema then
    warn(why .. ": no achievements")
    return
  end
  local decls = D.load(schema, warn)
  local grades, figures, replaced = grades_of(decls), figures_of(decls), replaced_keys(decls)
  local game_grades = game_grades_of(decls, grades)
  for _, g in pairs(grades) do
    if g.colour ~= nil and COLLECTOR.colours[g.letter] == nil then COLLECTOR.colours[g.letter] = g.colour end
  end
  for _, d in ipairs(decls) do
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
    if d.entry == "Achievement" and not replaced[d.key] then
      local a, reason = achievement_of(d, grades, figures, game_grades)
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
    BY_KEY[a.key] = a
    if a.on ~= nil then listen(a) end
  end
  if #LIST > 0 then
    local ok, err = pcall(VRFW.on, SAVE_APPLIED, refresh_after_load)
    if not ok then warn(string.format("%s: %s: the save-derived achievements wait for a screen", SAVE_APPLIED, tostring(err))) end
  end
  if #LIST == 0 then
    info("off: no mod declares an achievement")
  else
    info(string.format("on: %d achievements (%d read from the save or a measured state, the others counted from events since the achievement was added)",
      #LIST, #DERIVED))
  end
end

-- True when level `i` of achievement `a` was earned by a save scan, gives something and its rewards wait for the player's claim.
local function claimable(a, i, doc)
  local key, level = level_key(a, i), a.levels[i]
  return doc.earned[key] ~= nil and doc.unclaimed[key] == true and #level.rewards + #level.cards > 0
end

-- Where the slot stands with `a`: its progress, the goals of its levels in order, how many it reached and, level by level,
-- whether its rewards wait for the player's claim.
local function standing(a, doc)
  if a.games ~= nil then EventFilter.picked_games(a) end
  local total = a.count
  if is_measured(a) then
    local _, goal = measured(a)
    total = goal or total
  end
  local goals, waits = {}, {}
  for i = 1, #a.levels do goals[i] = goal_of(a, i, total) end
  if a.source == SOURCE_GAME then
    local progress, held, game_waits = GameAchievements.standing(a.game)
    return progress, goals, held, game_waits
  end
  for i = 1, #a.levels do waits[i] = claimable(a, i, doc) end
  return math.floor(tonumber(doc.progress[a.key]) or 0), goals, a.coming == nil and reached(a, doc) or 0, waits
end

-- What the screens show as the name of `a`: a text id, or the game's own name of it as it is.
local function title_of(a)
  if a.title == nil then return GameAchievements.name(a.game) end
  return VRFW.crc32(a.title)
end

-- The text id of what `a` asks for ({1} = the goal).
local GAME_GOAL_TEXT = "vrfw_achievement_game_goal"
local function description_of(a)
  return VRFW.crc32(a.description or GAME_GOAL_TEXT)
end

--- Internal: The achievements that give item `item` and still can (not earned, or their reward waits for a claim): { { title,
--- description = text ids (the title a text when it is the game's), hidden, letter, progress, count, claim } }, in screen order,
--- then the game's own that none of them shows, with `flag` (it has no number to reach) and `time` (its goal is seconds) (docs/framework/how-to-get.md).
function VRFW.achievements.giving(item)
  local out, doc, shown = {}, progress_doc(), {}
  -- Whether a level gives the item.
  local function gives(level)
    for _, reward in ipairs(level.rewards) do
      if VRFW.ids.unsigned(reward.id) == item then return true end
    end
    return false
  end
  for _, a in ipairs(LIST) do
    local progress, goals, held, waits = standing(a, doc)
    for i, level in ipairs(a.levels) do
      local claim = waits[i]
      if a.coming == nil and (i > held or claim) and gives(level) then
        out[#out + 1] = { title = title_of(a), description = description_of(a), hidden = a.hidden and held == 0,
          letter = level.letter, progress = math.min(progress, goals[i]), count = goals[i], claim = claim }
        break
      end
    end
    for _, id in ipairs(a.source == SOURCE_GAME and a.game.trophies or {}) do shown[id] = true end
  end
  for _, own in ipairs(GameAchievements.giving(item, shown)) do
    out[#out + 1] = { title = own.title, description = VRFW.crc32(GAME_GOAL_TEXT), progress = own.progress, count = own.goal,
      claim = own.claim, flag = own.flag, time = own.time }
  end
  return out
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CARDS() -> the ids of the player cards the declared achievements give (`reward_cards`).
function VRFW.achievements.cards()
  local out = {}
  for _, a in ipairs(LIST) do
    for _, level in ipairs(a.levels) do
      for _, reward in ipairs(level.cards) do out[#out + 1] = reward.id end
    end
  end
  return out
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CARD_LOCK(card id) -> the title (text key) of the first achievement that gives card
--- `card` while none of those is earned in the active save slot, and whether the screen hides that title; 0 when no
--- achievement keeps the card (docs/framework/achievements.md §2d).
function VRFW.achievements.card_lock(card)
  card = VRFW.ids.unsigned(tonumber(card) or 0)
  local earned, lock = progress_doc().earned, nil
  for _, a in ipairs(LIST) do
    for i, level in ipairs(a.levels) do
      for _, reward in ipairs(level.cards) do
        if reward.id == card then
          if earned[level_key(a, i)] ~= nil then return 0 end
          lock = lock or a
        end
      end
    end
  end
  if lock == nil then return 0 end
  return lock.title, lock.hidden
end

local HIDDEN_TITLE = "???"
-- The progress line's label of an achievement that declares no `progress` text of its own.
local PROGRESS_TEXT = "vrfw_achievement_progress"
local NO_CATEGORY = ""

-- The label of category `category` on the screen: the crc of its name's text key ([[category]] `name`); none for the
-- achievements with no category.
local function category_label(category)
  local name = (CATEGORIES[category] or {}).name
  return type(name) == "string" and VRFW.crc32(name) or ""
end

-- The label of the rewards; the line of an earned level ({1}: the day of its save stamp, «YYYY-MM-DD»); the line of an
-- achievement whose mode is still to come: in a version with a number ({1}), or some day.
local REWARD_LABEL = "vrfw_achievement_reward"
local EARNED_ON_TEXT = "vrfw_achievement_earned_on"
local COMING_IN_TEXT, COMING_LATER_TEXT = "vrfw_achievement_coming_in", "vrfw_achievement_coming_later"
-- What `ships_in` and `coming` say of content that has no version yet.
local NO_VERSION = "later"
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

-- The rewards of a level as the screens list them: the label, each item (its id) and its amount, and `cards`: each
-- player card it gives (its card id, the chara param id the game's card fill draws, and the level it is signed at).
local function rewards_view(level)
  local view = { label = VRFW.crc32(REWARD_LABEL), cards = {} }
  for _, r in ipairs(level.rewards) do view[#view + 1] = { item = r.id, count = r.count } end
  for i, c in ipairs(level.cards) do view.cards[i] = { card = c.id, level = c.level } end
  return view
end

-- The keys of the levels of `a` whose rewards wait for a claim (none of an achievement of the game: the game keeps them).
local function waiting_levels(a, doc)
  local keys = {}
  for i = 1, #a.levels do
    if claimable(a, i, doc) then keys[#keys + 1] = level_key(a, i) end
  end
  return keys
end

-- The line of an achievement whose mode is still to come; nil for one that can be earned now.
local function coming_line(a)
  if a.coming == nil then return nil end
  if a.coming == NO_VERSION then return { id = VRFW.crc32(COMING_LATER_TEXT), args = {} } end
  return { id = VRFW.crc32(COMING_IN_TEXT), args = { a.coming } }
end

-- Achievement `a` as an item of the showroom (docs/framework/achievements.md §3): the level being worked on (the last one
-- once all are reached) gives its goal, letter, colour and base; `steps` holds every level.
local function item_of(a, doc)
  local progress, goals, held, claims = standing(a, doc)
  local now, steps, waits = math.min(held + 1, #a.levels), {}, nil
  for i, level in ipairs(a.levels) do
    local day = i <= held and tostring(doc.earned[level_key(a, i)] or ""):match("^(%d+%-%d+%-%d+)") or nil
    steps[i] = {
      goal = goals[i], letter = level.letter, colour = level.colour, base = level.pedestal,
      earned = i <= held, claimable = i <= held and claims[i], rewards = rewards_view(level),
      earned_on = day and { id = VRFW.crc32(EARNED_ON_TEXT), args = { day } } or nil,
    }
    if steps[i].claimable then waits = waits or i end
  end
  local secret = a.hidden and held == 0
  return {
    key = a.key, title = secret and HIDDEN_TITLE or title_of(a), info = secret and "" or description_of(a),
    info_args = { goals[now] }, figure = a.figure, secret = secret,
    letter = a.levels[now].letter, colour = a.levels[now].colour, base = a.levels[now].pedestal,
    level = held, levels = #a.levels, steps = steps, earned = held == #a.levels, claimable = waits ~= nil,
    progress = not secret and { label = VRFW.crc32(a.progress or PROGRESS_TEXT), done = progress, goal = goals[now] } or nil,
    rewards = steps[waits or now].rewards, earned_on = steps[waits or math.max(held, 1)].earned_on, coming = coming_line(a),
  }, a.levels[now].rank
end

--- Internal: CMND_VRFW_ACHIEVEMENT_ENTRIES() -> the achievements as a showroom source (docs/framework/showroom.md §3):
--- { entries, ranks } packed for CMND_VRFW_SHOWROOM_LOAD (group = the category's place, entry n = items[n]),
--- groups = { { label, icon_atlas, icon_sprite } … } in screen order, items = the achievements (item_of) and colours =
--- { [grade letter] = colour } (the collector rank's letter is drawn in its grade's colour).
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
      local item, rank = item_of(a, doc)
      items[#items + 1] = item
      wire[#wire + 1] = { key = a.key, group = g, rank = rank, done = item.progress and item.progress.done or 0,
        goal = item.steps[math.min(item.level + 1, item.levels)].goal, earned = item.earned, claimable = item.claimable,
        hidden = a.hidden, level = item.level, levels = item.levels, coming = a.coming ~= nil }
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
    for i, level in ipairs(a.levels) do
      local key = level_key(a, i)
      if doc.earned[key] ~= nil and not doc.unclaimed[key] then
        local paid = paid_ids(doc.rewarded[key])
        for _, r in ipairs(level.rewards) do
          if not paid[r.id] then out[#out + 1] = { key = key, item = r.id, count = r.count, name = r.item } end
        end
        for _, c in ipairs(level.cards) do
          if not paid[c.id] then out[#out + 1] = { key = key, card = c.id, level = c.level, name = c.card } end
        end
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
--- slot, one per level: { { key, title = <text key>, level, levels } … } in screen order (the menu side shows them, docs/framework/achievements.md §2c).
--- Reads the document as it is: the menu side asks CMND_VRFW_ACHIEVEMENT_REWARDS first, which settles it.
function VRFW.achievements.news()
  local doc, out = progress_doc(), {}
  for _, a in ipairs(LIST) do
    for i = 1, #a.levels do
      local key = level_key(a, i)
      if doc.news[key] and doc.earned[key] ~= nil then
        out[#out + 1] = { key = key, title = a.title, level = i, levels = #a.levels }
      end
    end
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

-- The claim of the levels `keys`: their rewards join the rewards list (paid on the next listed menu, once each); false when
-- none waited or the claim was not saved.
local function claim_levels(keys, doc)
  if #keys == 0 then return false end
  for _, key in ipairs(keys) do doc.unclaimed[key] = nil end
  local ok, where = store:put(doc)
  if not ok then
    for _, key in ipairs(keys) do doc.unclaimed[key] = true end   -- not saved: the rewards keep waiting
    warn("claim not saved: " .. tostring(where))
    return false
  end
  info(string.format("rewards claimed: %d (%s)", #keys, table.concat(keys, ", ")))
  return true
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CLAIM(key) -> true when levels of achievement `key` were earned by a save scan and their
--- rewards waited for a claim: they join the rewards list (paid on the next listed menu, once); the game pays those of its
--- own achievements at once. False otherwise.
function VRFW.achievements.claim(key)
  local a, doc = BY_KEY[tostring(key)], progress_doc()
  if a ~= nil and a.source == SOURCE_GAME then return GameAchievements.claim(a.game) > 0 end
  return a ~= nil and claim_levels(waiting_levels(a, doc), doc)
end

--- Internal: CMND_VRFW_ACHIEVEMENT_CLAIM_ALL() -> how many levels had rewards waiting for a claim: they all join the
--- rewards list; 0 when none waited or the claim was not saved.
function VRFW.achievements.claim_all()
  local doc, keys, claimed = progress_doc(), {}, 0
  for _, a in ipairs(LIST) do
    if a.source == SOURCE_GAME then
      claimed = claimed + GameAchievements.claim(a.game)
    else
      for _, key in ipairs(waiting_levels(a, doc)) do keys[#keys + 1] = key end
    end
  end
  return claimed + (claim_levels(keys, doc) and #keys or 0)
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
