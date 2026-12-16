-- vrfw: library = true
-- The change mode of the Mix slot: a base card has at most one change partner; while his Mix slot holds the change
-- carrier, a press in the match swaps him into the partner card (look, stats, moves) until the next press. The pairs
-- live in the save's `mode_change.json`; the match reads them from the native table the swap declaration names.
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

-- every { partner, base } of the store of save slot `slot` (the active one when nil) whose two cards are in the bank,
-- at the handles they hold now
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
  for _, p in ipairs(pairs_list()) do
    if held(p[2]) then stored[#stored + 1] = { base = p[2], partner = p[1] } end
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
    local bases = load()
    bases[key(base)] = { partner_card = key(partner), partner_param = pc.param, partner_chara = pc.chara,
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
  local bases, k = load(), key(base)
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
  local k = key(base)
  local c = k and load()[k] or nil
  if not c then
    local owner = VRFW.character.copy_owner(base)
    local ok = owner and key(owner) or nil
    c = ok and load()[ok] or nil
  end
  if not c then return false, 0, 0, 0, "", "" end
  local label, in_team = VictoryRoadDeluxe.Pairing.PartnerInTeamTexts(SYSTEM)
  return true, c.partner_param, c.partner_chara, Keys.handle(c.partner_card) or 0, label, in_team
end

-- { [character] = the character of his mode form } from the game's mode change pairs (character/chara_mode_change:
-- card -> card of its mode form), read once: the first pair of each character counts (his cards of every rarity turn
-- into the same character).
local FORMS = nil
local function forms()
  if FORMS then return FORMS end
  FORMS = {}
  local Pairing = VictoryRoadDeluxe.Pairing
  for _, row in ipairs(VRFW.table.rows("character/chara_mode_change")) do
    local from = Pairing.CharacterOf(u32(row[1] or 0))
    local to = Pairing.CharacterOf(u32(row[2] or 0))
    if from ~= 0 and to ~= 0 and FORMS[from] == nil then FORMS[from] = to end
  end
  return FORMS
end

--- (character) -> the character of his mode form (0 = he has none): the «Habilidades» screen's Mode change model.
function Change.Form(chara)
  return forms()[u32(chara or 0)] or 0
end

-- The skill board's read of a player's six moves (its own VM: VRFW.call_script, as miximax.lua reads them).
local BOARD_MOVES = "VictoryRoadDeluxe.SkillBoard.Moves"
-- the most moves a partner's list gives (his six board slots)
local PARTNER_MOVES = 6

--- (character) -> n, move1..moveN: the moves of the change partner of the club's player of `character` (the
--- «Habilidades» Mode change tab's «Supertécnica» box, owner 2026-12-06: «el set de supertécnicas que le da cada
--- jugador»): the first stored pair, by base handle, whose base is that character and whose partner card is still in the
--- bank; his board moves (empty slots left out), at most PARTNER_MOVES. 0 when no player of `character` has a partner.
function Change.PartnerMoves(chara)
  chara = u32(chara or 0)
  if chara == 0 then return 0 end
  local Pairing = VictoryRoadDeluxe.Pairing
  local pairs_list = Change.Pairs()
  table.sort(pairs_list, function(x, y) return x.base < y.base end)
  for _, pair in ipairs(pairs_list) do
    local card = pair.partner ~= 0 and Pairing.Card(pair.base) or nil
    if card and u32(card.chara) == chara then
      local ok, moves = pcall(VRFW.call_script, BOARD_MOVES, pair.partner)
      if not ok or type(moves) ~= "table" then
        warn(string.format("partner moves of %s: %s", hex(pair.partner), tostring(moves)))
        return 0
      end
      local out = {}
      for _, m in ipairs(moves) do
        local move = u32(m)
        if move ~= 0 and #out < PARTNER_MOVES then out[#out + 1] = move end
      end
      return #out, table.unpack(out)
    end
  end
  return 0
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
