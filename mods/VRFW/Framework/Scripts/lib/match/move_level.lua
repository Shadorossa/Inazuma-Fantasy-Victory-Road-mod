--- Advanced: Library: the move level of the running match's rival: every technique at its max level where the match's
--- difficulty row (or its rival team on that row) has the generic key MaxTechniques (VRFW.rival_keys,
--- docs/framework/match-difficulties.md «Rival keys»), and the grades the rival team's own members carry (a team
--- declaration's member key `move_grades`, VRFW.rival_members).

local ME = VRFW.match.equipment
local Rows = VRFW.table_files

local M = {}

-- the answer of a key that holds: the grade word the move level readers take as the top grade
local MAX = "max"

-- { [card] = { [move] = grade } } of the members of rival team `team` that carry move grades; nil when none does.
local function member_grades(team)
  local ok, rows = pcall(VRFW.rival_members, VRFW.ids.unsigned(team or 0))
  if not ok or type(rows) ~= "table" then return nil end
  local out = nil
  for card, row in pairs(rows) do
    if type(row.grades) == "table" and next(row.grades) ~= nil then
      out = out or {}
      out[VRFW.ids.unsigned(card)] = row.grades
    end
  end
  return out
end

--- Advanced: The move level answer of `side` for match info `info`: { grade = "max" (nil: the game's grades), cards =
--- { [card] = { [move] = grade } } (nil: none), source } when the rival of that match plays its techniques at their max
--- level or its team's members carry their own grades, else nil. A member's own grade wins over `grade`.
function M.for_match_info(info, side)
  if side ~= "rival" then return nil end
  local game, diff = ME.match_of(info)
  if not game then return nil end
  local team = Rows.team(game, diff)
  local _, max = VRFW.rival_keys(VRFW.ids.unsigned(game), diff, team)
  local cards = member_grades(team)
  if not max and not cards then return nil end
  return { grade = max and MAX or nil, cards = cards, source = string.format("difficulty %d", diff) }
end

--- Advanced: The move level answer of `side` for the running match.
function M.running(side)
  local g = VRFW.game and VRFW.game.match_equipment_info
  if type(g) ~= "function" then return nil end
  local ok, info = pcall(g)
  if not ok or type(info) ~= "number" then return nil end
  return M.for_match_info(info, side)
end

return M
