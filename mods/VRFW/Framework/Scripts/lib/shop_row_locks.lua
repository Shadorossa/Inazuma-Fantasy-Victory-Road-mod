--- Advanced: Library: shop row locks ([[VRFW.Shop.RowLock]], docs/framework/shop-locks.md «Rows locked until earned»): rows a shop lists that stay locked until their item is earned in play (VRFW.earned), unless a condition lifts the lock (a cheat row).
local M = {}

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("shop_row_locks")

local TYPE = "VRFW.Shop.Lock"
local ENTRY = "ShopRowLock"
local ITEM_TABLE = VRFW.game_names.ITEM_TABLE
-- the list whose rows have a sub-category (item_kinds), and the 1-based columns of an item row: its id, its sub-category
local SKILL_LIST = VRFW.game_names.ITEM_SKILL_LIST
local ITEM_ID, ITEM_SUB = 1, 7
-- The unlock conditions of the schema (shop_lock.toml): its item earned; or earned, or a won match that can give it.
local UNLOCK_EARNED, UNLOCK_EARNED_OR_WON = "earned", "earned_or_won"

-- { { key, mod, shops = set | nil (every shop), items = set, lifted = conditions | nil, text = text id, unlock } }
local RULES = nil
-- item -> true: every item some rule locks
local LOCKABLE = nil

local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

local function rows(list, columns)
  local ok, r = pcall(VRFW.table.raw, VRFW.table_files.file_name(ITEM_TABLE), list, columns)
  if ok and type(r) == "table" then return r end
  warn(string.format("item_config %s not readable (%s): its items are not locked", list, tostring(r)))
  return {}
end

-- The items one declaration names: its items, every item of its lists, the special-skill items of its sub-categories.
local function items_of(v)
  local out = {}
  for _, id in ipairs(v.items or {}) do out[u32(id)] = true end
  for _, list in ipairs(v.item_lists or {}) do
    for _, r in ipairs(rows(list, { ITEM_ID })) do
      local id = u32(r[ITEM_ID])
      if id ~= 0 then out[id] = true end
    end
  end
  if v.item_kinds and #v.item_kinds > 0 then
    local wanted = {}
    for _, k in ipairs(v.item_kinds) do wanted[k] = true end
    for _, r in ipairs(rows(SKILL_LIST, { ITEM_ID, ITEM_SUB })) do
      local id = u32(r[ITEM_ID])
      if id ~= 0 and wanted[tonumber(r[ITEM_SUB]) or -1] then out[id] = true end
    end
  end
  return out
end

--- Internal: The declared row locks (read once): { { key, mod, shops = set | nil, items = set, lifted, text, unlock } }.
function M.rules()
  if RULES ~= nil then return RULES end
  RULES, LOCKABLE = {}, {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": no shop row waits to be earned")
    return RULES
  end
  for _, d in ipairs(D.load(schema, warn)) do
    if d.entry == ENTRY then
      local v = d.v
      local shops = nil
      if not v.all_shops then
        shops = {}
        for _, id in ipairs(v.shops or {}) do shops[u32(id)] = true end
      end
      local items = items_of(v)
      if shops and next(shops) == nil then
        warn(string.format("%s: neither `shops` nor `all_shops = true`: left out", d.where or tostring(d.key)))
      elseif next(items) == nil then
        warn(string.format("%s: no item (items, item_lists, item_kinds): left out", d.where or tostring(d.key)))
      else
        RULES[#RULES + 1] = { key = d.key, mod = d.mod, shops = shops, items = items, lifted = v.lifted_when,
          text = D.id_of(v.text), unlock = v.unlock or UNLOCK_EARNED }
        for id in pairs(items) do LOCKABLE[id] = true end
        info(string.format("%s: %d item(s) locked until %s in %s%s", tostring(d.key), count(items), v.unlock or UNLOCK_EARNED,
          shops and string.format("%d shop(s)", count(shops)) or "every shop", v.lifted_when and ", lifted by its condition" or ""))
      end
    end
  end
  return RULES
