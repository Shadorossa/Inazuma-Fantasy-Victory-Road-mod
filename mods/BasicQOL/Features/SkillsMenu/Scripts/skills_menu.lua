-- vrfw: memory_kb = 16384
-- BasicQOL's scripts of the skills menu (docs/mods/basicqol.md).
-- «Habilidades» list data: the moves the active squad learns (the «Estado» filter tab).
-- «Habilidades» list data (docs/mods/basicqol.md B8, the «Estado» tab of the move filter window): which moves a member
-- of the active squad learns. The list asks through CMND_BASICQOL_SKILLS_MENU_FACTS (Features/SkillsMenu/skills_menu.toml).
local ActiveSquad = require "lib/active_squad"

BasicQOL = BasicQOL or {}
BasicQOL.SkillsMenu = BasicQOL.SkillsMenu or {}
local SM = BasicQOL.SkillsMenu

local info = VRFW.logger("skills_menu")
local u32 = VRFW.ids.unsigned

-- [move] = true for every move a member of the active squad learns at any level
local function squad_learnables()
  local out = {}
  for _, m in ipairs(ActiveSquad.members() or {}) do
    for move in pairs(ActiveSquad.learn_set(m.param)) do out[move] = true end
  end
  return out
end

-- CMND_BASICQOL_SKILLS_MENU_FACTS("move,move,...") -> "learnable,..." in the same order (1 when a member of the active
-- squad learns the move, else 0)
function SM.Facts(list)
  local learnables, out = squad_learnables(), {}
  for text in tostring(list or ""):gmatch("[^,]+") do
    out[#out + 1] = learnables[u32(tonumber(text) or 0)] and "1" or "0"
  end
  return table.concat(out, ",")
end

info("ready")
