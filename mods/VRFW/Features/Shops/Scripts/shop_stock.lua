-- vrfw: order = 825
-- Shop stock of items never used up (docs/framework/item-kinds.md): the list shows max_stack − held (VRFW.shop.room)
-- instead of the row's stock − bought. Worked out when the shop list is built and after a purchase, never per frame.

ShopStock = ShopStock or {}

local info, warn = VRFW.logger("shop_stock")

local rd, wr = VRFW.memory.read, VRFW.memory.write

-- The shop row cells: the row of the list item fill's argument, its item, the stock it shows and its has-a-limit mark.
local FIELDS = { row = "ShopRowFill.Row", stock = "ShopRowFill.Stock", limited = "ShopRowFill.Limited", item = "ShopRow.Item" }
-- The game's stock cell is a u8 (ShopRowFill.Stock): a larger room shows and sells as its largest value.
local STOCK_MAX = 0xFF

local at = nil   -- the offsets of FIELDS, false when one does not resolve on this build

local function offsets()
  if at ~= nil then return at or nil end
  local out = {}
  for key, name in pairs(FIELDS) do
    local v = VRFW.game.field(name)
    if type(v) ~= "number" then
      warn("profile field " .. name .. " is missing: shop rows show their own stock")
      at = false
      return nil
    end
    out[key] = v
  end
  at = out
  return out
end

local function shown(room)
  return math.min(room, STOCK_MAX)
end

-- Shop.RowFill pre: a row of a never-used-up item shows its room and its limit mark.
local function fill_pre(ev)
  local F = offsets()
  local arg = ev.args[3]
  if F == nil or arg == nil or arg == 0 then return nil end
  local row = rd("ptr", arg + F.row)
  local item = row and row ~= 0 and rd("u32", row + F.item) or nil
  local room = item and VRFW.shop.room(item)
  if room == nil then return nil end
  wr("u8", arg + F.stock, shown(room))
  wr("u8", arg + F.limited, 1)
  return nil
end

local function forget()
  VRFW.shop.forget_rooms()
  return nil
end

--- Internal: CMND_VRFW_SHOP_ROOM(item) -> the stock a row of `item` sells (VRFW.shop.room, at most the game's stock
--- cell); -1 when the item's kind is not declared never used up (the row's own stock applies).
function ShopStock.Room(item)
  local room = VRFW.shop.room(item)
  return room ~= nil and shown(room) or -1
end

local function start()
  local ok, r, e = pcall(VRFW.hook.apply, "ShopRows.Fill")
  if not (ok and r == true) then
    warn(string.format("fill hook not installed (%s): shop rows show their own stock", tostring(ok and e or r)))
    return
  end
  VRFW.on("hook:ShopRows.Fill", fill_pre)
  -- a shop list is built when its menu opens; a purchase changes the copies held
  VRFW.on("menu:open", forget)
  VRFW.on("shop:purchase:post", forget)
  info("on: rows of items never used up sell max_stack - held")
end

start()
