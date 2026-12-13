-- Advanced: The shop rows a player can see (VRFW.shop): the framework hides a row by a condition that compares its never-written flag VRFW_ROW_HIDDEN.
local Shop = {}

local HASH_LITERAL = 0x34                  -- the token of a hash literal in condition bytecode (big-endian u32 after it)
local BASE64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

--- Advanced: VRFW.shop.base64_bytes(text): the bytes of base64 text as an array (1-based), e.g. a table's condition cell; the decode stops at the first character that is not base64.
function Shop.base64_bytes(text)
  local bytes, buffer, bits = {}, 0, 0
  for i = 1, #text do
    local value = BASE64:find(text:sub(i, i), 1, true)
    if value == nil then
      break
    end
    buffer = (buffer % 65536) * 64 + (value - 1)
    bits = bits + 6
    if bits >= 8 then
      bits = bits - 8
      bytes[#bytes + 1] = math.floor(buffer / 2 ^ bits) % 256
    end
  end
  return bytes
end

--- Internal: True when condition bytes (an array, 1-based) hold the hash literal `hash`.
function Shop.mentions(bytes, hash)
  for i = 1, #bytes - 4 do
    if bytes[i] == HASH_LITERAL and bytes[i + 1] * 16777216 + bytes[i + 2] * 65536 + bytes[i + 3] * 256 + bytes[i + 4] == hash then
      return true
    end
  end
  return false
end

-- The profile names of a shop row's facts (Framework/Profiles/<build>/structs.toml, globals.toml).
local ROW_FIELDS = { stock = "ShopRow.Stock", prices = "ShopRow.Prices", prices_end = "ShopRow.PricesEnd",
  cost1 = "ShopRow.Cost1", count1 = "ShopRow.Count1", cost2 = "ShopRow.Cost2", count2 = "ShopRow.Count2",
  row_id = "ShopRow.Id", item = "ShopRow.Item", token_group = "ShopRecord.TokenGroup", tokens = "ShopTokenGroup.Tokens",
  token_count = "ShopTokenGroup.Count", shop_tables = "Game.RootShopTables", shop_data = "Game.RootShopData" }
local row_layout = nil   -- the offsets above, false when one does not resolve on this build
local tokens_of_shop = {}   -- [shop id] = { [price slot] = token item } (the shop data does not change while the game runs)

local function layout()
  if row_layout ~= nil then return row_layout or nil end
  local out = {}
  for key, name in pairs(ROW_FIELDS) do
    local v = VRFW.game.field(name)
    if type(v) ~= "number" then
      VRFW.warn("VRFW.shop: profile field " .. name .. " is missing: no shop row facts")
      row_layout = false
      return nil
    end
    out[key] = v
  end
  row_layout = out
  return out
end

-- the built-in game root global
local GAME_ROOT = "game_root"

local function root_member(offset)
  local root = VRFW.game.global(GAME_ROOT)
  local member = root and VRFW.memory.read("ptr", root + offset) or nil
  return (member and member ~= 0) and member or nil
end

-- (function, manager, id) -> the record the game's find-by-id answers, nil when none
local function find(fn, manager, id)
  local out, key = VRFW.memory.buffer("shop_find_out", 8), VRFW.memory.buffer("shop_find_id", 4)
  VRFW.memory.write("ptr", out, 0)
  VRFW.memory.write("u32", key, id)
  local ok, err = pcall(VRFW.call, fn, manager, out, key)
  if not ok then
    VRFW.warn("VRFW.shop: " .. fn .. " failed (" .. tostring(err) .. ")")
    return nil
  end
  local record = VRFW.memory.read("ptr", out)
  return (record and record ~= 0) and record or nil
end

-- [price slot] = the token item that slot charges in shop `shop` (slot k = token k of the shop's token group)
local function shop_tokens(L, shop)
  local known = tokens_of_shop[shop]
  if known then return known end
  local tokens = {}
  local data = root_member(L.shop_data)
  local record = data and find("Shop.Find", data, shop)
  local group_id = record and VRFW.memory.read("u32", record + L.token_group)
  local group = group_id and group_id ~= 0 and find("Shop.TokenGroupFind", data, group_id) or nil
  if group then
    local list, n = VRFW.memory.read("ptr", group + L.tokens), VRFW.memory.read("i32", group + L.token_count) or 0
    for k = 1, (list and list ~= 0) and n or 0 do
      tokens[k] = VRFW.memory.read("u32", list + 4 * (k - 1)) or 0
    end
  end
  tokens_of_shop[shop] = tokens
  return tokens
end

--- Advanced: VRFW.shop.row_facts(row, shop): the facts of a raw shop row in memory (`row` = its address, as the shop
--- list's tab builder hands it; `shop` = the shop id): { item, stock, bought, limit, remaining, costs = { { item, count } } }.
--- `stock` 0 = no purchase limit of the row; `limit` = how many the row sells at most (its stock), nil without one,
--- `remaining` = what is left of it (`limit` - bought), nil without a limit. An item of a kind never used up
--- (VRFW.Item.Kind) is limited by the bag instead: `limit` = its max_stack, `remaining` = VRFW.shop.room(item); `costs` = every price slot the row charges (its token
--- item and amount, in slot order: `slot` = its place in the shop's price slots) then its item costs, each count at the
--- framework's price (VRFW.price: 0 while prices are free, as the shop shows and charges it). nil when the row cannot
--- be read.
-- the costs of row `row` of shop `shop` (layout `L`): its price slots in slot order, then its item costs (row_facts)
local function costs_of(L, row, shop)
  local rd = VRFW.memory.read
  local costs = {}
  local tokens = shop_tokens(L, shop)
  for slot = 1, math.floor((L.prices_end - L.prices) / 4) do
    local amount = rd("i32", row + L.prices + 4 * (slot - 1)) or 0
    if amount > 0 then costs[#costs + 1] = { item = tokens[slot] or 0, count = VRFW.price(amount), slot = slot } end
  end
  for _, pair in ipairs({ { L.cost1, L.count1 }, { L.cost2, L.count2 } }) do
    local cost, count = rd("u32", row + pair[1]) or 0, rd("i32", row + pair[2]) or 0
    if cost ~= 0 and count > 0 then costs[#costs + 1] = { item = cost, count = VRFW.price(count) } end
  end
  return costs
end

--- Advanced: VRFW.shop.row_costs(row, shop): only the `costs` of VRFW.shop.row_facts (no purchase count: the game's
--- Shop.RowBought is not called), for a reader that compares prices over a whole tab. nil when the row cannot be read.
function Shop.row_costs(row, shop)
  local L = layout()
  if not L or type(row) ~= "number" or row == 0 or VRFW.memory.read("u32", row + L.item) == nil then return nil end
  return costs_of(L, row, shop)
end

function Shop.row_facts(row, shop)
  local L = layout()
  if not L or type(row) ~= "number" or row == 0 then return nil end
  local rd = VRFW.memory.read
  local item = rd("u32", row + L.item)
  if item == nil then return nil end
  local facts = { item = item, stock = rd("u16", row + L.stock) or 0, bought = 0, costs = costs_of(L, row, shop) }
  if facts.stock > 0 then
    local manager = root_member(L.shop_tables)
    if manager then
      local shop_id, row_id = VRFW.memory.buffer("shop_row_shop", 4), VRFW.memory.buffer("shop_row_id", 4)
      VRFW.memory.write("u32", shop_id, shop)
      VRFW.memory.write("u32", row_id, rd("u32", row + L.row_id) or 0)
      local ok, n = pcall(VRFW.call, "Shop.RowBought", manager, shop_id, row_id)
      facts.bought = ok and type(n) == "number" and n % 256 or 0
    end
    facts.limit, facts.remaining = facts.stock, math.max(0, facts.stock - facts.bought)
  end
  local room = Shop.room(item)
  if room ~= nil then
    facts.limit, facts.remaining = Shop.max_stack(item), room
  end
  return facts
end

-- The item kinds whose items are never used up (VRFW.Item.Kind, docs/framework/item-kinds.md): a shop row of one sells
-- what the bag still takes, max_stack − the copies held, instead of its own stock − bought.
local ITEM_KIND_TYPE = "VRFW.Item.Kind"
local ITEM_CONFIG = "data/common/gamedata/item/item_config"
local ITEM_ID, ITEM_MAX_STACK = 1, 8   -- 1-based columns every ITEM_*_INFO list shares: id, max_stack
local max_stack_of = nil   -- item id -> max_stack of the items of the never-used-up kinds (the tables do not change while the game runs)
local room_of = {}         -- item id -> its room, since VRFW.shop.forget_rooms

-- the item_config lists declared never used up (a later declaration of a list wins)
local function never_used_up_lists()
  local D = VRFW.declarations
  local schema, why = D.schema(ITEM_KIND_TYPE)
  if not schema then
    VRFW.warn("VRFW.shop: " .. why .. ": every shop row keeps its own stock")
    return {}
  end
  local used_up = {}
  for _, d in ipairs(D.load(schema, VRFW.warn)) do used_up[d.v.list] = d.v.used_up end
  local lists = {}
  for list, u in pairs(used_up) do
    if u == false then lists[#lists + 1] = list end
  end
  table.sort(lists)
  return lists
end

local function max_stacks()
  if max_stack_of ~= nil then return max_stack_of end
  max_stack_of = {}
  local file = VRFW.table_files.file_name(ITEM_CONFIG)
  for _, list in ipairs(never_used_up_lists()) do
    local ok, rows = pcall(VRFW.table.raw, file, list, { ITEM_ID, ITEM_MAX_STACK })
    if not ok or type(rows) ~= "table" then
      VRFW.warn(string.format("VRFW.shop: item_config list %s is not readable (%s): its shop rows keep their own stock", list, tostring(rows)))
    else
      for _, r in ipairs(rows) do
        if type(r[ITEM_ID]) == "number" and type(r[ITEM_MAX_STACK]) == "number" then
          max_stack_of[VRFW.ids.unsigned(r[ITEM_ID])] = r[ITEM_MAX_STACK]
        end
      end
    end
  end
  return max_stack_of
end

--- Advanced: VRFW.shop.max_stack(item): how many copies of `item` the bag holds at most when the item's kind is
--- declared never used up (VRFW.Item.Kind); nil for any other item.
function Shop.max_stack(item)
  local id = VRFW.ids.unsigned_or(item, nil)
  return id ~= nil and max_stacks()[id] or nil
end

--- Advanced: VRFW.shop.room(item): how many more copies of `item` the bag takes (its max_stack − the copies the save
--- holds, 0 at least) when the item's kind is declared never used up (VRFW.Item.Kind); nil for any other item, and when
--- the held copies cannot be read. Kept until VRFW.shop.forget_rooms.
function Shop.room(item)
  local max = Shop.max_stack(item)
  if max == nil then return nil end
  local id = VRFW.ids.unsigned(item)
  local room = room_of[id]
  if room == nil then
    local held = VRFW.item.held(id)
    if held == nil then
      VRFW.warn(string.format("VRFW.shop: the held copies of item 0x%08X are not readable: its row keeps its own stock", id))
      return nil
    end
    room = math.max(0, max - held)
    room_of[id] = room
  end
  return room
end

--- Internal: Forgets every VRFW.shop.room answer (a shop list is built, a purchase gave items).
function Shop.forget_rooms()
  room_of = {}
end

return Shop
