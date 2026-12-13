-- vrfw: order = 1001
-- The card loadout (`VRFW.CardLoadout`, library lib/card_loadout.lua; docs/framework/card-loadout.md) answered to the
-- Lua patches through CMND_VRFW_CARD_LOADOUT: a patch runs in the game script's VM and reads no declaration.

VRFW.card_loadout_command = VRFW.card_loadout_command or {}

--- CMND_VRFW_CARD_LOADOUT() -> declared, moves, Spirit board slot, Mix board slot, equipment, passives (false and zeros
--- when no active mod declares a loadout).
function VRFW.card_loadout_command.answer()
  local l = VRFW.card_loadout.get()
  if not l then return false, 0, 0, 0, 0, 0 end
  return true, l.moves, l.spirit_slot, l.mix_slot, l.equipment, l.passives
end
