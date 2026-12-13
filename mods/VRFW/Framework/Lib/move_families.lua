-- Advanced: The technique families of the active mods (`VRFW.Hissatsu.Family` files, load order) and the families of a move.

local u32 = VRFW.ids.unsigned

local M = {}

local FAMILIES = nil   -- the families, load order
local OF_MOVE = nil    -- [move id] = the 1-based indices of its families in FAMILIES

local function read()
  local list = {}
  for i, f in ipairs(VRFW.technique_families()) do
    local moves = {}
    for j, id in ipairs(f.moves) do moves[j] = u32(id) end
    list[i] = { key = f.key, name = string.match(f.key, "([^%.]+)$") or f.key, text = f.text, icon = f.icon, moves = moves }
  end
  return list
end

--- Advanced: The families, load order: { key, name, text, icon, moves = { move id, ... } } each; read once.
function M.list()
  if not FAMILIES then FAMILIES = read() end
  return FAMILIES
end

--- Advanced: The 1-based indices in M.list() of the families that hold move `move` (empty when none).
function M.indices_of(move)
  if not OF_MOVE then
    OF_MOVE = {}
    for i, fam in ipairs(M.list()) do
      for _, m in ipairs(fam.moves) do
        local of = OF_MOVE[m] or {}
        of[#of + 1] = i
        OF_MOVE[m] = of
      end
    end
  end
  return OF_MOVE[u32(move)] or {}
end

--- Advanced: The families that hold move `move`, load order (entries of M.list()).
function M.of_move(move)
  local out = {}
  for _, i in ipairs(M.indices_of(move)) do out[#out + 1] = FAMILIES[i] end
  return out
end

return M
