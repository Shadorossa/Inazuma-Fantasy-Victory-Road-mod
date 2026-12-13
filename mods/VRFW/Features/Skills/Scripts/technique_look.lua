-- vrfw: order = 1020
-- Technique looks: every active mod's TechniqueLooks/*.toml (`VRFW.TechniqueLook` (schema 1), library
-- lib/technique_looks.lua) answered to the menus through CMND_VRFW_TECHNIQUE_LOOK.

VRFW.technique_look = VRFW.technique_look or {}

local info = VRFW.logger("technique_look")
local name_crc = VRFW.ids.name_crc

--- CMND_VRFW_TECHNIQUE_LOOK(move) -> has a look, card plate, row plate, icon (crc32 of the sprite names, 0 = the
--- game's), power shown, tension shown, levelable.
function VRFW.technique_look.of_move(move)
  local look = VRFW.technique_looks.of(move)
  if not look then return false, 0, 0, 0, true, true, true end
  return true, name_crc(look.card_plate), name_crc(look.row_plate), name_crc(look.icon), look.power, look.tension, look.levelable
end

do
  local kinds = VRFW.technique_looks.kinds()
  if #kinds > 0 then info("looks: " .. table.concat(kinds, ", ")) end
end
