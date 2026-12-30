-- VRFW › a shop row that sells one copy at most shows no owned count (docs/framework/item-kinds.md): sold out says it.
if VRFW.host ~= nil then
  local LIST = VRFW.name_ids.shop01_02_list_item
  local PLACE, NUMBER = VRFW.crc32("_pos_have01"), VRFW.crc32("num_shop_have01")

  -- the game shades each row it draws, after its fill: the instance is drawn again for another item as the list scrolls
  VRFW.host.on("shop_menu_buy", "SetupGrayout", { id = "VRFW.shop_once", phase = "before", fn = function(layer, inst)
    if layer ~= LIST then return end
    local shown = VRFW.host.command(VRFW.commands.VRFW_SHOP_ONCE, inst) ~= true
    VRFW.host.menu_command(VRFW.commands.NODE_VISIBLE, layer, PLACE, shown, inst)
    VRFW.host.menu_command(VRFW.commands.PRIM_VISIBLE, layer, inst, NUMBER, shown)
  end })
end
