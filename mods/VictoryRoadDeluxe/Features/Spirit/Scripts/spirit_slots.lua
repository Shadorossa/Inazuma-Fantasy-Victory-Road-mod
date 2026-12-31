-- vrfw: library = true
-- The Spirit and Mix slots of every saved card: the mod's own store, the native tables the match slot reads
-- ([VRFW.ExtraSlot.source] spirit_table / mix_table) and the commands the skill board and the player pages call.
-- The retail board, keshin, soul and miximax data in the save are never read or written here.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Slots = {}
VictoryRoadDeluxe.SpiritSlots = Slots

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info, warn = VRFW.logger("spirit slots")

-- the per-slot save file (migration 0301 moves the 0.3.1 file here); version 2 keys the cards by card id,
-- version 3 has the game's mode changes filled in (fill_mode_changes)
local STORE_FILE = "spirit_slots.json"
local STORE_VERSION = 3
local Keys = VRFW.save.card_keys
local GameModeChange = require "lib/game_mode_change"
-- the match slot declaration whose `source` names the slot rules and the two tables
local EXTRA_SLOT_TYPE = "VRFW.Character.ExtraSlot"
local SLOT_ID = "spirit_mix"
local SLOT_KEY = "VictoryRoadDeluxe." .. SLOT_ID
local TRANSFORM_TYPE = "VRFW.Transform"
-- An armour has this aura type; it stands for the keshin it comes from.
local ARMOUR_TYPE = 1

-- what a move is to the two slots: the command answer of each kind
local KIND = { spirit = 0, mix = 1, armour = 2, create = 3 }
local KIND_NONE = -1
local CARRIER = { fusion = 1, change = 2 }
-- the codes of the SET commands
local CODE = { ok = 0, refused = 1, not_written = 2, in_other_slot = 3 }
-- the other slot of each slot
local OTHER_SLOT = { spirit = "mix", mix = "spirit" }

