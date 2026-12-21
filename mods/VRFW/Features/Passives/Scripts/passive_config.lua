-- vrfw: order = 640
-- Passive configuration service (docs/framework/passive-config.md): each player's chosen passives per save slot, applied
-- natively by the slot reader detours (Features/Archetypes/archetype.toml) from the tables this script fills; the editor commands
-- and the retail command filters of Features/Passives/Code/passive_config.toml. Off until a mod declares a [VRFW.Passive.ConfigPolicy];
-- the game modes without passives ([[VRFW.Passive.ConfigOffMode]]) apply either way.

--- Internal: The handlers of the passive configuration commands and filters (Features/Passives/Code/passive_config.toml).
VRFW.passive_config_service = VRFW.passive_config_service or {}
local Service = VRFW.passive_config_service

local Rules = VRFW.passive_config.rules
local Catalog = VRFW.passive_config.catalog
local Slots = VRFW.passive_config.slots
local Store = VRFW.passive_config.store
local Sources = VRFW.passive_config.sources
local Roster = VRFW.passive_config.roster
local D = VRFW.declarations
local Id = VRFW.ids

local info, warn, err, debug = VRFW.logger("passive_config")

-- the script's fixed values in one table (the chunk's main function keeps room under Lua's 200-local limit)
local K = {}
K.TYPE = "VRFW.Passive.Config"
local N = Rules.N_SLOTS

-- the native service tables the detours read (docs/internal/native.md section 2.7)
K.T_SLOTS, K.T_UNLOCK, K.T_ALL = "Passive.SlotChoice", "Passive.SlotUnlock", "Passive.AllOpen"
K.T_OWN, K.T_OWN_OPEN = "Passive.OwnSlot", "Passive.OwnOpen"
K.T_MODE_OFF = "Passive.ModeOff"
-- the match members that are no saved player whose place gives them the other layout: their slot answers and unlocks
-- (read by the order = 100 detours)
K.T_PLACE_SLOT, K.T_PLACE_OPEN = "Passive.PlaceSlot", "Passive.PlaceOpen"
-- the signal of a roster write (VRFW.team_roster: the game's placement commands and VRFW's squad writes)
K.ROSTER_SIGNAL = "script:signal:VRFW.team_roster"
-- the slot reader hook whose original gives a slot without any configuration
K.SLOT_READER = "VRFW.PassiveSlotId"
K.RARITY_VERSION = "ArchPassiveRarity"
K.RECORD_STRUCT = "PassiveConfig.CharaRecord"
-- the off states (Features/Passives/Code/passive_slots.toml, Features/Passives/Code/passive_config.toml)
K.OFF_STATES = { "VRFW.passive.mode_off", "VRFW.passive.all_off", "VRFW.passive.slots_off" }
K.MODE_ID_STATE = "VRFW.mode.id."

-- retail command fields: CMND_GET_CHARA_TEAM_PASSIVE_INFO (0 id, 1 value, 2 unlocked), 0x4375DC93's archetype icon,
-- CMND_GET_CHARA_INFO's archetype of a param, CMND_GET_PASSIVE_EFFECT_INFO's build icon count and build icon
K.PLATE_ID, K.PLATE_VALUE, K.PLATE_UNLOCKED = 0, 1, 2
K.FIELD_EFFECT_BUILD_COUNT, K.FIELD_EFFECT_BUILD = 3, 4
-- character handle classes (bits 12-15): a saved character, a team copy, none
K.HANDLE_SAVED = { [0] = true, [7] = true }
K.HANDLE_NONE_FIRST, K.HANDLE_NONE_CLUB = 0xD, 6
-- the inventory record of an item: its item id at +4
K.INV_ITEM_AT = 4
K.POINTER_MIN = 0x10000

-- the writes between two steps of the refresh job, the writes of a command's pump; the pump and retry periods
K.PUMP_STEP_MS, K.SLICE_COMMAND_MS, K.PUMP_EVERY_MS, K.RETRY_EVERY_MS = 1, 3, 100, 1000
-- the job that scans a slot and writes the players it queued (VRFW.job)
K.REFRESH_JOB = "native tables"
-- the saved players the job's scan reads between two steps
K.STEP_PLAYERS = 128
-- unreadable records logged at most this many times
K.UNREADABLE_LOG_LIMIT = 12

local POLICY, LAYOUT, RULES, UNLOCK, PLAYER = nil, nil, nil, Rules.UNLOCK_CONFIGURED, nil
local CAT, POSITIONS, CARDS, VALUES = nil, {}, {}, {}
local TITLES, EFFECT_ICONS = {}, {}
local OWN, POSITION, BASES = {}, {}, {}
local ROLE_OF_ITEM, ROLE_OF_BADGE = {}, {}
local ACTIVE = false
local OFF_MODES = {}        -- mode key -> declaring mod
local NO_SWEEP_MODES = {}   -- mode key -> declaring mod: its mode:enter sweeps nothing ([[VRFW.Passive.ConfigNoSweepMode]])
local OFF_SIGNATURE = nil   -- the mode ids last written to T_MODE_OFF
local LIST = nil            -- the last list asked: { hdl, slot, category, rarity, ids }
local PLATE_ROW = 0         -- the player of the plate's first row (CMND_VRFW_PASSIVE_CONFIG_SPECIAL with no handle)
local LAST_SEQ, WATERMARK_DUE = -1, true
local DIRTY = false         -- stored choices re-placed in memory: written when the refresh queue is done
local INACTIVE_LOGGED, LOGGED_ANSWER = {}, {}
local BUF = nil
local VERSION_AT = {}
-- the roster places (lib/passive_config/roster.lua): saved owner handle -> place, out of a match from the squads, in a
-- match from the match teams; a card not listed is outside every team. Read again only when a roster write signalled
-- (ROSTER_DIRTY) and a character is next looked at.
local PLACES = {}
-- in a match: match handle -> place of the members that are no saved player (CPU rivals)
local COPY_PLACES = {}
local IN_MATCH, ROSTER_DIRTY, ROSTER_WHY = false, true, nil
local PLACE_WRITTEN = false   -- T_PLACE_SLOT / T_PLACE_OPEN hold entries
local follow_roster           -- (why): reads the places again (defined with the refresh queue below)

local natural_layout          -- (handle): the store layout of a card's own kind (defined with the probe below)

local DOC = VRFW.save.doc.new(Store.DOCUMENT, {
  version = Store.VERSION,
  card_keys = true,
  orphans = function(st) return { { st.players, st.orphans, function(e) return Store.entry(e) or nil end } } end,
  migrate = function(doc, slot) return Store.migrate(doc, slot, natural_layout) end,
  pretty = true,
  log = "passive_config",
  default = function(slot) return Store.new(slot) end,
  decode = function(doc, slot) return Store.from_doc(doc, slot) end,
  encode = function(st) return Store.to_doc(st) end,
})

local function arg_u32(v)
  if type(v) ~= "number" then return nil end
  return Id.unsigned(v)
end

local function arg_int(v)
  if type(v) ~= "number" then return nil end
  return v >= 0 and math.floor(v) or math.ceil(v)
end

-- a 0-based slot argument 0..4 -> the 1-based slot
local function arg_slot(v)
  local s = arg_int(v)
  if s and s >= 0 and s < N then return s + 1 end
  return nil
end

local function state_on(key)
  local ok, v = pcall(VRFW.state.get, key)
  return ok and tonumber(v) == 1
end

local function passives_off()
  for _, key in ipairs(K.OFF_STATES) do
    if state_on(key) then return true end
  end
  return false
end

