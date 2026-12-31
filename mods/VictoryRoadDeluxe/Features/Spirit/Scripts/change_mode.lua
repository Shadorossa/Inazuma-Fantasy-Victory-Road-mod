-- vrfw: library = true
-- The change mode of the Mix slot: a base card has at most one change partner; while his Mix slot holds the change
-- carrier, a press in the match swaps him into the partner card (look, stats, moves) until the next press. The pairs
-- live in the save's `mode_change.json`: the partner of what each card wears now, as the Mix slot store keeps his move. A
-- change mode belongs to a set (owner 2026-12-30): each build names its partner beside its Mix move (Change.Partner, the
-- build codec's `change`). The match reads the pairs from the native table the swap declaration names.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Change = {}
VictoryRoadDeluxe.ChangeMode = Change

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info, warn = VRFW.logger("change mode")

local SYSTEM = "change"
local STORE_FILE = "mode_change.json"
-- version 2 keys the base and the partner by card id (docs/framework/card-id.md)
local STORE_VERSION = 2
local Keys = VRFW.save.card_keys
local CREATE_ROW = "wmc_victoryroaddeluxe_create"
local AURA_TRIGGER = "change_mode_aura"

-- the answers of Create and PartnerOk (the create screen shows a text per code); 10 + n is Pairing.Check's code n
local CODE = { ok = 0, no_base = 31, no_partner = 32, same_character = 33, not_written = 34, miximax_card = 35, mix_slot_refused = 36 }
local PAIR_CHECK_OFFSET = 10
local NO_SWAP = { carriers = "", cooldown_s = 0, change_table = "" }

-- the swap rule of the Mix slot (Characters/ExtraSlots/spirit_mix.toml [swap])
local function swap_decl()
  return VictoryRoadDeluxe.SpiritSlots.Swap() or NO_SWAP
end

local function carrier_id()
  local c = swap_decl().carriers
  if c == "" then return 0 end
  return u32(VRFW.crc32((c:gsub("{k}", "0"))))
end

-- the store of the active save slot: { version, bases = { [base card id] = { partner_card, partner_param, partner_chara,
-- since } }, orphans = { [base handle hex] = version 1 entry } }
local function read_base(b)
  if type(b) ~= "table" or type(b.partner_card) ~= "string" then return nil end
  return { partner_card = b.partner_card, partner_param = u32(b.partner_param), partner_chara = u32(b.partner_chara),
    since = tonumber(b.since) or 0 }
end

-- The one change of a version 1 entry: an older store's list keeps its equipped change, else its first.
local function v1_change(b)
  if type(b) ~= "table" then return nil end
  local list = type(b.changes) == "table" and b.changes or { b }
  local c = list[(tonumber(b.equipped) or 0) + 1] or list[1]
  if type(c) ~= "table" or u32(c.partner_hdl) == 0 then return nil end
  return c
end

-- Version 1 keyed the base by handle and named the partner by handle: both become card ids; an entry whose base or
-- partner the slot no longer knows is kept in `orphans`, never dropped.
local function migrate(v, slot)
  if tonumber(v.version) ~= 1 then return nil, "version " .. tostring(v.version) .. " is unknown" end
  local club, why = Keys.club()
  if not club then
    info(string.format("slot %s: %s version 1 waits for the slot's cards (%s)", tostring(slot), STORE_FILE, tostring(why)))
    return nil, "waiting"
  end
  local out, orphans, moved, lost = {}, {}, 0, 0
  for k, b in pairs(type(v.bases) == "table" and v.bases or {}) do
    local c = v1_change(b)
    local base_id = club[u32(tonumber(tostring(k), 16) or 0)]
    local partner_id = c and club[u32(c.partner_hdl)] or nil
    if base_id and partner_id and out[base_id] == nil then
      out[base_id] = { partner_card = partner_id, partner_param = u32(c.partner_param), partner_chara = u32(c.partner_chara),
        since = tonumber(c.since) or 0 }
      moved = moved + 1
    else
      orphans[tostring(k)] = b
      lost = lost + 1
    end
  end
  info(string.format("slot %s: %s version 1 -> 2: %d pair(s) keyed by card id, %d kept as orphans", tostring(slot),
    STORE_FILE, moved, lost))
  return { version = STORE_VERSION, bases = out, orphans = orphans }
end

local STORE = VRFW.save.doc.new(STORE_FILE, {
  log = "change mode",
  version = STORE_VERSION,
  pretty = true,
  card_keys = true,
  migrate = migrate,
  default = function() return { version = STORE_VERSION, bases = {}, orphans = {} } end,
  decode = function(v)
    if type(v.bases) ~= "table" then return nil, "no bases table" end
    local bases = {}
    for k, b in pairs(v.bases) do bases[tostring(k)] = read_base(b) end
    return { version = STORE_VERSION, bases = bases, orphans = type(v.orphans) == "table" and v.orphans or {} }
  end,
})

-- The bases of save slot `slot` (the active one when nil).
local function load(slot)
  return (STORE:get(slot)).bases
end

-- The store key of base card `base`: its card id; nil for a card without one.
local function key(base) return Keys.of(u32(base)) end

-- a change pair names no set: it holds while what the base wears holds the carrier
local function held(base, slot) return VictoryRoadDeluxe.PartnerLock.Held(SYSTEM, base, nil, slot) end

-- The table and key that hold the change `base` wears: his copy's own slots for a shadow record, else the store by card
-- id; nil for neither. A match copy is his saved owner.
local function place_of(base)
  base = VRFW.card_moves.book.saved_handle(base)
  local copy = VictoryRoadDeluxe.SpiritSlots.CopyRow(base)
  if copy ~= nil then return copy, "change" end
  local k = key(base)
  if k == nil then return nil end
  return load(), k
end

-- every { partner, base } of the store of save slot `slot` (the active one when nil) whose two cards are in the bank,
-- at the handles they hold now, and of the other copies of repeated players
-- the card ids of the bases and partners of `bases` (a set: VRFW.save.card_keys.handles_of reads its keys)
local function pair_cards(bases)
  local ids = {}
  for k, c in pairs(bases) do
    ids[k] = true
    if type(c.partner_card) == "string" then ids[c.partner_card] = true end
  end
  return ids
end

local function pairs_list(slot)
  local bases = load(slot)
  local out, live = {}, Keys.handles_of(pair_cards(bases))
  for k, c in pairs(bases) do
    local base, partner = live[k], live[c.partner_card]
    if base and partner then out[#out + 1] = { partner, base } end
  end
  for copy, row in pairs(VictoryRoadDeluxe.SpiritSlots.CopyRows()) do
    local partner = row.change and Keys.handle(row.change.partner_card)
    if partner then out[#out + 1] = { partner, copy } end
  end
  return out
end

--- Every stored pair whose base is in the bank as { base, partner, partner_chara }: the handles the cards hold now
--- (partner 0 when his card left the bank) and the partner's character when the pair was made.
function Change.Pairs()
  local bases = load()
  local out, live = {}, Keys.handles_of(pair_cards(bases))
  for k, c in pairs(bases) do
    local base = live[k]
    if base then out[#out + 1] = { base = base, partner = live[c.partner_card] or 0, partner_chara = c.partner_chara } end
  end
  return out
end

--- Writes the pairs of save slot `slot` (the active one when nil) the match reads (base -> partner, held pairs only) and
--- gives every pair to the partner locks.
function Change.Publish(slot)
  local tbl = swap_decl().change_table
  if tbl == "" then return end
  pcall(VRFW.native.table_clear, tbl)
  -- the cards in memory are another slot's: nothing to resolve the pairs to yet
  if not Keys.ready() then return end
  local list = pairs_list(slot)
  for _, p in ipairs(list) do
    if held(p[2], slot) then pcall(VRFW.native.table_set, tbl, p[2], p[1]) end
  end
  VictoryRoadDeluxe.PartnerLock.Set(SYSTEM, list)
end

local function save()
  local ok, why = STORE:put(STORE:get(), nil, true)
  Change.Publish()
  if not ok then return false, tostring(why) end
  return true
end

-- What a refusal check reads once: the held change pairs, and whether the set the base wears holds a miximax (its Mix
-- slot is the miximax's: a change there would take its place). A miximax belongs to a set (owner 2026-12-15): a card
-- one of whose other sets is in a miximax, as its base or its partner, is never refused for it.
local function refusal_context(base)
  local stored = {}
  local function card_of(handle) return VRFW.shadows.source(handle) or handle end
  for _, p in ipairs(pairs_list()) do
    -- two copies of one player may share a partner: each set names its own
    if held(p[2]) and (p[2] == base or card_of(p[2]) ~= card_of(base)) then stored[#stored + 1] = { base = p[2], partner = p[1] } end
  end
  local mx_partner = VictoryRoadDeluxe.Miximax.Get(base)
  return { stored = stored, base_in_miximax = u32(mx_partner) ~= 0 }
end

-- 0 when the pair check `code` (Pairing.Check) passed and the set the base wears holds no miximax, else the refusal code
local function refusal_after_check(code, ctx)
  if code ~= 0 then return PAIR_CHECK_OFFSET + code end
  if ctx.base_in_miximax then return CODE.miximax_card end
  return CODE.ok
end

-- 0 when `partner` may become `base`'s change, else the refusal code
local function refusal(base, partner, ctx)
  ctx = ctx or refusal_context(base)
  return refusal_after_check(VictoryRoadDeluxe.Pairing.Check(SYSTEM, base, partner, ctx.stored), ctx)
end

--- () -> cooldown seconds, the create row id, the carrier id.
function Change.On()
  return math.floor(swap_decl().cooldown_s or 0), u32(VRFW.crc32(CREATE_ROW)), carrier_id()
end

--- (base) -> code, n, allowed, refused: the bank pick of the base's change partner in one answer (Pairing.Pick, one
--- card per character): code 0 when some card is allowed, else CODE.no_partner.
function Change.Candidates(b)
  local base = u32(b)
  local ctx = refusal_context(base)
  -- the base, the rules and the stored pairs read once (one Pairing.Checker); each partner is the club index's row (no
  -- game read per partner)
  local refusals = VictoryRoadDeluxe.Pairing.Refusals(SYSTEM)
  local check = VictoryRoadDeluxe.Pairing.Checker(VictoryRoadDeluxe.Pairing.Rules(SYSTEM), VictoryRoadDeluxe.Pairing.Card(base),
    ctx.stored)
  local base_refused = false
  local view = VictoryRoadDeluxe.Pairing.CandidateRows(SYSTEM, base, function(p)
    -- a change pair names no set: the partner's own card (set 0) is checked
    local answer, other = check(p, 0)
    if refusal_after_check(answer, ctx) == CODE.ok then return true end
    if VictoryRoadDeluxe.Pairing.RefusesPartner(answer) then
      refusals.add_check(answer, p.hdl, other)
    elseif not base_refused then
      -- the base himself is refused (the same for every card): one sentence, no card is left to pick
      base_refused = true
      refusals.refuse_base(answer, base, other)
    end
    return false
  end)
  local n, allowed, refused = VictoryRoadDeluxe.Pairing.Pick(SYSTEM, base, view, refusals)
  return n > 0 and CODE.ok or CODE.no_partner, n, allowed, refused
end

--- (base, partner) -> code (0 = stored): stores `partner` as `base`'s one change and puts the carrier in his Mix slot.
function Change.Create(b, p)
  local base, partner = u32(b), u32(p)
  local bc, pc = VictoryRoadDeluxe.Pairing.Card(base), VictoryRoadDeluxe.Pairing.Card(partner)
  local code = CODE.ok
  if not bc or not key(base) then
    code = CODE.no_base
  elseif not pc or not key(partner) then
    code = CODE.no_partner
  elseif bc.chara == pc.chara then
    code = CODE.same_character
  else
    code = refusal(base, partner)
  end
  if code == CODE.ok then
    local bases, k = place_of(base)
    bases[k] = { partner_card = key(partner), partner_param = pc.param, partner_chara = pc.chara,
      since = math.floor(VRFW.time.unix_ms() / 1000) }
    local ok, why = save()
    if not ok then
      warn("create: write failed:", why)
      code = CODE.not_written
    elseif not VictoryRoadDeluxe.SpiritSlots.MixSet(base, carrier_id()) then
      warn(string.format("create: the Mix slot of %s refused the change carrier: the pair is stored, not held", hex(base)))
      code = CODE.mix_slot_refused
    end
    Change.Publish()
  end
  info(string.format("create base %s + partner %s: code %d", hex(base), hex(partner), code))
  return code
end

--- (base) -> ok: forgets `base`'s change and empties his Mix slot when it held the change.
function Change.Clear(b)
  local base = u32(b)
  local bases, k = place_of(base)
  if not k or not bases[k] then return true end
  local was_held = held(base)
  bases[k] = nil
  local ok = save()
  if ok and was_held then VictoryRoadDeluxe.SpiritSlots.MixSet(base, 0) end
  info(string.format("clear base %s: %s", hex(base), tostring(ok)))
  return ok
end

--- (base) -> exists, partnerParam, partnerChara, partnerHdl, inactive label, partner-in-team reason.
function Change.Get(b)
  local base = u32(b)
  local bases, k = place_of(base)
  local c = k and bases[k] or nil
  if not c then return false, 0, 0, 0, "", "" end
  local label, in_team = VictoryRoadDeluxe.Pairing.PartnerInTeamTexts(SYSTEM)
  return true, c.partner_param, c.partner_chara, Keys.handle(c.partner_card) or 0, label, in_team
end

--- (base[, partner card id]) -> the card id of the partner of the change mode `base` wears ("" = none). With an id: makes
--- him that partner (his build is put on him) and answers true; false when his Mix slot holds no change mode, or when
--- the partner left the bank: he has no change partner then. The pair was checked when it was made: the pairs other
--- players wear now are of the team before the switch, or of players of no team, and refuse nothing here.
function Change.Partner(b, id)
  local base = u32(b)
  local bases, k = place_of(base)
  if not k then return id == nil and "" or false end
  local worn = bases[k]
  if id == nil then return worn and held(base) and worn.partner_card or "" end
  if not held(base) then return false end
  if worn and worn.partner_card == id then
    Change.Publish()                                 -- his Mix slot may have held another move since: his row is gone then
    return true
  end
  bases[k] = nil
  local partner = Keys.handle(id)
  local card = partner and VictoryRoadDeluxe.Pairing.Card(partner) or nil
  local code = card and CODE.ok or CODE.no_partner
  if code == CODE.ok then
    bases[k] = { partner_card = id, partner_param = card.param, partner_chara = card.chara,
      since = math.floor(VRFW.time.unix_ms() / 1000) }
  end
  local ok, why = save()
  if not ok then warn(string.format("partner of %s not written: %s", hex(base), tostring(why))) end
  info(string.format("change of base %s with partner %s, from his build: code %d", hex(base), id, code))
  return ok and code == CODE.ok
end

--- (base card id) -> the card id of the change partner stored for that card, nil when none: a build kept before its text
--- named the partner takes it (VictoryRoadDeluxe.RewriteBuild).
function Change.StoredPartner(k)
  local c = load()[tostring(k)]
  return c and c.partner_card or nil
end

--- (move, base) -> the change partner of card `base` when `move` is the change carrier, 0 when he has none in the bank;
--- nil when `move` is another move (a mode change of the game or of a character).
function Change.CarrierPartner(move, base)
  local carrier = carrier_id()
  if carrier == 0 or u32(move or 0) ~= carrier then return nil end
  local _, _, _, partner = Change.Get(base or 0)
  return u32(partner)
end

--- (base, partner) -> ok, code.
function Change.PartnerOk(b, p)
  local code = refusal(u32(b), u32(p))
  return code == CODE.ok, code
end

-- the green aura of the partner form, on and off with the swap of the Mix slot (spirit.lua loads spirit_slots.lua first)
VRFW.on("match:extra_slot:" .. VictoryRoadDeluxe.SpiritSlots.SLOT_KEY .. ":swap_on", function(ev)
  if ev.actor then VRFW.character_effect { trigger = AURA_TRIGGER } end
end)
VRFW.on("match:extra_slot:" .. VictoryRoadDeluxe.SpiritSlots.SLOT_KEY .. ":swap_off", function(ev)
  if ev.actor then VRFW.character_effect { clear = true, trigger = AURA_TRIGGER } end
end)

-- A slot load empties the pairs table before the game reads the file (the previous slot's pairs never reach its
-- matches); the pairs are published once the game applied the save (its cards are in memory then) and at the boot's
-- after-load event.
VRFW.on("save:loaded:post", function()
  Change.Publish()
  return nil
end)
VRFW.on("save:slot_load", function(ev)
  if not ev then return end
  Change.Publish()
end)

--- The [exports] function ChangeMode.Share(base) ([[VRFW.Share.MemberInfo]] of Features/Spirit/ShareMemberInfo/mode_change.toml):
--- the change partner of owned card `base`, { partner = card (VRFW.share.card_ref), partner_chara, since }; nil when he has none.
function Change.Share(b)
  local k = key(b)
  local c = k and load()[k] or nil
  if not c then return nil end
  return { partner = VRFW.share.card_ref(c.partner_card), partner_chara = VRFW.share.id_ref("chara", c.partner_chara), since = c.since }
end

return Change
