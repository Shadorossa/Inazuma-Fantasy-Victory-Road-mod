-- The special move grade rules: what each grade of a move takes (its uses, its item) and gives. A move's grades are the
-- engine's answer (VRFW.technique_grades.of: the `grades` of its file, and [config.hissatsu_levels] for the rest).

local S = require("hissatsu_levels/settings")

local warn = select(2, VRFW.logger("VictoryRoadDeluxe.hissatsu_levels"))
local NO_STATE = {}

local M = {}

local states = {}       -- [move] = its grades, kept: they never change while the game runs
local items = {}        -- [item name] = its id, 0 for a name no item has

--- What move `move` is at grade `grade` ({ uses, item, power, recast, tp, … }; empty when nothing says it).
function M.at(move, grade)
  local known = states[move]
  if known == nil then
    known = VRFW.technique_grades.of(move)
    states[move] = known
  end
  return known and known[grade] or NO_STATE
end

--- The id of the item that gives grade `grade` of `move`, 0 when none does.
function M.item_of(move, grade)
  local name = M.at(move, grade).item
  if name == nil then return 0 end
  if items[name] == nil then
    items[name] = VRFW.ids.item(name) or 0
    if items[name] == 0 then
      warn(string.format("move %s: grade %d names the item %s, which no item is: no item gives it", VRFW.ids.hex_text(move), grade, name))
    end
  end
  return items[name]
end

--- The last grade `move` can reach, by its uses or by an item.
function M.top(move)
  for grade = 1, S.rank_max do
    if M.at(move, grade).uses == nil and M.item_of(move, grade) == 0 then return grade - 1 end
  end
  return S.rank_max
end

--- The grade `uses` uses of `move` reach: a grade without uses stops them (only its item gives it).
function M.of_uses(move, uses)
  for grade = 1, S.rank_max do
    local need = M.at(move, grade).uses
    if need == nil or uses < need then return grade - 1 end
  end
  return S.rank_max
end

--- The uses `move` counts once it has grade `grade` (0 for the first grade).
function M.uses_for(move, grade)
  local uses = 0
  for n = 1, grade do uses = math.max(uses, M.at(move, n).uses or 0) end
  return uses
end

--- The uses of the next grade of `move` after `grade`, 0 when uses reach no further.
function M.next_at(move, grade)
  return M.at(move, grade + 1).uses or 0
end

--- `grade` held to 0..the game's last grade.
function M.clamp(grade)
  return math.max(0, math.min(math.floor(grade), S.rank_max))
end

return M
