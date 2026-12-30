-- Library: what an event must be to count: the trigger and the filters of a declaration (VRFW.Achievement, a mission of VRFW.DailyBoard).
-- The filters of a counted event (docs/framework/achievements.md «What counts»), one copy for every counter: parse()
-- checks a declaration's `on`, `side`, `count` and filter keys, amount() says how much one event adds to it.

local M = {}

local MatchResults = require "lib/match/results"
local Watched = require "lib/match/watched"

local info, warn = VRFW.logger("event_filter")

-- The signal of a finished match: its result filters (outcome, goal difference, conceded) apply.
local MATCH_RESULT = "script:signal:VRFW.match_result"
-- The signal of a finished competition run (lib/competition/results): its filters (competition, champion, lost_at_most) apply.
local COMPETITION_END = "script:signal:VRFW.competition_end"
-- The signal of a ranked win (the menu side, VRFW.match_rank_signal): sent after the match's result, with the won
-- rank's Order in the rule flag VRFW.match.rank.ORDER_FLAG; the result filters still read that match.
local MATCH_RANK = "script:signal:VRFW.match_rank"
local SIDE_DEFAULT, SIDE_ANY = "user", "any"
local OUTCOMES = { win = true, draw = true, loss = true }
-- The game table whose rows name the matches a per-match filter picks with `games`.
local GAMES_TABLE_DEFAULT = "soccer/soccer_game_info"
-- What `free_match_tabs` without `games` picks from: every match, whatever its name.
local EVERY_NAME = { "" }
-- The rule of the free-match list's tabs: [defaults.engine_limits.limit.opponent_tab].
local TAB_RULE_DEFAULTS, TAB_RULE = "engine_limits", "opponent_tab"

local RANK_ORDERS = nil -- rank Id -> Order of the declared match ranks, read once in a handler

-- True when trigger `on` is sent after a finished match, so the result filters (lib/match/results) apply.
local function reads_result(on)
  return on == MATCH_RESULT or on == MATCH_RANK
end

