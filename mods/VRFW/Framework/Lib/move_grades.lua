-- Advanced: The grades a card starts its techniques at (`VRFW.MoveGrades` of the character files), for every script VM:
-- the framework's sweep (Features/Grades/Scripts/move_grades.lua) and a mod that owns the grades read the same answer;
-- a mod with its own level system takes the grades over (`take_over`) and the framework's sweep stays off.

local u32 = VRFW.ids.unsigned

local M = {}

local by_card = {}
VRFW.on("game:reset", function() by_card = {} end)

--- Advanced: The grade card `card` (a chara_param id) starts each move at, by move id: empty when it declares none, or
--- while the character build is not handed over yet. One answer per card until the game resets.
function M.starting(card)
  local c = by_card[card]
  if c then return c end
  local ok, list = pcall(VRFW.traits.move_grades, card)
  if not ok or type(list) ~= "table" then return {} end
  c = {}
  for _, e in ipairs(list) do
    local m, g = u32(e[1]), tonumber(e[2]) or 0
    if m ~= 0 and g > 0 then c[m] = g end
  end
  by_card[card] = c
  return c
end

--- Advanced: The calling mod keeps the saved players' move grades itself (its own level system takes the starting
--- grades, `M.starting`): the framework's raise of the saved lists stays off in every script VM. Call it at load.
function M.take_over()
  VRFW.take_over_move_grades()
end

--- Advanced: The mod that keeps the move grades itself (`M.take_over`), nil when none does: the framework raises them.
function M.owner()
  return VRFW.move_grades_owner()
end

return M