-- The slot rules from the declarations: the aura types of each slot, the two table names, the carriers and the create entries.
local function read_rules()
  local r = { spirit = {}, mix = {}, carriers = {}, create = {}, create_flag = "", swap = nil, spirit_table = "", mix_table = "" }
  local ok, files = pcall(VRFW.files.declarations, EXTRA_SLOT_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local d = type(f.data) == "table" and f.data or {}
    for _, list in ipairs({ d.add or {}, d.edit or {} }) do
      for _, s in ipairs(list) do
        local mine = type(s) == "table" and (s.id == SLOT_KEY or (s.id == SLOT_ID and f.mod == "VictoryRoadDeluxe"))
        if mine and type(s.source) == "table" then
          for _, t in ipairs(s.source.types or {}) do r.spirit[VRFW.aura_type(t)] = true end
          for _, t in ipairs(s.source.mix_types or {}) do r.mix[VRFW.aura_type(t)] = true end
          r.spirit_table = tostring(s.source.spirit_table or r.spirit_table)
          r.mix_table = tostring(s.source.mix_table or r.mix_table)
        end
        if mine and type(s.fusion) == "table" and type(s.fusion.carrier) == "string" then
          r.carriers[u32(VRFW.crc32(s.fusion.carrier))] = "fusion"
        end
        if mine and type(s.swap) == "table" and type(s.swap.carriers) == "string" then
          r.swap = { carriers = s.swap.carriers, cooldown_s = tonumber(s.swap.cooldown_s) or 0, change_table = tostring(s.swap.change_table or "") }
          for k = 0, (tonumber(s.swap.count) or 0) - 1 do
            r.carriers[u32(VRFW.crc32((s.swap.carriers:gsub("{k}", tostring(k)))))] = "change"
          end
        end
      end
    end
  end
  -- the pickers' create entries ([ability_list] create of the transform files) open a creation flow and are never stored
  local okt, transforms = pcall(VRFW.files.declarations, TRANSFORM_TYPE)
  for _, f in ipairs(okt and type(transforms) == "table" and transforms or {}) do
    local list = type(f.data) == "table" and type(f.data.ability_list) == "table" and f.data.ability_list or {}
    for _, name in ipairs(type(list.create) == "table" and list.create or {}) do
      if type(name) == "string" then r.create[u32(VRFW.crc32(name))] = true end
    end
    -- the UI flag a picker sets to list the create entries (a later mod wins, as in the framework)
    if type(list.create_flag) == "string" and list.create_flag ~= "" then r.create_flag = list.create_flag end
  end
  if r.spirit_table == "" or r.mix_table == "" then
    warn(string.format("%s declares no spirit_table / mix_table: the match reads no Spirit or Mix slot", SLOT_KEY))
  end
  return r
end

local RULES = nil
local function rules()
  if not RULES then RULES = VRFW.derived("spirit_slot_rules", nil, read_rules) end
  return RULES
end
-- The rules come from the mods' files only, so they are read while the script loads, never in a slot load on the game
-- thread; the files do not change while the game runs, so a game reset keeps them.
rules()

local AURA_TYPE = {}
local function aura_type(id)
  if id == 0 then return nil end
  local known = AURA_TYPE[id]
  if known == nil then
    local ok, t = pcall(VRFW.extra_slot.aura_type, id)
    known = ok and type(t) == "number" and t or false
    AURA_TYPE[id] = known
  end
  return known or nil
end

-- The kind of move `id` ("spirit", "mix", "armour" with its keshin, "create") or nil.
local function kind_of(id)
  local r = rules()
  if r.create[id] then return "create" end
  if r.carriers[id] then return "mix" end
  local t = aura_type(id)
  if t == nil then return nil end
  if r.mix[t] then return "mix" end
  if r.spirit[t] then return "spirit" end
  if t == ARMOUR_TYPE then
    local ok, keshin = pcall(VRFW.form.spirit_of, id)
    return "armour", ok and u32(keshin or 0) or 0
  end
  return nil
end

-- The saved card a handle stands for: a match copy (a screen opened in a match) reads and writes its owner's slots.
local function saved_card(card) return VRFW.card_moves.book.saved_handle(u32(card or 0)) end

-- The store key of saved card `card`: its card id (docs/framework/card-id.md); nil for a card without one.
local function card_key(card) return Keys.of(u32(card)) end

-- A stored row's move (8 hex digits); nil for none.
local function decode_row(v)
  local id = u32(tonumber(tostring(v), 16) or 0)
  return id ~= 0 and id or nil
end

local function decode_map(map)
  local out = {}
  for k, v in pairs(type(map) == "table" and map or {}) do
    local id = decode_row(v)
    if id ~= nil and type(k) == "string" then out[k] = id end
  end
  return out
end

local function encode_map(map)
  local out = {}
  for k, id in pairs(map) do out[k] = string.format("%08X", id) end
  return out
end

-- The chara_param id a card id names ("<param 8 hex>:<get order>"); nil for a personal avatar's.
local function param_of_key(key) return tonumber(key:match("^(%x+):") or "", 16) end

-- Puts the game's mode change of each card of `club` (handle -> card id) on its empty Mix row (owner 2026-12-15: the
-- players recruited before their cards had it back); a row that holds a move is left alone. Answers how many it filled,
-- nil while the game's tables cannot be read.
local function fill_mode_changes(mix, spirit, club)
  local filled = 0
  for _, key in pairs(club) do
    local param = decode_row(mix[key]) == nil and param_of_key(key) or nil
    if param then
      local move = GameModeChange.of(param)
      if move == nil then return nil end
      if move ~= 0 and decode_row(spirit[key]) ~= move then
        mix[key] = string.format("%08X", move)
        filled = filled + 1
      end
    end
  end
  return filled
end