local function id_list(list)
  local v = {}
  for _, id in ipairs(list) do v[#v + 1] = string.format("0x%08X", id) end
  return table.concat(v, ", ")
end

-- ------------------------------------------------------------------------------------------------ declarations

-- the declarations of every active mod, sorted by entry: { [entry] = { d } }
local function declarations()
  local schema, why = D.schema(K.TYPE)
  if not schema then error(tostring(why)) end
  local by = {}
  for _, d in ipairs(D.load(schema, function(line) warn(line) end)) do
    by[d.entry] = by[d.entry] or {}
    table.insert(by[d.entry], d)
  end
  return by
end

-- the game modes without passives: their current ids in T_MODE_OFF (the ids are known once the mode service runs)
local function fill_off_modes()
  local entries, names = {}, {}
  for key, mod in pairs(OFF_MODES) do
    local id = tonumber((VRFW.state.get(K.MODE_ID_STATE .. key)))
    if id and id ~= 0 then
      entries[#entries + 1] = { { id }, 0 }
      names[#names + 1] = string.format("%s (%s, id %d)", key, mod, id)
    end
  end
  table.sort(names)
  local signature = table.concat(names, ",")
  if signature == OFF_SIGNATURE then return end
  OFF_SIGNATURE = signature
  VRFW.native.table_replace(K.T_MODE_OFF, nil, entries)
  local total = 0
  for _ in pairs(OFF_MODES) do total = total + 1 end
  info(string.format("passives off in %d of %d declared mode(s): %s", #entries, total, #names > 0 and signature or "none known yet"))
end

local function read_off_modes(by)
  for _, d in ipairs(by.OffMode or {}) do
    if OFF_MODES[d.v.mode] == nil then OFF_MODES[d.v.mode] = d.mod end
  end
  for _, d in ipairs(by.NoSweepMode or {}) do
    if NO_SWEEP_MODES[d.v.mode] == nil then NO_SWEEP_MODES[d.v.mode] = d.mod end
  end
end

-- true while a mode declared without a sweep on enter runs (the game holds no loaded save there)
local function in_no_sweep_mode()
  for key in pairs(NO_SWEEP_MODES) do
    local ok, on = pcall(VRFW.mode_is, key)
    if ok and on then return true end
  end
  return false
end

-- the one policy (first in load order) and its tunables, nil when no mod declares one
local function read_policy(by)
  local list = by.Policy or {}
  if #list == 0 then return nil end
  local d = list[1]
  for i = 2, #list do warn(string.format("%s: a policy of %s is already used: left out", list[i].where, d.mod)) end
  local p, why = Rules.policy(VRFW.config(d.v.config, nil, nil, nil, d.mod))
  if not p then error(string.format("%s: [config.%s] of %s: %s", d.where, d.v.config, d.mod, why)) end
  p.mod = d.mod
  return p
end

-- the last declared value of a single entry (a WARN for each one it replaces)
local function last_of(list, what)
  local d = nil
  for _, x in ipairs(list or {}) do
    if d and d.mod ~= x.mod then warn(string.format("%s: %s replaces the one of %s", x.where, what, d.mod)) end
    d = x
  end
  return d
end

local function read_rules(by)
  local d = last_of(by.Slots, "the slot rules")
  if not d then return Rules.default_rules() end
  local r, w = Rules.slot_rules(d.v, d.mod)
  for _, line in ipairs(w) do warn(d.where .. ": " .. line) end
  for _, l in ipairs(by.Lock or {}) do
    if l.mod == d.mod then Rules.add_lock(r, l.v) else warn(l.where .. ": a lock of a mod whose slot rules are not used: left out") end
  end
  return r
end

local function parse_id(v)
  local x = Id.parse(v, { hash_names = true })
  if x == 0 then return nil end
  return x
end

-- an option row a declaration names: "<Mod>.<row>", or "<row>" of the declaring mod
local function option_key(row, mod)
  if row:find(".", 1, true) then return row end
  return mod .. "." .. row
end

-- true while an option row is on (a toggle on, or a list row at any value but its first)
local function option_on(key)
  local v = VRFW.option(key)
  return v == true or (tonumber(v) or 0) ~= 0
end

-- the passives the mods offer: { [id] = true / false / "auto" } (exclusive), with their titles; the passives whose
-- required option row is off now ({ [id] = option key }): they are hidden (catalog.is_hidden); and who holds each
-- ({ [id] = holders list }; none = by its kind: a general passive staff, an archetype passive players)
local function read_offers(by)
  local offered, hidden, holders = {}, {}, {}
  for _, d in ipairs(by.Offer or {}) do
    local id = parse_id(d.v.passive)
    if not id then
      warn(d.where .. ": passive: a key or an id: left out")
    else
      if d.v.exclusive ~= nil then offered[id] = d.v.exclusive elseif offered[id] == nil then offered[id] = "auto" end
      if d.v.title then TITLES[id] = d.v.title end
      if d.v.holders then holders[id] = d.v.holders end
      local row = d.v.requires_option
      if type(row) == "string" and row ~= "" then
        local key = option_key(row, d.mod)
        if not option_on(key) then hidden[id] = key end
      end
    end
  end
  return offered, hidden, holders
end

local function read_specials(by)
  local shared, restricted = {}, {}
  for _, d in ipairs(by.Special or {}) do
    local id = parse_id(d.v.passive)
    if not id then
      warn(d.where .. ": passive: a key or an id: left out")
    else
      if d.v.characters and #d.v.characters > 0 then
        restricted[#restricted + 1] = { id = id, who = d.v.characters }
      else
        shared[#shared + 1] = id
      end
      if d.v.title then TITLES[id] = d.v.title end
    end
  end
  return shared, restricted
end

local function id_set(list, field)
  local set = {}
  for _, d in ipairs(list or {}) do
    local id = parse_id(d.v[field])
    if id then set[id] = true else warn(d.where .. ": " .. field .. ": a key or an id: left out") end
  end
  return set
end

local function read_effect_icons(by)
  for _, d in ipairs(by.EffectIcon or {}) do
    local e = parse_id(d.v.effect)
    local s = d.v.sprite ~= nil and parse_id(d.v.sprite) or nil
    local icon = type(d.v.icon) == "string" and d.v.icon ~= "" and d.v.icon or nil
    if e and s then
      EFFECT_ICONS[e] = s
    elseif e and icon and d.v.sprite == nil then
      EFFECT_ICONS[e] = icon -- a declared [[VRFW.Icon]] key: resolved when the effect is first asked
    else
      warn(d.where .. ": effect and one of sprite (a key or an id) or icon (a declared icon): left out")
    end
  end
end

local function read_positions(by)
  local out = {}
  for _, d in ipairs(by.PositionDefault or {}) do out[d.v.position] = d.v.categories end
  return out
end

local function read_cards(by)
  local list = {}
  for _, d in ipairs(by.Card or {}) do list[#list + 1] = d.v end
  return Rules.card_kinds(list)
end

local function read_player_archetype(by)
  local d = last_of(by.PlayerArchetype, "the player archetype rule")
  if not d then return nil end
  return { derive = d.v.derive == true, without = d.v.without, avatars = d.v.avatars, origin = d.mod }
end

-- ------------------------------------------------------------------------------------------------ the catalog

local function resolve_version(id, rarity)
  if id == 0 or not VRFW.is_on(K.RARITY_VERSION) then return id end
  local out, idb = VRFW.memory.buffer("passive_config_version", 8), VRFW.memory.buffer("passive_config_id", 4)
  VRFW.memory.write("ptr", out, 0)
  VRFW.memory.write("u32", idb, id)
  if not pcall(VRFW.call, K.RARITY_VERSION, out, idb, rarity) then return id end
  local p = VRFW.memory.read("ptr", out)
  if p and p >= K.POINTER_MIN then
    local v = VRFW.memory.read("u32", p)
    if v and v ~= 0 then return v end
  end
  return id
end

-- the version of a passive at the player's rarity, as the game's own slots hold it (cached per id and rarity)
local function applied_version(id, rarity)
  if id == 0 then return 0 end
  local by_rarity = VERSION_AT[id]
  if not by_rarity then
    by_rarity = {}
    VERSION_AT[id] = by_rarity
  end
  local v = by_rarity[rarity or 0]
  if v == nil then
    v = resolve_version(id, rarity or 0)
    by_rarity[rarity or 0] = v
  end
  return v
end

-- a WARN for each declared archetype whose list has fewer passives than the archetype slots (its last slots stay
-- empty). An archetype no passive belongs to (picked by a state only, archetype.md §2) fills no slot: no player's
-- archetype is ever read as it, so it has no list to check (one INFO line names them).
local function check_archetype_lists(catalog, custom)
  local n = #Rules.archetype_slots(RULES)
  if n == 0 then return end
  local carried = {}
  for _, p in pairs(catalog.by_id) do
    if p.archetype ~= nil then carried[p.archetype] = true end
  end
  local stateless = {}
  for a in pairs(custom) do
    if not carried[a] then
      stateless[#stateless + 1] = tostring(a)
    else
      local count = #Catalog.archetype_defaults(catalog, a)
      if count < n then
        warn(string.format("declared archetype %d lists %d pickable passive(s) for %d archetype slot(s): its last slot(s) stay empty", a, count, n))
      end
    end
  end
  if stateless[1] then
    table.sort(stateless)
    info("declared archetype(s) with no passive (picked by a state only, no archetype slot list): " .. table.concat(stateless, ", "))
  end
end

local function staff_roles(by, catalog)
  local kinds = {}
  for _, d in ipairs(by.StaffRole or {}) do kinds[d.v.item_kind] = d end
  local passives, why = Sources.staff_passives(kinds)
  if not passives then
    warn("item_config not readable: coaches and managers keep their equipped passives (" .. tostring(why) .. ")")
    return
  end
  local lines = {}
  for kind, d in pairs(kinds) do
    local ids = { table.unpack(passives[kind]) }
    for _, id in ipairs(Catalog.staff_offers(catalog, d.v.name)) do ids[#ids + 1] = id end
    local unknown = Catalog.set_staff(catalog, d.v.name, ids)
    if #unknown > 0 then warn(string.format("%d %s passive(s) of item_config are not match passives (not offered)", #unknown, d.v.name)) end
    local badge = parse_id(d.v.badge)
    if badge and Catalog.staff_count(catalog, d.v.name) > 0 then ROLE_OF_ITEM[badge] = d.v.name end
    lines[#lines + 1] = string.format("%s %d (of %d items)", d.v.name, Catalog.staff_count(catalog, d.v.name), #passives[kind])
  end
  table.sort(lines)
  info("staff passives: " .. table.concat(lines, ", "))
end

local function load_catalog(by)
  local chars = Sources.characters()
  local archetype_of, custom = Sources.declared_archetypes()
  local raws = Sources.passives()
  local defs = Sources.definitions(Catalog.N_ARCHETYPES)
  local handlers = id_set(by.RewardHandler, "function")
  local rewards = Sources.reward_effects(handlers)
  local rewards_from = rewards and "soccer_basic_effect_config" or "the declared reward effect ids"
  rewards = rewards or id_set(by.RewardEffect, "effect")
  local offered, hidden, holders = read_offers(by)
  local offer = { mods = {}, exclusive = Catalog.exclusive(offered, chars.own_ids), rewards = rewards, archetype_of = archetype_of, custom = custom,
    hidden = hidden, holders = holders }
  for id in pairs(offered) do offer.mods[id] = true end
  local diamond = {}
  for rarity, kind in pairs(CARDS) do
    if kind == Rules.DIAMOND then diamond[rarity] = true end
  end
  local catalog = Catalog.build(raws, defs, offer, diamond)
  local shared, restricted = read_specials(by)
  local unknown = Catalog.set_shared_specials(catalog, shared)
  for _, id in ipairs(Catalog.set_restricted_specials(catalog, restricted)) do unknown[#unknown + 1] = id end
  if #unknown > 0 then warn("declared specials that are no passive of passive_skill_config (ignored): " .. id_list(unknown)) end
  local versions, vwhy = Sources.rarity_versions()
  if not versions then warn("passive_skill_rarity_table not readable (" .. tostring(vwhy) .. "): staff passives at their base value") end
  Catalog.set_versions(catalog, versions, resolve_version)
  Catalog.hide_versions(catalog)
  if next(hidden) ~= nil then
    local lines = {}
    for id, key in pairs(hidden) do lines[#lines + 1] = string.format("0x%08X (%s off)", id, key) end
    table.sort(lines)
    info("hidden while their option row is off (kept stored; a chosen slot shows its default, a game slot reads empty): "
      .. table.concat(lines, ", "))
  end
  staff_roles(by, catalog)
  check_archetype_lists(catalog, custom)
  for _, r in ipairs(raws) do
    if #r.defs > 0 then VALUES[r.id] = r.value end
  end
  local missing = {}
  for id in pairs(offered) do
    if not catalog.by_id[id] then missing[#missing + 1] = id end
  end
  if #missing > 0 then
    table.sort(missing)
    warn("declared passives not in passive_skill_config (not offered; is the mod that adds them installed whole?): " .. id_list(missing))
  end
  OWN, POSITION, BASES = chars.own, chars.position, chars.base
  info(string.format("tables: chara_param (%d rows), passive_skill_config (%d rows), %d offered passive(s); rewards from %s",
    chars.rows, #raws, #catalog.list, rewards_from))
  return catalog
end

-- ------------------------------------------------------------------------------------------------ one character

local function mode_slot()
  local ok, reserved = pcall(VRFW.slots.reserved, VRFW.slots.active())
  return ok and reserved == true
end

local function owner_of(hdl)
  if hdl == nil or hdl == 0 or Rules.list_index(hdl) then return nil end
  local class = bit32.band(bit32.rshift(hdl, 12), 0xF)
  if K.HANDLE_SAVED[class] then return hdl end
  if class >= K.HANDLE_NONE_FIRST or class == K.HANDLE_NONE_CLUB then return nil end
  local ok, owner = pcall(VRFW.character.owner, hdl)
  return ok and owner or nil
end

local function record(hdl)
  local ok, r = pcall(VRFW.character.record, hdl)
  if ok then return r end
  return nil
end

-- (badge, rolled build, rolled Diamond build) of a character record
local function extra(rec)
  local x = VRFW.memory.read_struct(K.RECORD_STRUCT, rec.addr)
  if not x then return 0, Rules.NO_ARCHETYPE, Rules.NO_ARCHETYPE end
  return x.Badge or 0, x.Build or Rules.NO_ARCHETYPE, x.DiamondBuild or Rules.NO_ARCHETYPE
end

-- the staff role of a badge (its inventory handle -> the item it holds), nil = no role whose passives are offered
local function role_of_badge(badge)
  if badge == 0 or next(ROLE_OF_ITEM) == nil then return nil end
  local known = ROLE_OF_BADGE[badge]
  if known ~= nil then return known or nil end
  local ok, p = pcall(function()
    local items = VRFW.game.board_items()
    if not items or items < K.POINTER_MIN then return nil end
    return VRFW.call("Board.InvRecord", items, badge)
  end)
  if not ok or not p or p < K.POINTER_MIN then return nil end
  local item = VRFW.memory.read("u32", p + K.INV_ITEM_AT)
  if not item then return nil end
  local role = ROLE_OF_ITEM[item] or false
  ROLE_OF_BADGE[badge] = role
  return role or nil
end

-- slot k of record `rec` (badge `badge`) from his chara_param's own passives, with that chara_param id; nil when none
local function own_of(rec, badge, k)
  if next(OWN) == nil or k < 1 or k > N then return nil end
  local own = OWN[rec.param]
  if not own then return nil end
  local id = Rules.slot_override(own, k, badge)
  if id then return id, rec.param end
  return nil
end

local function own_for(hdl, k)
  if next(OWN) == nil or k < 1 or k > N then return nil end
  local rec = record(hdl)
  if not rec then return nil end
  return own_of(rec, (extra(rec)), k)
end

local function rarity_of(hdl)
  local rec = record(hdl)
  return rec and rec.rarity or 0
end

-- slot k as the game answers it without this service
local function engine_slot(hdl, k, copy)
  VRFW.memory.write("u32", BUF, 0)
  if not pcall(VRFW.hook.original, K.SLOT_READER, BUF, hdl, k - 1, copy or 0) then return 0 end
  return VRFW.memory.read("u32", BUF) or 0
end

-- the slots of `hdl` without this service; `pr` (his probe, when `hdl` is the saved owner) gives the record read once
local function base_slots(hdl, copy, pr)
  local out = {}
  for k = 1, N do
    local own
    if pr then own = own_of(pr.rec, pr.badge, k) else own = own_for(hdl, k) end
    out[k] = own or engine_slot(hdl, k, copy)
  end
  return out
end

local function unlocked_retail(hdl, k)
  local ok, v = pcall(VRFW.hook.original, "VRFW.PassiveSlotUnlocked", hdl, k - 1, 0)
  if not ok then return true end
  return v ~= 0 and v ~= false
end

-- the store of the active save slot and its slot; the archetype watermark is set once (archetype mode)
-- the personal avatars' handles among the saved characters (an avatar has no get order: the watermark records them by card id)
local function avatar_handles(cols)
  local list = {}
  for i, h in ipairs(cols.handle) do
    if cols.kind[i] == VRFW.character.avatar_kind then list[#list + 1] = h end
  end
  return list
end

local function store()
  local st, slot = DOC:get()
  if not WATERMARK_DUE or mode_slot() or not Rules.archetype_mode(RULES) then return st, slot end
  if st.watermark ~= nil and st.old_avatars ~= nil then return st, slot end
  WATERMARK_DUE = false
  local cols = VRFW.character.saved_columns({ "handle", "get_order", "kind" })
  local orders = cols.get_order
  if #orders == 0 then return st, slot end
  local avatars = avatar_handles(cols)
  -- a store from before the avatar list: the avatars the save holds now are the ones it held at its watermark
  local fresh = st.watermark == nil
  if fresh then
    local max = 0
    for _, order in ipairs(orders) do max = math.max(max, order) end
    st.watermark = max
  end
  st.old_avatars = Store.avatar_keys(avatars)
  local ok, where = DOC:put(st, slot, true)
  if ok then
    info(string.format("slot %s: watermark get_order %d (%d saved characters, %d personal avatar(s)%s): they keep their old archetype as 2 archetype passives (%s)",
      tostring(slot), st.watermark, #orders, #avatars, fresh and "" or ", avatars added to an older watermark", tostring(where)))
  else
    err("cannot write the store: " .. tostring(where))
  end
  return st, slot
end

local function save(st)
  local ok, where = DOC:put(st, nil, true)
  if not ok then err("cannot write the store: " .. tostring(where)) end
  return ok
end

-- the store layout of the kind card `hdl` has by himself, his place left aside (the layout version 2 called «own»)
natural_layout = function(hdl)
  local rec = record(hdl)
  if not rec then return Store.PLAYER end
  local badge = extra(rec)
  return Store.layout_of(Rules.card_of(CARDS, rec.rarity or 0, badge, role_of_badge(badge)))
end

local function probe(hdl)
  local owner = owner_of(hdl)
  if not owner then return nil end
  local rec = record(owner)
  if not rec then return nil end
  local badge, build, diamond_build = extra(rec)
  local rarity = rec.rarity or 0
  local rolled = CARDS[rarity] == Rules.DIAMOND and diamond_build or build
  if rolled >= Catalog.N_ARCHETYPES then rolled = nil end
  local natural_role = role_of_badge(badge)
  local natural = mode_slot() and Rules.BLOCKED or Rules.card_of(CARDS, rarity, badge, natural_role)
  -- the place decides the layout: a card in a place of the other layout takes it, with its own stored choices
  local at = PLACES[owner]
  local card, role = Rules.card_in_place(RULES, CARDS, natural, rarity, natural_role, at and at.place, at and at.role)
  -- a personal avatar under the player archetype rule's avatars = "none": his editor type is never his archetype
  local bare = PLAYER ~= nil and PLAYER.avatars == "none" and VRFW.character.kind(owner) == VRFW.character.avatar_kind
  -- hidden: his place gives no passive at all (the none and locked layouts): every slot reads empty; shut: the locked
  -- layout, so the plate shows the slots of his own layout with the lock (none: no plate offers his passive page)
  return { owner = owner, param = rec.param, rarity = rarity, card = card, role = role, rolled = not bare and rolled or nil, bare = bare,
    get_order = rec.get_order or 0,
    main_position = POSITION[rec.param] or 0, special = own_of(rec, badge, 1) or 0, who = { rec.param, BASES[rec.param] or 0 },
    cross = card ~= natural, layout = Store.layout_of(card), hidden = Rules.place_hides(RULES, at and at.place),
    shut = Rules.place_locks(RULES, at and at.place), rec = rec,
    badge = badge, natural = natural }
end

local function subject(pr, base, old)
  return { card = pr.card, role = pr.role, rarity = pr.rarity, base = base, rolled = pr.rolled, old = old, bare = pr.bare,
    main_position = pr.main_position, special = pr.special, who = pr.who }
end

local function open_of(pr)
  return Rules.open_slots(RULES, pr.card, pr.rarity)
end

local function active_of(pr, cfgd)
  if not cfgd then return {} end
  return Rules.active(LAYOUT, cfgd, open_of(pr))
end

local function note_inactive(slot, pr, cfgd)
  local off = Rules.inactive(LAYOUT, cfgd, open_of(pr))
  if #off == 0 then return end
  local key = tostring(slot) .. ":" .. pr.owner
  if INACTIVE_LOGGED[key] then return end
  INACTIVE_LOGGED[key] = true
  info(string.format("chara 0x%08X: slot(s) %s configured but inactive (max_slots = %d): kept stored, their defaults are used",
    pr.owner, table.concat(off, ", "), LAYOUT.max))
end

-- (probe, effective slots, configured slots as they count, defaults, slots emptied because they hold a hidden passive)
-- of a character; a stored choice of a hidden passive counts as none (its slot shows its default), the store keeps it
local function view(hdl, copy)
  if not ACTIVE then return nil end
  if not IN_MATCH and Rules.follows_places(RULES) and (ROSTER_DIRTY or Roster.active_changed()) then follow_roster("roster written") end
  local pr = probe(hdl)
  if not pr then return nil end
  local base = base_slots(hdl, copy, pr.owner == hdl and pr or nil)
  if pr.card == Rules.BLOCKED then return pr, base, nil, base, {} end
  local st, slot = store()
  local s = subject(pr, base, Store.is_old(st, pr.get_order, Store.key(pr.owner)))
  -- the choices of the layout his place gives him (player or staff), whatever his badge
  local stored = Store.get(st, pr.owner, pr.param, pr.layout)
  if stored then
    -- choices stored under other slot rules move to the slots of their kind (a choice no slot takes is dropped)
    local placed, changed = Slots.place(CAT, s, RULES, stored)
    if changed then
      info(string.format("chara 0x%08X: stored choices %s re-placed under the slot rules: %s", pr.owner, id_list(stored), id_list(placed)))
      for k = 1, N do Store.set(st, pr.owner, pr.param, k, placed[k], pr.layout) end
      stored = Store.get(st, pr.owner, pr.param, pr.layout)
      DIRTY = true
    end
  end
  local cfgd = Slots.visible_choices(CAT, stored)
  if cfgd then note_inactive(slot, pr, cfgd) end
  local eff, masked = Slots.mask_hidden(CAT, Slots.effective(CAT, POSITIONS, s, cfgd, LAYOUT, RULES))
  return pr, eff, cfgd, (Slots.mask_hidden(CAT, Slots.default_slots(CAT, POSITIONS, s, RULES))), masked
end

-- ------------------------------------------------------------------------------------------------ native tables

local function rules_touch_everyone()
  return Rules.reshapes(RULES)
end

-- the subject of a character that is no saved player (a CPU rival, any match copy) with chara_param id `param` and
-- base slots `base`: a full card (rarity unknown, not old)
local function param_subject(param, base)
  return { card = Rules.FULL, rarity = 0, base = base, rolled = nil, old = false, main_position = POSITION[param] or 0,
    special = base[1] or 0, who = { param, BASES[param] or 0 } }
end

-- the slots of such a character from his chara_param passives: under rules that reshape every player, the defaults of
-- the slot rules; else his own passives
local function param_slots(param, own)
  if not rules_touch_everyone() then return own end
  return Slots.default_slots(CAT, POSITIONS, param_subject(param, own), RULES)
end

local function fill_static()
  local own, open = {}, {}
  local reshaped = rules_touch_everyone()
  for param, base in pairs(OWN) do
    local slots = param_slots(param, base)
    for k = 1, N do
      -- under reshaping rules every slot is answered (an empty one too); else only the own passives
      if slots[k] ~= 0 or reshaped then own[#own + 1] = { { param, k - 1 }, slots[k] } end
      if slots[k] ~= 0 and POLICY.always_unlocked then open[#open + 1] = { { param, k - 1 }, 1 } end
    end
  end
  VRFW.native.table_replace(K.T_OWN, nil, own)
  VRFW.native.table_replace(K.T_OWN_OPEN, nil, open)
  info(string.format("native tables: %d chara_param passive slot(s)%s%s", #own,
    reshaped and " (the slot rules' defaults)" or "", POLICY.always_unlocked and ", always unlocked" or ""))
end

-- the slot and unlock values of one saved character into `slots` / `unlock` (index k = slot k, nil = no entry); false
-- when his record is not readable
local function player_entries(hdl, slots, unlock)
  local pr, eff, cfgd, _, masked = view(hdl, 0)
  if not pr then return false end
  if pr.card == Rules.BLOCKED or pr.owner ~= hdl then return true end
  local act = active_of(pr, cfgd)
  -- a coach / manager keeps his equipped passives in the slots he did not configure; a card in a place of the other
  -- layout is answered in every slot (the game's answer, or Passive.OwnSlot, is his own layout's)
  local everyone = (rules_touch_everyone() and pr.card ~= Rules.STAFF) or pr.cross
  for k = 1, N do
    local applied = cfgd and act[k] and Slots.kind_accepts(CAT, subject(pr, eff, false), RULES, k, cfgd[k])
    -- a game slot holding a hidden passive is answered too: it reads empty
    if everyone or applied or masked[k] then
      slots[k] = applied_version(eff[k], pr.rarity)
    end
    if Rules.kind(RULES, k) == Rules.SPECIAL and not Rules.slot_open(RULES, pr.card, pr.rarity, k) and eff[k] == 0 then
      unlock[k] = 0
    elseif (UNLOCK == Rules.UNLOCK_ALL and eff[k] ~= 0 and (applied or everyone)) or (UNLOCK == Rules.UNLOCK_CONFIGURED and act[k]) then
      unlock[k] = 1
    end
  end
  return true
end

-- the refresh queue per save slot: { sig = { [hdl] = signature }, todo, head, tail, queued, done, why, doc }
local CACHE = {}
local RETRY, LAST_RETRY, UNREADABLE_LOGGED = false, 0, 0
local LAST_PUMP, PUMPING = -K.PUMP_EVERY_MS, false
local ARCH, INFO = {}, {}
-- the refresh job's own code is on the stack now (false while it waits at a step); a refresh asked from inside it
-- (an event a native read of the job published: a mode query that saw a change, mode/current.rs `snapshot`) is the
-- job's to run again, kept in REFRESH_AGAIN, because a job cannot restart or cancel itself (VRFW.job, scripts.md 3.11)
local IN_REFRESH_JOB, REFRESH_AGAIN = false, nil

-- VRFW.job.step() for the refresh job's code: the job is not on the stack while it waits for its next slice
local function refresh_step()
  local was = IN_REFRESH_JOB
  IN_REFRESH_JOB = false
  VRFW.job.step()
  IN_REFRESH_JOB = was
end

local function clear_player(slot, hdl)
  for k = 0, N - 1 do
    VRFW.native.table_set(K.T_SLOTS, { slot, hdl, k }, nil)
    VRFW.native.table_set(K.T_UNLOCK, { slot, hdl, k }, nil)
  end
end

local function clear_slot_tables(slot)
  VRFW.native.table_clear(K.T_SLOTS, slot)
  VRFW.native.table_clear(K.T_UNLOCK, slot)
end

-- what a player's entries depend on besides the store and the static tables: his record (its chara_param and get order
-- are his card id, so another card on the handle after a save load differs), his badge's staff role, his place and his
-- game slots
-- one buffer for every signature: a sweep reads thousands of players, and a table each was garbage enough to run a
-- collection cycle inside the handler (issues.log 2026-11-26: mode:leave 220 ms, script memory 18.5 -> 10.3 MB)
local SIG_PARTS = {}
K.SIG_FIXED = 9   -- the parts before the game slots

-- the fixed parts of a signature into SIG_PARTS
local function sig_parts(hdl, param, rarity, level, get_order, badge, build, diamond_build)
  local s = SIG_PARTS
  s[1], s[2], s[3], s[4] = param or 0, rarity or 0, level or 0, get_order or 0
  s[5], s[6], s[7], s[8] = badge or 0, build or Rules.NO_ARCHETYPE, diamond_build or Rules.NO_ARCHETYPE, Roster.text(PLACES[hdl])
  s[9] = tostring(role_of_badge(badge or 0) or "")
end

local function signature(hdl)
  local rec = record(hdl)
  if not rec then return nil end
  local badge, build, diamond_build = extra(rec)
  sig_parts(hdl, rec.param, rec.rarity, rec.level, rec.get_order, badge, build, diamond_build)
  for k = 1, N do SIG_PARTS[K.SIG_FIXED + k] = engine_slot(hdl, k, 0) end
  return table.concat(SIG_PARTS, ":", 1, K.SIG_FIXED + N)
end

-- The signatures of every saved player as signature() writes them, read in 2 + N calls (the saved columns, the record
-- fields, one slot reader batch per slot): { [handle] = signature } and the handles in the game's order. Until
-- 2026-11-29 each player cost about 20 Lua-Rust crossings (record, read_struct, N x the slot reader), about 45 ms for
-- 3500 players at every slot load, mode:enter and match:end.
K.SAVED_FIELDS = { "handle", "param", "rarity", "level", "get_order", "addr" }
-- the game's own slot values the last sweep read: [k][position] and the position of each handle (the refresh's count of
-- written entries equal to them, the measure of how many writes the game's answer would make needless)
local SWEEP_SLOTS, SWEEP_AT = {}, {}
K.RECORD_FIELDS = { "Badge", "Build", "DiamondBuild" }
local function saved_signatures()
  local cols = VRFW.character.saved_columns(K.SAVED_FIELDS)
  local handles = cols.handle
  if #handles == 0 then return {}, handles end
  local x = VRFW.memory.read_struct_columns(K.RECORD_STRUCT, cols.addr, K.RECORD_FIELDS) or {}
  local badge, build, diamond = x.Badge or {}, x.Build or {}, x.DiamondBuild or {}
  local slots = {}
  for k = 1, N do slots[k] = VRFW.hook.original_out(K.SLOT_READER, "u32", handles, k - 1, 0) or {} end
  local out, s = {}, SIG_PARTS
  SWEEP_SLOTS, SWEEP_AT = slots, {}
  for i, hdl in ipairs(handles) do
    SWEEP_AT[hdl] = i
    sig_parts(hdl, cols.param[i], cols.rarity[i], cols.level[i], cols.get_order[i], badge[i], build[i], diamond[i])
    for k = 1, N do s[K.SIG_FIXED + k] = slots[k][i] or 0 end
    out[hdl] = table.concat(s, ":", 1, K.SIG_FIXED + N)
    if i % K.STEP_PLAYERS == 0 then refresh_step() end
  end
  return out, handles
end

local function cache_of(slot, st)
  local c = CACHE[slot]
  if c == nil then
    clear_slot_tables(slot)
    c = { sig = {}, todo = {}, head = 1, tail = 0, queued = {}, done = 0, ms = 0, entries = 0, same = 0, unlock = 0 }
    CACHE[slot] = c
  end
  if c.doc ~= st or c.watermark ~= st.watermark then
    -- the slot's store read again (a game reset forgets the kept documents, a save load reads the slot): only the
    -- cards whose choices differ are written again, the signatures catch every other change (a record, a place, another
    -- card on a handle); a first read or a new watermark writes everyone. Until 2026-11-30 a save load wrote every saved
    -- player again (`slot_load 2: VRFW/passive_config.lua took 79 ms`, 3525 players, loader.log 2026-11-30 00:57:22)
    if c.doc ~= nil and c.watermark == st.watermark then
      for hdl in pairs(Store.changed_handles(c.doc, st)) do c.sig[hdl] = nil end
    else
      c.sig = {}
    end
    c.doc, c.watermark = st, st.watermark
  end
  return c
end

-- false only when the saved list is readable and does not hold the handle; `sweep` (the signatures of the sweep running
-- in this handler, by saved handle) answers without reading the list again
local function still_saved(hdl, sweep)
  if sweep then return sweep[hdl] ~= nil end
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle" })
  if not ok or type(columns) ~= "table" or #columns.handle == 0 then return true end
  for _, handle in ipairs(columns.handle) do
    if handle == hdl then return true end
  end
  return false
end

-- counts into the refresh `c` the entries written for `hdl`: slot entries, those equal to his game slot as the sweep
-- read it (the raw game value; an own passive slot of Passive.OwnSlot may answer before it), unlock entries
local function count_entries(c, hdl, slots, unlock, sweep)
  local at = sweep and SWEEP_AT[hdl]
  for k = 1, N do
    if slots[k] ~= nil then
      c.entries = c.entries + 1
      local own = at and SWEEP_SLOTS[k] and SWEEP_SLOTS[k][at]
      if own ~= nil and own == slots[k] then c.same = c.same + 1 end
    end
    if unlock[k] ~= nil then c.unlock = c.unlock + 1 end
  end
end

-- writes the entries of saved player `hdl` into slot `slot`'s tables, each slot once; with `sweep` (as still_saved)
-- his signature comes from the sweep, not from 2 + 3N more calls
local function write_player(slot, hdl, c, why, sweep)
  local slots, unlock = {}, {}
  if not player_entries(hdl, slots, unlock) then
    if c then c.sig[hdl] = nil end
    if not still_saved(hdl, sweep) then
      clear_player(slot, hdl)
      return false
    end
    RETRY = true
    UNREADABLE_LOGGED = UNREADABLE_LOGGED + 1
    if UNREADABLE_LOGGED <= K.UNREADABLE_LOG_LIMIT then
      info(string.format("chara 0x%08X: record not readable (%s): his native entries are kept, written again at the next scan", hdl, tostring(why)))
    end
    return false
  end
  for k = 1, N do
    VRFW.native.table_set(K.T_SLOTS, { slot, hdl, k - 1 }, slots[k])
    VRFW.native.table_set(K.T_UNLOCK, { slot, hdl, k - 1 }, unlock[k])
  end
  if c then
    c.sig[hdl] = (sweep and sweep[hdl]) or signature(hdl)
    count_entries(c, hdl, slots, unlock, sweep)
  end
  return true
end

local function refresh_player(hdl)
  ARCH[hdl], INFO[hdl] = nil, nil
  local slot = VRFW.slots.active()
  local c = CACHE[slot]
  write_player(slot, hdl, c and c.doc == (DOC:get()) and c or nil, "choice changed")
end

-- works off the queue of `slot` for up to `ms` milliseconds; `sweep` as write_player. True while the queue holds more.
local function pump(slot, ms, sweep)
  local c = CACHE[slot]
  if c == nil or c.head > c.tail or PUMPING then return false end
  PUMPING = true
  local t0 = VRFW.now_ms()
  local ok, e = pcall(function()
    while c.head <= c.tail do
      local hdl = c.todo[c.head]
      c.todo[c.head] = nil
      c.head = c.head + 1
      c.queued[hdl] = nil
      if write_player(slot, hdl, c, c.why, sweep) then c.done = c.done + 1 end
      if VRFW.now_ms() - t0 >= ms then break end
    end
  end)
  c.ms = c.ms + (VRFW.now_ms() - t0)
  PUMPING = false
  if not ok then err("refresh (" .. tostring(c.why) .. "): " .. tostring(e)) end
  if c.head > c.tail then
    if DIRTY then
      DIRTY = false
      save((store()))
    end
    c.todo, c.head, c.tail = {}, 1, 0
    if c.done > 0 then
      info(string.format("native tables of slot %d (%s): %d player(s) updated in %.0f ms of writes: %d slot entries (%d equal to the game's own slot), %d unlock entries",
        slot, tostring(c.why), c.done, c.ms, c.entries, c.same, c.unlock))
    end
    c.done, c.ms, c.entries, c.same, c.unlock = 0, 0, 0, 0, 0
  end
  return ok and c.head <= c.tail
end

-- queues every player whose entries may have changed (configured players; everyone when the rules touch everyone);
-- answers the signatures it read of every saved player (nil when it read none)
local function scan(slot, why)
  local st = store()
  local c = cache_of(slot, st)
  local present, queued, gone = {}, 0, 0
  -- every saved player is looked at when the rules touch everyone: their signatures in one batch
  local everyone = rules_touch_everyone() or Rules.follows_places(RULES)
  local sigs, saved = nil, nil
  if everyone then sigs, saved = saved_signatures() end
  local function consider(hdl)
    if present[hdl] then return end
    present[hdl] = true
    if c.queued[hdl] then return end
    local old = c.sig[hdl]
    if old == nil or old ~= ((sigs and sigs[hdl]) or signature(hdl)) then
      c.queued[hdl] = true
      c.tail = c.tail + 1
      c.todo[c.tail] = hdl
      queued = queued + 1
    end
  end
  for hdl in pairs(Store.handles(st)) do consider(hdl) end
  local saved_read = true
  if everyone then
    if #saved == 0 then saved_read, RETRY = false, true end
    for i, handle in ipairs(saved) do
      consider(handle)
      if i % K.STEP_PLAYERS == 0 then refresh_step() end
    end
  end
  if saved_read then
    for hdl in pairs(c.sig) do
      if not present[hdl] then
        clear_player(slot, hdl)
        c.sig[hdl] = nil
        gone = gone + 1
      end
    end
  end
  VRFW.native.table_set(K.T_ALL, slot, UNLOCK == Rules.UNLOCK_ALL and 1 or nil)
  if queued > 0 or gone > 0 then
    c.why = why
    info(string.format("native tables of slot %d (%s): %d player(s) to update, %d gone", slot, why, queued, gone))
  end
  if saved_read and sigs and #saved > 0 then return sigs end
  return nil
end

-- ------------------------------------------------------------------------------------------------ roster places

-- the slot answers of a match member that is no saved player (record `rec`, match handle `h`) in place `at`, as
-- native entries into `slots` / `open`, when that place gives him the other layout: a staff layout's slots are his
-- game slots, a player layout's the slot rules' defaults of his chara_param
local function copy_entries(h, rec, at, slots, open)
  local ok, badge = pcall(extra, rec)
  badge = ok and badge or 0
  local natural = Rules.card_of(CARDS, rec.rarity or 0, badge, role_of_badge(badge))
  local card = Rules.card_in_place(RULES, CARDS, natural, rec.rarity or 0, nil, at.place, at.role)
  if card == natural then return end
  local base = {}
  for k = 1, N do base[k] = engine_slot(h, k, 0) end
  local out = card == Rules.STAFF and base or Slots.default_slots(CAT, POSITIONS, param_subject(rec.param, base), RULES)
  for k = 1, N do
    slots[#slots + 1] = { { h, k - 1 }, out[k] }
    open[#open + 1] = { { h, k - 1 }, out[k] ~= 0 and 1 or 0 }
  end
end

-- the roster places now (in a match: the match teams; else the squads) as { [saved owner] = place }, and the native
-- entries of the match members that are no saved player; nil, why when not readable
local function read_places()
  if not IN_MATCH then
    local places, why = Roster.squads()
    return places, {}, {}, why
  end
  local members, why = Roster.match()
  if not members then return nil, nil, nil, why end
  local places, slots, open = {}, {}, {}
  COPY_PLACES = {}
  for h, at in pairs(members) do
    local owner = owner_of(h)
    if owner then
      places[owner] = at
    else
      COPY_PLACES[h] = at
      local rec = record(h)
      if rec and rec.param then copy_entries(h, rec, at, slots, open) end
    end
  end
  return places, slots, open
end

-- reads the roster places again (after a roster write, a match start or end, a save load); the saved players whose
-- place changed get their native entries written again
follow_roster = function(why)
  if not (ACTIVE and Rules.follows_places(RULES)) then return end
  ROSTER_DIRTY = false
  local places, slots, open, fail = read_places()
  if not places then
    ROSTER_DIRTY = true   -- read again at the next look at a character (in a match: the first possession)
    if ROSTER_WHY ~= fail then
      ROSTER_WHY = fail
      info(string.format("roster places (%s) not readable: %s (the last ones are kept)", why, tostring(fail)))
    end
    return
  end
  ROSTER_WHY = nil
  local changed = Roster.changed(PLACES, places)
  PLACES = places
  if #slots > 0 or PLACE_WRITTEN then
    VRFW.native.table_replace(K.T_PLACE_SLOT, nil, slots)
    VRFW.native.table_replace(K.T_PLACE_OPEN, nil, open)
    PLACE_WRITTEN = #slots > 0
  end
  if #changed > 0 then ARCH, INFO = {}, {} end
  local slot = VRFW.slots.active()
  local c = CACHE[slot]
  if c and #changed > 0 then
    for _, hdl in ipairs(changed) do
      c.sig[hdl] = nil
      if not c.queued[hdl] then
        c.queued[hdl] = true
        c.tail = c.tail + 1
        c.todo[c.tail] = hdl
      end
    end
    c.why = "roster changed"
    pump(slot, K.SLICE_COMMAND_MS)
  end
  if #changed > 0 or #slots > 0 then
    debug(string.format("roster places (%s): %d card(s) changed place, %d slot answer(s) of other match members", why, #changed, #slots))
  end
end

-- The scan of `slot` and the writes it queues, as a job: a slice per frame within the frames' job time (VRFW.job).
-- Until 2026-12-01 the event ran the scan and 40 ms of writes in its own call: 68-75 ms on the game thread at every
-- slot load and mode:enter with 3525 saved players (issues.log 2026-12-01: `slot_load 2: VRFW/passive_config.lua took
-- 75 ms`, `mode_engine.current on scene_create took 69.1 ms`).
-- The start of a refresh: the caches it drops; answers the active slot to scan, nil when it is a mode's own slot (its
-- tables emptied).
local function refresh_slot()
  ARCH, INFO = {}, {}
  RETRY, LAST_RETRY = false, VRFW.now_ms()
  local slot = VRFW.slots.active()
  if not mode_slot() then return slot end
  clear_slot_tables(slot)
  VRFW.native.table_set(K.T_ALL, slot, nil)
  CACHE[slot] = nil
  return nil
end

-- A refresh asked inside the job (REFRESH_AGAIN) stops the pump and runs the scan again on the slot active then.
local function refresh_job(slot, why)
  return function()
    IN_REFRESH_JOB = true
    while slot ~= nil do
      REFRESH_AGAIN = nil
      -- the signatures the scan read: the pump takes each written player's from them
      local sweep = scan(slot, why)
      while REFRESH_AGAIN == nil and pump(slot, K.PUMP_STEP_MS, sweep) do refresh_step() end
      if REFRESH_AGAIN == nil then break end
      why = REFRESH_AGAIN
      slot = refresh_slot()
    end
    IN_REFRESH_JOB, REFRESH_AGAIN = false, nil
  end
end

local function refresh(why)
  if not ACTIVE then return end
  -- a failed job is dropped with its flag still up: only a job still listed is on the stack
  if IN_REFRESH_JOB and VRFW.job.running(K.REFRESH_JOB) then
    REFRESH_AGAIN = why
    info(string.format("refresh (%s) asked inside the job «%s»: it scans again when its running step ends", why, K.REFRESH_JOB))
    return
  end
  IN_REFRESH_JOB, REFRESH_AGAIN = false, nil
  local ok, e = pcall(function()
    local slot = refresh_slot()
    if slot == nil then
      VRFW.job.cancel(K.REFRESH_JOB)
      return
    end
    VRFW.job.start(K.REFRESH_JOB, refresh_job(slot, why))
  end)
  if not ok then err("refresh (" .. why .. "): " .. tostring(e)) end
end

-- a command's cheap check: a save slot event refreshes, a pending queue goes on, a failed read is retried
local function follow_slots()
  local seq = VRFW.slots.event_seq()
  if seq ~= LAST_SEQ then
    LAST_SEQ, WATERMARK_DUE = seq, true
    refresh("save slot event")
  elseif RETRY and VRFW.now_ms() - LAST_RETRY >= K.RETRY_EVERY_MS then
    refresh("retry")
  else
    local now = VRFW.now_ms()
    if now - LAST_PUMP >= K.PUMP_EVERY_MS then
      LAST_PUMP = now
      pump(VRFW.slots.active(), K.SLICE_COMMAND_MS)
    end
  end
end

-- ------------------------------------------------------------------------------------------------ retail command filters

local function default_for(hdl, k)
  local pr, _, cfgd, def = view(hdl, 0)
  if not pr or pr.card == Rules.BLOCKED or not active_of(pr, cfgd)[k] then return nil end
  return def[k]
end

K.OUTSIDE_PLACE = { place = Rules.PLACE_OUTSIDE }

-- the roster place of a character that is no saved player: in a match the match teams' place; else nil for a team copy
-- (he sits in a place of his card's own kind) and outside every team for any other handle (a chara_param card of the
-- album or a list)
local function unsaved_place(h)
  local at = IN_MATCH and COPY_PLACES[h] or nil
  if at ~= nil then return at end
  local class = bit32.band(bit32.rshift(h, 12), 0xF)
  if class >= K.HANDLE_NONE_FIRST or class == K.HANDLE_NONE_CLUB then return K.OUTSIDE_PLACE end
  return nil
end

-- true when character `h` sits in a place of the none or locked layout (a saved card, a team copy, a card of no team): every slot
-- of his reads empty
local function hidden(h)
  local pr = view(h, 0)
  if pr then return pr.hidden end
  local at = ACTIVE and unsaved_place(h) or nil
  return at ~= nil and Rules.place_hides(RULES, at.place)
end

-- logs an answer only when it differs from the last one logged for the same query
local function log_on_change(key, value, fmt, ...)
  if LOGGED_ANSWER[key] == value then return end
  LOGGED_ANSWER[key] = value
  debug(string.format(fmt, ...))
end

local function plate_value(field, id, ver, unlocked)
  if field == K.PLATE_ID then return ver end
  if field == K.PLATE_VALUE then
    local v = VALUES[ver] or 0
    if v == 0 then v = VALUES[id] or 0 end
    return v
  end
  return unlocked
end

-- a rival player of the rival players rule: that rule's filter answers his plate
local function rival_player(h)
  if (tonumber(VRFW.flag("VRFW.rival_players.count")) or 0) == 0 then return false end
  local rec = record(h)
  if not (rec and rec.param and VRFW.flag(string.format("VRFW.rival_players.slots.%d", Id.unsigned(rec.param)))) then return false end
  local ok, owner = pcall(VRFW.character.owner, h)
  return ok and owner == nil
end

--- Internal: CMND_GET_CHARA_TEAM_PASSIVE_INFO filter: a plate row's configured passive, value and unlock; the editor list rows.
function Service.plate_info(h, slot, field, _copy, preview)
  h, slot, field = arg_u32(h), arg_u32(slot), arg_u32(field)
  if not (h and slot and field) or field > K.PLATE_UNLOCKED or rival_player(h) then return false end
  local li = Rules.list_index(h)
  if not li and slot < N and passives_off() then
    if field == K.PLATE_UNLOCKED then return true, true, false end
    return true, true, 0
  end
  if not ACTIVE then return false end
  follow_slots()
  if li then
    local id = LIST and LIST.ids[li + 1] or 0
    return true, true, plate_value(field, id, resolve_version(id, LIST and LIST.rarity or 0), true)
  end
  if slot >= N then return false end
  local k = slot + 1
  -- a card in a place of the none or locked layout: every row empty and locked, as in a mode without passives
  if hidden(h) then
    if field == K.PLATE_UNLOCKED then return true, true, false end
    return true, true, 0
  end
  if preview == true then
    local id = default_for(h, k)
    if id == nil then return false end
    return true, true, plate_value(field, id, resolve_version(id, rarity_of(h)), true)
  end
  if slot == 0 and field == K.PLATE_ID then PLATE_ROW = h end
  local own = own_for(h, k)
  local pr, eff, cfgd = view(h, 0)
  local conf = (pr and pr.card ~= Rules.BLOCKED) and eff[k] or nil
  local forced = false
  if pr and pr.card == Rules.STAFF then
    forced = cfgd ~= nil and active_of(pr, cfgd)[k] == true and Slots.kind_accepts(CAT, subject(pr, eff, false), RULES, k, cfgd[k])
  elseif pr and pr.card ~= Rules.BLOCKED then
    if UNLOCK == Rules.UNLOCK_ALL then forced = eff[k] ~= 0 else forced = active_of(pr, cfgd)[k] == true end
  end
  local id, what
  if conf then id, what = conf, "configured" elseif own then id, what = own, "own" else return false end
  if conf and not own and not forced and engine_slot(h, k, 0) == applied_version(id, rarity_of(h)) then return false end
  local ver = resolve_version(id, rarity_of(h))
  local unlocked = true
  if field == K.PLATE_UNLOCKED then
    local locked = pr ~= nil and pr.card ~= Rules.BLOCKED and Rules.kind(RULES, k) == Rules.SPECIAL and not Rules.slot_open(RULES, pr.card, pr.rarity, k) and eff[k] == 0
    unlocked = not locked and (forced or (own ~= nil and conf == nil and POLICY.always_unlocked) or unlocked_retail(h, k))
  end
  log_on_change(h * 64 + k * 8 + field, what .. ver, "plate chara 0x%08X slot %d field %d -> %s 0x%08X", h, k, field, what, ver)
  return true, true, plate_value(field, id, ver, unlocked)
end

--- Internal: 0x40A079E0 filter: the retail inherit menu opens for a configurable player.
function Service.can_inherit(h)
  h = arg_u32(h)
  if not ACTIVE or not h then return false end
  local pr = probe(h)
  if not pr then return false end
  return true, pr.card ~= Rules.BLOCKED
end

--- Internal: 0xE1611D0F filter: the inherited passive of a slot is its active configured passive.
function Service.inherit_id(h, slot)
  h, slot = arg_u32(h), arg_int(slot)
  if not ACTIVE or not (h and slot) then return false end
  if Rules.list_index(h) then return true, true, 0 end
  if slot < 0 or slot >= N then return false end
  local pr, _, cfgd = view(h, 0)
  if not pr or pr.card == Rules.BLOCKED then return false end
  local on = active_of(pr, cfgd)[slot + 1]
  return true, true, (on and cfgd) and cfgd[slot + 1] or 0
end

--- Internal: 0xB5948BCF filter: the retail clear menu clears the configured slot.
function Service.inherit_clear(h, slot)
  h, slot = arg_u32(h), arg_int(slot)
  if not ACTIVE or not (h and slot) or slot < 0 or slot >= N then return false end
  local pr, _, cfgd = view(h, 0)
  if not pr or pr.card == Rules.BLOCKED or pr.owner ~= h then return false end
  local was = cfgd and cfgd[slot + 1] or 0
  local st = store()
  if was ~= 0 and Store.set(st, h, pr.param, slot + 1, 0, pr.layout) and save(st) then
    info(string.format("chara 0x%08X (param 0x%08X) slot %d: configured 0x%08X removed (clear menu)", h, pr.param, slot + 1, was))
    refresh_player(h)
  end
  return true, was ~= 0
end

-- (archetype, found) of a character under the player archetype rule, cached until the next refresh
local function archetype_of(h)
  if not PLAYER then return nil end
  local hit = ARCH[h]
  if hit ~= nil then return hit or nil end
  local pr, eff = view(h, 0)
  local a, found = nil, false
  if pr then
    local first, _, any = Slots.derive(CAT, eff, PLAYER.slots)
    a, found = first, any
  end
  if not pr or (not found and PLAYER.without == "game" and not pr.bare) then
    ARCH[h] = false
    return nil
  end
  ARCH[h] = a
  return a
end

--- Internal: 0x4375DC93 filter: an editor list row's any field, else field 36 (the filter's `answers`), the archetype
--- icon from the archetype slots.
function Service.chara_status(h)
  h = arg_u32(h)
  if not ACTIVE or not h then return false end
  if Rules.list_index(h) then return true, 0 end
  local a = archetype_of(h)
  if not a then return false end
  log_on_change(-h - 1, a, "chara 0x%08X archetype icon -> %d", h, a)
  return true, a
end

--- Internal: 0x2B16FA30 filter: the build type from the archetype slots.
function Service.chara_build(h)
  h = arg_u32(h)
  if not ACTIVE or not h then return false end
  local a = archetype_of(h)
  if not a then return false end
  return true, true, a
end

--- Internal: CMND_GET_PASSIVE_EFFECT_INFO filter: the build icon of a declared archetype's passive definitions.
function Service.effect_build(def, field)
  local a = CAT and CAT.custom_defs[arg_u32(def) or 0]
  if not a then return false end
  field = arg_u32(field)
  if field == K.FIELD_EFFECT_BUILD_COUNT then return true, true, 1 end
  if field == K.FIELD_EFFECT_BUILD then return true, true, a end
  return false
end

--- Internal: CMND_GET_CHARA_INFO filter: field 20 (the filter's `answers`), no archetype of its own for a chara_param
--- in archetype mode.
function Service.param_build()
  if not ACTIVE or not Rules.archetype_mode(RULES) then return false end
  return true, true, Rules.NO_ARCHETYPE
end

-- ------------------------------------------------------------------------------------------------ editor commands

--- Internal: CMND_VRFW_PASSIVES_OFF: true while no player carries a passive here.
function Service.off()
  return passives_off()
end

-- the answer of CMND_VRFW_PASSIVE_CONFIG_INFO
local function info_of(h)
  local pr, eff, cfgd
  if h and ACTIVE then pr, eff, cfgd = view(h, 0) end
  local max = LAYOUT and LAYOUT.max or 0
  if not pr then return false, 0, Rules.NO_ARCHETYPE, Rules.NO_ARCHETYPE, max, 0 end
  local a, b = Rules.NO_ARCHETYPE, Rules.NO_ARCHETYPE
  if PLAYER then a, b = Slots.derive(CAT, eff, PLAYER.slots) end
  local mode = 0
  for k = 1, N do
    if Rules.slot_open_in(RULES, pr.card, pr.rarity, k, LAYOUT) then mode = 1 end
  end
  return true, mode, a, b, max, cfgd and #Rules.inactive(LAYOUT, cfgd, open_of(pr)) or 0
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_INFO: ok, mode, two archetypes, max slots, inactive count of a player.
function Service.info(h)
  h = arg_u32(h)
  if ACTIVE then follow_slots() end
  local hit = h and INFO[h]
  if hit then return table.unpack(hit, 1, 6) end
  local out = { info_of(h) }
  if h and ACTIVE then INFO[h] = out end
  return table.unpack(out, 1, 6)
end

-- the slot kind of a character that is no saved player (nothing of his is configurable): the layout of his place
-- (unsaved_place; none in a place of the none or locked layout: nobody owns him, so no plate shows him a lock); nil when his record is not readable
local function unsaved_kind(h, k)
  local rec = record(h)
  if not rec then return nil end
  local at = unsaved_place(h)
  if at and Rules.place_hides(RULES, at.place) then return Rules.NONE end
  local ok, badge = pcall(extra, rec)
  badge = ok and badge or 0
  local role = role_of_badge(badge)
  local natural = Rules.card_of(CARDS, rec.rarity or 0, badge, role)
  local card = at and Rules.card_in_place(RULES, CARDS, natural, rec.rarity or 0, role, at.place, at.role) or natural
  if card == Rules.BLOCKED then return Rules.ANY end
  return Rules.slot_kind(RULES, card, k)
end

--- Internal: How many archetype passives a whole team can carry: the slots that take one of each starter, of the captain
--- and of all its managers and its coach.
function Service.archetype_slots()
  local T, rules = VRFW.teams.config, RULES or Rules.default_rules()
  local player = 0
  for k = 1, N do
    local kind = Rules.slot_kind(rules, Rules.FULL, k)
    if kind == Rules.ARCHETYPE or kind == Rules.ANY then player = player + 1 end
  end
  return T.STARTER_COUNT * player, player, (T.COACH_SLOT - T.FIRST_MANAGER_SLOT + 1) * N
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_SLOT: passive, configured, locked, stored inactive, kind code and lock reason of a slot.
function Service.slot(h, slot)
  h, slot = arg_u32(h), arg_slot(slot)
  local pr, eff, cfgd
  if h and slot then pr, eff, cfgd = view(h, 0) end
  if not pr then
    local kind = (ACTIVE and h and slot and not Rules.list_index(h)) and unsaved_kind(h, slot) or nil
    return 0, false, true, 0, kind and Rules.KIND_CODE[kind] or 0, 1
  end
  if pr.hidden then
    local shown = pr.shut and pr.natural ~= Rules.BLOCKED and Rules.slot_kind(RULES, pr.natural, slot) or Rules.NONE
    return 0, false, true, 0, Rules.KIND_CODE[shown], 1
  end
  local stored = cfgd and cfgd[slot] or 0
  local kind = Rules.slot_kind(RULES, pr.card, slot)
  local fits = stored == 0 or Slots.kind_accepts(CAT, subject(pr, eff, false), RULES, slot, stored) or kind == Rules.SPECIAL
  local on = active_of(pr, cfgd)[slot] == true and fits
  local reason = 0
  if not Rules.slot_open(RULES, pr.card, pr.rarity, slot) then reason = 1 elseif not Rules.allows(LAYOUT, slot) then reason = 2 end
  return eff[slot], stored ~= 0 and on, reason ~= 0, on and 0 or stored, Rules.KIND_CODE[kind] or 0, reason
end

-- the categories a slot of a character offers
local function slot_categories(pr, kind, exclude)
  if pr.card == Rules.STAFF then return Catalog.staff_categories(CAT, pr.role, pr.rarity, exclude) end
  return Catalog.kind_categories(CAT, kind, exclude)
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_LIST: builds a slot's list in a category; count, category, current index.
function Service.list(h, slot, cat)
  h, slot = arg_u32(h), arg_slot(slot)
  local pr, eff
  if h and slot then pr, eff = view(h, 0) end
  if not pr or pr.hidden then return 0, 0 end
  local want = math.min(math.max(arg_int(cat) or 0, 0), 255)
  local kind = Rules.slot_kind(RULES, pr.card, slot)
  local exclude = Slots.other_defs(CAT, eff, slot, POLICY.allow_duplicates)
  local category = Catalog.CAT_ALL
  for _, x in ipairs(slot_categories(pr, kind, exclude)) do
    if x == want then category = want end
  end
  local ids
  if pr.card == Rules.STAFF then
    ids = Catalog.staff_pick(CAT, pr.role, pr.rarity, category, exclude)
  elseif kind == Rules.SPECIAL then
    ids = Catalog.special_list(CAT, pr.special, pr.who, exclude)
  else
    ids = Catalog.pick(CAT, kind, category, exclude)
  end
  local cur = Slots.current_index(CAT, ids, eff[slot])
  LIST = { hdl = h, slot = slot, category = category, rarity = pr.rarity, ids = ids }
  return #ids, category, cur and (cur - 1) or -1
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_LIST_ID: the passive of a row of the last list.
function Service.list_id(i)
  i = arg_int(i) or -1
  if i < 0 or not LIST then return 0 end
  return LIST.ids[i + 1] or 0
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_CATEGORY_NEXT: the next or previous category a slot offers.
function Service.category_next(h, slot, cur, dir)
  h, slot = arg_u32(h), arg_slot(slot)
  local pr, eff
  if h and slot then pr, eff = view(h, 0) end
  if not pr then return 0 end
  cur = math.min(math.max(arg_int(cur) or 0, 0), 255)
  local cats = slot_categories(pr, Rules.kind(RULES, slot), Slots.other_defs(CAT, eff, slot, POLICY.allow_duplicates))
  local i = 0
  for j, x in ipairs(cats) do
    if x == cur then i = j - 1 break end
  end
  local n = #cats
  return cats[((i + ((arg_int(dir) or 1) < 0 and -1 or 1)) % n + n) % n + 1]
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_SET: stores a choice (0 = the default); ok and the refusal code.
function Service.set(h, slot, id)
  h = arg_u32(h)
  if not h or not ACTIVE then return false, Slots.E_NOT_ALLOWED end
  local s = arg_int(slot)
  if not s or s < 0 or s >= N then return false, Slots.E_BAD_SLOT end
  local k = s + 1
  id = arg_u32(id) or 0
  follow_slots()
  local pr, eff, cfgd = view(h, 0)
  -- only the saved character itself, never a match copy
  if not pr or pr.owner ~= h then return false, Slots.E_NOT_ALLOWED end
  local code = Slots.check_set(CAT, subject(pr, eff, false), eff, cfgd, k, id, LAYOUT, RULES, POLICY.allow_duplicates)
  if code then return false, code end
  local st = store()
  if Store.set(st, pr.owner, pr.param, k, id, pr.layout) and not save(st) then return false, Slots.E_NOT_ALLOWED end
  local _, after = view(h, 0)
  info(string.format("chara 0x%08X (param 0x%08X) slot %d -> %s (was 0x%08X); slots %s", h, pr.param, k,
    id == 0 and "default" or string.format("0x%08X", id), eff[k], id_list(after or {})))
  refresh_player(h)
  return true, 0
end

-- The store layout a team set names: "player" or "staff" (the layouts a team set keeps, both of them: a card's role
-- follows its team slot, so the badge he wears at a dock switch is not the one of the team being kept, owner log
-- 2026-12-17); nil (anything else) = the layout of his own kind now.
local function layout_arg(v)
  if v == Store.PLAYER or v == Store.STAFF then return v end
  return nil
end

-- (owner, chara_param, store layout, subject) for a set's choices in layout `layout` (nil = the one of his own kind now,
-- his place left aside); nil when he is no saved player of his own or nothing of his is configurable (a slot a mode
-- reserved). The subject is the card of that layout: a staff card for the staff layout, his rarity's player card for
-- the player one.
local function own_kind(h, layout)
  local pr = (ACTIVE and h) and probe(h) or nil
  if not pr or pr.owner ~= h or pr.natural == Rules.BLOCKED then return nil end
  local card = pr.natural
  if layout == Store.STAFF then
    card = Rules.STAFF
  elseif layout == Store.PLAYER and card == Rules.STAFF then
    card = Rules.card_of(CARDS, pr.rarity, 0, nil)
  end
  local s = subject(pr, { 0, 0, 0, 0, 0 }, false)
  s.card = card
  return pr.owner, pr.param, Store.layout_of(card), s
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_CHOICES: true and the 5 stored choices (0 = the slot's default) of player `h` in
--- layout `layout` ("player" / "staff"; anything else: the layout of his own kind now), whatever his place (a team set's
--- passives, docs/plans/mods/victoryroaddeluxe-player-sets.md §4.3: they never depend on the team position); a choice
--- of a slot not open yet is answered too. False when the service is off or `h` is no saved player.
function Service.choices(h, layout)
  local owner, param, kind = own_kind(arg_u32(h), layout_arg(layout))
  if not owner then return false end
  local stored = Store.get(store(), owner, param, kind) or {}
  local out = {}
  for k = 1, N do out[k] = stored[k] or 0 end
  return true, table.unpack(out, 1, N)
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_CHOICES_PUT: the 5 choices `...` (0 = default) become player `h`'s stored choices
--- in layout `layout` (as CHOICES), whatever his place: the team set he wears writes them whole. A choice stays in its
--- slot when the slot's kind takes it (open or not yet: a closed slot keeps it stored); when one does not, all are
--- re-placed under the slot rules of that layout (slots.place). Answers true (and whether the store changed); false
--- when the service is off or `h` is no saved player.
function Service.choices_put(h, layout, ...)
  h = arg_u32(h)
  local ids = {}
  for k = 1, N do ids[k] = arg_u32((select(k, ...))) or 0 end
  follow_slots()
  local owner, param, kind, s = own_kind(h, layout_arg(layout))
  if not owner then return false end
  local placed = ids
  for k = 1, N do
    if ids[k] ~= 0 and not Slots.kind_accepts(CAT, s, RULES, k, ids[k]) then
      placed = Slots.place(CAT, s, RULES, ids)
      break
    end
  end
  local st = store()
  local changed = false
  for k = 1, N do changed = Store.set(st, owner, param, k, placed[k] or 0, kind) or changed end
  if not changed then return true, false end
  if not save(st) then return false end
  info(string.format("chara 0x%08X (param 0x%08X): set choices %s (%s layout)", owner, param, id_list(placed), kind))
  refresh_player(owner)
  return true, true
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_PLACE: the 5 passive ids `...` (a build's slots) re-placed under the slot rules
--- of player `h` (slots.place: each to a slot of its kind, the rest dropped); the ids as given when the service is off.
function Service.place(h, ...)
  local ids = {}
  for k = 1, N do ids[k] = arg_u32((select(k, ...))) or 0 end
  h = arg_u32(h)
  if not (ACTIVE and h) then return table.unpack(ids, 1, N) end
  local pr = probe(h)
  if not pr then return table.unpack(ids, 1, N) end
  local out = Slots.place(CAT, subject(pr, { 0, 0, 0, 0, 0 }, false), RULES, ids)
  return table.unpack(out, 1, N)
end

--- Internal: The 5 slots of CPU rival card `card` given the passives `list` a rival rule chose for him (at most 5, in
--- order): each placed in a slot of its kind (slots.place), the archetype slots left filled from the list of the
--- archetype of the first one (slots.fill_archetypes). Answers the slots and how many passives of `list` no slot took;
--- nil while the service is off (the rule's list is used as it is).
function Service.rival_slots(card, list)
  if not ACTIVE then return nil end
  local ids = {}
  for k = 1, N do ids[k] = list[k] or 0 end
  local s = param_subject(card, OWN[card] or { 0, 0, 0, 0, 0 })
  local out = Slots.place(CAT, s, RULES, ids)
  local arch_slots, used, seed = Rules.archetype_slots(RULES), {}, {}
  local is_arch = {}
  for _, k in ipairs(arch_slots) do
    is_arch[k] = true
    if out[k] ~= 0 then seed[#seed + 1] = out[k] end
  end
  for k = 1, N do
    local d = Catalog.def_of(CAT, out[k])
    if d and not is_arch[k] then used[d] = true end
  end
  local filled = Slots.fill_archetypes(CAT, seed, #arch_slots, seed[1] and Catalog.archetype(CAT, seed[1]) or nil, used)
  for i, k in ipairs(arch_slots) do out[k] = filled[i] or 0 end
  local kept, dropped = {}, 0
  for k = 1, N do kept[out[k]] = true end
  for _, id in ipairs(list) do
    if id ~= 0 and not kept[id] then dropped = dropped + 1 end
  end
  return out, dropped
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_RESET: removes a player's choices.
function Service.reset(h)
  h = arg_u32(h)
  if not h or not ACTIVE then return false end
  follow_slots()
  local pr = view(h, 0)
  if not pr or pr.card == Rules.BLOCKED or pr.owner ~= h then return false end
  local st = store()
  -- only the choices of the layout his place gives him; the other layout's and the hidden choices stay stored
  local stored = Store.get(st, h, pr.param, pr.layout)
  if not stored then return false end
  local kept = Slots.hidden_choices(CAT, stored)
  local removed = false
  for k = 1, N do
    if not kept[k] and stored[k] ~= 0 then removed = Store.set(st, h, pr.param, k, 0, pr.layout) or removed end
  end
  if not removed then return false end
  if not save(st) then return false end
  info(string.format("chara 0x%08X (param 0x%08X): configuration removed (default passives)%s", h, pr.param,
    next(kept) and ", hidden choices kept" or ""))
  refresh_player(h)
  return true
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_SPECIAL: the special passive, its title, the tile and the special slot of a player.
function Service.special(h)
  h = arg_u32(h)
  if not h or h == 0 then h = PLATE_ROW end
  local sp = RULES and Rules.special_slot(RULES)
  local id
  if sp and ACTIVE and h ~= 0 then
    local pr, eff = view(h, 0)
    if pr and pr.card ~= Rules.BLOCKED and pr.card ~= Rules.STAFF and eff[sp] ~= 0 then id = eff[sp] end
  end
  return id ~= nil, id and TITLES[id] or "", RULES and RULES.special_tile or 0, sp and (sp - 1) or -1
end

--- Internal: CMND_VRFW_PASSIVE_CONFIG_EFFECT_ICON: the declared list icon of an effect (0 = the game's).
function Service.effect_icon(e)
  e = arg_u32(e)
  local icon = e and EFFECT_ICONS[e]
  if type(icon) == "string" then
    local resolved = VRFW.icons.resolve(icon)
    if resolved == nil then
      warn(string.format("effect icon %q is no declared [[VRFW.Icon]]: the game's icon", icon))
    end
    icon = resolved and resolved.picture_id or 0
    EFFECT_ICONS[e] = icon
  end
  return icon or 0
end

-- ------------------------------------------------------------------------------------------------ start

local function start(by)
  local policy = read_policy(by)
  if not policy then
    info("no mod declares a [VRFW.Passive.ConfigPolicy]: the game's own passives")
    return
  end
  if not (VRFW.is_on(K.SLOT_READER) and VRFW.is_on("VRFW.PassiveSlotUnlocked")) then
    err("the slot reader hooks are off: the game's own passives")
    return
  end
  POLICY = policy
  RULES = read_rules(by)
  UNLOCK = policy.unlock or RULES.unlock
  LAYOUT = Rules.layout(policy.max, RULES.order)
  PLAYER = Rules.player_rule(RULES, read_player_archetype(by))
  POSITIONS, CARDS = read_positions(by), read_cards(by)
  read_effect_icons(by)
  BUF = VRFW.memory.buffer("passive_config_slot", 8)
  CAT = load_catalog(by)
  fill_static()
  for _, role in ipairs({ Roster.ROLE_COACH, Roster.ROLE_MANAGER }) do
    if Rules.follows_places(RULES) and Catalog.staff_count(CAT, role) == 0 then
      warn(string.format("no [[VRFW.Passive.ConfigStaffRole]] %s with passives: a player card in that staff place has empty lists", role))
    end
  end
  ACTIVE = true
  info(string.format("on (policy of %s, max %d configurable slot(s), unlock %s); %s; player archetype %s", policy.mod, LAYOUT.max,
    UNLOCK, Rules.describe(RULES), Rules.describe_player_rule(PLAYER)))
  follow_roster("start")
  refresh("start")
end

-- the off modes' current ids into T_MODE_OFF; a failure is logged with `why`
local function follow_off_modes(why)
  if next(OFF_MODES) == nil then return end
  local ok, e = pcall(fill_off_modes)
  if not ok then err("off modes (" .. why .. "): " .. tostring(e)) end
end

do
  local ok, by = pcall(declarations)
  if not ok then
    err(tostring(by) .. ": the game's own passives")
  else
    read_off_modes(by)
    follow_off_modes("start")
    local started, e = pcall(start, by)
    if not started then
      ACTIVE = false
      err(tostring(e) .. ": the game's own passives")
    end
  end
end

-- The events after which a signature sweep of every saved player runs (the refresh job; 45-130 ms with 3500 players when
-- it ran in the event's call).
-- A mode change is mode:leave, often game:reset, then mode:enter of the next mode, with a load between them and no
-- passive shown: one sweep at the enter sees every change of the mode left (issues.log 2026-11-26: leave, reset and
-- enter swept in turn, 300-400 ms per change). A match start changes no saved player (the menus before it were seen by
-- their own events): only the roster places.
K.SWEEPS = { ["mode:enter"] = true, ["match:end"] = true, ["save:slot_load"] = true }

for _, event in ipairs({ "mode:enter", "mode:leave", "match:start", "match:end", "save:slot_load", "game:reset" }) do
  VRFW.on(event, function()
    follow_off_modes(event)
    if not ACTIVE then return end
    LAST_SEQ, WATERMARK_DUE = VRFW.slots.event_seq(), true
    if event == "match:start" or event == "match:end" then IN_MATCH, COPY_PLACES = event == "match:start", {} end
    -- a save load keeps the places and the signatures (the roster is read again just below, and a player whose place,
    -- record or card changed differs in his signature); a badge's inventory record belongs to the save that holds it
    if event == "save:slot_load" then ROLE_OF_BADGE = {} end
    -- A game reset keeps the places it found: the roster is read again when a character is next looked at, and the
    -- mode:enter after the reset reads it in any case, so only the cards whose place changed are written again. Until
    -- 2026-11-29 the reset emptied the places and read the roster mid-reset: every card in a squad (1000-1900) was
    -- written again at the next mode:enter, 51-72 ms of that handler (loader_fps.log 18:47-18:53).
    if event == "game:reset" then
      ROSTER_DIRTY = true
      return
    end
    follow_roster(event)
    -- a mode declared without a sweep on enter: the save load or the next mode change that follows sweeps
    if K.SWEEPS[event] and not (event == "mode:enter" and in_no_sweep_mode()) then refresh(event) end
  end)
end

-- the match teams may still be empty at match:start: the first possession reads them again
VRFW.on("match:possession", function()
  if ACTIVE and IN_MATCH and ROSTER_DIRTY then follow_roster("match:possession") end
end)

-- a roster write (VRFW.team_roster): the places are read again when a character is next looked at (out of a match)
VRFW.on(K.ROSTER_SIGNAL, function()
  ROSTER_DIRTY = true
end)

-- One layout's stored choices as passive references (VRFW.share.id_ref, 0 = an empty slot); nil when none is chosen.
local function passive_refs(slots)
  if type(slots) ~= "table" then return nil end
  local out, chosen = {}, false
  for k = 1, N do
    local id = slots[k] or 0
    out[k] = VRFW.share.id_ref("passive", id)
    chosen = chosen or id ~= 0
  end
  return chosen and out or nil
end

ShareMember = ShareMember or {}

--- The [exports] function ShareMember.Passives(handle) ([[VRFW.Share.MemberInfo]] of Features/ShareFiles/MemberInfo/passives.toml):
--- the passives chosen for owned card `handle`, { slots = { 5 passives }, cross = { 5 passives } } (the card's own
--- layout and the other one), nil when he has no choice.
function ShareMember.Passives(handle)
  local h = arg_u32(handle)
  local rec = h and record(h)
  if type(rec) ~= "table" or rec.param == nil then return nil end
  local st = store()
  local mine = natural_layout(h)
  local other = mine == Store.STAFF and Store.PLAYER or Store.STAFF
  local own, cross = passive_refs(Store.get(st, h, rec.param, mine)), passive_refs(Store.get(st, h, rec.param, other))
  if not own and not cross then return nil end
  return { slots = own, cross = cross }
end
