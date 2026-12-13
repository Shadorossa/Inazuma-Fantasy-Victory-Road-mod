-- vrfw: budget = 500000, memory_kb = 8192
-- BasicQOL's scripts of the shop filter (docs/mods/basicqol.md).
-- Shop filter and technique search, shop side (Features/ShopFilters/shop_filter.toml); fills the game's filter block per tab build.
-- Shop filter and technique name search, shop side: the hooks of Features/ShopFilters/shop_filter.toml drop the rows of a shop tab
-- the player's filter (the game's item filter window) or name search rejects; the grafts basicqol_shop_filter and
-- Features/TechniqueSearch/Patches/shop_menu_buy and Features/ShopFilters/Patches/shop_menu_buy call the commands below.
local Memory = VRFW.memory
-- CMenuListViewShop (game profile): a row's item id, the shop view's shop record, the «new» id list and its length,
-- rows per tab. A missing name stops the script with its name: every hook below reads them.
local View, missing = VRFW.game.fields({ row_item = "ShopRow.Item", shop = "Shop.MenuShop", new_list = "Shop.MenuNewItems",
  new_max = "Shop.MenuNewItemsMax", tab_rows = "Shop.MenuRowsMax" })
if View == nil then
  error("game profile field " .. tostring(missing) .. " missing: the shop filter cannot read the shop menu")
end
local ROW_ITEM = View.row_item
local VIEW_SHOP = View.shop
local VIEW_NEW_LIST, NEW_LIST_MAX = View.new_list, View.new_max
local MAX_TAB_ROWS = View.tab_rows
local NO_TAB = 0xFFFFFFFF

local Id = VRFW.ids
local u32 = Id.unsigned

-- inventory type of the item filter window -> engine test (nil = no filter for that type)
local function pred_of_inv(inv)
  if inv <= 3 then
    return { series = true, mask = 0x2000 * 2 ^ inv }
  elseif inv == 4 then
    return { series = true, mask = 0x20000 }
  elseif inv == 5 then
    return { series = true, mask = 0x40000 }
  elseif inv <= 9 then
    return { series = false, mask = 0x80000000 * 2 ^ (inv - 6), kind = inv - 5 }
  elseif inv <= 16 then
    return { series = false, mask = 0x800000000, kind = 8 }
  end
  return nil
end

local function series_stat_block(params)
  local b = {}
  for i = 0, 0x1F do
    b[i] = 0
  end
  b[0x1C], b[0x1D] = 1, 1
  for _, p in ipairs(params) do
    local t, v = p[1], p[2]
    if t == 1 and b[0] < 10 then
      b[4 + b[0]] = v % 256
      b[0] = b[0] + 1
    elseif t == 2 and b[0x10] < 8 then
      b[0x14 + b[0x10]] = v % 256
      b[0x10] = b[0x10] + 1
    elseif t == 8 and v == 1 then
      b[0x1C] = 0
    elseif t == 8 and v == 2 then
      b[0x1D] = 0
    end
  end
  return b, 0x20
end

local function skill_block(params)
  local b = {}
  for i = 0, 0x37 do
    b[i] = 0
  end
  for i = 0x34, 0x37 do
    b[i] = 1
  end
  local lists = { [3] = { 0x00, 0x04, 6 }, [4] = { 0x0C, 0x10, 6 }, [5] = { 0x18, 0x1C, 7 }, [6] = { 0x24, 0x28, 9 } }
  for _, p in ipairs(params) do
    local t, v = p[1], p[2]
    local l = lists[t]
    if l and b[l[1]] < l[3] then
      b[l[2] + b[l[1]]] = v % 256
      b[l[1]] = b[l[1]] + 1
    elseif t == 8 and v >= 3 and v <= 6 then
      b[0x34 + v - 3] = 0
    end
  end
  return b, 0x38
end

-- The most filter rows one game fill takes (options.toml [config.shop_filter] max_params).
local MAX_PARAMS = VRFW.config("shop_filter.max_params")
if type(MAX_PARAMS) ~= "number" or MAX_PARAMS < 1 then
  VRFW.warn("options.toml [config.shop_filter] max_params is missing or not a positive number: technique and aura tabs use the shop's own filter")
  MAX_PARAMS = nil