-- Version 1 keyed the cards by handle: each row moves to its card id; a row of a handle the slot no longer knows is kept
-- in `orphans`, never dropped. Version 2 takes the mode changes of fill_mode_changes: the version the file has then is
-- what keeps the fill from running again, so a Mix row emptied later stays empty.
local function migrate(v, slot)
  local from = tonumber(v.version)
  if from ~= 1 and from ~= 2 then return nil, "version " .. tostring(v.version) .. " is unknown" end
  local club, why = Keys.club()
  if not club then
    info(string.format("slot %s: %s version %d waits for the slot's cards (%s)", tostring(slot), STORE_FILE, from, tostring(why)))
    return nil, "waiting"
  end
  local out = { version = STORE_VERSION, spirit = v.spirit, mix = v.mix, orphans = v.orphans }
  if from == 1 then
    out.orphans = { spirit = {}, mix = {} }
    for _, kind in ipairs({ "spirit", "mix" }) do
      local moved, lost
      out[kind], moved, lost = Keys.rekey(v[kind], club, out.orphans[kind])
      info(string.format("slot %s: %s version 1: %s rows: %d keyed by card id, %d kept as orphans", tostring(slot),
        STORE_FILE, kind, moved, lost))
    end
  end
  out.spirit = type(out.spirit) == "table" and out.spirit or {}
  out.mix = type(out.mix) == "table" and out.mix or {}
  local filled = fill_mode_changes(out.mix, out.spirit, club)
  if filled == nil then
    info(string.format("slot %s: %s version %d waits for the game's mode changes", tostring(slot), STORE_FILE, from))
    return nil, "waiting"
  end
  info(string.format("slot %s: %s version %d -> %d: %d empty Mix row(s) take the game's mode change of the card",
    tostring(slot), STORE_FILE, from, STORE_VERSION, filled))
  return out
end

local function decode_orphans(o)
  o = type(o) == "table" and o or {}
  return { spirit = type(o.spirit) == "table" and o.spirit or {}, mix = type(o.mix) == "table" and o.mix or {} }
end

local STORE = VRFW.save.doc.new(STORE_FILE, {
  log = "spirit slots",
  version = STORE_VERSION,
  card_keys = true,
  migrate = migrate,
  orphans = function(st) return { { st.spirit, st.orphans.spirit, decode_row }, { st.mix, st.orphans.mix, decode_row } } end,
  default = function() return { version = STORE_VERSION, spirit = {}, mix = {}, orphans = decode_orphans(nil) } end,
  decode = function(v)
    return { version = STORE_VERSION, spirit = decode_map(v.spirit), mix = decode_map(v.mix), orphans = decode_orphans(v.orphans) }
  end,
  encode = function(st)
    return { version = STORE_VERSION, spirit = encode_map(st.spirit), mix = encode_map(st.mix), orphans = st.orphans }
  end,
})

local function store(slot)
  return (STORE:get(slot))
end

-- Empties the two native tables the match slot reads.
local function clear_tables()
  local r = rules()
  for _, table_name in ipairs({ r.spirit_table, r.mix_table }) do
    if table_name ~= "" then pcall(VRFW.native.table_clear, table_name) end
  end
end

-- What each other copy of a repeated player (a shadow record, docs/framework/shadow-records.md) has in his slots:
-- { [handle] = { made, spirit, mix } }. His build is put on him again whenever his record is made (a load), so it is
-- never stored.
local COPIES = {}