end

--- Advanced: VRFW.shop_row_locks.lockable(): every item a row lock covers, earned or not (item id -> true).
function M.lockable()
  M.rules()
  return LOCKABLE
end

--- Internal: True when some row lock covers shop `shop`.
function M.covers(shop)
  for _, r in ipairs(M.rules()) do
    if r.shops == nil or r.shops[shop] then return true end
  end
  return false
end

-- item -> whether a win that can give it is in the save, until M.forget_wins()
local WON = {}
-- the won sources could not be read since the last M.forget_wins() (said once)
local SOURCES_WARNED = false

local function chain_progress()
  return require "lib/teams/chain_progress"
end

-- True when the save won a match that can give `item`: a Chronicle board match whose drop row at that difficulty
-- draws it, or a chain board match tile that plays such a game or lists it in its own drops (VRFW.earned.sources).
local function source_won(item)
  local games, tiles = VRFW.earned.sources(item)
  for _, g in ipairs(games) do
    if VRFW.call_script("Chronicle.GameCleared", g[1], g[2]) == true then return true end
  end
  for _, t in ipairs(tiles) do
    if chain_progress().tile_won(t[1], t[2] + 1) then return true end
  end
  return false
end

-- A rule's unlock condition holds for `item` now.
local function unlocked(r, item)
  if VRFW.earned.has(item) then return true end
  if r.unlock ~= UNLOCK_EARNED_OR_WON then return false end
  if WON[item] == nil then
    local ok, won = pcall(source_won, item)
    if not ok then
      if not SOURCES_WARNED then
        SOURCES_WARNED = true
        warn(string.format("item 0x%08X: its winning sources are not readable (%s): such rows stay locked", item, tostring(won)))
      end
      won = false
    end
    WON[item] = won
  end
  return WON[item]
end

--- Internal: Forgets the answers of the won sources (a menu that opens may follow a won match; another slot).
function M.forget_wins()
  WON, SOURCES_WARNED = {}, false
end

--- Advanced: VRFW.shop_row_locks.locked(shop, item): the text id of the lock text while a row of shop `shop` selling `item` is locked now (its item not earned, no lifting condition holding, not online), else nil. Read at each call: a cheat row or an item earned applies at the next drawn row.
function M.locked(shop, item)
  item = u32(item)
  if item == 0 or not M.lockable()[item] then return nil end
  local ok, online = pcall(VRFW.online_play)
  if ok and online then return nil end
  shop = u32(shop)
  for _, r in ipairs(RULES) do
    if (r.shops == nil or r.shops[shop]) and r.items[item] and not (r.lifted and D.holds(r.mod, r.lifted)) and not unlocked(r, item) then
      return r.text
    end
  end
  return nil
end

--- Internal: The first load of a slot without an earned record (save slot `slot`, nil = the one being played): every lockable item the save holds and every lockable move of a saved player's match list counts as earned (VRFW.earned.seed); answers how many were new.
function M.seed_owned(slot)
  if not VRFW.earned.seeding(slot) then return 0 end
  local lockable, owned = M.lockable(), {}
  for id in pairs(lockable) do
    if (tonumber(VRFW.item.held(id)) or 0) > 0 then owned[#owned + 1] = id end
  end
  local held = #owned
  local cols = VRFW.character.saved_columns({ "handle" })
  for _, hdl in ipairs(type(cols) == "table" and cols.handle or {}) do
    local ok, list = pcall(VRFW.card_moves.list, hdl)
    for _, m in ipairs(ok and type(list) == "table" and list or {}) do
      m = u32(m)
      if lockable[m] then owned[#owned + 1] = m end
    end
  end
  local new = VRFW.earned.seed(owned)
  info(string.format("first earned record of this slot: %d lockable item(s) held, %d lockable move(s) in the players' lists: %d new", held, #owned - held, new))
  return new
end

return M
