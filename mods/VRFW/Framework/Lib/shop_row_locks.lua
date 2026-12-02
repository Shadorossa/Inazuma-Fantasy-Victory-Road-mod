--- Advanced: Library: shop row locks ([[VRFW.Shop.RowLock]], docs/framework/shop-locks.md «Rows locked until earned»): rows a shop lists that stay locked until their item is earned in play (VRFW.earned), unless a condition lifts the lock (a cheat row). The items are the ones whose own record names the lock (`shop_lock`).
local M = {}

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("shop_row_locks")

local TYPE = "VRFW.Shop.Lock"
local ENTRY = "ShopRowLock"
local OFF_MODE_ENTRY = "ShopRowLockOffMode"
local UNLOCK_ALL_ENTRY = "ShopUnlockAll"
-- the game state that is 1 while a mode key is current (the current-mode service: the key, an entered context or a hold)
local MODE_IS_STATE = "VRFW.mode.is."
-- The field of a sold thing's own record that names the lock its rows wait for (`<mod>.<id>`, `<id>` = the record's mod).
local LOCK_FIELD = "shop_lock"
-- The move type's records that can carry it and the key that names their item (docs/framework/shop-locks.md «Which
-- rows»): a mod's new move (its manual, `<mod>.<id>`), an edit of a move, a keshin / armour / soul / Mix-Max command, a
-- new command with its manual (its key); the item type's new items and edits.
local HISSATSU_TYPE, ITEM_TYPE = "VRFW.Hissatsu", "VRFW.Item"
local HISSATSU_RECORDS = {
  { path = "add", key = "id", new_move = true },
  { path = "edit", key = "id", move = true },
  { path = "VRFW.HissatsuAura", key = "aura" },
  { path = "VRFW.HissatsuAuraCommand", key = "id" },
}
local ITEM_RECORDS = {
  { path = "add", key = "id", new_item = true },
  { path = "edit", key = "id" },
}
-- A declaration type with a schema gives an entry the field (`shop_lock = { type = "string", item = "<field>" }`): `item`
-- names the record's field that holds the item key.
local SCHEMA_TYPE = "VRFW.Framework.DeclSchema"
-- The unlock conditions of the schema (shop_lock.toml): its item earned; or earned, or a won match that can give it.
local UNLOCK_EARNED, UNLOCK_EARNED_OR_WON = "earned", "earned_or_won"

-- { { key, mod, shops = set | nil (every shop), items = set, lifted = conditions | nil, text = text id, unlock } }
local RULES = nil
-- item -> true: every item some rule locks
local LOCKABLE = nil
-- the mode keys in which no row lock applies ([[VRFW.Shop.RowLockOffMode]]: the story, whose shops must never softlock)
local OFF_MODES = nil
-- { { key, mod, on = conditions } }: the switches that skip every requirement of every shop row ([[VRFW.Shop.UnlockAll]])
local UNLOCK_ALL = nil

local function count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- `<mod>.<id>` of the lock a record of mod `mod` names
local function lock_key(v, mod)
  if type(v) ~= "string" or v == "" then return nil end
  if string.find(v, ".", 1, true) then return v end
  return tostring(mod) .. "." .. v
end

