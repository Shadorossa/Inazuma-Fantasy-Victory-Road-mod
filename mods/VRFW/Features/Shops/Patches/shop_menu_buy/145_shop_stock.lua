-- VRFW › shop stock of items never used up, menu side (docs/framework/item-kinds.md): the stock a purchase reads is the
-- room the host answers (max_stack − held), the number the list shows.
if VRFW.host ~= nil then
  local ROOM = VRFW.commands.VRFW_SHOP_ROOM   -- CMND_VRFW_SHOP_ROOM(item) -> stock, -1 = the row's own stock
  -- retail GetShopListItemInfo(cell, row, …) cells: 0 the item, 2 the stock (read only by SetupPurchaseData)
  local ITEM_CELL, STOCK_CELL = 0, 2

  VRFW.host.on("shop_menu_buy", "GetShopListItemInfo", { id = "VRFW.shop_stock", phase = "around",
    fn = function(nxt, cell, row, ...)
      if cell ~= STOCK_CELL then return nxt(cell, row, ...) end
      local item = nxt(ITEM_CELL, row)
      local room = type(item) == "number" and tonumber((VRFW.host.command(ROOM, item))) or nil
      if room == nil or room < 0 then return nxt(cell, row, ...) end
      return room
    end })
end