end

local function game_skill_block(params)
  if MAX_PARAMS == nil or #params > MAX_PARAMS then
    return nil
  end
  local bp, pp = VRFW.memory.buffer("fill_block", 0x38), VRFW.memory.buffer("fill_params", 12 * MAX_PARAMS)
  for i = 0, 0x37 do
    VRFW.memory.write("u8", bp + i, (i >= 0x34) and 1 or 0)
  end
  for i, p in ipairs(params) do
    local at = pp + 12 * (i - 1)
    VRFW.memory.write("u32", at, u32(VRFW.value.number(p[1], 0)) % 256)
    VRFW.memory.write("u32", at + 4, u32(VRFW.value.number(p[2], 0)))
    VRFW.memory.write("u32", at + 8, u32(VRFW.value.number(p[3], 0)))
  end
  local ok, err = pcall(VRFW.call, "ItemFilterBlockFill", bp, pp, #params)
  if not ok then
    VRFW.warn("game filter fill failed (" .. tostring(err) .. "): the shop's own block is used")
    return nil
  end
  local bytes = VRFW.memory.read_array("u8", bp, 0x38)
  if type(bytes) ~= "table" then
    return nil
  end
  local b = {}
  for i = 0, 0x37 do
    b[i] = bytes[i + 1]
  end
  return b, 0x38
end

local function filter_of(inv, params)
  local pred = pred_of_inv(inv)
  if not pred then
    return nil
  end
  local block, n
  if pred.series then
    block, n = series_stat_block(params)
  else
    block, n = game_skill_block(params)
    if not block then
      block, n = skill_block(params)
    end
  end
  pred.block, pred.n = block, n
  return pred
end

-- t1, v1, o1, … -> { { t1, v1, o1 }, … }
local function triples(...)
  local flat = {}
  for _, x in ipairs({ ... }) do
    flat[#flat + 1] = u32(VRFW.value.number(x, 0))
  end
  local out = {}
  for i = 1, #flat - 2, 3 do
    out[#out + 1] = { flat[i], flat[i + 1], flat[i + 2] }
  end
  return out
end

-- engine test of `item` (a failed call lets it pass)
local function passes(f, item)
  local bp, idp = VRFW.memory.buffer("block", 0x38), VRFW.memory.buffer("item", 4)
  for i = 0, f.n - 1 do
    VRFW.memory.write("u8", bp + i, f.block[i])
  end
  VRFW.memory.write("u32", idp, item)
  local ok, r
  if f.series then
    ok, r = pcall(VRFW.call, "ItemTestSeriesStat", 0, f.mask, idp, bp)
  else
    ok, r = pcall(VRFW.call, "ItemTestSkill", 0, f.mask, f.kind, idp, bp)
  end
  if not ok then
    VRFW.warn(string.format("engine item test failed (%s, item 0x%08X): row kept", tostring(r), item))
    return true
  end
  return bit32.band(r or 0, 0xFF) ~= 0
end

local filters = {} -- slot type -> filter
local hits = 0
local rec -- rows and items of the tab built last

local function rec_reset(view, slot)
  rec = { view = view, slot = slot, rows = {}, items = {}, seen = {}, step = 0 }
end
rec_reset(0, -1)

-- set of the item ids of the tab built last
local function tab_items()
  local set = {}
  for _, item in ipairs(rec.items) do
    set[item] = true
  end
  return set
end

-- every item a shop tab listed since the game started (the universe of the Mods filter section)
local seen_items, seen_list = {}, {}
-- the shop slot each seen item was listed in, and the filter window's inventory type of each slot
local slot_of_item, inv_of_slot = {}, {}
-- the raw shop row each seen item was listed by last: { row = address, shop = shop id } (VRFW.shop.row_facts / row_costs read it)
local row_of_item = {}

-- The stock view of the limited rows (VRFW.shop.row_facts `limit`: the row's purchase limit, or the bag's max_stack for
-- an item never used up; rows without a limit are never hidden): nil = every row, "sold_out" = rows with nothing left
-- are hidden, "unbought" = only rows with their whole limit left stay.
local STOCK_VIEWS = { [0] = false, [1] = "sold_out", [2] = "unbought" }
local stock_view = nil

local function stock_view_drops(row, shop)
  if stock_view == nil then
    return false
  end
  local facts = VRFW.shop.row_facts(row, shop)
  if facts == nil or facts.limit == nil then
    return false
  end
  if stock_view == "sold_out" then
    return facts.remaining == 0
  end
  return facts.remaining < facts.limit
end

local name_search = nil

local function rec_add(view, slot, row, item)
  local last = rec.rows[#rec.rows]
  local step = (last ~= nil and row ~= last) and ((row > last) and 1 or -1) or 0
  if rec.view ~= view or rec.slot ~= slot or rec.rows[1] == row or (rec.step ~= 0 and step ~= 0 and step ~= rec.step) then
    rec_reset(view, slot)
    step = 0
  end
  if rec.step == 0 and step ~= 0 then
    rec.step = step
  end
  if #rec.rows < 4 * MAX_TAB_ROWS and not rec.seen[row] then
    rec.seen[row] = true
    rec.rows[#rec.rows + 1] = row
    rec.items[#rec.items + 1] = item
  end
end

local function name_search_drops(item)
  return name_search ~= nil and item ~= 0 and name_search.scope[item] and not name_search.keep[item]
end

-- ev.args = (rcx, category, sub, slot type being built), r13 = list view, rsi = row, ev.ret = the game's tab
VRFW.on("hook:ShopTabOf:post", function(ev)
  local t, slot = ev.ret, ev.args[4]
  if t ~= slot then
    return nil
  end
  local view, row = ev.regs.r13, ev.regs.rsi
  local item = Memory.read("u32", row + ROW_ITEM)
  item = item or 0
  rec_add(view, slot, row, item)
  if rec.shop == nil then
    rec.shop = Memory.read("u32", view + VIEW_SHOP) or 0
  end
  if item ~= 0 and not seen_items[item] then
    seen_items[item] = true
    seen_list[#seen_list + 1] = item
    slot_of_item[item] = slot
  end
  if item ~= 0 then
    -- the same row of the same shop keeps its record (its costs are read once: costs_of)
    local at = row_of_item[item]
    if at == nil or at.row ~= row or at.shop ~= rec.shop then
      row_of_item[item] = { row = row, shop = rec.shop }
    end
  end
  if name_search_drops(item) or stock_view_drops(row, rec.shop) then
    return { ret = NO_TAB }
  end
  local f = filters[slot]
  if f and item ~= 0 and not passes(f, item) then
    if hits == 0 then
      local shop = Memory.read("u32", view + VIEW_SHOP)
      VRFW.log(string.format("shop 0x%08X slot %d: item 0x%08X filtered out (first hit)", shop or 0, slot, item))
    end
    hits = hits + 1
    return { ret = NO_TAB }
  end
  return nil
end)

local function live()
  return VRFW.is_on("ShopTabOf")
end

-- slot, inv, t1, v1, o1, … -> ok
function BasicQOL.ShopFilterSet(slot, inv, ...)
  slot, inv = u32(VRFW.value.number(slot, 0)), u32(VRFW.value.number(inv, 0))
  inv_of_slot[slot] = inv
  local params = triples(...)
  local ok = true
  if #params == 0 then
    filters[slot] = nil
  else
    local f = filter_of(inv, params)
    if f then
      filters[slot] = f
    else
      ok = false
    end
  end
  hits = 0
  VRFW.log(string.format("CMND_BASICQOL_SHOP_FILTER_SET(slot %d, inv %d, %d params) -> %s", slot, inv, #params, tostring(ok)))
  return ok and live()
end

-- inv, t1, v1, o1, … -> shown, total over the rows of the tab built last
function BasicQOL.ShopFilterCount(inv, ...)
  inv = u32(VRFW.value.number(inv, 0))
  inv_of_slot[rec.slot] = inv
  local params = triples(...)
  local f = filter_of(inv, params)
  local total, shown = #rec.items, #rec.items
  if f then
    shown = 0
    for _, it in ipairs(rec.items) do
      if it == 0 or passes(f, it) then
        shown = shown + 1
      end
    end
  end
  return shown, total
end

-- mode (0 every row, 1 hide sold-out limited rows, 2 only never-bought limited rows) -> live
function BasicQOL.ShopStockView(mode)
  local view = STOCK_VIEWS[math.floor(VRFW.value.number(mode, 0))]
  if view == nil then
    VRFW.warn("CMND_BASICQOL_SHOP_STOCK_VIEW: mode " .. tostring(mode) .. " is not 0, 1 or 2")
    return false
  end
  stock_view = view or nil
  VRFW.log("CMND_BASICQOL_SHOP_STOCK_VIEW: " .. tostring(stock_view or "every row"))
  return live()
end

-- -> live, cleared
function BasicQOL.ShopFilterReset()
  local n = 0
  for _ in pairs(filters) do
    n = n + 1
  end
  filters = {}
  stock_view = nil
  if name_search ~= nil then
    name_search = nil
    n = n + 1
  end
  if n > 0 then
    VRFW.log("CMND_BASICQOL_SHOP_FILTER_RESET: " .. n .. " tab filters dropped")
  end
  return live(), n
end

function BasicQOL.ShopNameItems()
  return #rec.items, table.unpack(rec.items)
end

function BasicQOL.ShopNameSet(...)
  local keep = {}
  local n = 0
  for _, x in ipairs({ ... }) do
    keep[u32(VRFW.value.number(x, 0))] = true
    n = n + 1
  end
  if n == 0 then
    name_search = nil
  else
    name_search = { keep = keep, scope = tab_items() }
  end
  VRFW.log(string.format("CMND_BASICQOL_SHOP_NAME_SET: %d item(s) kept of %d", n, #rec.items))
  return live()
end

-- "new" list of the list view built last (a 0 ends it)
local function view_new_list()
  local out = {}
  if not VRFW.memory.is_pointer(rec.view) then
    return out
  end
  for i = 0, NEW_LIST_MAX - 1 do
    local id = Memory.read("u32", rec.view + VIEW_NEW_LIST + 4 * i)
    if id == nil or id == 0 then
      break
    end
    out[#out + 1] = id
  end
  return out
end

-- -> n, id1, …, idN
function BasicQOL.ShopNewList()
  local v = view_new_list()
  return #v, table.unpack(v)
end

-- id -> true (getter answered), isNew
function BasicQOL.ShopNewState(id)
  id = u32(VRFW.value.number(id, 0))
  if id == 0 then
    return true, false
  end
  for _, x in ipairs(view_new_list()) do
    if x == id then
      return true, true
    end
  end
  return true, false
end

-- The shop's Mods and Price filter sections (Menus\ItemFilterSections\mods.toml, price.toml): Mods = one row for the
-- game's items and one per mod that holds an item id, named as in its mod.toml (a row holds the items of its mod);
-- Price = price bands of the tab's rows and «affordable now» (the bag counts the menu side answers).
do
  local owners = nil
  local function owner_of(item)
    if not owners then
      local ok, t = pcall(VRFW.ids.owners, VRFW.ids.kinds.item)
      owners = ok and type(t) == "table" and t or {}
    end
    return owners[u32(item)]
  end

  -- "mods": the base game row, then one row per mod holding an item id, in load order. The mods do not change while
  -- the game runs, so the rows are made once.
  local mod_rows = nil
  local function row_list(name)
    if name ~= "mods" then return {} end
    if mod_rows then return mod_rows end
    owner_of(0)
    local held = {}
    for _, mod in pairs(owners) do held[mod] = true end
    local okb, base = pcall(VRFW.text, "BasicQOL.filter_row_base_game")
    local rows = { { name = "base_game", label = okb and type(base) == "string" and base or "", test = "mod:" } }
    -- Only the name of each manifest is read: the rest of a mod.toml is never turned into Lua tables here.
    local ok, manifests = pcall(VRFW.files.declarations, "mod.toml", "name")
    for _, f in ipairs(ok and type(manifests) == "table" and manifests or {}) do
      local id = tostring(f.mod)
      if held[id] then
        held[id] = nil
        local label = type(f.data) == "table" and type(f.data.name) == "string" and f.data.name ~= "" and f.data.name or id
        rows[#rows + 1] = { name = id, label = label, test = "mod:" .. id }
      end
    end
    mod_rows = rows
    return rows
  end

  -- the costs read per listing ({ row, shop } of row_of_item -> costs; a row not read is asked again): a listing's row
  -- is the shop's static table, so its costs are read once. Every filter window open read every row's costs again
  -- from memory (CMND_BASICQOL_ITEM_FILTER 50-70 ms on a 371-row tab: owner log 2026-12-09); a listing by another row
  -- reads them again.
  local costs_read = setmetatable({}, { __mode = "k" })
  -- the costs of the row that listed `item` last (VRFW.shop.row_costs: no purchase count read), nil when none
  local function costs_of(item)
    local at = row_of_item[item]
    if not at then return nil end
    local costs = costs_read[at]
    if costs == nil then
      costs = VRFW.shop.row_costs(at.row, at.shop)
      costs_read[at] = costs
    end
    return costs
  end

  -- the first price slot a row charges: { slot, count }, nil when it charges none (only item costs, or free)
  local function first_price(costs)
    for _, cost in ipairs(costs or {}) do
      if cost.slot ~= nil then return cost end
    end
    return nil
  end

  -- "price:<band>/<bands>": the row's price is in that band of the prices of the tab built last, cut into <bands>
  -- groups of as many rows each (by its first price slot: one currency's prices are only compared among themselves)
  local function price_test(band, bands)
    local by_slot = {}
    for _, item in ipairs(rec.items) do
      local price = first_price(costs_of(item))
      if price then
        by_slot[price.slot] = by_slot[price.slot] or {}
        table.insert(by_slot[price.slot], price.count)
      end
    end
    -- [slot] = the band edges: a price above edge k is past band k
    local edges = {}
    for slot, prices in pairs(by_slot) do
      table.sort(prices)
      local e = {}
      for k = 1, bands - 1 do e[k] = prices[math.max(1, math.ceil(k * #prices / bands))] end
      edges[slot] = e
    end
    return function(item)
      local price = first_price(costs_of(item))
      local e = price and edges[price.slot]
      if not e then return false end
      local at = 1
      for _, edge in ipairs(e) do
        if price.count > edge then at = at + 1 end
      end
      return at == band
    end
  end

  -- "affordable": the player holds every cost of the row (each price slot's token and each item cost)
  local function affordable_test(context)
    return function(item)
      local costs = costs_of(item)
      if not costs then return false end
      for _, cost in ipairs(costs) do
        if context.count(cost.item) < cost.count then return false end
      end
      return true
    end
  end

  -- "mod:<id>" holds the items of mod <id>; "mod:" the game's own; "price:<band>/<bands>"; "affordable"
  local function row_test(test, _, _, context)
    local mod = string.match(test, "^mod:(.*)$")
    if mod ~= nil then
      return function(item)
        return (owner_of(item) or "") == mod
      end
    end
    local band, bands = string.match(test, "^price:(%d+)/(%d+)$")
    band, bands = tonumber(band), tonumber(bands)
    if band and bands and band >= 1 and band <= bands then
      return price_test(band, bands)
    end
    if test == "affordable" and context ~= nil then
      return affordable_test(context)
    end
    return nil
  end

  -- the items «affordable» counts: every token and item cost of the rows of the tab built last
  local function counted()
    local seen, out = {}, {}
    for _, item in ipairs(rec.items) do
      for _, cost in ipairs(costs_of(item) or {}) do
        if cost.item ~= 0 and not seen[cost.item] then
          seen[cost.item] = true
          out[#out + 1] = cost.item
        end
      end
    end
    return out
  end

  if type(VRFW.item_filter) == "table" then
    BasicQOL.ItemFilter = VRFW.item_filter.server({ command = "CMND_BASICQOL_ITEM_FILTER",
      items = function() return seen_list end, test = row_test, list = row_list, counted = counted,
      inventory_of = function(item) return inv_of_slot[slot_of_item[item] or -1] end })
  else
    VRFW.warn("VRFW.item_filter is missing: the shop's Mods filter tab answers nothing")
  end
end
