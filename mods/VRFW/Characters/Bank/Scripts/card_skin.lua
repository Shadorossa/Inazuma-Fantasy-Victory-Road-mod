-- Card skins (docs/framework/card-skins.md): the VRFW.Card.Skin declarations of the active mods, the per-slot store
-- (VRFW.card_skin, Rust) and the commands the menus call. A skin is only a look: no record and no stat changes.
-- With no declared skin (the declaring files are off) nothing is read or written and every card keeps its look.
--- Internal: The card skins service of the script VM, answered by the CMND_VRFW_CARD_SKIN_* commands.
VRFW.card_skins = VRFW.card_skins or {}

local D = VRFW.declarations
local Store = VRFW.card_skin

local info, warn = VRFW.logger("card_skins")

local TYPE = "VRFW.Card.Skin"
local SKIN_ENTRY, FILE_ENTRY = "CardSkin", "CardSkinFile"
local SOURCE_TOKEN = "token"
local DEFAULT_TOKEN_COST = 1

local SKINS = nil      -- the declared skins, highest order first: { key, label, look, token, token_item, token_cost, ... }
local BY_KEY = {}      -- skin key -> skin
local RULES = nil      -- VRFW.card_skin.rules of SKINS
-- The looks of the bank (handle -> rarity value drawn). Read again only after an event that can change them
-- (`dirty`): a slot load, a game reset, a signing (chara:joined), a worn skin, a grant pass; never on a timer.
local looks = { version = 0, map = {}, dirty = true }

-- A text key of `mod` as written in its file: a key without a dot gets the mod's prefix.
local function text_key(mod, key)
  if type(key) ~= "string" or key:find(".", 1, true) then return key end
  return tostring(mod) .. "." .. key
end

-- The item id of a skin file's token_item: a mod item `<mod>.<name>` is the number its declaration got; an item key
-- (item_config column 11: a game item, or a mod item with key_id = true) is its crc32,
-- the id the game gives every item of that key. nil when a `<mod>.<name>` has no number.
local function token_item_id(ref)
  if type(ref) ~= "string" or ref == "" then return nil end
  if ref:find(".", 1, true) then return (VRFW.ids.resolve("item", ref)) end
  return VRFW.ids.unsigned(VRFW.crc32(ref))
end

