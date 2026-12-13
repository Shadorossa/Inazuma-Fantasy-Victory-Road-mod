-- vrfw: library = true
-- Miximax in the Mix slot: the player picks a base and a partner card; the framework's miximax store keeps the fusion
-- and builds the look from the palettes (a prebuilt pair wins); this script checks the pair, gives the stat transfer
-- in the match and answers the create screens and the scene.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Miximax = VictoryRoadDeluxe.Miximax or {}
local SYSTEM = "miximax"
-- the signal of a miximax made with the create option (its fusion stored): counted by the achievements
local CREATED_SIGNAL = "VictoryRoadDeluxe.miximax_created"
local StatTransfer = require "lib/miximax_stat_transfer"
local Scene = require "lib/miximax_scene"
local SCENE_JOB = "miximax.scene_load"   -- the first slot load's serve of the scene lists (VRFW.job)
local Learnable = require "lib/miximax_learnable"

local Id = VRFW.ids
local u32 = Id.unsigned

local hex = Id.hex_text
local info, warn = VRFW.logger("miximax")

local function mx(op)
  local ok, r = pcall(VRFW.miximax.call, op)
  if ok then return r end
  return nil
end

-- the fusion store { version, fusions = { … } } of save slot `slot` (the active one when nil)
local function store(slot)
  local s = mx { op = "store", slot = slot }
  if type(s) == "table" and type(s[2]) == "table" then return s[2] end
  return { version = 1, fusions = {} }
end

local function pairs_of(fusions)
  local out = {}
  for i, f in ipairs(type(fusions) == "table" and fusions or {}) do
    out[i] = { base = u32(f.base_hdl), partner = u32(f.partner_hdl), partner_chara = u32(f.partner_chara) }
  end
  return out
end

