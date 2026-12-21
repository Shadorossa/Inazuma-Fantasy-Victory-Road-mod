--- Advanced: Library: the move level of the running match's rival: the grade its techniques are played at where the match's
--- difficulty row (MaxTechniques) or its rival team (technique_grade, technique_power) says one (VRFW.rival_keys,
--- docs/framework/match-difficulties.md «Rival keys»), and the grades the rival team's own members carry (a team
--- declaration's member key `move_grades`, VRFW.rival_members), with the technique power chosen for a move.

local ME = VRFW.match.equipment
local Rows = VRFW.table_files

local M = {}

-- { [card] = { [move] = value } } of field `field` ("grades", "powers") of the members `rows` that carry any; nil when
-- none does.
local function member_values(rows, field)
  local out = nil
  for card, row in pairs(rows) do
    if type(row[field]) == "table" and next(row[field]) ~= nil then
      out = out or {}
      out[VRFW.ids.unsigned(card)] = row[field]
    end
  end
  return out
end

-- what the members of rival team `team` carry (VRFW.rival_members), empty for a team that carries nothing
local function members(team)
  local ok, rows = pcall(VRFW.rival_members, VRFW.ids.unsigned(team or 0))
  return ok and type(rows) == "table" and rows or {}
end

--- Advanced: The move level answer of `side` for match info `info`: { grade = "max" or a number (1 = G2; nil: the game's
--- grades), power = the technique power of the moves at the last grade (nil: the game's), cards =
--- { [card] = { [move] = grade } } (nil: none), powers = { [card] = { [move] = power } } (nil: none),
--- source } when the rival of that match has any of them, else nil. A member's own grade wins over `grade`, his own power
--- over `power`.
function M.for_match_info(info, side)
  if side ~= "rival" then return nil end
  local game, diff = ME.match_of(info)
  if not game then return nil end
  local team = Rows.team(game, diff)
  local _, grade, power = VRFW.rival_keys(VRFW.ids.unsigned(game), diff, team)
  local rows = members(team)
  local cards = member_values(rows, "grades")
  if not grade and not power and not cards then return nil end
  return { grade = grade, power = power, cards = cards, powers = member_values(rows, "powers"), source = string.format("difficulty %d", diff) }
end

--- Advanced: The move level answer of `side` for the running match.
function M.running(side)
  local info = ME.running_info()
  if type(info) ~= "number" then return nil end
  return M.for_match_info(info, side)
end

return M