-- The declared skins and their rules, read once (the files of a mod whose gate is off are not served).
local function load()
  if SKINS then return SKINS end
  SKINS = {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(tostring(why) .. ": no card skins")
    return SKINS
  end
  local records = D.load(schema, warn)
  local files = {}
  for _, d in ipairs(records) do
    if d.entry == FILE_ENTRY then files[tostring(d.mod) .. "/" .. tostring(d.file)] = d.v end
  end
  for place, d in ipairs(records) do
    if d.entry == SKIN_ENTRY then
      local file = files[tostring(d.mod) .. "/" .. tostring(d.file)] or {}
      local v = d.v
      if BY_KEY[d.key] then
        warn(string.format("%s: skin %s is declared twice: left out", d.where, d.key))
      else
        local token = v.token == true and type(file.token_item) == "string"
        if v.token == true and not token then
          warn(string.format("%s: skin %s takes tokens but its file names no token_item: prize only", d.where, d.key))
        end
        local skin = { key = d.key, mod = d.mod, place = place, label = text_key(d.mod, v.label), look = v.look_rarity,
          look_frame = v.look_frame,
          token = token, token_item = token and file.token_item or nil,
          token_cost = token and (tonumber(file.token_cost) or DEFAULT_TOKEN_COST) or nil,
          grant_from = v.grant_from_rarities or {}, auto_for = v.auto_for_rarities or {}, order = v.order or 0 }
        BY_KEY[d.key] = skin
        SKINS[#SKINS + 1] = skin
      end
    end
  end
  table.sort(SKINS, function(a, b)
    if a.order ~= b.order then return a.order > b.order end
    return a.place < b.place
  end)
  local problems
  RULES, problems = Store.rules(SKINS)
  for _, why_left in ipairs(problems or {}) do warn("skin left out of the looks and grants: " .. tostring(why_left)) end
  info(string.format("%d card skin(s)", #SKINS))
  return SKINS
end

local DOC = VRFW.save.doc.new(Store.blob, {
  text = true,
  stage = true,
  log = "card_skins",
  default = function() return Store.open(nil) end,
  decode = function(text) return Store.open(text) end,
  encode = function(store) return store:encode() end,
})

-- The active save slot when skins may be kept there; nil on no slot, the locked vanilla slot or a mode's slot.
local function usable_slot()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return nil end
  local okl, locked = pcall(VRFW.slots.locked)
  if okl and locked == slot then return nil end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then return nil end
  return slot
end

-- The store of the active slot; nil and why when there is none (no skin declared, no usable slot).
local function store_now()
  if #load() == 0 then return nil, "no_skins" end
  local slot = usable_slot()
  if slot == nil then return nil, "no_slot" end
  local store = DOC:get(slot)
  if store == nil then return nil, "unreadable" end
  return store, slot
end

local function keep(store, slot, what)
  local ok, why = DOC:put(store, slot)
  if not ok then warn(string.format("slot %d: %s not kept (%s)", slot, what, tostring(why))) end
  return ok
end

-- True when the looks maps `a` and `b` hold the same handles with the same looks (one pass each, no copies: a
-- formatted and sorted text of every handle cost about 12 ms a refresh on a full bank, 2026-11-23).
local function same_looks(a, b)
  local count = 0
  for handle, look in pairs(a) do
    if b[handle] ~= look then return false end
    count = count + 1
  end
  for _ in pairs(b) do
    count = count - 1
    if count < 0 then return false end
  end
  return count == 0
end

-- Recomputes the looks (handle -> rarity value drawn); the version moves only when the map changed.
local function refresh_looks()
  local store = store_now()
  local map = (store and RULES) and store:looks(RULES) or {}
  if not same_looks(map, looks.map) then
    looks.version, looks.map = looks.version + 1, map
  end
  looks.dirty = false
end

-- The looks are read again at the next ask (the event that changed them may come in a burst: a whole squad signed).
local function looks_changed()
  looks.dirty = true
  return nil
end

-- The card id of a handle argument (a signed card's, or a personal avatar's `avatar:<index>`); nil and why.
local function card_of(handle)
  local id = type(handle) == "number" and VRFW.character.card_id(handle) or nil
  if id == nil then return nil, "no_card" end
  return id
end

-- One-time grants by saved rarity and the orphan pass, at each load of a slot.
local function on_slot_load()
  local store, slot = store_now()
  if store == nil then
    refresh_looks()
    return
  end
  local orphaned, revived = store:settle()
  local changed = orphaned + revived > 0
  if orphaned + revived > 0 then
    info(string.format("slot %d: %d card(s) left the save (kept aside), %d came back", slot, orphaned, revived))
  end
  local grants = false
  for _, skin in ipairs(SKINS) do
    if #skin.grant_from > 0 then grants = true end
  end
  -- The save is copied (a synchronous write of the whole slot) only when the pass has a grant to make.
  if grants and RULES and store:grants_due(RULES) > 0 then
    local protected, why = Store.protect()
    if protected ~= true then
      warn(string.format("slot %d: no backup of the save (%s): no grant by saved rarity this time", slot, tostring(why)))
    else
      local report = store:grant_by_rarity(RULES)
      for _, line in ipairs(report.granted or {}) do info(string.format("slot %d: granted %s", slot, line)) end
      for _, line in ipairs(report.worn or {}) do info(string.format("slot %d: %s", slot, line)) end
      changed = changed or #(report.granted or {}) > 0
    end
  end
  if changed then keep(store, slot, "card skins") end
  refresh_looks()
end

--- CMND_VRFW_CARD_SKIN_DECLARED() -> true when some active mod declares a card skin.
function VRFW.card_skins.declared()
  return #load() > 0
end

--- CMND_VRFW_CARD_SKIN_LOOKS(seen version) -> version, { [handle] = rarity value drawn } (nil when `seen` is current).
function VRFW.card_skins.looks(seen)
  if looks.dirty then refresh_looks() end
  if seen == looks.version then return looks.version, nil end
  return looks.version, looks.map
end

-- The row of `skin` for card `id` of `store`.
local function row_of(skin, store, id)
  local unlocked = store:unlocked(id)
  return { key = skin.key, name = VRFW.text(skin.label), look = RULES and RULES:look(skin.key), token = skin.token,
    unlocked = unlocked[skin.key] ~= nil, source = unlocked[skin.key], worn = store:worn(id) == skin.key }
end

--- CMND_VRFW_CARD_SKIN_LIST(handle) -> { { key, name, look, token, unlocked, source, worn }, ... } every declared skin, highest order first; nil, why.
function VRFW.card_skins.list(handle)
  local store, why = store_now()
  if store == nil then return nil, why end
  local id, no = card_of(handle)
  if id == nil then return nil, no end
  local rows = {}
  for _, skin in ipairs(SKINS) do rows[#rows + 1] = row_of(skin, store, id) end
  return rows
end

-- The screen that last said which owned card it shows (a screen over the player plate, such as a skill table): it owns
-- the open key while it is up, which opens the panel for that card (handle 0: nothing, the screen offers no card now):
-- { menu, handle }, nil when none said so.
local shown_card = nil

--- CMND_VRFW_CARD_SKIN_SHOWN_SET(menu, handle) -> true: screen `menu` (its hash) now owns the open key and shows owned card `handle` (0 = none: the key opens nothing).
function VRFW.card_skins.set_shown(menu, handle)
  shown_card = { menu = tonumber(menu) or 0, handle = tonumber(handle) or 0 }
  return true
end

--- CMND_VRFW_CARD_SKIN_SHOWN() -> the menu hash and the card handle (0 = none) of the screen that last said it owns the open key; nil when none.
function VRFW.card_skins.shown()
  if shown_card == nil then return nil end
  return shown_card.menu, shown_card.handle
end

--- CMND_VRFW_CARD_SKIN_WORN(handle) -> the key of the skin the card wears, or nil.
function VRFW.card_skins.worn(handle)
  local store = store_now()
  local id = store and card_of(handle)
  return id and store:worn(id) or nil
end

--- CMND_VRFW_CARD_SKIN_WEAR(handle, skin key or "" for the normal look) -> true, or why not.
function VRFW.card_skins.wear(handle, key)
  local store, slot = store_now()
  if store == nil then return slot end
  local id, why = card_of(handle)
  if id == nil then return why end
  if key == "" then key = nil end
  local ok, refused = store:wear(id, key)
  if not ok then return refused end
  keep(store, slot, "worn skin")
  looks_changed()
  return true
end

--- CMND_VRFW_CARD_SKIN_TOKEN_CHOICES(handle) -> rows of every skin a token unlocks (as LIST, each with `item` = its token item id and `cost` = the tokens one unlock takes: two skin files may take different items); nil, why.
function VRFW.card_skins.token_choices(handle)
  local store, why = store_now()
  if store == nil then return nil, why end
  local id, no = card_of(handle)
  if id == nil then return nil, no end
  local rows = {}
  for _, skin in ipairs(SKINS) do
    if skin.token then
      local row = row_of(skin, store, id)
      row.item, row.cost = token_item_id(skin.token_item), skin.token_cost
      rows[#rows + 1] = row
    end
  end
  return rows
end

--- CMND_VRFW_CARD_SKIN_TOKEN_PRICE(skin key) -> the token item id and the tokens one unlock of the skin takes; nil, why.
function VRFW.card_skins.token_price(key)
  load()
  local skin = BY_KEY[key]
  if skin == nil then return nil, "unknown_skin" end
  if not skin.token then return nil, "prize_only" end
  local item = token_item_id(skin.token_item)
  if item == nil then return nil, "no_token_item" end
  return item, skin.token_cost
end

--- CMND_VRFW_CARD_SKIN_USE_TOKEN(handle, skin key) -> true once the menu took the tokens and the skin is unlocked; else why not (nothing unlocked).
function VRFW.card_skins.use_token(handle, key)
  local store, slot = store_now()
  if store == nil then return slot end
  local id, why = card_of(handle)
  if id == nil then return why end
  local skin = BY_KEY[key]
  if skin == nil then return "unknown_skin" end
  if not skin.token then return "prize_only" end
  if not store:unlock(id, key, SOURCE_TOKEN) then return "unlocked" end
  if not keep(store, slot, "token unlock") then return "not_kept" end
  info(string.format("slot %d: %s unlocked %s with a token", slot, id, key))
  return true
end

--- CMND_VRFW_CARD_SKIN_GRANT(handle, skin key, source) -> true when unlocked now, false when the card had it; else why not.
function VRFW.card_skins.grant(handle, key, source)
  local store, slot = store_now()
  if store == nil then return slot end
  local id, why = card_of(handle)
  if id == nil then return why end
  if BY_KEY[key] == nil then return "unknown_skin" end
  if not store:unlock(id, key, tostring(source or "grant")) then return false end
  keep(store, slot, "grant")
  info(string.format("slot %d: %s granted %s (%s)", slot, id, key, tostring(source)))
  return true
end

-- the declarations are read while the script loads (the loader's thread), not in the first menu frame that asks
local ok_load, why_load = pcall(load)
if not ok_load then
  SKINS = nil
  warn("card skins not read at load (" .. tostring(why_load) .. "): read on the first ask")
end

VRFW.on("save:slot_load", function()
  local ok, why = pcall(on_slot_load)
  if not ok then
    warn("slot load pass failed: " .. tostring(why))
    looks_changed()
  end
  return nil
end)

-- The skin screen's section of VRFW's options.toml: its layout and the names the opening menu and the screen share.
local MENU_SECTION = "card_skin_menu"

--- CMND_VRFW_CARD_SKIN_MENU() -> the skin screen's layout and names ([config.card_skin_menu] of VRFW's options.toml).
function VRFW.card_skins.menu_layout()
  local section = VRFW.config(MENU_SECTION, {})
  return type(section) == "table" and section or {}
end

-- the events that change which card a handle is or which skin it wears: the looks are read again at the next ask
VRFW.on("chara:joined:post", looks_changed)
VRFW.on("game:reset", looks_changed)

ShareMember = ShareMember or {}

--- The [exports] function ShareMember.CardSkin(handle) ([[VRFW.Share.MemberInfo]] of Teams/ShareFiles/MemberInfo/card_skin.toml):
--- the look of owned card `handle`, { worn = skin key, unlocked = { skin keys } } (sorted), nil when he has neither.
function ShareMember.CardSkin(handle)
  local store = store_now()
  local id = store and card_of(handle)
  if not id then return nil end
  local unlocked = {}
  for key in pairs(store:unlocked(id)) do unlocked[#unlocked + 1] = key end
  table.sort(unlocked)
  local worn = store:worn(id)
  if worn == nil and #unlocked == 0 then return nil end
  return { worn = worn, unlocked = #unlocked > 0 and unlocked or nil }
end

--- The [exports] function ShareMember.CardSkinApply(handle, answer) (`apply` of the same declaration, called by
--- VRFW.share.member_apply at a team file import): puts the skin `answer.worn` on the importer's owned card `handle` when
--- that card has unlocked it. true when worn now or nothing to wear (no `worn`: the card keeps its look); else false and
--- why (`locked`: the card has not unlocked it, nothing is granted; `no_slot`, `no_skins`, `no_card`).
function ShareMember.CardSkinApply(handle, answer)
  local key = type(answer) == "table" and answer.worn or nil
  if type(key) ~= "string" or key == "" then return true end
  if VRFW.card_skins.worn(handle) == key then return true end
  local worn = VRFW.card_skins.wear(handle, key)
  if worn ~= true then
    info(string.format("imported look %s not worn by card %s: %s", key, tostring(handle), tostring(worn)))
    return false, worn
  end
  info(string.format("imported look %s worn by card %s", key, tostring(handle)))
  return true
end
