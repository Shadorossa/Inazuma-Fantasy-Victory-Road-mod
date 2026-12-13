-- vrfw: order = 410
-- Item sub-kinds by name (docs/framework/item-sub-kinds.md): the declared VRFW.Item.SubKind with a shop slot fill the
-- native answer table of the hook ItemShopSlot (Features/Shops/Code/item_shop_slots.toml), so the shops list their items in that game
-- tab. Those with `shop_card_as` are listed for the shop menu (CMND_VRFW_ITEM_SHOP_CARDS), which draws their items' card as
-- the game does for that sub-kind. The names themselves are resolved by the declaration reader (lib/declarations.lua).

VRFW.item_sub_kinds = VRFW.item_sub_kinds or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("item_sub_kinds")

-- The native answer table of ItemShopSlot: { item category, item sub-kind } -> shop slot type.
local SHOP_SLOT_TABLE = "Item.ShopSlot"

-- The declared shop card stand-ins: { sub, as, key } in load order.
local SHOP_CARDS = {}

local function start()
  local schema, why = D.schema("VRFW.Item.SubKind")
  if not schema then
    warn(why .. ": every item kind keeps the game's shop tab")
    return
  end
  local parts = {}
  for _, d in ipairs(D.load(schema, warn)) do
    local v = d.v
    if v.shop_slot ~= nil then
      if v.item_category == nil then
        warn(string.format("%s: shop_slot needs item_category: its items keep the game's shop tab", d.key))
      else
        local ok, err = pcall(VRFW.native.table_set, SHOP_SLOT_TABLE, { v.item_category, v.value }, v.shop_slot)
        if ok then
          parts[#parts + 1] = string.format("%s (%d/%d -> slot %d)", d.key, v.item_category, v.value, v.shop_slot)
        else
          warn(string.format("%s: %s: its items keep the game's shop tab", d.key, tostring(err)))
        end
      end
    end
    if v.shop_card_as ~= nil then
      SHOP_CARDS[#SHOP_CARDS + 1] = { sub = v.value, as = v.shop_card_as, key = d.key }
    end
  end
  if #parts == 0 then
    info("off: no mod declares a shop slot for an item sub-kind")
  else
    table.sort(parts)
    info("shop slots: " .. table.concat(parts, ", "))
  end
  if #SHOP_CARDS > 0 then
    local cards = {}
    for _, c in ipairs(SHOP_CARDS) do
      cards[#cards + 1] = string.format("%s (%d -> card of %d)", c.key, c.sub, c.as)
    end
    info("shop cards: " .. table.concat(cards, ", "))
  end
end

--- Internal: CMND_VRFW_ITEM_SHOP_CARDS: the count, then sub-kind and stand-in sub-kind pairs.
function VRFW.item_sub_kinds.shop_cards()
  local out = {}
  for _, c in ipairs(SHOP_CARDS) do
    out[#out + 1] = c.sub
    out[#out + 1] = c.as
  end
  return #SHOP_CARDS, table.unpack(out)
end

start()
