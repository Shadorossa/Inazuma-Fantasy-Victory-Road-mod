-- Advanced: The shop rows a player can see (VRFW.shop): the framework hides a row by a condition that compares its never-written flag VRFW_ROW_HIDDEN.
local Shop = {}

local SHOP_TABLE = "data/common/gamedata/shop/shop_config"
local SHOP_ROWS = "SHOP_INFO_ITEM"
local SHOP_ITEM, SHOP_CONDITION = 3, 23    -- 1-based columns of a shop row: its item, its condition
local HIDE_FLAG = "VRFW_ROW_HIDDEN"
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

--- Internal: True when a shop row's base64 condition text hides the row (it compares VRFW_ROW_HIDDEN).
function Shop.hidden(condition)
  return type(condition) == "string" and condition ~= "" and Shop.mentions(Shop.base64_bytes(condition), VRFW.crc32(HIDE_FLAG))
end

--- Advanced: The items some shop row sells and does not hide: item id -> true.
function Shop.sold_items()
  local sold, hidden_by_text = {}, {}
  for _, row in ipairs(VRFW.table.raw(VRFW.table_files.file_name(SHOP_TABLE), SHOP_ROWS, { SHOP_ITEM, SHOP_CONDITION })) do
    local text = row[SHOP_CONDITION]
    local hidden = false
    if type(text) == "string" then
      if hidden_by_text[text] == nil then
        hidden_by_text[text] = Shop.hidden(text)
      end
      hidden = hidden_by_text[text]
    end
    if not hidden and type(row[SHOP_ITEM]) == "number" then
      sold[VRFW.ids.unsigned(row[SHOP_ITEM])] = true
    end
  end
  return sold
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
--- list's tab builder hands it; `shop` = the shop id): { item, stock, bought, remaining, costs = { { item, count } } }.
--- `stock` 0 = no purchase limit (`remaining` is then nil); `costs` = every price slot the row charges (its token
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
    facts.remaining = math.max(0, facts.stock - facts.bought)
  end
  return facts
end

return Shop