-- The item id of item reference `ref` written by mod `mod`: a game key (its crc32: a game item's id) or a mod's
-- `<mod>.<name>` (the number the build gave it); nil when unknown.
local function item_id(ref, mod)
  if type(ref) ~= "string" or ref == "" then return nil end
  if string.find(ref, ".", 1, true) then
    local id = VRFW.ids.resolve(VRFW.ids.kinds.item, ref)
    return id and u32(id) or nil
  end
  return D.id_of(ref)
end

-- The item of one record (`spec` of the lists above) of file `f`: a move's manual is the move's id, an item its id.
local function record_item(spec, r, f)
  local ref = r[spec.key]
  if type(ref) ~= "string" or ref == "" then return nil end
  if spec.new_move then return VRFW.ids.technique(tostring(f.mod) .. "." .. ref) end
  if spec.move then return VRFW.ids.technique(ref) end
  if spec.new_item then
    -- an item whose id is the crc32 of its key string (`key_id`), else the number its key `<mod>.<id>` got
    if r.key_id == true and type(r.icon_key) == "string" then return D.id_of(r.icon_key) end
    return item_id(tostring(f.mod) .. "." .. ref, f.mod)
  end
  return item_id(ref, f.mod)
end

-- the records at dotted path `path` of a parsed file
local function records_at(data, path)
  local t = data
  for part in string.gmatch(path, "[^.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return type(t) == "table" and t or nil
end

-- Calls `found(lock key, item id, where)` for every record of type `type_name` (`specs`: its record paths) that names a lock.
local function each_named(type_name, specs, found)
  local paths = {}
  for _, spec in ipairs(specs) do
    paths[#paths + 1] = spec.path .. "." .. LOCK_FIELD
    paths[#paths + 1] = spec.path .. "." .. spec.key
    paths[#paths + 1] = spec.path .. ".key_id"
    paths[#paths + 1] = spec.path .. ".icon_key"
  end
  local ok, files = pcall(VRFW.files.declarations, type_name, paths)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    for _, spec in ipairs(specs) do
      for i, r in ipairs(records_at(f.data or {}, spec.path) or {}) do
        local key = type(r) == "table" and lock_key(r[LOCK_FIELD], f.mod) or nil
        if key then
          found(key, record_item(spec, r, f), string.format("mods/%s/%s: [[%s]] #%d", tostring(f.mod), tostring(f.file), spec.path, i))
        end
      end
    end
  end
end

-- Calls `found(...)` as above for the records of every declaration type whose schema gives an entry the field.
local function each_named_by_schema(found)
  local ok, files = pcall(VRFW.files.declarations, SCHEMA_TYPE, { "add.id", "add.entry" })
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    for _, kind in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
      for entry, fields in pairs(type(kind) == "table" and type(kind.entry) == "table" and kind.entry or {}) do
        local spec = type(fields) == "table" and fields[LOCK_FIELD] or nil
        if type(spec) == "table" and type(spec.item) == "string" then
          local records, why = D.entries(kind.id, entry)
          if why then warn(string.format("%s: %s", tostring(kind.id), why)) end
          for _, e in ipairs(records) do
            local key = lock_key(e.record[LOCK_FIELD], e.mod)
            if key then
              found(key, item_id(e.record[spec.item], e.mod), string.format("mods/%s/%s: %s #%d", tostring(e.mod), tostring(e.file), entry, e.index))
            end
          end
        end
      end
    end
  end
end

--- Internal: The declared row locks (read once): { { key, mod, shops = set | nil, items = set, lifted, text, unlock } }.
function M.rules()
  if RULES ~= nil then return RULES end
  RULES, LOCKABLE, OFF_MODES, UNLOCK_ALL = {}, {}, {}, {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": no shop row waits to be earned")
    return RULES
  end
  for _, d in ipairs(D.load(schema, warn)) do
    if d.entry == UNLOCK_ALL_ENTRY then
      UNLOCK_ALL[#UNLOCK_ALL + 1] = { key = d.key, mod = d.mod, on = d.v.on_when }
      info(string.format("%s: while its condition holds every requirement of every shop row is skipped", d.where or tostring(d.key)))
    elseif d.entry == OFF_MODE_ENTRY then
      OFF_MODES[#OFF_MODES + 1] = d.v.mode
      info(string.format("%s: no row lock applies while mode %s is current", d.where or tostring(d.key), d.v.mode))
    elseif d.entry == ENTRY then
      local v = d.v
      local shops = nil
      if not v.all_shops then
        shops = {}
        for _, id in ipairs(v.shops or {}) do shops[u32(id)] = true end
      end
      if shops and next(shops) == nil then
        warn(string.format("%s: neither `shops` nor `all_shops = true`: left out", d.where or tostring(d.key)))
      else
        RULES[#RULES + 1] = { key = d.key, mod = d.mod, shops = shops, items = {}, lifted = v.lifted_when,
          text = D.id_of(v.text), unlock = v.unlock or UNLOCK_EARNED }
      end
    end
  end
  -- the items: every record that names a lock (`shop_lock`); a lock no active mod declares (its mod is off) is no lock
  local by_key, absent = {}, {}
  for _, r in ipairs(RULES) do by_key[r.key] = r end
  local function found(key, item, where)
    local r = by_key[key]
    if not r then
      absent[key] = (absent[key] or 0) + 1
    elseif not item or item == 0 then
      warn(string.format("%s: shop_lock %s: its item is unknown (not built?): left out", where, key))
    else
      r.items[u32(item)] = true
    end
  end
  each_named(HISSATSU_TYPE, HISSATSU_RECORDS, found)
  each_named(ITEM_TYPE, ITEM_RECORDS, found)
  each_named_by_schema(found)
  for key, n in pairs(absent) do
    info(string.format("%d record(s) name the row lock %s, which no active mod declares: no lock for them", n, key))
  end
  for _, r in ipairs(RULES) do
    for id in pairs(r.items) do LOCKABLE[id] = true end
    if next(r.items) == nil then warn(string.format("%s: no record names it (shop_lock): it locks nothing", tostring(r.key))) end
    info(string.format("%s: %d item(s) locked until %s in %s%s", tostring(r.key), count(r.items), r.unlock,
      r.shops and string.format("%d shop(s)", count(r.shops)) or "every shop", r.lifted and ", lifted by its condition" or ""))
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

--- Advanced: VRFW.shop_row_locks.off_mode(): the key of a current mode declared without row locks ([[VRFW.Shop.RowLockOffMode]], e.g. the story), else nil. Asked when a row is drawn: the mode service keeps the answer, nothing polls.
function M.off_mode()
  M.rules()
  for _, key in ipairs(OFF_MODES) do
    local ok, is = pcall(VRFW.state.get, MODE_IS_STATE .. key)
    if ok and tonumber(is) == 1 then return key end
  end
  return nil
end

--- Internal: True when some active mod declares a [[VRFW.Shop.UnlockAll]] (its rows must reach the condition hook).
function M.unlock_all_declared()
  M.rules()
  return #UNLOCK_ALL > 0
end

--- Advanced: VRFW.shop_row_locks.unlock_all(): the key of a [[VRFW.Shop.UnlockAll]] whose condition holds now (offline only), else nil. While it answers, every requirement of every shop row is skipped: the game's own row conditions, the progress locks and every row lock. Read at each call: no restart.
function M.unlock_all()
  M.rules()
  if #UNLOCK_ALL == 0 then return nil end
  local ok, online = pcall(VRFW.online_play)
  if ok and online then return nil end
  for _, u in ipairs(UNLOCK_ALL) do
    if D.holds(u.mod, u.on) then return u.key end
  end
  return nil
end

--- Advanced: VRFW.shop_row_locks.locked(shop, item): the text id of the lock text while a row of shop `shop` selling `item` is locked now (its item not earned, no lifting condition holding, no unlock-all switch on, not online, no off mode current), else nil. Read at each call: a cheat row or an item earned applies at the next drawn row.
function M.locked(shop, item)
  item = u32(item)
  if item == 0 or not M.lockable()[item] then return nil end
  local ok, online = pcall(VRFW.online_play)
  if ok and online then return nil end
  if M.off_mode() ~= nil or M.unlock_all() ~= nil then return nil end
  shop = u32(shop)
  for _, r in ipairs(RULES) do
    if (r.shops == nil or r.shops[shop]) and r.items[item] and not (r.lifted and D.holds(r.mod, r.lifted)) and not unlocked(r, item) then
      return r.text
    end
  end
  return nil
end

-- Every lockable item the save holds and every lockable move of a saved player's match list; answers them and how many
-- of them are held items.
local function owned_lockable()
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
  return owned, held
end

--- Internal: The first load of a slot without an earned record (save slot `slot`, nil = the one being played): every lockable item the save holds and every lockable move of a saved player's match list counts as earned (VRFW.earned.seed); answers how many were new.
function M.seed_owned(slot)
  if not VRFW.earned.seeding(slot) then return 0 end
  local owned, held = owned_lockable()
  local new = VRFW.earned.seed(owned)
  info(string.format("first earned record of this slot: %d lockable item(s) held, %d lockable move(s) in the players' lists: %d new", held, #owned - held, new))
  return new
end

--- Internal: The save check («Revisar errores», docs/framework/save-check.md): every lockable item the save holds and every lockable move of a saved player's match list that the earned record lacks counts as earned (owned = earned, as the first load's seed); answers how many were new.
function M.mark_owned()
  local owned, held = owned_lockable()
  local new = VRFW.earned.mark(owned)
  info(string.format("save check: %d lockable item(s) held, %d lockable move(s) in the players' lists: %d new in the earned record", held, #owned - held, new))
  return new
end

return M
