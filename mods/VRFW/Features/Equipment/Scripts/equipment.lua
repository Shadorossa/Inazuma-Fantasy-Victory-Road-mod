-- vrfw: order = 210
-- Equipment of a player, for the game's Lua (docs/internal/types/item.md §15).

-- PlayerEquipment: the framework's command handlers (Features/Equipment/Code/equipment.toml)
PlayerEquipment = {}

-- Values ITEM_WEARERS answers at most (two per player).
local WEARER_VALUES = 128

function PlayerEquipment.Items(hdl)
  local ok, a, b, c, d = pcall(VRFW.item.equipped, tonumber(hdl) or 0)
  if not ok or a == nil then return end
  return a, b, c, d
end

-- CMND_VRFW_ITEM_WEARERS(item) -> handle, equip slot 1-4, ... of every player of the club, and of every other copy of a
-- repeated one, who wears the item
function PlayerEquipment.Wearers(item)
  local club = VRFW.save.card_keys.club()
  local handles, out = {}, {}
  for handle in pairs(club or {}) do handles[#handles + 1] = handle end
  for shadow in pairs(VRFW.shadows ~= nil and VRFW.shadows.list() or {}) do handles[#handles + 1] = shadow end
  local ok, wearers = pcall(VRFW.item.wearers, tonumber(item) or 0, handles)
  for handle, slot in pairs(ok and type(wearers) == "table" and wearers or {}) do
    if #out >= WEARER_VALUES then break end
    out[#out + 1], out[#out + 2] = handle, slot
  end
  return table.unpack(out)
end

function PlayerEquipment.SetPieces(hdl, name)
  if type(name) ~= "string" then return -1 end
  local ok, n = pcall(VRFW.item.set_pieces, tonumber(hdl) or 0, name)
  if not ok or n == nil then return -1 end
  return n
end

function PlayerEquipment.StatBonus(hdl, item, slot)
  local ok, points = pcall(VRFW.item.equipment_additions, tonumber(hdl) or 0, tonumber(item) or 0, tonumber(slot) or 0)
  if not ok or type(points) ~= "table" then return end
  return table.unpack(points)
end

function PlayerEquipment.Luck(hdl)
  local ok, luck = pcall(VRFW.item.luck, tonumber(hdl) or 0)
  return (ok and tonumber(luck)) or 0
end
