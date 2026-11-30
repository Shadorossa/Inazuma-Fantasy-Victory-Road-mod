-- VRFW › shop cards of declared item sub-kinds, menu side (docs/framework/item-sub-kinds.md «Shop card»).
if VRFW.host ~= nil then
  local ID = "VRFW.shop_card_as_"

  local CMD = {
    CARDS = VRFW.commands.VRFW_ITEM_SHOP_CARDS,
    ITEM_PARAM = VRFW.commands.GET_ITEM_PARAM,     -- CMND_GET_ITEM_PARAM (item, field): field 3 is the item's sub-kind
  }
  local FIELD_SUB_KIND = 3

  local ST = { loaded = false, card_as = {}, any = false }
  --- Internal: Namespace: the shop card stand-ins (loaded, card_as by sub-kind, any).
  VRFW.shop_card_as = ST

  -- The declared stand-ins are fetched from the plugin once per shop, on the first focused row.
  local function load()
    if ST.loaded then return end
    ST.loaded = true
    local r = table.pack(VRFW.host.command(CMD.CARDS))
    if type(r[1]) ~= "number" then return end
    for k = 1, r[1] do
      local sub, as = r[2 * k], r[1 + 2 * k]
      if type(sub) == "number" and type(as) == "number" then
        ST.card_as[sub] = as
        ST.any = true
      end
    end
  end

  VRFW.host.on("shop_menu_buy", "OnInit", { id = ID .. "OnInit", phase = "before", fn = function()
    ST.loaded, ST.card_as, ST.any = false, {}, false
  end })

  -- The game picks the focused row's card by its sub-kind; a declared sub-kind is answered with its stand-in while the
  -- game's own code draws the card, so the item gets that sub-kind's card filled with its own data.
  -- Retail's arguments are (row, item, category, …): the item is the second one, as in 130_shop_locks / 160_shop_outfits.
  VRFW.host.on("shop_menu_buy", "UpdateSelectItemInfo", { id = ID .. "UpdateSelectItemInfo", phase = "around",
    fn = function(nxt, row, item, category, ...)
      load()
      if not ST.any or type(item) ~= "number" then
        return nxt(row, item, category, ...)
      end
      local as = ST.card_as[VRFW.host.command(CMD.ITEM_PARAM, item, FIELD_SUB_KIND)]
      if as == nil then
        return nxt(row, item, category, ...)
      end
      local function stand_in(continue, c, asked, field, ...)
        if asked == item and field == FIELD_SUB_KIND then
          return as
        end
        return continue(c, asked, field, ...)
      end
      return VRFW.host.with_commands({ [CMD.ITEM_PARAM] = stand_in }, nxt, row, item, category, ...)
    end })
end
