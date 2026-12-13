--- Library: one saved player as the training reads him: his card, effective level, stat arrays and trained points.

local Rules = require "lib/training_rules"

local _, warn = VRFW.logger("training")
local read_memory = VRFW.memory.read

local M = {}

-- the param block arrays the game sums for a shown stat, base first (profile struct CharaStatusParams)
local PARAM_ARRAYS = { "Base", "Bonus1", "Bonus2", "Bonus3", "Beans" }
-- the arrays the equipment fills (docs/framework/level-sync.md: Bonus1 the equipped items' stats, Bonus2 their
-- abilities): never part of the training (owner 2026-12-10)
local EQUIPMENT_ARRAYS = { Bonus1 = true, Bonus2 = true }
-- The size of one i32 stat in an array, and the i32 range that the game's sum wraps around.
local STAT_BYTES = 4
local I32_SPAN, I32_TOP = 4294967296, 2147483648

local OFFSETS = nil      -- the profile offsets, read once (false: one does not resolve on this build)
local LEVEL_FLAG = nil   -- the buffer that receives the flag byte of Chara.HumanGetLevel

-- the profile offsets the library reads, or nil when one is missing
local function offsets()
  if OFFSETS == nil then
    local names = { params = "CharaStatus.Params", trained = "CharaData.TrainedPoints" }
    for k, array in ipairs(PARAM_ARRAYS) do names[k] = "CharaStatusParams." .. array end
    local found, missing = VRFW.game.fields(names)
    if not found then warn("the game profile has no field " .. tostring(missing) .. ": the training reads no player") end
    OFFSETS = found or false
  end
  return OFFSETS or nil
end

--- Whether the game functions and profile fields the library needs are there.
function M.ready()
  return VRFW.is_on("Chara.HumanGetLevel") and offsets() ~= nil
end

-- the effective level of a status object, or nil and the reason
local function level_of(status)
  -- the game writes one flag byte; the buffer is one word so the write stays aligned
  if not LEVEL_FLAG then LEVEL_FLAG = VRFW.memory.buffer("VictoryRoadDeluxe.training_level_flag", 8) end
  local ok, v = pcall(VRFW.call, "Chara.HumanGetLevel", status, LEVEL_FLAG)
  if not ok or type(v) ~= "number" then return nil, "level not read: " .. tostring(v) end
  return v % 65536
end

--- The player of character handle `handle`: { handle, card, level, record, params }, or nil and the reason.
function M.read(handle)
  local o = offsets()
  if not o then return nil, "no profile fields" end
  local r = VRFW.character.record(handle)
  if type(r) ~= "table" or not r.status then return nil, "no saved record" end
  local params = read_memory("ptr", r.status + o.params)
  if not params or params == 0 then return nil, "no param block" end
  local level, why = level_of(r.status)
  if not level then return nil, why end
  if type(r.param) ~= "number" then return nil, "no card in the record" end
  return { handle = handle, card = VRFW.ids.unsigned(r.param), level = level, record = r.addr, params = params }
end

-- a sum of i32 stats wrapped as the game's i32 sum wraps
local function wrap_i32(sum)
  sum = sum % I32_SPAN
  if sum >= I32_TOP then sum = sum - I32_SPAN end
  return sum
end

--- Stat `i` of the player's param block: its base array value, the sum of every array and the sum of every array but
--- the equipment's, or nil.
function M.param_stat(player, i)
  local o = offsets()
  local base = read_memory("i32", player.params + o[1] + i * STAT_BYTES)
  if base == nil then return nil end
  local sum, own = 0, 0
  for k = 1, #PARAM_ARRAYS do
    local v = read_memory("i32", player.params + o[k] + i * STAT_BYTES)
    if v == nil then return nil end
    sum = sum + v
    if not EQUIPMENT_ARRAYS[PARAM_ARRAYS[k]] then own = own + v end
  end
  return base, wrap_i32(sum), wrap_i32(own)
end

--- The trained points of the saved record at address `record` (index 1 = stat 0), or nil when unreadable.
function M.trained_points_at(record)
  local o = offsets()
  if not o or type(record) ~= "number" then return nil end
  return VRFW.memory.read_array("i32", record + o.trained, Rules.GAME_STATS)
end

--- The player's trained points (index 1 = stat 0), or nil when unreadable.
function M.trained_points(player)
  return M.trained_points_at(player.record)
end

--- Writes the player's trained points and reads them back: true when the record holds them.
function M.write_trained_points(player, points)
  local o = offsets()
  for i = 0, Rules.GAME_STATS - 1 do
    if not VRFW.memory.write("i32", player.record + o.trained + i * STAT_BYTES, points[i + 1]) then return false end
  end
  local back = M.trained_points(player)
  if not back then return false end
  for i = 1, Rules.GAME_STATS do
    if back[i] ~= points[i] then return false end
  end
  return true
end

return M
