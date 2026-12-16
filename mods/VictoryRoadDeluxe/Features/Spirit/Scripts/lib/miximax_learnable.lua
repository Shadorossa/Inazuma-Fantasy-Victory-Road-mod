-- Which partner moves a miximax base may learn, and why one is refused (docs/plans/mods/victoryroaddeluxe-spirit-port.md,
-- «Miximax move in the partner bank»). Owner 2026-11-27: a miximax teaches any kind of move (shots, dribbles, blocks,
-- every goalkeeper move to any position, Talents); only the game's real skills are left out by kind, and a
-- partner's move on a slot his level has not opened yet, which he does not have himself (owner 2026-12-15). A Talent it
-- teaches is one more beside the two of his set (owner: «2 en el set + 1 de miximax»), so no Talent limit applies here.
-- One source for CMND_VICTORYROADDELUXE_MIXIMAX_PARTNER_MOVES (the partner bank's move rows) and the pair rule
-- partner_needs_learned_move (MIXIMAX_SET code 25).
local M = {}

local u32 = VRFW.ids.unsigned
-- taken as this library loads: its option table is read ahead from then on, not in the first partner list's frame
local real_skill = VRFW.move_kinds.real_skill

--- The refusal codes of a partner move (0 = the base may learn it). The skill board's partner bank maps each nonzero
--- code to its sentence (mods/VictoryRoadDeluxe/Features/SkillBoard/Graft/victoryroaddeluxe_skill_board/parts/spirit.lua, MOVE_REFUSAL_TEXT).
M.ALLOWED = 0
M.KNOWN = 1          -- the base has it on his board already: learning it would change nothing
M.REAL_SKILL = 2     -- one of the game's real skills (VRFW.move_kinds.real_skill)
M.LOCKED = 3         -- the partner's level has not opened the move's slot yet

--- The learner of base card moves `board` (his board moves, any list of ids).
function M.learner(board)
  local mine = {}
  for _, m in ipairs(board or {}) do
    local id = u32(m)
    if id ~= 0 then mine[id] = true end
  end
  return { mine = mine }
end

--- The refusal code of move `move` for learner `who` (M.learner): M.ALLOWED when he may learn it. `open` = false when the
--- partner's slot of the move is not open at his level (nil = not asked).
function M.refusal(who, move, open)
  move = u32(move)
  if who.mine[move] then return M.KNOWN end
  if real_skill(move) then return M.REAL_SKILL end
  if open == false then return M.LOCKED end
  return M.ALLOWED
end

return M