--- The slots of the shadow record `card` ({ made, spirit, mix, change = the change mode's pair }); nil for any other card.
function Slots.CopyRow(card)
  local made = VRFW.shadows.made(card)
  if made == nil then
    COPIES[card] = nil
    return nil
  end
  local row = COPIES[card]
  if row == nil or row.made ~= made then
    row = { made = made }
    COPIES[card] = row
  end
  return row
end

--- Every live shadow record that has slots: { [handle] = Slots.CopyRow }.
function Slots.CopyRows()
  local out = {}
  for handle, row in pairs(COPIES) do
    if VRFW.shadows.made(handle) == row.made then out[handle] = row end
  end
  return out
end

-- Publishes every stored slot of the active save slot into the two native tables the match slot reads, each card at the
-- handle it holds now (a boxed or gone card is left out); nothing while the cards in memory are another slot's.
local function publish()
  clear_tables()
  if not Keys.ready() then return end
  local r, st = rules(), store()
  local cards = {}
  for _, map in ipairs({ st.spirit, st.mix }) do
    for k in pairs(map) do cards[k] = true end
  end
  local live = Keys.handles_of(cards)
  for slot, table_name in pairs({ spirit = r.spirit_table, mix = r.mix_table }) do
    if table_name ~= "" then
      for k, id in pairs(st[slot]) do
        if live[k] then pcall(VRFW.native.table_set, table_name, live[k], id) end
      end
      for handle, row in pairs(Slots.CopyRows()) do
        if row[slot] then pcall(VRFW.native.table_set, table_name, handle, row[slot]) end
      end
    end
  end
end

-- True when both slots take move `id` (its aura type is in `types` and in `mix_types`: an awakening).
local function fits_both(id)
  local r, t = rules(), aura_type(id)
  return t ~= nil and r.spirit[t] == true and r.mix[t] == true and not r.carriers[id] and not r.create[id]
end

-- True when slot `slot` takes move `id`.
local function fits(slot, id)
  return kind_of(id) == slot or fits_both(id)
end

-- Who may hold each game Mix-Max / mode change row (the framework's owner rule: { owners, cards }, false = anyone),
-- read once per row.
local ROW_OWNERS = {}
local function row_owners(id)
  local known = ROW_OWNERS[id]
  if known == nil then
    local ok, o = pcall(VRFW.miximax.call, { op = "item_owners", aura = id })
    known = ok and type(o) == "table" and o or false
    ROW_OWNERS[id] = known
  end
  return known or nil
end

-- True when character `chara` or card `param` is among the row's owners or listed cards (`person`: compared by person,
-- every version of one character counting as him).
local function among_owners(o, chara, param, person)
  local Pairing = VictoryRoadDeluxe.Pairing
  local function same(other) return person and VRFW.persons.of_character(other) == person or other == chara end
  for _, x in ipairs(o.cards or {}) do
    if u32(x) == param or (person and same(Pairing.CharacterOf(x))) then return true end
  end
  for _, x in ipairs(o.owners or {}) do
    if same(u32(x)) then return true end
  end
  return false
end

-- True when card `card` (saved or not: the album, scout and rival screens ask too) may hold premade row `id`: a row
-- the game gives no owners is anyone's; else his character is an owner or his card is listed, and with the pairing
-- system's premade_any_version rule any version of them fits too (the original mod's rule).
local function premade_fits(card, id)
  local o = row_owners(id)
  if not o then return true end
  local Pairing = VictoryRoadDeluxe.Pairing
  local c = Pairing.AnyCard(card)
  if not c then return false end
  if among_owners(o, c.chara, c.param, nil) then return true end
  local system = Pairing.SystemOfAuraType(aura_type(id))
  if not system or Pairing.Rules(system).premade_any_version ~= true then return false end
  return among_owners(o, c.chara, c.param, VRFW.persons.of_character(c.chara))
end

-- The command game row `id` becomes for saved card `card` (one game item serves several players, each with his own
-- row and look); `id` itself when the row has no change for him.
local function own_row(card, id)
  local ok, row = pcall(VRFW.miximax.call, { op = "item_row", aura = id, hdl = card })
  row = ok and u32(row or 0) or 0
  if row == 0 or row == id or kind_of(row) ~= "mix" then return id end
  info(string.format("mix slot of %s: item %s is %s for this card", hex(card), hex(id), hex(row)))
  return row
end

-- The move slot `slot` of saved card `card` holds in save slot `save_slot` (the active one when nil; a match copy reads
-- its owner's); 0 when empty or no longer that slot's kind (an aura of a mod that is not installed stays stored and shows
-- again with its mod).
local function get(slot, card, save_slot)
  card = saved_card(card)
  local copy = Slots.CopyRow(card)
  local key = copy == nil and card_key(card) or nil
  local id = copy ~= nil and copy[slot] or key and store(save_slot)[slot][key] or 0
  return fits(slot, id) and id or 0
end

-- Writes move `id` (0 = empty) into slot `slot` of saved card `card`: ok, code.
local function set(slot, card, id)
  card = saved_card(card)
  if card == 0 then return false, CODE.refused end
  if id ~= 0 and not fits(slot, id) then
    info(string.format("%s slot of %s: %s refused: not a %s move", slot, hex(card), hex(id), slot))
    return false, CODE.refused
  end
  -- the same move never fills both slots of one player (a move both slots take)
  if id ~= 0 and get(OTHER_SLOT[slot], card) == id then
    info(string.format("%s slot of %s: %s refused: his %s slot holds it", slot, hex(card), hex(id), OTHER_SLOT[slot]))
    return false, CODE.in_other_slot
  end
  local copy = Slots.CopyRow(card)
  local st, key = store(), card_key(card)
  if not key then
    info(string.format("%s slot of %s: refused: the card has no card id", slot, hex(card)))
    return false, CODE.refused
  end
  local map = copy or st[slot]
  if copy ~= nil then key = slot end
  local old = map[key] or 0
  map[key] = id ~= 0 and id or nil
  local ok, why = true, nil
  if copy == nil then ok, why = STORE:put(st, nil, true) end
  if not ok then
    map[key] = old ~= 0 and old or nil
    warn(string.format("%s slot of %s not saved (%s)", slot, hex(card), tostring(why)))
    return false, CODE.not_written
  end
  local table_name = rules()[slot .. "_table"]
  if id ~= 0 and table_name ~= "" then
    pcall(VRFW.native.table_set, table_name, card, id)
  elseif id == 0 then
    publish()
  end
  info(string.format("%s slot of %s: %s -> %s", slot, hex(card), hex(old), hex(id)))
  return true, CODE.ok
end

--- The kind of move `id` to the two slots: kind (0 Spirit, 1 Mix, 2 armour, 3 create entry, -1 none), its keshin, its
--- carrier, and 1 when both slots take it (kind is then 0: a picker lists it for the Spirit and for the Mix slot).
function Slots.SlotOf(id)
  id = u32(id or 0)
  local what, keshin = kind_of(id)
  return KIND[what] or KIND_NONE, keshin or 0, CARRIER[rules().carriers[id]] or 0, fits_both(id) and 1 or 0
end

--- The move slot `slot` ("spirit" or "mix") stores for move `id`, or nil and the reason ("create": a picker create
--- entry, "type": not that slot's kind). An armour stands for its keshin in the Spirit slot.
function Slots.Accepts(slot, id)
  id = u32(id or 0)
  local what, keshin = kind_of(id)
  if what == "create" then return nil, "create" end
  if fits(slot, id) then return id end
  if slot == "spirit" and what == "armour" and (keshin or 0) ~= 0 then return keshin end
  return nil, "type"
end

--- The move slot `slot` stores for move `id` on card `card` (saved or not), or nil and the reason: Accepts' reasons
--- ("create": a create entry, whose flow answers itself whether a partner exists) and "not_owner" (a premade miximax or
--- mode change of another character, or an awakening that needs an ideal miximax on a player without one:
--- ideal_miximax.lua). It reads only this card, its fusions and the move, never the other saved players.
function Slots.AcceptsFor(slot, card, id)
  card, id = u32(card or 0), u32(id or 0)
  local stored, why = Slots.Accepts(slot, id)
  if not stored then return nil, why end
  if kind_of(stored) == "mix" and not rules().carriers[stored] and not premade_fits(card, stored) then
    return nil, "not_owner"
  end
  local Ideal = VictoryRoadDeluxe.IdealMiximax
  if Ideal and Ideal.Needs(stored) and not Ideal.Fits(card) then return nil, "not_owner" end
  return stored
end

--- The create entries of the pickers ([ability_list] create and create_flag of the transform files): the UI flag a
--- picker sets to list them (its crc32, 0 = none), n, then their ids.
function Slots.CreateEntries()
  local r, out = rules(), {}
  for id in pairs(r.create) do out[#out + 1] = id end
  table.sort(out)
  return r.create_flag ~= "" and u32(VRFW.crc32(r.create_flag)) or 0, #out, table.unpack(out)
end

--- The first move of `moves` (a list) slot `slot` accepts, as that slot stores it; 0 when none.
function Slots.FirstAccepted(slot, moves)
  for _, m in ipairs(type(moves) == "table" and moves or {}) do
    local stored = Slots.Accepts(slot, m)
    if stored then return stored end
  end
  return 0
end

--- The move slot `slot` ("spirit" or "mix") of saved card `card` holds (0 = empty).
function Slots.Get(slot, card) return get(slot, u32(card or 0)) end

--- Every stored row of the active save slot's bank cards: { spirit = { [handle hex] = move }, mix = { … } } (the moves
--- each row still takes, each card at the handle it holds now), for the skill board's count of the copies in use.
function Slots.Rows()
  local st, out = store(), { spirit = {}, mix = {} }
  local cards = {}
  for _, map in ipairs({ st.spirit, st.mix }) do
    for k in pairs(map) do cards[k] = true end
  end
  local live = Keys.handles_of(cards)
  for slot, map in pairs(out) do
    for key, id in pairs(st[slot]) do
      if live[key] and fits(slot, id) then map[string.format("%08X", live[key])] = id end
    end
  end
  return out
end

--- The character of the saved player who carries move `id` in his Spirit or Mix slot and his card handle (0, 0 = nobody):
--- the «Habilidades» screen's Awakening model and its look's element. Several carry it: the one at the lowest card
--- handle, so the answer stays the same.
function Slots.Holder(id)
  id = u32(id or 0)
  if id == 0 then return 0, 0 end
  -- only the rows holding the move are resolved to their card's handle now (a boxed or gone card has none)
  local st, best = store(), nil
  for _, slot in ipairs({ "spirit", "mix" }) do
    if fits(slot, id) then
      for key, stored in pairs(st[slot]) do
        local hdl = stored == id and Keys.handle(key) or nil
        if hdl and (best == nil or u32(hdl) < best) then best = u32(hdl) end
      end
    end
  end
  local card = best and VictoryRoadDeluxe.Pairing.Card(best) or nil
  if card == nil then return 0, 0 end
  return card.chara or 0, best
end

--- The armour the «Habilidades» Keshin tab shows for keshin move `id` on Y (owner 2026-12-07): the armour the player
--- who carries the keshin in his Spirit or Mix slot wears for it (VRFW.form.armour_for, as the match picks it), else
--- the keshin's first armour; answers that armour move and its card (the armoured variant card), 0, 0 when the keshin
--- has no armour.
function Slots.Armour(id)
  id = u32(id or 0)
  if id == 0 then return 0, 0 end
  if not VRFW.auras.load() then return 0, 0 end
  local armour = VRFW.auras.armours_of(id)[1]
  if armour == nil then return 0, 0 end
  local _, hdl = Slots.Holder(id)
  local card = hdl ~= 0 and VictoryRoadDeluxe.Pairing.Card(hdl) or nil
  if card ~= nil then
    local ok, worn = pcall(VRFW.form.armour_for, id, card.param)
    worn = ok and u32(worn or 0) or 0
    if worn ~= 0 then armour = worn end
  end
  local row = VRFW.auras.row(armour)
  return armour, row and row.card or 0
end

--- Writes slot `slot` ("spirit" or "mix") of saved card `card` (move or 0): ok, reason ("" ok, AcceptsFor's reasons,
--- "not_written", "in_other_slot"). An armour is stored as its keshin; a game Mix-Max / mode change item as this card's
--- own row of it.
function Slots.Put(slot, card, id)
  card = saved_card(card)
  local stored = u32(id or 0)
  if stored ~= 0 then
    local why
    stored, why = Slots.AcceptsFor(slot, card, stored)
    if not stored then return false, why end
    if slot == "mix" then stored = own_row(u32(card or 0), stored) end
  end
  local ok, code = set(slot, u32(card or 0), stored)
  if ok then return true, "" end
  for word, value in pairs(CODE) do
    if value == code then return false, word == "refused" and "type" or word end
  end
  return false, "type"
end

--- The Spirit slot move of saved card `card` (0 = empty).
function Slots.SpiritGet(card) return get("spirit", u32(card or 0)) end

--- Writes the Spirit slot of saved card `card` (move or 0): ok, code (0 ok, 1 not a Spirit move, 2 not written, 3 his Mix slot holds it).
function Slots.SpiritSet(card, id) return set("spirit", u32(card or 0), u32(id or 0)) end

--- The Mix slot move of saved card `card` in save slot `save_slot` (the active one when nil; 0 = empty).
function Slots.MixGet(card, save_slot) return get("mix", u32(card or 0), save_slot) end

--- Writes the Mix slot of saved card `card` (move or 0): ok, code (0 ok, 1 not a Mix move, 2 not written, 3 his Spirit slot holds it).
function Slots.MixSet(card, id) return set("mix", u32(card or 0), u32(id or 0)) end

--- The carrier kind of the Mix slot of saved card `card`: "fusion", "change" or nil.
function Slots.MixCarrier(card)
  return rules().carriers[Slots.MixGet(card)]
end

--- The match slot key of the Spirit and Mix slots (`<mod>.<name>`), for its match events.
Slots.SLOT_KEY = SLOT_KEY
--- The declaration type of the transformation files.
Slots.TRANSFORM_TYPE = TRANSFORM_TYPE

--- The miximax carrier the Mix slot holds for a stored fusion ([fusion] carrier), 0 when none is declared.
function Slots.FusionCarrier()
  for id, kind in pairs(rules().carriers) do
    if kind == "fusion" then return id end
  end
  return 0
end

--- The change mode swap rule of the Mix slot ({ carriers, cooldown_s, change_table }), nil when none is declared.
function Slots.Swap()
  return rules().swap
end

--- True unless the Mix slot of saved card `card` holds a change mode (a change swaps the stats instead of adding them).
function Slots.MixAddsStats(card)
  return Slots.MixCarrier(card) ~= "change"
end

-- Every move the file of save slot `slot` stores in a Spirit or Mix row (orphans included): the rows' moves need no card,
-- so a file whose migration waits for the slot's cards is read as it is.
local function stored_moves(slot)
  local st, owned = store(slot), {}
  if STORE:is_waiting(slot) then
    local text = VRFW.save.doc.read_text(STORE_FILE, slot)
    local ok, raw = pcall(VRFW.json.decode, text or "")
    st = ok and type(raw) == "table" and { spirit = decode_map(raw.spirit), mix = decode_map(raw.mix) } or { spirit = {}, mix = {} }
  end
  for _, map in ipairs({ st.spirit, st.mix, decode_map(st.orphans and st.orphans.spirit), decode_map(st.orphans and st.orphans.mix) }) do
    for _, id in pairs(map) do owned[#owned + 1] = id end
  end
  return owned
end

-- A slot load empties the two tables before the game reads the file (the previous slot's rows never reach its matches);
-- they are published once the game applied the save (its cards are in memory then) and at the boot's after-load event;
-- a game reset forgets the aura types and the row owners it read.
VRFW.on("save:loaded:post", function()
  publish()
  return nil
end)
VRFW.on("save:slot_load", function(ev)
  if ev and ev.after_load then publish() else clear_tables() end
  -- the first load of a slot without an earned record (VRFW.earned.seeding): the stored Spirit and Mix moves count as
  -- earned, so their shop rows are not locked (Content/Items/Shops/Locks/earned_rows.toml)
  local slot = ev and tonumber(ev.slot) or nil
  if VRFW.earned.seeding(slot) then
    local owned = stored_moves(slot)
    info(string.format("earned record seed: %d stored Spirit / Mix move(s), %d new", #owned, VRFW.earned.seed(owned)))
  end
end)
VRFW.on("game:reset", function()
  AURA_TYPE, ROW_OWNERS = {}, {}
end)

--- The [exports] function SpiritSlots.Share(card) ([[VRFW.Share.MemberInfo]] of Features/Spirit/ShareMemberInfo/spirit_slots.toml):
--- the Spirit and Mix slot moves of owned card `card`, { spirit, mix } (VRFW.share.id_ref, 0 = empty); nil when both are empty.
function Slots.Share(card)
  local spirit, mix = get("spirit", u32(card or 0)), get("mix", u32(card or 0))
  if spirit == 0 and mix == 0 then return nil end
  return { spirit = VRFW.share.id_ref("move", spirit), mix = VRFW.share.id_ref("move", mix) }
end
