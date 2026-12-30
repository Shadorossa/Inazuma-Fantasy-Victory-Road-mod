-- The Draft's constants, its options ([config.draft]) and the Draft tile's declaration (Teams/Tiles/draft, read through the
-- tile library).
local Shared = require "lib/battle_bay/draft/context"
local Tiles = require "lib/battle_bay/tiles"
local Keys = require "lib/battle_bay/state_keys"
local TeamConfig = VRFW.teams.config

local D = {}

local floor = math.floor

local CANDIDATES = 5
local POS_ANY, POS_GK, POS_DF = 0, 1, 4
local STARTERS = 11
local STAFF = { coach = 5, manager = 6 }
local NONE, PICKING, COMPLETE, CAMPAIGN = 0, 1, 2, 3
local PHASE_NAME = { [0] = "None", "Picking", "Complete", "Campaign" }

local ROSTER_VERSION = 2
local BLOB = "battle_bay_draft.json"               -- the drafted squads of the runs and the open draft, per save slot
local FILTER_BLOB = "battle_bay_draft_filters.json" -- the last choices of the Draft's filter panel, per save slot
local FILTER_ROWS = { "scouts", "gender", "random_moves", "chaos" }
local GENDER_ALL, GENDER_MALE, GENDER_FEMALE = 0, 1, 2 -- The filter's «all» value and the chara_gender values of a person.
-- The values each start panel row offers, the default first (scouts: 1 = in the pool, 0 = out; random_moves: 1 = the
-- drafted players play drawn special moves, lib/battle_bay/draft/moves.lua; chaos: 1 = «Chaos mode», the moves drawn
-- from every kind for every player ([config.draft.chaos]); it holds random_moves on while it is on).
local FILTER_CHOICES = { scouts = { 1, 0 }, gender = { GENDER_ALL, GENDER_MALE, GENDER_FEMALE }, random_moves = { 0, 1 },
  chaos = { 0, 1 } }
local FILTERS = { scouts = 1, gender = GENDER_ALL, random_moves = 0, chaos = 0 }
Shared.FILTER_SLOT = nil
local OBJ_SIZE = 0x8A0                     -- the grid object image of the BB pages service (record pass)

-- The name of the Draft's seeded generator (VRFW.random).
local RANDOM_NAME = "VictoryRoadDeluxe.BattleBayDraft"

local KEY_TEAM = "VictoryRoadDeluxe.battle_bay_draft.team"
local KEY_PHASE = "VictoryRoadDeluxe.battle_bay_draft.phase"

local info, warn, err = VRFW.logger("VictoryRoadDeluxe.BattleBayDraft")

local function fail(msg)
  error(msg, 0)
end

-- An integer argument of a command (nil = `default`; true / false = 1 / 0).
local function int(value, default)
  if type(value) == "number" then
    return floor(value)
  end
  if value == true then
    return 1
  end
  if value == false then
    return 0
  end
  return default
end

local function num_set(list)
  local s = {}
  if type(list) == "table" then
    for _, v in ipairs(list) do
      if type(v) == "number" then
        s[floor(v)] = true
      end
    end
  end
  return s
end

local function num_set_u32(list)
  local s = {}
  if type(list) == "table" then
    for _, v in ipairs(list) do
      if type(v) == "number" then
        s[VRFW.ids.unsigned(v)] = true
      end
    end
  end
  return s
end

local CFG = {
  team = Tiles.draft_id(),
  special = num_set(VRFW.config("draft.special_rarities", {})),
  exclude = num_set_u32(VRFW.config("draft.exclude", {})),
  exclude_aura_types = VRFW.config("draft.exclude_aura_types", {}),
  auto_pick = tostring(VRFW.config("draft.auto_pick", "random")),
  captain_first = VRFW.config("draft.captain_first", true) == true,
  seed = tonumber(VRFW.config("campaign.seed", 0)) or 0,
}

