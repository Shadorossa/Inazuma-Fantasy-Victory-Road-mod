-- The friendly zones («pachangas»): the zones and friendlies of every active mod's FriendlyZones files, the rival teams
-- they name, the armed friendly's match and its won mark (save key won.<mod>.<friendly>). Each open friendly is one
-- player NPC of the BasicQOL school hub, spread over its walk maps (Modes/FriendlyZones/school_hub/*/friendly_zones.lua asks the
-- commands of Features/friendly_zones.toml).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local P = {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.FriendlyZones")

local TYPE = "VictoryRoadDeluxe.FriendlyZone"
local SCHEMA_VERSION = 1
local TEAM_TYPE = VRFW.teams.ids.TEAM_TYPE
local WON_KEY_PREFIX = "won."
local MATCH_WON = "win"                   -- VRFW.match.results outcome of a won match
local LEVEL_SCALE_TEAM = "team"           -- FriendlyLevel scale: the user's team level plus the friendly's offset
local DEFAULT_LEVEL = { scale = "data", min = 1, max = 200 }

local crc = VRFW.crc32

local ZONES = nil      -- { { id, title, stadium, game, music, after, after_won, friendlies = { ... } } ... }
local LEVEL = DEFAULT_LEVEL
local BASE = nil       -- the user's team level the levels scale from (scale "team")
local BY_KEY = {}      -- friendly key -> friendly
local LIVE = nil       -- the armed friendly's match: { key, armed, result }
local PLAYED = nil     -- { key, won } of the last armed friendly's match, until its result is judged

-- The own records of a FriendlyZones file, or nil (with a warning) when its type or schema is another.
local function own_records(file)
  local data = type(file.data) == "table" and file.data or {}
  if data.type ~= TYPE or tonumber(data.schema) ~= SCHEMA_VERSION then
    warn(string.format("mods/%s/%s: type %s schema %s is not %s schema %d: file left out", tostring(file.mod),
      tostring(file.file), tostring(data.type), tostring(data.schema), TYPE, SCHEMA_VERSION))
    return nil
  end
  return type(data.VictoryRoadDeluxe) == "table" and data.VictoryRoadDeluxe or nil
end

-- The keys of each team read: every team's whole record is several times a script's memory limit.
local TEAM_KEYS = { "add.id", "add.name", "add.member.slot", "add.member.card" }

-- A team's name as text: a plain name, or a name per language (the English one, else any).
local function name_text(name, fallback)
  if type(name) == "table" then
    if type(name.en) == "string" then return name.en end
    for _, v in pairs(name) do
      if type(v) == "string" then return v end
    end
    return fallback
  end
  return name ~= nil and tostring(name) or fallback
end

-- { ["<mod>.<team id>"] = { name, cards (goalkeeper first) } } of the teams the active mods declare.
local function declared_teams()
  local teams = {}
  for _, file in ipairs(VRFW.files.declarations(TEAM_TYPE, TEAM_KEYS)) do
    local data = type(file.data) == "table" and file.data or {}
    for _, team in ipairs(type(data.add) == "table" and data.add or {}) do
      if type(team.id) == "string" then
        local members = type(team.member) == "table" and team.member or {}
        table.sort(members, function(a, b) return (tonumber(a.slot) or 0) < (tonumber(b.slot) or 0) end)
        local cards = {}
        for _, member in ipairs(members) do
          if tonumber(member.card) ~= nil then cards[#cards + 1] = VRFW.ids.unsigned(member.card) end
        end
        teams[file.mod .. "." .. team.id] = { name = team.name, cards = cards }
      end
    end
  end
  return teams
end

local function read_level(record)
  LEVEL = { scale = tostring(record.scale or DEFAULT_LEVEL.scale),
            min = math.floor(tonumber(record.min) or DEFAULT_LEVEL.min),
            max = math.floor(tonumber(record.max) or DEFAULT_LEVEL.max) }
end

local function add_zone(record, by_zone)
  if type(record.id) ~= "string" or type(record.after) ~= "string" or by_zone[record.id] ~= nil then return end
  local won = {}
  for _, d in ipairs(type(record.after_won) == "table" and record.after_won or {}) do
    if tonumber(d) then won[#won + 1] = math.floor(tonumber(d)) end
  end
  local zone = { id = record.id, title = crc(tostring(record.title or "")), stadium = crc(tostring(record.stadium or "")),
                 game = record.game, music = 0, after = crc(record.after), after_won = won, friendlies = {} }
  ZONES[#ZONES + 1] = zone
  by_zone[record.id] = zone
end

local function add_friendly(file, record, by_zone, teams)
  local zone = by_zone[record.zone]
  local team_key = file.mod .. "." .. tostring(record.team)
  local team = teams[team_key]
  if zone == nil or type(record.id) ~= "string" or team == nil then
    warn(string.format("mods/%s/%s: friendly %s: unknown zone %s or team %s: left out", tostring(file.mod),
      tostring(file.file), tostring(record.id), tostring(record.zone), tostring(record.team)))
    return
  end
  local key = file.mod .. "." .. record.id
  local entry = { key = key, zone = zone, team = VRFW.teams.ids.of(team_key) or crc(tostring(record.team)),
                  team_name = name_text(team.name, record.id), level = math.floor(tonumber(record.level) or 1),
                  level_offset = math.floor(tonumber(record.level_offset) or 0), cards = team.cards }
  zone.friendlies[#zone.friendlies + 1] = entry
  BY_KEY[key] = entry
end

local function load_zones()
  if ZONES ~= nil then return ZONES end
  ZONES = {}
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not ok then
    warn("the friendly zones could not be read (" .. tostring(files) .. "): none")
    return ZONES
  end
  local teams = declared_teams()
  local by_zone, pending, music = {}, {}, {}
  for _, file in ipairs(type(files) == "table" and files or {}) do
    local own = own_records(file)
    if own ~= nil then
      if type(own.FriendlyLevel) == "table" then read_level(own.FriendlyLevel) end
      for _, record in ipairs(own.FriendlyZone or {}) do add_zone(record, by_zone) end
      for _, record in ipairs(own.FriendlyMusic or {}) do
        if type(record.game) == "string" and type(record.set) == "string" and music[record.game] == nil then
          music[record.game] = crc(record.set)
        end
      end
      for _, record in ipairs(own.Friendly or {}) do pending[#pending + 1] = { file = file, record = record } end
    end
  end
  for _, item in ipairs(pending) do add_friendly(item.file, item.record, by_zone, teams) end
  local count = 0
  for _, zone in ipairs(ZONES) do
    count = count + #zone.friendlies
    zone.music = music[zone.game] or 0
  end
  info(string.format("%d zone(s), %d friendly(s)", #ZONES, count))
  return ZONES
end

local function level_of(friendly)
  local level = friendly.level
  if LEVEL.scale == LEVEL_SCALE_TEAM and BASE ~= nil then
    level = BASE + friendly.level_offset
  end
  return math.max(LEVEL.min, math.min(LEVEL.max, level))
end

local function won(key)
  return VRFW.save.get(WON_KEY_PREFIX .. key, false) == true
end

-- The won mark of a judged friendly: kept in this slot's save at once (a school pachanga's match returns to the
-- title, which reads the game's save again).
local function judged(result)
  info(string.format("%s judged: %s", result.key, result.won and "won" or "not won"))
  if not result.won or won(result.key) then return end
  VRFW.save.set(WON_KEY_PREFIX .. result.key, true)
  local ok, done = pcall(VRFW.save.commit)
  info(string.format("%s: won mark kept (commit %s)", result.key, tostring(ok and done)))
end

-- Every friendly with its rival team and the Chronicle game that opens its zone: { { key, team, cards (goalkeeper
-- first), after, after_won } ... }, zone by zone in the data's order (the game Lua decides which are open: their
-- Chronicle game won). Each open one is one player NPC of the school hub.
function P.People()
  local out = {}
  for _, zone in ipairs(load_zones()) do
    for _, f in ipairs(zone.friendlies) do
      out[#out + 1] = { key = f.key, team = f.team, cards = f.cards, after = zone.after, after_won = zone.after_won }
    end
  end
  return out
end

-- (key) -> rival team, level, stadium, music set (0 = the game's), team name, won
function P.Friendly(key)
  load_zones()
  local f = BY_KEY[tostring(key)]
  if not f then return nil end
  return f.team, level_of(f), f.zone.stadium, f.zone.music, f.team_name, won(f.key)
end

function P.Arm(key)
  load_zones()
  local friendly = BY_KEY[tostring(key)]
  if friendly == nil then return false end
  LIVE = { key = friendly.key, armed = true }
  PLAYED = nil
  info("armed " .. friendly.key)
  return true
end

VRFW.on("match:start", function()
  if LIVE and LIVE.armed then
    LIVE.armed = false
  elseif LIVE then
    LIVE = nil
  end
  return nil
end)

VRFW.on("script:signal:VRFW.match_result", function()
  local last = VRFW.match.results.last()
  if type(last) ~= "table" then return nil end
  if LIVE and not LIVE.armed then
    LIVE.result = last
  elseif PLAYED then
    PLAYED.won = last.outcome == MATCH_WON
    judged(PLAYED)
    PLAYED = nil
  end
  return nil
end)

VRFW.on("match:end", function()
  if not LIVE or LIVE.armed then return nil end
  local result = LIVE.result
  PLAYED = { key = LIVE.key, won = result ~= nil and result.outcome == MATCH_WON }
  LIVE = nil
  -- a result already read: judged now; else the result signal that follows judges it
  if result ~= nil then
    judged(PLAYED)
    PLAYED = nil
  end
  return nil
end)

function P.Base(level)
  load_zones()
  local team_level = math.floor(tonumber(level) or 0)
  BASE = team_level >= 1 and team_level or nil
  return true
end

function P.Level(key)
  load_zones()
  local friendly = BY_KEY[tostring(key)]
  if not friendly then return nil end
  return level_of(friendly)
end

-- the commands (Features/friendly_zones.toml)
VictoryRoadDeluxe.FriendlyPeople = P.People
VictoryRoadDeluxe.FriendlyOf = P.Friendly
VictoryRoadDeluxe.FriendlyArm = P.Arm
VictoryRoadDeluxe.FriendlyBase = P.Base
VictoryRoadDeluxe.FriendlyLevel = P.Level

pcall(load_zones)
