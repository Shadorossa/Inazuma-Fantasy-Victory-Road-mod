-- The special move grade rules: uses to grade, the grade caps, the recast of a grade. Only data in, numbers out.

local S = require("hissatsu_levels/settings")

local M = {}

local F32_BUFFER = "VictoryRoadDeluxe.f32"
local F32_BYTES = 8
local f32_buffer = nil

--- x rounded to single precision, as the engine computes the recast.
function M.f32(x)
  f32_buffer = f32_buffer or VRFW.memory.buffer(F32_BUFFER, F32_BYTES)
  VRFW.memory.write("f32", f32_buffer, x)
  return VRFW.memory.read("f32", f32_buffer) or x
end

--- The last grade the use thresholds reach.
function M.by_use_max()
  return #S.thresholds
end

--- The last grade uses alone reach: the threshold count, always below the last grade (only its item gives it).
function M.use_cap()
  return math.min(M.by_use_max(), S.rank_max - 1)
end

--- The last grade a move can reach: the game's last grade when a last grade item is set, else the use cap.
function M.top()
  return S.last_grade_item ~= 0 and S.rank_max or M.use_cap()
end

--- The grade `uses` uses reach, capped at the use cap.
function M.of_uses(uses)
  local g = 0
  for _, t in ipairs(S.thresholds) do
    if uses < t then break end
    g = g + 1
  end
  return math.min(g, M.use_cap())
end

--- The uses a move at `grade` counts (the threshold of that grade, 0 for the first grade).
function M.uses_for(grade)
  if grade <= 0 then return 0 end
  return S.thresholds[math.min(grade, M.by_use_max())]
end

--- The uses of the next grade after `grade`, 0 when uses reach no further.
function M.next_at(grade)
  if grade >= M.use_cap() then return 0 end
  return S.thresholds[grade + 1] or 0
end

--- `grade` held to 0..the game's last grade.
function M.clamp(grade)
  return math.max(0, math.min(math.floor(grade), S.rank_max))
end

--- The recast of a move with base recast `base` at grade `rank`, in the engine's single precision.
function M.recast(base, rank)
  if base ~= base or base == math.huge or base == -math.huge then return 0 end
  local factor = M.f32(1.0 + M.f32(M.f32(S.recast_per_grade) * math.min(rank, S.rank_max)))
  return math.max(math.floor(M.f32(base * factor)), 0)
end

--- The recast growth of `grade` over the first grade in percent, one decimal.
function M.recast_percent(grade)
  return math.floor(S.recast_per_grade * grade * 1000 + 0.5) / 10
end

return M
