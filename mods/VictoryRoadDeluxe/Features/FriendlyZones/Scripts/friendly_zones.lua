-- The South Cirrus street pachangas: the scout pachangas of every active mod's ScoutPachanga files (built by the
-- scout_pachangas builder: every scout in one five, Modes/SouthCirrus/ScoutPachangas.toml) with the stadium and music of
-- their friendly zone (the FriendlyZones files: the zones and their music and level rule; their Friendly records are the
-- builder's data only), the armed pachanga's match and its won mark (save key won.<mod>.<pachanga>). Each pachanga is
-- one player NPC of the South Cirrus school (Modes/SouthCirrus), its leader, on the walk map the builder gave it, all of
-- them from the start (Features/FriendlyZones/Patches/*/950_friendly_zones.lua asks the commands of friendly_zones.toml).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local P = {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.FriendlyZones")

local TYPE = "VictoryRoadDeluxe.FriendlyZone"
local SCOUT_TYPE = "VictoryRoadDeluxe.ScoutPachanga"
local SCHEMA_VERSION = 1
local WON_KEY_PREFIX = "won."
local MATCH_WON = "win"                   -- VRFW.match.results outcome of a won match
local LEVEL_SCALE_TEAM = "team"           -- FriendlyLevel scale: the user's team level (a pachanga's offset is 0)
local DEFAULT_LEVEL = { scale = "data", min = 1, max = 200 }

local crc = VRFW.crc32

local ZONES = nil      -- { { id, title, stadium, game, music, after, after_won } ... }
local PACHANGAS = {}   -- { { key, zone, team, level, map, leader, keeper, cards } ... } in the data's order
local LEVEL = DEFAULT_LEVEL
local BASE = nil       -- the user's team level the levels scale from (scale "team")
local BY_KEY = {}      -- pachanga key -> pachanga
local LIVE = nil       -- the armed pachanga's match: { key, armed, result }
local PLAYED = nil     -- { key, won } of the last armed pachanga's match, until its result is judged

-- The own records of a file of type `kind`, or nil (with a warning) when its type or schema is another.
local function own_records(file, kind)
  local data = type(file.data) == "table" and file.data or {}
  if data.type ~= kind or tonumber(data.schema) ~= SCHEMA_VERSION then
    warn(string.format("mods/%s/%s: type %s schema %s is not %s schema %d: file left out", tostring(file.mod),
      tostring(file.file), tostring(data.type), tostring(data.schema), kind, SCHEMA_VERSION))
    return nil
  end
  return type(data.VictoryRoadDeluxe) == "table" and data.VictoryRoadDeluxe or nil
end

-- The declaration files of type `kind`, or none (with a warning).
local function files_of(kind)
  local ok, files = pcall(VRFW.files.declarations, kind)
  if not ok then
    warn(kind .. " could not be read (" .. tostring(files) .. "): none")
    return {}
  end
  return type(files) == "table" and files or {}
end

-- The name the game shows for card `card` in the game's language, else `fallback`.
local function shown_card_name(card, fallback)
  local s = VRFW.names.shown_card_name(card)
  return s ~= "" and s or fallback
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
                 game = record.game, music = 0, after = crc(record.after), after_won = won }
  ZONES[#ZONES + 1] = zone
  by_zone[record.id] = zone
end

-- A scout pachanga of a ScoutPachanga file: its team (VRFW.teams.members), its zone, map, leader and keeper.
local function add_pachanga(file, record, by_zone)
  local zone = by_zone[record.zone]
  local team, why = VRFW.teams.members(file.mod .. "." .. tostring(record.team))
  local leader, keeper = tonumber(record.leader), tonumber(record.keeper)
  if zone == nil or type(record.id) ~= "string" or team == nil or leader == nil or type(record.map) ~= "string"
    or type(record.cards) ~= "table" then
    warn(string.format("mods/%s/%s: pachanga %s: unknown zone %s or team %s (%s), or no leader, map or cards: left out",
      tostring(file.mod), tostring(file.file), tostring(record.id), tostring(record.zone), tostring(record.team),
      tostring(why)))
    return
  end
  local cards = {}
  for _, c in ipairs(record.cards) do
    if tonumber(c) then cards[#cards + 1] = tonumber(c) end
  end
  local key = file.mod .. "." .. record.id
  local entry = { key = key, zone = zone, team = team.id, level = math.floor(tonumber(record.level) or 1),
                  level_offset = 0, map = record.map, leader = leader, keeper = keeper or 0, cards = cards }
  PACHANGAS[#PACHANGAS + 1] = entry
  BY_KEY[key] = entry
end

local function load_zones()
  if ZONES ~= nil then return ZONES end
  ZONES = {}
  local by_zone, music = {}, {}
  for _, file in ipairs(files_of(TYPE)) do
    local own = own_records(file, TYPE)
    if own ~= nil then
      if type(own.FriendlyLevel) == "table" then read_level(own.FriendlyLevel) end
      for _, record in ipairs(own.FriendlyZone or {}) do add_zone(record, by_zone) end
      for _, record in ipairs(own.FriendlyMusic or {}) do
        if type(record.game) == "string" and type(record.set) == "string" and music[record.game] == nil then
          music[record.game] = crc(record.set)
        end
      end
    end
  end
  for _, zone in ipairs(ZONES) do zone.music = music[zone.game] or 0 end
  for _, file in ipairs(files_of(SCOUT_TYPE)) do
    local own = own_records(file, SCOUT_TYPE)
    for _, record in ipairs(own and own.ScoutPachanga or {}) do add_pachanga(file, record, by_zone) end
  end
  info(string.format("%d zone(s), %d scout pachanga(s)", #ZONES, #PACHANGAS))
  return ZONES
end

local function level_of(pachanga)
  local level = pachanga.level
  if LEVEL.scale == LEVEL_SCALE_TEAM and BASE ~= nil then
    level = BASE + pachanga.level_offset
  end
  return math.max(LEVEL.min, math.min(LEVEL.max, level))
end

local function won(key)
  return VRFW.save.get(WON_KEY_PREFIX .. key, false) == true
end

-- The won mark of a judged pachanga: kept in this slot's save at once (a school pachanga's match returns to the
-- title, which reads the game's save again).
local function judged(result)
  info(string.format("%s judged: %s", result.key, result.won and "won" or "not won"))
  if not result.won or won(result.key) then return end
  VRFW.save.set(WON_KEY_PREFIX .. result.key, true)
  local ok, done = pcall(VRFW.save.commit, WON_KEY_PREFIX .. result.key)
  info(string.format("%s: won mark kept (commit %s)", result.key, tostring(ok and done)))
end

-- Every scout pachanga: { { key, team, map, leader, keeper, cards } ... } in the data's order; each is one player NPC
-- of the school hub (the leader, else the first of the other cards nobody else shows) on its walk map.
function P.People()
  load_zones()
  local out = {}
  for _, f in ipairs(PACHANGAS) do
    out[#out + 1] = { key = f.key, team = f.team, map = f.map, leader = f.leader, keeper = f.keeper, cards = f.cards }
  end
  return out
end

-- (key) -> rival team, level, stadium, music set (0 = the game's), the leader's name, won
function P.Friendly(key)
  load_zones()
  local f = BY_KEY[tostring(key)]
  if not f then return nil end
  f.name = f.name or shown_card_name(f.leader, f.key)
  return f.team, level_of(f), f.zone.stadium, f.zone.music, f.name, won(f.key)
end

function P.Arm(key)
  load_zones()
  local pachanga = BY_KEY[tostring(key)]
  if pachanga == nil then return false end
  LIVE = { key = pachanga.key, armed = true }
  PLAYED = nil
  info("armed " .. pachanga.key)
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
  local pachanga = BY_KEY[tostring(key)]
  if not pachanga then return nil end
  return level_of(pachanga)
end

-- the commands (friendly_zones.toml)
VictoryRoadDeluxe.FriendlyPeople = P.People
VictoryRoadDeluxe.FriendlyOf = P.Friendly
VictoryRoadDeluxe.FriendlyArm = P.Arm
VictoryRoadDeluxe.FriendlyBase = P.Base
VictoryRoadDeluxe.FriendlyLevel = P.Level

pcall(load_zones)
