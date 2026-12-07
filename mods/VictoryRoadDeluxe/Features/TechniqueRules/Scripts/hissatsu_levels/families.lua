-- The move families of the level rules and when a use of each counts ([config.hissatsu_levels] families / count_on):
-- a family is a list of VRFW move kinds (VRFW.move_kinds), and counts on "performed" or on "won" (owner 2026-11-16).

local S = require("hissatsu_levels/settings")

local M = {}

--- The two answers of counts_on.
M.PERFORMED, M.WON = "performed", "won"

local FAMILY_OF_KIND = nil   -- [kind word] = family
local CACHE = {}             -- the answer of counts_on per move id

-- every kind word of the families, read once
local function family_of_kind()
  if FAMILY_OF_KIND then return FAMILY_OF_KIND end
  FAMILY_OF_KIND = {}
  for family, kinds in pairs(S.families) do
    for _, k in ipairs(kinds) do FAMILY_OF_KIND[k] = family end
  end
  return FAMILY_OF_KIND
end

--- When a use of move `skill` counts: M.PERFORMED, M.WON, or nil when no family names its kinds (it counts never).
function M.counts_on(skill)
  local cached = CACHE[skill]
  if cached ~= nil then return cached or nil end
  local answer = false
  local of = family_of_kind()
  -- the most precise kind first (VRFW.move_kinds.of)
  for _, k in ipairs(VRFW.move_kinds.of(skill)) do
    local family = of[k]
    if family then
      answer = S.count_on[family] or false
      break
    end
  end
  CACHE[skill] = answer
  return answer or nil
end

return M