--- Every stored fusion as { base, partner, partner_chara } (the partner card's handle and character when the pair was made).
function VictoryRoadDeluxe.Miximax.Pairs()
  return pairs_of(store().fusions)
end

-- True while base card `base`'s Mix slot holds the fusion carrier (the partner locks own the rule).
local function held(base)
  return VictoryRoadDeluxe.PartnerLock.Held(SYSTEM, base)
end

local function publish_locks(fusions)
  local list = {}
  for _, f in ipairs(type(fusions) == "table" and fusions or {}) do
    local partner, base = u32(f.partner_hdl), u32(f.base_hdl)
    if partner ~= 0 then list[#list + 1] = { partner, base, tonumber(f.partner_set) or 0 } end
  end
  VictoryRoadDeluxe.PartnerLock.Set(SYSTEM, list)
end

local LAST = {}
function VictoryRoadDeluxe.Miximax.Validity(fusions)
  local codes = VictoryRoadDeluxe.Pairing.Validity(SYSTEM, pairs_of(fusions))
  publish_locks(fusions)
  for i, f in ipairs(type(fusions) == "table" and fusions or {}) do
    local b, v = u32(f.base_hdl), codes[i] or 0
    if LAST[b] ~= v then
      LAST[b] = v
      info(string.format("fusion %s + %s: %s", hex(b), hex(f.partner_hdl), v == 0 and "ON" or ("OFF (code " .. v .. ")")))
    end
  end
  return codes
end

local function without_empty_lists(record)
  local out = {}
  for k, v in pairs(type(record) == "table" and record or {}) do
    if not (type(v) == "table" and next(v) == nil) then out[k] = v end
  end
  return out
end

local CHECK = nil   -- { base, others }

-- the reason of each Set code, in words (one loader.log line per refusal)
local REFUSAL_WORDS = {
  [1] = "the VRFW's miximax look is not running",
  [11] = "the base is not an owned card", [12] = "the partner is not an owned card", [13] = "the base and the partner are the same card",
  [14] = "the base and the partner are the same character", [15] = "the base's rarity may not be fused",
  [16] = "the partner's rarity may not be a partner", [17] = "the partner is already the partner of another player",
  [18] = "the partner is the base of another miximax", [19] = "the base is already the partner of another miximax",
  [20] = "not a retail / declared pair and no mod turns the any-pair generator on",
  [21] = "the framework could not make the fusion record", [22] = "the framework did not store the fusion",
  [23] = "no saved card can be his partner", [24] = "the base's model has no head",
  [25] = "the partner has no move the base may learn",
}
-- The code of a partner refused by the pair rule partner_needs_learned_move, and the text a press on him in the bank shows.
local NO_MOVE_TO_LEARN = 25
local NO_MOVE_TO_LEARN_TEXT = VRFW.crc32("VictoryRoadDeluxe.SkillBoardMixPartnerNoMoves")

local function refused(code, base, partner, detail)
  local words = REFUSAL_WORDS[code] or "unknown reason"
  warn(string.format("set %s + %s refused (code %d): %s%s", hex(base), hex(partner), code, words, detail and (" - " .. detail) or ""))
  return code
end

-- The skill board's read of a player's six moves; the skill board runs in its own VM, so it is reached through VRFW.call_script.
local BOARD_MOVES = "VictoryRoadDeluxe.SkillBoard.Moves"
local BOARD_TEACHERS = "VictoryRoadDeluxe.SkillBoard.Teachers"

local board_moves_failed = false
local function moves_failed(path, why)
  if not board_moves_failed then
    board_moves_failed = true
    warn(string.format("%s failed (%s): every player reads as having no board move", path, tostring(why)))
  end
end

-- the six board moves of saved card `hdl` (the skill board's own: a board not started yet answers the start it will get)
local function board_moves(hdl)
  local ok, moves = pcall(VRFW.call_script, BOARD_MOVES, hdl)
  if not ok then moves_failed(BOARD_MOVES, moves) end
  return ok and type(moves) == "table" and moves or {}
end

-- The cards of `handles` (u32 already) that hold a board move base card `base` may learn by a miximax, as a set
-- ([handle] = true): the skill board answers it where the moves live, in one cross-script call for a bank of any size
-- (a call per card cost a third of a second for a bank of thousands; pulling every card's six moves across to test
-- them here is the work the skill board's VM does at once). A failed call answers no card (logged once).
local function teachers_of(base, handles)
  local ok, list = pcall(VRFW.call_script, BOARD_TEACHERS, base, handles)
  if not ok then moves_failed(BOARD_TEACHERS, list) end
  local set = {}
  for _, h in ipairs(ok and type(list) == "table" and list or {}) do set[u32(h)] = true end
  return set
end

-- What base card `base` may learn by a miximax: his board moves, read once per base.
local function learner(base)
  return Learnable.learner(board_moves(base.hdl))
end

-- Whether saved card `partner` has a board move the learner `who` may learn.
local function has_move_to_learn(who, partner)
  for _, m in ipairs(board_moves(partner)) do
    local move = u32(m)
    if move ~= 0 and Learnable.refusal(who, move) == Learnable.ALLOWED then return true end
  end
  return false
end

-- The pair rule partner_needs_learned_move: the partner must have a move the base may learn.
local function needs_move_to_learn()
  return VictoryRoadDeluxe.Pairing.Rules(SYSTEM).partner_needs_learned_move == true
end

local SLOW_SET_MS = 20

-- the carrier the Mix slot holds while a stored fusion is in use
local function fusion_carrier() return VictoryRoadDeluxe.SpiritSlots.FusionCarrier() end

-- the pair (base, partner) stored as a fusion with the partner moves `move1` / `move2` the player picked (0 = none) from
-- the partner's set `partner_set` (a build slot of his card, worn by the caller while this runs; 0 / nil = his current
-- build, docs/plans/bank-sets.md §5).
function VictoryRoadDeluxe.Miximax.Set(base, partner, move1, move2, partner_set)
  base, partner = u32(base), u32(partner)
  local moves = {}
  for _, m in ipairs({ u32(move1), u32(move2) }) do
    if m ~= 0 then moves[#moves + 1] = m end
  end
  local started = VRFW.now_ms()
  local steps = {}
  local function step(name) steps[#steps + 1] = string.format("%s %d ms", name, VRFW.now_ms() - started) end
  if mx { op = "status" } == nil then return refused(1, base, partner) end
  local st = store()
  step("store")
  local others = {}
  for _, p in ipairs(pairs_of(st.fusions)) do
    if p.base ~= base and held(p.base) then others[#others + 1] = p end
  end
  local code, other = VictoryRoadDeluxe.Pairing.Check(SYSTEM, base, partner, others)
  step("pair check")
  if code ~= 0 then
    return refused(10 + code, base, partner, u32(other) ~= 0 and ("other base " .. hex(other)) or nil)
  end
  local b, p = VictoryRoadDeluxe.Pairing.Card(base), VictoryRoadDeluxe.Pairing.Card(partner)
  step("cards")
  if type(b) ~= "table" or type(p) ~= "table" then
    return refused(type(b) ~= "table" and 11 or 12, base, partner, "no card record")
  end
  if needs_move_to_learn() and not has_move_to_learn(learner(b), partner) then
    return refused(NO_MOVE_TO_LEARN, base, partner)
  end
  if mx { op = "allowed", base_param = b.param, base_chara = b.chara, partner_chara = p.chara } == false then
    return refused(20, base, partner)
  end
  local r = mx { op = "make", base_hdl = base, base_param = b.param, partner_hdl = partner, partner_param = p.param, moves = #moves > 0 and moves or { 0 } }
  step("make")
  if type(r) ~= "table" or type(r.Ok) ~= "table" then
    return refused(21, base, partner, type(r) == "table" and ("framework code " .. tostring(r.Err)) or "no answer")
  end
  local fusion = r.Ok.f or r.Ok
  fusion.partner_set = math.max(0, math.floor(tonumber(partner_set) or 0))
  local w = mx { op = "put", fusion = without_empty_lists(fusion) }
  pcall(Scene.ended, "new fusion")
  step("put")
  if VRFW.now_ms() - started >= SLOW_SET_MS then
    info(string.format("set %s + %s slow: %s", hex(base), hex(partner), table.concat(steps, ", ")))
  end
  if type(w) ~= "table" or w.Err then
    return refused(22, base, partner, type(w) == "table" and ("framework code " .. tostring(w.Err) .. " (5 same card, 7 write error)") or "the framework did not read the record")
  end
  if fusion_carrier() ~= 0 and not VictoryRoadDeluxe.SpiritSlots.MixSet(base, fusion_carrier()) then
    warn(string.format("set %s + %s: the Mix slot refused the miximax carrier: the pair is stored, not held", hex(base), hex(partner)))
  end
  publish_locks(store().fusions)
  CHECK = nil
  local kept = {}
  for _, m in ipairs(type(fusion.moves) == "table" and fusion.moves or {}) do kept[#kept + 1] = hex(m) end
  info(string.format("fusion %s (%s) + %s (%s) stored, partner moves [%s]", hex(base), tostring(fusion.base), hex(partner), tostring(fusion.partner), table.concat(kept, ", ")))
  -- one more miximax made with the create option (scripts: `script:signal:VictoryRoadDeluxe.miximax_created`)
  local sent, why = pcall(VRFW.signal, CREATED_SIGNAL)
  if not sent then warn("signal " .. CREATED_SIGNAL .. " not sent: " .. tostring(why)) end
  return 0
end

local function check_pairs(base)
  if CHECK and CHECK.base == base then return CHECK.others end
  local others = {}
  for _, p in ipairs(pairs_of(store().fusions)) do
    if p.base ~= base and held(p.base) then others[#others + 1] = p end
  end
  CHECK = { base = base, others = others }
  return others
end

-- The Set code of the pair (base, partner) without storing it; `who` is the base's learner when the pair rule
-- partner_needs_learned_move holds (nil = that rule is off).
local function pair_code(base, partner, others, who)
  local code = VictoryRoadDeluxe.Pairing.Check(SYSTEM, base, partner, others)
  if code ~= 0 then return 10 + code end
  local b, p = VictoryRoadDeluxe.Pairing.Card(base), VictoryRoadDeluxe.Pairing.Card(partner)
  if type(b) ~= "table" then return 11 end
  if type(p) ~= "table" then return 12 end
  if who and not has_move_to_learn(who, partner) then return NO_MOVE_TO_LEARN end
  if mx { op = "allowed", base_param = b.param, base_chara = b.chara, partner_chara = p.chara } == false then return 20 end
  return 0
end

-- The base's learner when the pair rule partner_needs_learned_move holds, else nil.
local function learner_of(base)
  local card = needs_move_to_learn() and VictoryRoadDeluxe.Pairing.Card(base) or nil
  return type(card) == "table" and learner(card) or nil
end

-- CMND_VICTORYROADDELUXE_MIXIMAX_CHECK(base, partner) -> code (0 = a miximax can be made).
function VictoryRoadDeluxe.Miximax.Check(base, partner)
  base, partner = u32(base), u32(partner)
  if mx { op = "status" } == nil then return 1 end
  if partner ~= 0 then return pair_code(base, partner, check_pairs(base), learner_of(base)) end
  CHECK = nil
  local card = VictoryRoadDeluxe.Pairing.Card(base)
  if type(card) == "table" and mx { op = "has_head", chara = card.chara } == false then return 24 end
  local others = check_pairs(base)
  local who = learner_of(base)
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle" })
  local first = 12
  for _, handle in ipairs(ok and type(columns) == "table" and columns.handle or {}) do
    local h = u32(handle)
    if h ~= 0 and h ~= base then
      local code = pair_code(base, h, others, who)
      if code == 0 then return 0 end
      -- a refusal of the base himself ends the scan (it is the same for every partner)
      if code == 11 or code == 15 or code == 19 then
        info(string.format("check %s: no miximax (code %d)", hex(base), code))
        return code
      end
      first = code
    end
  end
  info(string.format("check %s: no saved card can be his partner (last code %d)", hex(base), first))
  return 23
end

-- The Set codes that refuse the base himself (the same for every partner).
local BASE_REFUSALS = { [11] = true, [15] = true, [19] = true }

-- The framework's pair rule (a head on both, the pool's pairs) for every character of `charas` in one call:
-- [character] = allowed. An answer that is not a list refuses them all, logged once.
local allowed_many_failed = false
local function framework_allows(b, charas)
  local out = {}
  if #charas == 0 then return out end
  local r = mx { op = "allowed_many", base_param = b.param, base_chara = b.chara, partner_charas = charas }
  if type(r) ~= "table" then
    if not allowed_many_failed then
      allowed_many_failed = true
      warn("the framework does not answer allowed_many: no partner is offered")
    end
    return out
  end
  for i, c in ipairs(charas) do out[c] = r[i] == true end
  return out
end

--- CMND_VICTORYROADDELUXE_MIXIMAX_CANDIDATES(base) -> code, n, allowed, refused: the bank pick of the base's partner
--- in one answer (Pairing.Pick): code 0 when some saved card may be his partner (else the Set code: 1, 11, 15, 19,
--- 23, 24), the allowed handles and the refused ones with a text of their own (no move to learn), packed. The base
--- is read once, the partners come from the club index, the stored pairs are read once into one Pairing.Checker, the
--- framework's rule is asked once for every character, and the skill board answers once which of the cards the pair
--- check lets through can teach the base a move (SkillBoard.Teachers): no game read per partner, and a partner costs a
--- few table reads (a bank of thousands of cards used to cost more than the script's whole budget: owner log 2026-12-01).
--- The refusal order is pair_code's: the pair check, then no move to learn, then the framework's rule.
function VictoryRoadDeluxe.Miximax.Candidates(b)
  local base = u32(b)
  if mx { op = "status" } == nil then return 1, 0, "", "" end
  local card = VictoryRoadDeluxe.Pairing.Card(base)
  if type(card) ~= "table" then return 11, 0, "", "" end
  if mx { op = "has_head", chara = card.chara } == false then return 24, 0, "", "" end
  CHECK = nil
  local checker = VictoryRoadDeluxe.Pairing.Checker(VictoryRoadDeluxe.Pairing.Rules(SYSTEM), card, check_pairs(base))
  local who = learner_of(base)
  -- [handle] = the Set code of the pair with that candidate
  local codes = {}
  local view = VictoryRoadDeluxe.Pairing.CandidateRows(SYSTEM, base, function(p)
    local code = codes[p.hdl]
    return code == 0, code == NO_MOVE_TO_LEARN and NO_MOVE_TO_LEARN_TEXT or nil
  end)
  local rows = VictoryRoadDeluxe.Pairing.Rows(view)
  -- the pair check of every candidate; the ones it lets through have their board moves read when the rule needs them
  local through = {}
  for _, row in ipairs(rows) do
    local check = checker({ hdl = row[1], param = row[2], chara = row[3], rarity = row[6] or 0 })
    local code = check ~= 0 and 10 + check or 0
    if BASE_REFUSALS[code] then
      info(string.format("candidates %s: no miximax (code %d)", hex(base), code))
      return code, 0, "", ""
    end
    codes[row[1]] = code
    if code == 0 and who then through[#through + 1] = row[1] end
  end
  if #through > 0 then
    local teachers = teachers_of(base, through)
    for _, h in ipairs(through) do
      if not teachers[h] then codes[h] = NO_MOVE_TO_LEARN end
    end
  end
  local allows = framework_allows(card, VictoryRoadDeluxe.Pairing.Characters(view))
  for _, row in ipairs(rows) do
    if codes[row[1]] == 0 and allows[row[3]] ~= true then codes[row[1]] = 20 end
  end
  local n, allowed, refused = VictoryRoadDeluxe.Pairing.Pick(view)
  if n == 0 then
    info(string.format("candidates %s: no saved card can be his partner", hex(base)))
    return 23, 0, "", refused
  end
  return 0, n, allowed, refused
end

--- CMND_VICTORYROADDELUXE_MIXIMAX_PARTNER_MOVES(base, partner) -> n, n x (move, refusal): the partner's board rows in
--- row order (the move rows of his player page; an empty row answers 0, 0) and the refusal code of each for the base
--- (lib/miximax_learnable: 0 = he may learn it by a miximax, 1 he has it, 2 a real skill). The partner bank's move step reads it (VRFW.bank_pick spec.moves).
function VictoryRoadDeluxe.Miximax.PartnerMoves(b, p)
  local base, partner = VictoryRoadDeluxe.Pairing.Card(b), u32(p)
  if not base then return 0 end
  local who = learner(base)
  local out = { 0 }
  for _, m in ipairs(board_moves(partner)) do
    local move = u32(m)
    out[#out + 1] = move
    out[#out + 1] = move ~= 0 and Learnable.refusal(who, move) or Learnable.ALLOWED
    out[1] = out[1] + 1
  end
  return table.unpack(out)
end

function VictoryRoadDeluxe.Miximax.Get(base)
  local l = mx { op = "fusion_of", hdl = u32(base) }
  local f = type(l) == "table" and (l.f or l) or nil
  if type(f) ~= "table" then return 0, 0 end
  return u32(f.partner_hdl), u32(f.partner_chara)
end

function VictoryRoadDeluxe.Miximax.Clear(base)
  base = u32(base)
  local was_held = held(base)
  local ok = mx { op = "clear", hdl = base } == true
  if ok and was_held then VictoryRoadDeluxe.SpiritSlots.MixSet(base, 0) end
  publish_locks(store().fusions)
  CHECK = nil
  return ok
end

-- the running fusion record of a card ({ f, overdrive }), nil = none
local function record_of(card)
  local l = mx { op = "fusion_of", hdl = u32(card) }
  if type(l) == "table" and type(l.f) == "table" then return l end
  return nil
end

local function record_or_owner(card)
  if card == 0 then return nil end
  local l = record_of(card)
  if l then return l end
  local owner = VRFW.character.copy_owner(card)
  return owner and record_of(owner) or nil
end

-- The text key that says why a stored fusion is off, by its validity code (pairing.lua PairValidity).
local OFF_TEXT = { [2] = "create_refused_2", [4] = "create_refused_7", [6] = "create_refused_6" }

local function text_of(key)
  local ok, s = pcall(VRFW.text, "VictoryRoadDeluxe." .. key)
  return ok and type(s) == "string" and s or ""
end

-- The stored fusion of a base card, running or off.
local function stored_of(card)
  for _, f in ipairs(store().fusions or {}) do
    if u32(f.base_hdl) == card then return f end
  end
  return nil
end

--- () -> base, partner, base, partner, ... of every stored fusion that names no partner set (made before sets existed,
--- or with his own card) and whose partner is in the bank: the bank moves each onto a new set of the partner
--- (owner 2026-12-02: a miximax never locks his own card; VictoryRoadDeluxe.Miximax.PartnerSetPut).
function VictoryRoadDeluxe.Miximax.Unset()
  local out = {}
  for _, f in ipairs(store().fusions or {}) do
    local partner = u32(f.partner_hdl)
    if partner ~= 0 and (tonumber(f.partner_set) or 0) == 0 then
      out[#out + 1] = u32(f.base_hdl)
      out[#out + 1] = partner
    end
  end
  return table.unpack(out)
end

--- (base, slot) -> true when kept: base card `base`'s fusion now names set `slot` of its partner (the pair's lock).
function VictoryRoadDeluxe.Miximax.PartnerSetPut(base, slot)
  base, slot = u32(base), math.floor(tonumber(slot) or 0)
  local f = stored_of(base)
  if f == nil or slot < 1 then return false end
  f.partner_set = slot
  local w = mx { op = "put", fusion = without_empty_lists(f) }
  if type(w) ~= "table" or w.Err then
    warn(string.format("fusion %s: partner set %d not kept (%s)", hex(base), slot, type(w) == "table" and tostring(w.Err) or "no answer"))
    return false
  end
  publish_locks(store().fusions)
  CHECK = nil
  info(string.format("fusion %s: the lock moved to set %d of partner %s", hex(base), slot, hex(f.partner_hdl)))
  return true
end

-- (card) -> exists, partner param, move 1, move 2, partner chara, best match, partner handle, off reason, inactive label, partner-in-team reason
-- ("" unless the partner plays, with the set the pair locks, in the worn team beside the base: the match gives no fusion
-- then), partner element (0 unknown). The screens ask once per player shown, never per frame.
function VictoryRoadDeluxe.Miximax.FusionGet(card)
  card = u32(card)
  local l = record_or_owner(card)
  local f = l and l.f or stored_of(card)
  if not f then return false, 0, 0, 0, 0, false, 0 end
  local mv = type(f.moves) == "table" and f.moves or {}
  local best = f.best_match == true or (l ~= nil and u32(l.overdrive) ~= 0)
  local code = LAST[u32(f.base_hdl)] or 0
  local off = code ~= 0 and text_of(OFF_TEXT[code] or "create_refused_other") or ""
  local label = VictoryRoadDeluxe.Pairing.PartnerInTeamTexts(SYSTEM)
  local in_team = ""
  if label ~= "" and VictoryRoadDeluxe.Pairing.PartnerSetInTeam(f.base_hdl, f.partner_hdl, f.partner_set) then
    in_team = text_of("pair_partner_set_in_team")
  end
  local okc, partner_card = pcall(VRFW.character.card, u32(f.partner_param))
  local element = okc and type(partner_card) == "table" and tonumber(partner_card.element) or 0
  return true, u32(f.partner_param), u32(mv[1]), u32(mv[2]), u32(f.partner_chara), best, u32(f.partner_hdl),
    off, label ~= "" and label or text_of("pair_inactive_label"), in_team, element
end

--- (card, move) -> the partner card of card `card`'s miximax (his running fusion or his saved owner's, else his stored
--- one, as FusionGet) when that fusion passes him `move`, 0 when it does not: an inherited move keeps the partner's
--- level (hissatsu_levels records.lua level_owner). Asked only for a move his own list and board do not hold.
function VictoryRoadDeluxe.Miximax.MoveLender(card, move)
  card, move = u32(card), u32(move)
  if card == 0 or move == 0 then return 0 end
  local l = record_or_owner(card)
  local f = l and l.f or stored_of(card)
  if not f then return 0 end
  for _, m in ipairs(type(f.moves) == "table" and f.moves or {}) do
    if u32(m) == move then return u32(f.partner_hdl) end
  end
  if u32(f.move or 0) == move then return u32(f.partner_hdl) end
  return 0
end

-- Why the page gains of a base card are none (base -> reason, "" = given): one loader.log line when it changes. The page
-- asks once per player shown (its availability is kept until the page closes), never per frame.
local GAINS_WHY = {}
local function gains_said(card, why)
  if GAINS_WHY[card] ~= why then
    GAINS_WHY[card] = why
    if why ~= "" then info(string.format("page gains %s: none (%s)", hex(card), why)) end
  end
end

function VictoryRoadDeluxe.Miximax.Gains(card)
  card = u32(card)
  if not StatTransfer.Owned() then return false end
  local okm, adds = pcall(VictoryRoadDeluxe.SpiritSlots.MixAddsStats, card)
  if okm and adds == false then gains_said(card, "the Mix slot holds a change mode"); return false end
  local l = record_of(card)
  if not l then gains_said(card, "no running fusion"); return false end
  local mask, g = StatTransfer.Gains(l)
  if not mask then gains_said(card, "partner " .. hex(l.f.partner_hdl) .. ": " .. tostring(g)); return false end
  gains_said(card, "")
  local okp, pe, pe_favoured = pcall(StatTransfer.PeGain, l)
  pe = okp and tonumber(pe) or 0
  return true, mask, g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8], g[9], StatTransfer.Kind(l), pe or 0,
    (okp and pe_favoured == true) and 1 or 0
end

function VictoryRoadDeluxe.Miximax.Preview(base, partner, move, partner_set)
  if not StatTransfer.Owned() then return false end
  base, partner = u32(base), u32(partner)
  local b, p = VictoryRoadDeluxe.Pairing.Card(base), VictoryRoadDeluxe.Pairing.Card(partner)
  if type(b) ~= "table" or type(p) ~= "table" then return false end
  local r = mx { op = "make", base_hdl = base, base_param = b.param, partner_hdl = partner, partner_param = p.param, moves = { u32(move) } }
  local l = type(r) == "table" and type(r.Ok) == "table" and r.Ok or nil
  if not l or type(l.f) ~= "table" then
    info(string.format("preview %s + %s: no fusion record (%s)", hex(base), hex(partner), type(r) == "table" and tostring(r.Err) or "no answer"))
    return false
  end
  l.f.partner_set = math.max(0, math.floor(tonumber(partner_set) or 0))
  local mask, g = StatTransfer.Gains(l)
  if not mask then
    info(string.format("preview %s + %s set %d: no gains (%s)", hex(base), hex(partner), l.f.partner_set, tostring(g)))
    return false
  end
  local okp, pe, pe_favoured = pcall(StatTransfer.PeGain, l)
  pe = okp and tonumber(pe) or 0
  local pe_base = (pe or 0) > 0 and StatTransfer.PeBase(l) or 0
  info(string.format("preview %s + %s set %d move %s: kind %d mask %d, gains %s, PE %d +%d", hex(base), hex(partner),
    l.f.partner_set, hex(move), StatTransfer.Kind(l), mask, table.concat(g, ","), pe_base, pe or 0))
  return true, mask, g[1], g[2], g[3], g[4], g[5], g[6], g[7], g[8], g[9], StatTransfer.Kind(l), pe or 0,
    (okp and pe_favoured == true) and 1 or 0, pe_base
end

local PE_SOURCE = "miximax"
local PE_ON = {}                                     -- actor handle -> PE added this fusion

-- the fusion aura actor `hdl` runs now (0 = none)
local function fused_aura(hdl)
  local ok, players = pcall(VRFW.extra_slot.players)
  local p = ok and type(players) == "table" and players[hdl] or nil
  return type(p) == "table" and u32(p.fusion or 0) or 0
end

-- the stat transfer and the PE of a fusion that starts in the match
local function on_fusion_start(ev)
  local a = ev and ev.actor
  if not a or not a.handle or not StatTransfer.Owned() then return end
  -- the actor's card is a match copy; its saved owner holds the stored pair
  local chara = u32(a.chara or 0)
  local l = record_or_owner(chara)
  -- a stored pair gives its stats only to the miximax it made: a match script's miximax (the story) keeps the game's own
  local aura = fused_aura(a.handle)
  if l and aura ~= 0 and u32(l.f.move or 0) ~= aura then
    info(string.format("match: actor %s chara %s: fusion %s is not his stored pair's %s (retail stats, no PE)", hex(a.handle),
      hex(chara), hex(aura), hex(u32(l.f.move or 0))))
    return
  end
  local mask, g = nil, nil
  if l then mask, g = StatTransfer.Gains(l) end
  if not mask then
    info(string.format("match: actor %s chara %s: fusion stats: no stored pair / partner stats (retail stats, no PE)", hex(a.handle), hex(chara)))
    return
  end
  local gains = {}
  for i = 1, 8 do gains[i] = g[i] or 0 end
  local ok = VRFW.extra_slot.fusion_stats(a.handle, gains)
  local okp, pe = pcall(StatTransfer.PeGain, l)
  pe = okp and math.max(0, math.floor(tonumber(pe) or 0)) or 0
  local pe_given, code = false, nil
  local key = StatTransfer.Rules().pe_resource
  if pe > 0 and key and type(VRFW.resource) == "table" and type(VRFW.resource.set_max_add) == "function" then
    local okc, done, c = pcall(VRFW.resource.set_max_add, key, a.handle, PE_SOURCE, pe)
    pe_given, code = okc and done == true, okc and c or done
    if pe_given then PE_ON[a.handle] = pe end
  end
  info(string.format("match: actor %s chara %s: fusion stats %s (%s, kind %d), max PE +%d (%s)", hex(a.handle), hex(chara),
    table.concat(gains, ","), ok and "given" or "refused", StatTransfer.Kind(l), pe,
    pe == 0 and "none" or (pe_given and "given" or ("not given: " .. tostring(code)))))
end

-- the PE a fusion added goes when it ends
local function on_fusion_end(ev)
  local a = ev and ev.actor
  if not a or not a.handle or not PE_ON[a.handle] then return end
  local pe = PE_ON[a.handle]
  PE_ON[a.handle] = nil
  local okc, done = pcall(VRFW.resource.set_max_add, StatTransfer.Rules().pe_resource, a.handle, PE_SOURCE, 0)
  info(string.format("match: actor %s: fusion over: max PE -%d (%s)", hex(a.handle), pe, (okc and done == true) and "taken off" or "not taken off"))
end

VRFW.on("match:start", function() PE_ON = {} end)

-- CMND_VICTORYROADDELUXE_MIXIMAX_SCENE(base) -> ok, event, map, partnerHdl, finalEvent, effectsOk | false, why
function VictoryRoadDeluxe.Miximax.Scene(b)
  local base = u32(b)
  local l = record_of(base)
  if not l then
    warn(string.format("scene: base %s: no valid fusion for this card", hex(base)))
    return false, "no valid fusion for this card"
  end
  if VRFW.job.running(SCENE_JOB) then VRFW.job.finish(SCENE_JOB) end
  local ok, final, effects = Scene.prepare(base, l.f)
  if not ok then
    warn(string.format("scene: base %s: %s", hex(base), tostring(final)))
    return false, final
  end
  return true, Scene.EVENT, Scene.MAP, u32(l.f.partner_hdl), final, effects
end

-- CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_STATE() -> pending, base, seconds
function VictoryRoadDeluxe.Miximax.SceneState() return Scene.state() end

function VictoryRoadDeluxe.Miximax.SceneEnd(why) Scene.ended(tostring(why or "")) end

-- the fusion events of the Spirit and Mix match slot (spirit.lua loads spirit_slots.lua before this script)
VRFW.on("match:extra_slot:" .. VictoryRoadDeluxe.SpiritSlots.SLOT_KEY .. ":fusion_start", on_fusion_start)
VRFW.on("match:extra_slot:" .. VictoryRoadDeluxe.SpiritSlots.SLOT_KEY .. ":fusion_end", on_fusion_end)

-- The scene lists are served by a job in the frames after the first save slot load (a scene asked before it ends runs
-- its rest first); every load gives the partner locks the fusions of the slot it names in the load's own call, since a
-- slot switch fires its load before the game reads that slot and the active slot is not yet the new one.
local SCENE_SERVED = false
VRFW.on("save:slot_load", function(ev)
  if not SCENE_SERVED then
    SCENE_SERVED = true
    VRFW.job.start(SCENE_JOB, function() pcall(Scene.load) end)
  end
  publish_locks(store(ev and tonumber(ev.slot) or nil).fusions)
end)

--- The [exports] function Miximax.Share(base) ([[VRFW.Share.MemberInfo]] of Features/Spirit/ShareMemberInfo/miximax.toml):
--- the miximax of owned card `base`, { partner = card (VRFW.share.card_ref), partner_chara, move, moves = { partner moves
--- he gains }, since }; nil when he has none.
function VictoryRoadDeluxe.Miximax.Share(base)
  base = u32(base)
  for _, f in ipairs(store().fusions or {}) do
    if u32(f.base_hdl) == base then
      local moves = {}
      for i, m in ipairs(type(f.moves) == "table" and f.moves or {}) do moves[i] = VRFW.share.id_ref("move", m) end
      return { partner = VRFW.share.card_ref(f.partner_card), partner_chara = VRFW.share.id_ref("chara", f.partner_chara),
        move = VRFW.share.id_ref("move", f.move), moves = #moves > 0 and moves or nil, since = f.since }
    end
  end
  return nil
end
