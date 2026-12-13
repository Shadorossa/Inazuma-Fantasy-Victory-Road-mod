-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save"], after = "battle_bay_campaign.lua"
-- The «Dificultad» rows of the free match's and the Campaign grid's settings: the mod's rival levels, the level picked
-- kept in the save slot
-- Victory Road Deluxe, Battle Bay part: the «Dificultad» rows of the Estadio BB settings (Ajustes). A row offers the
-- levels of [config.battle_bay_difficulty] (value names of the row «Rival difficulty»); the level picked is kept per save
-- slot and per scope: "free" = the free match's settings (difficulty_free.lua), "run" = the settings of the Campaign grid,
-- whose level a Campaign, Draft, Tournament or League takes at its start for all its matches (run_settings.lua). The graft
-- victoryroaddeluxe_battle_bay_draft draws the rows and asks each match to play the level on the CPU teams
-- (CMND_VRFW_MATCH_OPTION_NEXT).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayDifficulty")

-- The levels offered, in order (value names of the row «Rival difficulty»).
local LEVELS = VRFW.config("battle_bay_difficulty.levels", {})
-- The game's own AI index (its difficulty window's level, 0-3) of each level.
local GAME_INDEX = VRFW.config("battle_bay_difficulty.game_index", {})
-- The level of a save slot that never picked one (a value name of `levels`).
local DEFAULT = VRFW.config("battle_bay_difficulty.default")
-- The save slot document that holds the level picked (its value name), per scope.
local DOCUMENTS = { free = "battle_bay_difficulty", run = "battle_bay_run_difficulty" }

-- The store of each document: its text is the level's value name ("" = none picked).
local STORES = {}
for scope, document in pairs(DOCUMENTS) do
  STORES[scope] = VRFW.save.doc.new(document, {
    text = true, aside = false, log = "VictoryRoadDeluxe.BattleBayDifficulty",
    default = function() return "" end,
    decode = function(text) return text end,
  })
end

-- The document of scope `scope` (nil = "free") and its store; errors on an unknown scope.
local function document_of(scope)
  local document = DOCUMENTS[scope or "free"]
  if document == nil then
    error("scope " .. tostring(scope) .. " is not free or run")
  end
  return document, STORES[scope or "free"]
end

-- The position (1-based) of value name `name` in LEVELS, or nil.
local function position_of(name)
  for position, level in ipairs(LEVELS) do
    if level == name then
      return position
    end
  end
  return nil
end

-- Warned once per stored text that is not a level.
local bad_stored = {}

-- The position of the level of scope `scope` in the active save slot: the stored one, else the default.
local function chosen(scope)
  local _, store = document_of(scope)
  local stored = store:get()
  local position = stored ~= "" and position_of(stored) or nil
  if position == nil and stored ~= "" and not bad_stored[stored] then
    bad_stored[stored] = true
    warn("level " .. stored .. " of the save slot is not offered ([config.battle_bay_difficulty] levels): the default")
  end
  if position == nil then
    position = position_of(DEFAULT)
  end
  if position == nil then
    error("[config.battle_bay_difficulty] default " .. tostring(DEFAULT) .. " is not one of its levels")
  end
  return position
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY([scope]) -> the level picked (0-based), its game AI index (-1 = none), the
-- value name of each level offered; false when the levels cannot be read.
function VictoryRoadDeluxe.BattleBayDifficulty(scope)
  local ok, position = pcall(chosen, scope)
  if not ok then
    warn("levels: " .. tostring(position))
    return false
  end
  local game = tonumber(GAME_INDEX[position])
  if game == nil then
    warn("[config.battle_bay_difficulty] game_index has no index for level " .. position .. ": the game's own difficulty")
    game = -1
  end
  return position - 1, game, table.unpack(LEVELS)
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_SET(level[, scope]) -> true when level `level` (0-based) is kept for the
-- save slot in scope `scope`.
function VictoryRoadDeluxe.BattleBaySetDifficulty(level, scope)
  local name = type(level) == "number" and LEVELS[math.floor(level) + 1] or nil
  if name == nil then
    warn("level " .. tostring(level) .. " is not offered: not kept")
    return false
  end
  local okd, document, store = pcall(document_of, scope)
  if not okd then
    warn("level " .. name .. " not kept: " .. tostring(document))
    return false
  end
  local written, where = store:put(name)
  if not written then
    warn("level " .. name .. " not kept (" .. tostring(where) .. ")")
    return false
  end
  info("level " .. name .. " kept (" .. document .. ")")
  return true
end