-- The Draft tile's team as built (VRFW.teams.members): { id, key, formation, level, members = { { slot, card } } }; nil,
-- why when it does not fit.
local function draft_decl(team)
  if team.formation == 0 then
    return nil, "the team has no formation"
  end
  if #team.members == 0 then
    return nil, "the team has no members"
  end
  local members = {}
  for _, m in ipairs(team.members) do
    if m.card ~= 0 then members[#members + 1] = { slot = floor(m.slot) % 256, card = m.card } end
  end
  return { id = team.id, key = team.internal, formation = team.formation, level = math.max(0, team.level), members = members }
end

local function find_decl(id)
  local tile = Tiles.resolve(id)
  if tile.record == nil then
    return nil, tile.why
  end
  return draft_decl(tile.record)
end

local DECL, DECL_ERR = find_decl(CFG.team)
local TEAM = DECL and DECL.id or 0

if DECL then
  info(string.format("team %s = %s (%s), %d members, formation %s, level %d", CFG.team, DECL.key, VRFW.ids.hex_text(TEAM),
    #DECL.members, VRFW.ids.hex_text(DECL.formation), DECL.level))
else
  warn("off (" .. tostring(DECL_ERR) .. "): the Draft tile does nothing")
end
pcall(VRFW.state.set, KEY_TEAM, TEAM)
pcall(VRFW.state.set, KEY_PHASE, NONE)

-- The names the later parts of the Draft read.
Shared.TeamConfig = TeamConfig
Shared.D = D
Shared.CANDIDATES = CANDIDATES
Shared.POS_ANY = POS_ANY
Shared.POS_GK = POS_GK
Shared.POS_DF = POS_DF
Shared.STARTERS = STARTERS
Shared.STAFF = STAFF
Shared.NONE = NONE
Shared.PICKING = PICKING
Shared.COMPLETE = COMPLETE
Shared.CAMPAIGN = CAMPAIGN
Shared.PHASE_NAME = PHASE_NAME
Shared.BLOB = BLOB
Shared.FILTER_BLOB = FILTER_BLOB
-- The drafted squads: { version, squads = { [mode] = squad }, open = the draft not played yet }. Staged: they reach the
-- slot's files with the game's own save, like the runs that play them. A version 1 document held one squad for whatever
-- run played the Draft team: each mode reads it as its own (the top menu sync drops it for the modes without such a run).
Shared.ROSTER_STORE = VRFW.save.doc.new(BLOB, {
  pretty = true, aside = false, stage = true, version = ROSTER_VERSION, log = "VictoryRoadDeluxe.BattleBayDraft",
  default = function() return { version = ROSTER_VERSION, squads = {} } end,
  migrate = function(old)
    if old.version ~= 1 then return nil end
    local squads = {}
    for _, mode in ipairs(Keys.MODES) do squads[mode] = old end
    return { version = ROSTER_VERSION, squads = squads }
  end,
  decode = function(doc)
    if type(doc.squads) ~= "table" then return nil, "no squads" end
    return doc
  end,
})
-- the save store of the filter panel's last choices: none kept = an empty table
Shared.FILTER_STORE = VRFW.save.doc.new(FILTER_BLOB, {
  pretty = true, aside = false, log = "VictoryRoadDeluxe.BattleBayDraft", default = function() return {} end,
})
Shared.FILTER_ROWS = FILTER_ROWS
Shared.GENDER_ALL = GENDER_ALL
Shared.GENDER_MALE = GENDER_MALE
Shared.GENDER_FEMALE = GENDER_FEMALE
Shared.FILTER_CHOICES = FILTER_CHOICES
Shared.FILTERS = FILTERS
Shared.OBJ_SIZE = OBJ_SIZE
Shared.KEY_PHASE = KEY_PHASE
Shared.RANDOM_NAME = RANDOM_NAME
Shared.info = info
Shared.warn = warn
Shared.err = err
Shared.fail = fail
Shared.int = int
Shared.CFG = CFG
Shared.DECL = DECL
Shared.TEAM = TEAM
