-- vrfw: order = 210
-- Equipment of a player, for the game's Lua (docs/internal/types/item.md §15).

-- PlayerEquipment: the framework's command handlers (Features/Equipment/Code/equipment.toml)
PlayerEquipment = {}

function PlayerEquipment.Items(hdl)
  local ok, a, b, c, d = pcall(VRFW.item.equipped, tonumber(hdl) or 0)
  if not ok or a == nil then return end
  return a, b, c, d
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
