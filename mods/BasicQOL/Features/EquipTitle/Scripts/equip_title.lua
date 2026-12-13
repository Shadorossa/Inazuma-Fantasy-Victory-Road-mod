-- vrfw: budget = 50000, memory_kb = 1024
-- BasicQOL's script of the «Equipamiento» title row (docs/mods/basicqol.md «Title row»).
-- The card's worn title through the game's setter (CMND_BASICQOL_SET_EQUIP_TITLE, Features/EquipTitle/equip_title_code.toml).
-- The worn title of a card for «Equipamiento»'s title row (Features/EquipTitle/equip_title_code.toml): the game's own
-- setter, the call the title list's decide makes beside the learning board. The pick's rules (the same title takes it
-- off, the title taken off back to the bag) stay in the screen's graft (basicqol_equip_title.lua T.wear).

BasicQOL = BasicQOL or {}
BasicQOL.EquipTitle = BasicQOL.EquipTitle or {}

local SET_EQUIP_TITLE = "BasicQOL.SetEquipTitle"
local _, warn = VRFW.logger("equip title")

--- (handle, title | 0) -> true when the game's setter ran | false, why.
function BasicQOL.EquipTitle.Set(handle, title)
  if type(handle) ~= "number" or handle == 0 or type(title) ~= "number" then
    return false, "bad arguments"
  end
  if not VRFW.is_on(SET_EQUIP_TITLE) then
    return false, "the game's title setter is not resolved"
  end
  local ok, err = pcall(VRFW.call, SET_EQUIP_TITLE, VRFW.ids.unsigned(handle), VRFW.ids.unsigned(title))
  if not ok then
    warn("title " .. VRFW.ids.hex_text(title) .. " on " .. VRFW.ids.hex_text(handle) .. " failed: " .. tostring(err))
    return false, tostring(err)
  end
  return true
end
