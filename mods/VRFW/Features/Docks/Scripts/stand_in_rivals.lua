-- vrfw: order = 890
-- VRFW: stand-in rivals (docs/framework/stand-in-rival.md). A free-match game whose rival is a slot team that plays, at
-- each match, as a team drawn from a pool of free-match teams: one draw for good, or again every period when the
-- declaration refreshes (VRFW.daily.cycle over the period id, VRFW.time.period). At every match request of the rule's
-- game (match:start_request: the one booking point of the free-match list, its class menu and the top menu's rematch)
-- this script puts the period's draw on the slot team (TeamLineup.StandIn and its look and levels) and the match in its
-- stadium; it records the first win of each period in the save slot (VRFW.save), sends the declared signal and keeps the
-- reward due. The menu parts (menu/_all/071_stand_in_rival.lua) give the reward and show the guide line.
StandInRival = StandInRival or {}

local info, warn = VRFW.logger("stand_in_rival")

local D, Catalogue, TeamConfig, Id = VRFW.declarations, VRFW.catalogue, VRFW.teams.config, VRFW.ids
local MatchResults = require "lib/match/results"
local u32 = Id.unsigned

local TYPE = "VRFW.Team.StandInRival"
-- The request of Match.StartRequest (Features/Docks/Code/stand_in_rival.toml): its stadium is written.
local REQUEST_STRUCT = "StandInRivalRequest"
local REQUEST_GAME = VRFW.game.field("Match.StartRequestInfo") + VRFW.game.field("MatchInfo.Game")
-- The level every member of a flat-level draw is given, counted from the same base: offset 0, the class row's level.
local FLAT_LEVEL = 1
-- The save slot record of a rule: { beaten = the last period won, paid = the last period whose reward was given }.
local RECORD_PREFIX = "stand_in_rival."

-- The highest number a bystander is picked with.
local MAX_ROLL = 65535

local RULES, BY_KEY = nil, nil
local PICKED = {}   -- "<key>@<period>" -> the draw (false: none), once per session
local PLAYED = {}   -- rule key -> the period of the draw its last match request played (the period its win counts for)
local STANDING = {} -- slot team -> true while it stands in for a draw

local function id_of(v)
  local id = Id.parse(v, { hash_names = true })
  return id and u32(id) or nil
end

-- the players of `team` in slot order (staff left out) and its coach card (0 = none)
local function players_of(team)
  local list, coach = {}, 0
  for _, m in ipairs(Catalogue.members(team)) do
    if m.card ~= 0 then
      if not TeamConfig.is_staff(m.slot) then list[#list + 1] = m end
      if m.slot == TeamConfig.COACH_SLOT then coach = m.card end
    end
  end
  table.sort(list, function(a, b) return a.slot < b.slot end)
  return list, coach
end

local function rule_of(d)
  local v = d.v
  local r = { key = d.key, where = d.where, game = id_of(v.game), slot = id_of(v.slot), class = v.class,
    pool_class = v.pool_class or v.class, min_players = v.min_players, refresh = v.refresh, version = v.version,
    flat_level = v.flat_level == true, hide_players = v.hide_players == true, signal = v.signal,
    reward_item = v.reward_item and id_of(v.reward_item) or nil, reward_count = v.reward_count or 0,
    guide_text = v.guide_text, open_text = v.open_text, beaten_text = v.beaten_text, exclude = {} }
  if not (r.game and r.slot) then error("game or slot is not a name or an id") end
  for _, e in ipairs(v.exclude or {}) do
    local id = id_of(e)
    if not id then error("exclude: " .. tostring(e) .. " is not a team") end
    r.exclude[id] = true
  end
  if r.reward_count > 0 and not r.reward_item then error("reward_count without reward_item") end
  -- the slot team's own player rows: the most players a draw can bring
  r.capacity = #(players_of(r.slot))
  if r.capacity == 0 then error("slot team " .. tostring(v.slot) .. " has no player rows") end
  return r
end

-- the declared rules, read once; kept only once whole (the warm-up job reads them over several frames)
local function read_rules()
  if RULES then return RULES end
  local rules, by_key = {}, {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why) .. ": no stand-in rival")
    RULES, BY_KEY = rules, by_key
    return RULES
  end
  D.each(D.load(schema, warn), warn, function(d)
    local r = rule_of(d)
    if by_key[r.key] then warn(r.where .. ": " .. r.key .. " declared again (the later one wins)") end
    by_key[r.key] = r
  end)
  for _, r in pairs(by_key) do rules[#rules + 1] = r end
  table.sort(rules, function(a, b) return a.key < b.key end)
  RULES, BY_KEY = rules, by_key
  info(string.format("%d stand-in rival(s) declared", #RULES))
  return RULES
end

-- The rules and their pools are read by a job from the script's load on, a window of the team tables a frame: built in
-- the first call (CMND_VRFW_STAND_IN_RIVALS as the free match list opened) they held the game thread 108 ms + 41 ms
-- (this VM's team roster from the game tables, 5.6 MB, and a pool of 486 teams; owner log 2026-11-29).
local WARM_UP_JOB = "stand_in_rival.warm_up"

-- the rules for a command or a handler: the rest of the warm-up runs now when it has not ended yet
local function load()
  if VRFW.job.running(WARM_UP_JOB) then VRFW.job.finish(WARM_UP_JOB) end
  return read_rules()
end

local POOLS = {}   -- rule key -> the team ids of its pool, sorted
local function pool_of(r)
  if POOLS[r.key] then return POOLS[r.key] end
  local teams, why = Catalogue.free_match_teams(r.pool_class)
  if not teams then
    warn(string.format("%s: free-match class %d not readable (%s): no draw", r.key, r.pool_class, tostring(why)))
    return {}
  end
  local ids = {}
  for _, team in ipairs(teams) do
    if team ~= r.slot and not r.exclude[team] and #(players_of(team)) >= r.min_players then ids[#ids + 1] = team end
    VRFW.job.step()
  end
  table.sort(ids)
  info(string.format("%s: pool of %d of the %d team(s) of class %d with at least %d players", r.key, #ids, #teams,
    r.pool_class, r.min_players))
  if #ids > 0 then POOLS[r.key] = ids end
  return ids
end

VRFW.job.start(WARM_UP_JOB, function()
  for _, r in ipairs(read_rules()) do pool_of(r) end
end)

-- the draw of rule `r` for period `period`: { team, cards, coach, stadium }, or false when the pool is empty
local function draw(r, period)
  local at = r.key .. "@" .. period
  if PICKED[at] ~= nil then return PICKED[at] end
  local team, why = VRFW.daily.cycle({ salt = r.key, version = r.version }, pool_of(r), period)
  local got = false
  if team then
    local list, coach = players_of(team)
    local cards = {}
    for i = 1, math.min(#list, r.capacity) do cards[i] = list[i].card end
    got = { team = team, cards = cards, coach = coach, stadium = Catalogue.free_match_stadium(r.pool_class, team) }
    info(string.format("%s: period %d draws team 0x%08X (%d player(s))", r.key, period, team, #cards))
  else
    warn(string.format("%s: period %d: no team (%s), the slot team plays as itself", r.key, period, tostring(why)))
  end
  PICKED[at] = got
  return got
end

local function record(r)
  local ok, v = pcall(VRFW.save.get, RECORD_PREFIX .. r.key, nil)
  return ok and type(v) == "table" and v or {}
end

local function store(r, rec)
  VRFW.save.set(RECORD_PREFIX .. r.key, rec)
  pcall(VRFW.save.commit, RECORD_PREFIX .. r.key)
end

local function period_of(v)
  local p = math.floor(tonumber(v) or -1)
  return p >= 0 and p or nil
end

--- Internal: CMND_VRFW_STAND_IN_RIVALS () -> the declared rules the menus need: { { key, game, slot, class, refresh, hide_players, guide_text, open_text, beaten_text, reward_count } }.
function StandInRival.Rules()
  local out = {}
  for _, r in ipairs(load()) do
    out[#out + 1] = { key = r.key, game = r.game, slot = r.slot, class = r.class, refresh = r.refresh,
      hide_players = r.hide_players, guide_text = r.guide_text, open_text = r.open_text, beaten_text = r.beaten_text,
      reward_count = r.reward_count }
  end
  return out
end

--- Internal: CMND_VRFW_STAND_IN_RIVAL_PICK (key, period) -> { ok, team, cards, coach, stadium, slot, flat_level, beaten, reward_item, reward_count (due now: 0 = none), why }.
function StandInRival.Pick(key, period)
  load()
  local r = BY_KEY[tostring(key)]
  period = period_of(period)
  if not r or not period then return { ok = false, why = r and "period" or "rule" } end
  local rec = record(r)
  local beaten = rec.beaten == period
  local due = beaten and rec.paid ~= period and r.reward_count or 0
  local got = draw(r, period)
  if not got then return { ok = false, why = "no team", beaten = beaten, reward_item = r.reward_item, reward_count = due } end
  return { ok = true, team = got.team, cards = got.cards, coach = got.coach, stadium = got.stadium, slot = r.slot,
    flat_level = r.flat_level, beaten = beaten, reward_item = r.reward_item, reward_count = due }
end

--- Internal: CMND_VRFW_STAND_IN_RIVAL_BYSTANDERS (key, count) -> { { team, roll } }: `count` teams of the rule's pool at random,
--- others at every call, each with a random number that picks one of its players; {} for no such rule.
function StandInRival.Bystanders(key, count)
  load()
  local r = BY_KEY[tostring(key)]
  if not r then return {} end
  local random = VRFW.random.int
  local gen = VRFW.random("VRFW.stand_in_rival.bystanders", { random(0, MAX_ROLL) })
  local out = {}
  for i, team in ipairs(gen:sample(pool_of(r), math.max(0, math.floor(tonumber(count) or 0)))) do
    out[i] = { team = team, roll = random(0, MAX_ROLL) }
  end
  return out
end

--- Internal: CMND_VRFW_STAND_IN_RIVAL_PAID (key, period) -> true when the period's reward was due and is now marked given.
function StandInRival.Paid(key, period)
  load()
  local r = BY_KEY[tostring(key)]
  period = period_of(period)
  if not r or not period then return false end
  local rec = record(r)
  if rec.beaten ~= period or rec.paid == period then return false end
  rec.paid = period
  store(r, rec)
  info(string.format("%s: period %d reward given", r.key, period))
  return true
end

-- the period a rule's match plays now (0 for a rule that never refreshes), nil when not readable
local function current_period(r)
  if r.refresh == nil then return 0 end
  return period_of((VRFW.time.period(r.refresh)))
end

local function done(what, ok, why)
  if ok ~= true then warn(what .. " not set: " .. tostring(why or ok)) end
  return ok == true
end

-- every slot team back to its own data
local function restore_all()
  for slot in pairs(STANDING) do
    VRFW.call_script("TeamLineup.StandInRestore", slot)
    STANDING[slot] = nil
  end
end

-- the slot team of rule `r` stands in for the period's draw, the match in the draw's stadium
local function apply(r, request)
  local period = current_period(r)
  local got = period and draw(r, period)
  if not got or #got.cards == 0 then
    warn(string.format("%s: no draw for period %s, the slot team plays as itself", r.key, tostring(period)))
    return
  end
  if not done("stand-in", VRFW.call_script("TeamLineup.StandIn", r.slot, got.team, table.unpack(got.cards))) then return end
  STANDING[r.slot] = true
  PLAYED[r.key] = period
  if got.coach ~= 0 then done("coach", VRFW.call_script("TeamLineup.StandInLook", r.slot, 0, 0, got.coach)) end
  if r.flat_level then
    local levels = {}
    for i = 1, #got.cards do levels[i] = FLAT_LEVEL end
    done("member levels", VRFW.call_script("TeamLineup.MemberLevels", r.slot, FLAT_LEVEL, table.unpack(levels)))
  end
  local map = VRFW.match.home_stadium(got.team) or (got.stadium ~= 0 and got.stadium or nil)
  if map then
    local view = VRFW.memory.struct(REQUEST_STRUCT, request)
    if not (view and pcall(function() view.Stadium = map end)) then
      warn(string.format("%s: stadium 0x%08X not written: the row's stadium", r.key, map))
      map = nil
    end
  end
  info(string.format("%s: period %d: slot team 0x%08X plays as 0x%08X (%d player(s)), stadium %s", r.key, period, r.slot,
    got.team, #got.cards, map and string.format("0x%08X", map) or "of the row"))
end

-- Every match request (any menu that books it): a stand-in rival's game plays the period's draw; any other match plays
-- the slot teams as themselves.
VRFW.on("match:start_request", function(ev)
  local request = ev.args and ev.args[2]
  if type(request) ~= "number" or not VRFW.memory.readable(request) then return nil end
  local ok, err = pcall(function()
    local rules = load()
    if #rules == 0 then return end
    local game = u32(VRFW.memory.read("u32", request + REQUEST_GAME) or 0)
    restore_all()
    for _, r in ipairs(rules) do
      if r.game == game then apply(r, request) end
    end
  end)
  if not ok then warn("match request: " .. tostring(err) .. ": the slot teams play as themselves") end
  return nil
end)

-- the first win of a period at the rule's game and class: recorded, its signal sent
VRFW.on("script:signal:VRFW.match_result", function()
  local last = MatchResults.last()
  if type(last) ~= "table" or last.outcome ~= "win" then return nil end
  for _, r in ipairs(load()) do
    local period = PLAYED[r.key]
    if period and u32(last.game or 0) == r.game and last.difficulty == r.class then
      PLAYED[r.key] = nil
      local rec = record(r)
      if rec.beaten ~= period then
        rec.beaten = period
        store(r, rec)
        info(string.format("%s: period %d beaten (%d-%d)", r.key, period, last.score_for or 0, last.score_against or 0))
        if r.signal then VRFW.signal(r.signal) end
      end
    end
  end
  return nil
end)