--- Internal: The checked filter of declaration `v` (its `on`, `side`, `count`, `sum` and filter keys), named `key` in the
--- log; `measured`: its progress is read from the save, so rank_at_least needs no ranked win. nil and the reason when it
--- cannot be counted.
function M.parse(key, v, measured)
  if v.outcome ~= nil and not OUTCOMES[v.outcome] then return nil, "outcome must be win, draw or loss" end
  local result_only = v.outcome ~= nil or v.goal_difference ~= nil or v.conceded_at_most ~= nil or v.out_of_position_at_least ~= nil
    or v.match_difficulties ~= nil
  if result_only and not reads_result(v.on) then
    return nil, "outcome / goal_difference / conceded_at_most / out_of_position_at_least / match_difficulties need on = \""
      .. MATCH_RESULT .. "\" or \"" .. MATCH_RANK .. "\""
  end
  if v.rank_at_least ~= nil and v.on ~= MATCH_RANK and not measured then
    return nil, "rank_at_least needs on = \"" .. MATCH_RANK .. "\" or chains"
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
  local tabs = type(v.free_match_tabs) == "table" and #v.free_match_tabs > 0 and v.free_match_tabs or nil
  if tabs and not (type(v.match_difficulties) == "table" and #v.match_difficulties > 0) then
    return nil, "free_match_tabs needs match_difficulties"
  end
  local count = math.floor(tonumber(v.count) or 1)
  if count < 1 then return nil, "count must be 1 or more" end
  local games = type(v.games) == "table" and #v.games > 0 and v.games or tabs and EVERY_NAME or nil
  if games and not reads_result(v.on) then
    return nil, "games / free_match_tabs need on = \"" .. MATCH_RESULT .. "\" or \"" .. MATCH_RANK .. "\""
  end
  if games and v.count ~= nil then return nil, "games / free_match_tabs count each picked match once: leave count out" end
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
  return {
    key = key, on = v.on, side = v.side or SIDE_DEFAULT, count = count,
    outcome = v.outcome, goal_difference = v.goal_difference, conceded_at_most = v.conceded_at_most,
    out_of_position_at_least = v.out_of_position_at_least, item = item, sum = v.sum ~= nil, arg = v.arg,
    games = games, free_match_tabs = tabs, games_tables = v.games_tables or { GAMES_TABLE_DEFAULT }, option = v.option, option_value = v.option_value,
    option_at_least = v.option_at_least, competition = v.competition and VRFW.crc32(v.competition) or nil,
    champion = v.champion, lost_at_most = v.lost_at_most,
    games_group = v.games_group, games_exclude = v.games_exclude, match_difficulties = v.match_difficulties, rank_at_least = v.rank_at_least,
    technique = v.technique, final_seconds = v.final_seconds, day_of = v.day_of,
  }
end

-- Whether match `name` is one of the filter's `games_exclude` (never picked, whatever `games` says).
local function excluded(a, name)
  for _, pattern in ipairs(a.games_exclude or {}) do
    if name:find(pattern) then return true end
  end
  return false
end

-- The rows of game table `key`; an empty list and a warning when it cannot be read.
local function rows_of(a, key)
  local ok, rows = pcall(VRFW.table.rows, key)
  if ok and type(rows) == "table" then return rows end
  warn(string.format("%s: game table %s not read: %s", a.key, tostring(key), tostring(rows)))
  return {}
end

-- The matches the free match lists on the tabs `a.free_match_tabs` with a row of one of `a.match_difficulties`, as a set of
-- game ids.
local function free_match_games(a)
  local fixed, board_type = {}, nil
  for _, f in ipairs(VRFW.declarations.defaults(TAB_RULE_DEFAULTS)) do
    local rule = type(f.data) == "table" and type(f.data.limit) == "table" and f.data.limit[TAB_RULE] or nil
    local group = type(rule) == "table" and rule.group or nil
    if type(group) == "table" then
      for _, r in ipairs(group.fixed or {}) do fixed[r.value] = r.group end
      board_type = group.ignore and group.ignore[1] or board_type
    end
  end
  local tab_of = VRFW.achievement_sources.free_match_tabs(rows_of(a, "soccer/soccer_opponent_info"), rows_of(a, "vsroute/vs_route"),
    rows_of(a, "vsroute/vs_route_piece"), rows_of(a, "vsroute/vs_route_piece_event"), fixed, board_type)
  local listed = {}
  for _, difficulty in ipairs(a.match_difficulties) do
    local games, why = VRFW.catalogue.class_games(difficulty)
    if games == nil then warn(string.format("%s: matches of difficulty %d not read: %s", a.key, difficulty, tostring(why))) end
    for game in pairs(games or {}) do
      if VRFW.lists.contains(a.free_match_tabs, tab_of[game]) then listed[game] = true end
    end
  end
  return listed
end

--- Internal: The game ids (unsigned) of the rows of `a.games_tables` whose name matches one of the Lua patterns `a.games` (with
--- `free_match_tabs`: and that the free match lists there), read once: id -> the key its win is kept under (the game id in hex, or with `games_group` the pattern's capture of its
--- name, so the games of one group count once); the filter's count becomes the number of keys. Call: in a handler.
function M.picked_games(a)
  if a.picked ~= nil then return a.picked end
  local picked, keys, total = {}, {}, 0
  local listed = a.free_match_tabs and free_match_games(a) or nil
  for _, table_key in ipairs(a.games_tables) do
    for _, row in ipairs(rows_of(a, table_key)) do
      local name, id = row.name, tonumber(row.id)
      if type(name) == "string" and id ~= nil and picked[VRFW.ids.unsigned(id)] == nil and not excluded(a, name)
        and (listed == nil or listed[VRFW.ids.unsigned(id)]) then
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

--- Internal: True when the option `a` names holds its value (always true without one).
function M.option_holds(a)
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
  if a.games ~= nil and M.picked_games(a)[VRFW.ids.unsigned(r.game or 0)] == nil then return false end
  if a.match_difficulties ~= nil and not VRFW.lists.index_of(a.match_difficulties, r.difficulty) then return false end
  return true
end

--- Internal: Rank Id -> Order of the declared match ranks (every active mod's defaults match_rank.toml, merged by Id: a later
--- mod's keys win), read once.
function M.rank_orders()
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
  local need = M.rank_orders()[a.rank_at_least]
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

-- The value at `path` ("base.birthday": one table inside the other) of table `t`; nil when a step is no table.
local function field_at(t, path)
  for word in tostring(path):gmatch("[^.]+") do t = type(t) == "table" and t[word] or nil end
  return t
end

-- The day (VRFW.time.month_day) of the declared row `a.day_of` names: { type = <declaration type>, rows = <list key>,
-- date = <field>, <field> = <value>… }: the first row of that type (every active mod and part) in the file's list
-- `rows` (default: the list the type's own name makes, `[[A.B]]`) whose fields hold those values, its `date` table's
-- `month` and `day` (default: the row's own); nil when no such row is read now.
local function declared_day(spec)
  for _, file in ipairs(VRFW.files.declarations(spec.type)) do
    local rows = field_at(file.data, spec.rows or spec.type)
    for _, row in ipairs(type(rows) == "table" and rows or {}) do
      local match = type(row) == "table"
      for field, value in pairs(spec) do
        if match and not DAY_OF_PLACE[field] and field_at(row, field) ~= value then match = false end
      end
      local date = match and (spec.date == nil and row or field_at(row, spec.date)) or nil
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

-- How much one event adds to `a`: the event's count for a summing filter (0 when it is not a real gain), else 1;
-- 0 when the event names another item than `a.item` or carries another argument than `a.arg`.
local function amount_of(a, ev)
  if a.arg ~= nil and (type(ev) ~= "table" or ev.arg ~= a.arg) then return 0 end
  if a.item == nil and not a.sum then return 1 end
  local item, count, given = grant_of(ev)
  if a.item ~= nil and item ~= a.item then return 0 end
  if not a.sum then return 1 end
  return (given and count > 0) and math.floor(count) or 0
end

-- True when the event's actor is on the side `a` counts (an event without an actor always counts).
local function side_holds(a, ev)
  if a.side == SIDE_ANY or type(ev) ~= "table" or type(ev.actor) ~= "table" then return true end
  return ev.actor.side == a.side
end

--- Internal: How much event `ev` adds to filter `a`: 0 when a filter refuses it or the match is one the player only
--- watches (lib/match/watched), the event's count for a summing filter, else 1.
--- Call: in a handler of the filter's trigger.
function M.amount(a, ev)
  if Watched.on() then return 0 end
  local amount = amount_of(a, ev)
  if amount > 0 and side_holds(a, ev) and M.option_holds(a)
      and (not reads_result(a.on) or result_holds(a)) and (a.on ~= COMPETITION_END or competition_holds(a))
      and rank_holds(a) and technique_holds(a, ev) and final_seconds_hold(a) and day_holds(a) then
    return amount
  end
  return 0
end

return M
