-- The learnable moves at the last grade: how many of the moves a retail character learns on his own (the move columns of
-- the game's own character table) a player of the loaded slot holds at the last grade. Published as shared states for
-- the achievement that counts them (the Content/Achievements folders (`<kind>/Achievements/`), docs/plans/mods/victoryroaddeluxe-achievements.md).

local S = require("hissatsu_levels/settings")
local Grades = require("hissatsu_levels/grades")
local Records = require("hissatsu_levels/records")
local Store = require("hissatsu_levels/store")

local info, warn = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32 = VRFW.ids.unsigned

local M = {}

-- the shared states the achievement reads and the signal that makes it read them (the states are declared
-- [[VRFW.State]] keys of the mod: Features/TechniqueRules/features.toml)
local AT_TOP_STATE = "VictoryRoadDeluxe.learnable_moves_at_top"
local LEARNABLE_STATE = "VictoryRoadDeluxe.learnable_moves"
local CHANGED_SIGNAL = "VictoryRoadDeluxe.learnable_moves_at_top"

-- the job that reads the game's tables over several frames (the walk is too long for one call's budget)
local BUILD_JOB = "learnable_moves"

local learnable, total = nil, 0
local published = nil

-- The game's own rows of `key` (no mod changes), only the columns `columns`; nil and a warning when unreadable.
local function game_rows(key, columns)
  local ok, rows = pcall(VRFW.table.game_rows, key, columns)
  if ok and type(rows) == "table" then return rows end
  warn(string.format("learnable moves: table %s not read: %s", tostring(key), tostring(rows)))
  return nil
end

-- Every move a retail character learns on his own: a move of the learn columns of the game's character table that
-- the game's skill table holds and that can reach the last grade (Records.levelable: aura and spirit moves have no
-- grades, a kind kept at +0 never gains one). Built once, inside a job.
local function build_learnable()
  local set, count = {}, 0
  local skills = game_rows(S.skill_table, { S.skill_id_column })
  VRFW.job.step()
  local charas = game_rows(S.learnable_table, S.learnable_columns)
  VRFW.job.step()
  if skills and charas then
    local known = {}
    for _, row in ipairs(skills) do
      local id = tonumber(row[S.skill_id_column])
      if id then known[u32(id)] = true end
      VRFW.job.step()
    end
    for _, row in ipairs(charas) do
      for _, column in ipairs(S.learnable_columns) do
        local move = u32(tonumber(row[column]) or 0)
        if move ~= 0 and known[move] and not set[move] and Records.levelable(move) then
          set[move] = true
          count = count + 1
        end
      end
      VRFW.job.step()
    end
    info(string.format("learnable moves: %d (the %d move columns of %s found in %s)", count, #S.learnable_columns,
      S.learnable_table, S.skill_table))
  end
  learnable, total = set, count
end

--- The learnable moves some player of the loaded slot holds at the last grade, and the number of learnable moves
--- (0, 0 until the job built the learnable set).
function M.count()
  local set = learnable or {}
  local st = Store.current()
  local have, seen = 0, {}
  for _, moves in pairs(st and st.map or {}) do
    for k, e in pairs(moves) do
      local move = tonumber(k, 16)
      local grade = tonumber(e[2]) or 0
      if move and set[move] and not seen[move] and grade > 0 and grade >= Grades.top(move) then
        seen[move] = true
        have = have + 1
      end
    end
  end
  return have, total
end

--- Publishes the count when it moved (or the slot changed) and signals it.
function M.publish()
  if not learnable then
    if not VRFW.job.running(BUILD_JOB) then
      VRFW.job.start(BUILD_JOB, function()
        build_learnable()
        M.publish()
      end)
    end
    return
  end
  local have, goal = M.count()
  local key = string.format("%d:%d/%d", tonumber(VRFW.slots.active()) or 0, have, goal)
  if key == published then return end
  published = key
  for state, value in pairs({ [AT_TOP_STATE] = have, [LEARNABLE_STATE] = goal }) do
    local ok, e = pcall(VRFW.state.set, state, value)
    if not ok then warn(string.format("state %s not set to %d: %s", state, value, tostring(e))) end
  end
  local ok, e = pcall(VRFW.signal, CHANGED_SIGNAL)
  if not ok then warn("signal " .. CHANGED_SIGNAL .. " not sent: " .. tostring(e)) end
end

return M
