-- The recast of a move with a chosen technique power (powers.lua; owner 2026-12-17): the recast of the moves with that
-- tension cost ([config.hissatsu_levels] power_recast).

local S = require("hissatsu_levels/settings")
local Grades = require("hissatsu_levels/grades")
local Store = require("hissatsu_levels/store")

local M = {}

-- the recast of the moves that cost `power` tension: the last step that begins at or under it, nil when none does
local function of_tension(power)
  local seconds = nil
  for _, step in ipairs(S.power_recast) do
    if power >= step[1] then seconds = step[2] end
  end
  return seconds
end

--- The recast in seconds of `move` with chosen power `power`; nil = the move keeps its own, or has none.
function M.of(move, power)
  if (Grades.at(move, 0).recast or 0) <= 0 then return nil end
  return of_tension(power)
end

--- The power player `own` chose for `move`, nil when none or while the move is below its last grade.
function M.chosen(own, move)
  local st = Store.current()
  if not st then return nil end
  local _, grade = Store.get(st, own, move)
  return grade == S.rank_max and Store.power(st, own, move) or nil
end

--- Move slot `slot` of match unit `unit`, with `move`, takes the recast and tension cost of its grade, and the recast of
--- chosen power `power` (nil = none); the rules' `match:recast` multiplier comes after, in the framework.
function M.apply(unit, slot, move, power)
  VRFW.technique_grades.apply(unit, slot, power and M.of(move, power) or nil)
end

return M
