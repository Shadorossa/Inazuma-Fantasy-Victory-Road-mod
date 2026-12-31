-- vrfw: library = true
-- Miximax in the Mix slot: the player picks a base and a partner card; the framework's miximax store keeps the fusion
-- and builds the look from the palettes (a prebuilt pair wins); this script checks the pair, gives the stat transfer
-- in the match and answers the create screens and the scene. A miximax belongs to a set on both sides, never to the
-- player himself (owner 2026-12-15): the fusion names the base's set that holds it (`base_set`) and the partner's set it
-- locks (`partner_set`); the framework's store is the one source of «which set is in a miximax and with whom».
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

local function set_number(v) return math.max(0, math.floor(tonumber(v) or 0)) end

local function pairs_of(fusions)
  local out = {}
  for i, f in ipairs(type(fusions) == "table" and fusions or {}) do
    out[i] = { base = u32(f.base_hdl), base_set = set_number(f.base_set), partner = u32(f.partner_hdl),
      partner_set = set_number(f.partner_set), partner_chara = u32(f.partner_chara) }
  end
  return out
end

--- Every stored fusion as { base, base_set, partner, partner_set, partner_chara } (the cards' handles, their sets and
--- the partner's character when the pair was made).
function VictoryRoadDeluxe.Miximax.Pairs()
  return pairs_of(store().fusions)
end

--- The set card `card` plays now (the framework's team loadout: the build a menu dresses him in, else his team slot's
--- in the worn team; 0 = his own card, which holds no miximax).
local function plays(card)
  local ok, set = pcall(VRFW.call_export, "VRFW", "TeamLoadout.Wears", u32(card))
  return ok and set_number(set) or 0
end

-- True while the Mix slot of base card `base`'s set `set` holds the fusion carrier (the partner locks own the rule).
local function held(base, set)
  return set_number(set) > 0 and VictoryRoadDeluxe.PartnerLock.Held(SYSTEM, base, set)
end

local function publish_locks(fusions)
  local list = {}
  for _, p in ipairs(pairs_of(fusions)) do
    if p.partner ~= 0 then list[#list + 1] = { p.partner, p.base, p.partner_set, p.base_set } end
  end
  VictoryRoadDeluxe.PartnerLock.Set(SYSTEM, list)
end

-- the key of a base set in the per-fusion tables
local function base_key(base, set) return u32(base) .. ":" .. set_number(set) end

local LAST = {}
function VictoryRoadDeluxe.Miximax.Validity(fusions)
  local codes = VictoryRoadDeluxe.Pairing.Validity(SYSTEM, pairs_of(fusions))
  publish_locks(fusions)
  for i, f in ipairs(type(fusions) == "table" and fusions or {}) do
    local k, v = base_key(f.base_hdl, f.base_set), codes[i] or 0
    if LAST[k] ~= v then
      LAST[k] = v
      info(string.format("fusion %s set %d + %s set %d: %s", hex(f.base_hdl), set_number(f.base_set), hex(f.partner_hdl),
        set_number(f.partner_set), v == 0 and "ON" or ("OFF (code " .. v .. ")")))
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

local CHECK = nil   -- { key, others }: the stored pairs a base set is checked beside, read once per base set

-- The stored pairs of every other base set (the pairs base card `base`'s set `set` is checked beside): all of them,
-- held or not, the same list VictoryRoadDeluxe.Miximax.Validity runs them by. Until 2026-12-18 only the held pairs
-- (PartnerLock.Held) were checked: a partner set an older pair claimed could be stored again for another base, and
-- that new pair then ran off (partner_claimed; owner log 2026-12-18, Axel's set 1 given to two players).
local function check_pairs(base, set)
  local key = base_key(base, set)
  if CHECK and CHECK.key == key then return CHECK.others end
  local others = {}
  for _, p in ipairs(pairs_of(store().fusions)) do
    if base_key(p.base, p.base_set) ~= key then others[#others + 1] = p end
  end
  CHECK = { key = key, others = others }
  return others
end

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
  [26] = "the base plays his own card: a miximax belongs to a set of his",
  [27] = "the partner's set plays in the active team",
}
-- The code of a pair whose base set is his own card (owner 2026-12-15: never the player himself).
local NO_BASE_SET = 26
-- The code of a partner refused by the pair rule partner_needs_learned_move.
local NO_MOVE_TO_LEARN = 25
-- The code of a partner set refused by the pair rule partner_set_in_team_pickable (it plays in the active team).
local SET_IN_TEAM = 27

local function refused(code, base, partner, detail)
  local words = REFUSAL_WORDS[code] or "unknown reason"
  warn(string.format("set %s + %s refused (code %d): %s%s", hex(base), hex(partner), code, words, detail and (" - " .. detail) or ""))
  return code
end

-- The skill board's read of a player's six moves; the skill board runs in its own VM, so it is reached through VRFW.call_script.
local BOARD_MOVES = "VictoryRoadDeluxe.SkillBoard.Moves"
local BOARD_OPEN_MOVES = "VictoryRoadDeluxe.SkillBoard.MovesAndOpen"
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

-- the board moves of partner `hdl` as rows { move, open }: open = his level has opened the move's slot
local function partner_rows(hdl)
  local ok, r = pcall(VRFW.call_script, BOARD_OPEN_MOVES, hdl)
  if not ok then moves_failed(BOARD_OPEN_MOVES, r) end
  local out = {}
  if ok and type(r) == "table" then
    for slot, m in ipairs(r.moves) do out[slot] = { u32(m), r.open[slot] == true } end
  end
  return out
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

-- Whether saved card `partner` has a board move the learner `who` may learn (on a slot the partner's level has opened).
local function has_move_to_learn(who, partner)
  for _, row in ipairs(partner_rows(partner)) do
    if row[1] ~= 0 and Learnable.refusal(who, row[1], row[2]) == Learnable.ALLOWED then return true end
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
-- build, docs/plans/bank-sets.md §5), held by the base's set `base_set` (nil = the set he plays now; his own card is
-- refused: a miximax belongs to a set, the caller dresses him in one first).
function VictoryRoadDeluxe.Miximax.Set(base, partner, move1, move2, partner_set, base_set)
  base, partner = u32(base), u32(partner)
  partner_set = set_number(partner_set)
  base_set = base_set ~= nil and set_number(base_set) or plays(base)
  local moves = {}
  for _, m in ipairs({ u32(move1), u32(move2) }) do
    if m ~= 0 then moves[#moves + 1] = m end
  end
  local started = VRFW.now_ms()
  local steps = {}
  local function step(name) steps[#steps + 1] = string.format("%s %d ms", name, VRFW.now_ms() - started) end
  if mx { op = "status" } == nil then return refused(1, base, partner) end
  if base_set == 0 then return refused(NO_BASE_SET, base, partner) end
  local others = check_pairs(base, base_set)
  step("store")
  local code, other = VictoryRoadDeluxe.Pairing.Check(SYSTEM, base, partner, others, base_set, partner_set)
  step("pair check")
  if code ~= 0 then
    return refused(10 + code, base, partner, u32(other) ~= 0 and ("other base " .. hex(other)) or nil)
  end
  local b, p = VictoryRoadDeluxe.Pairing.Card(base), VictoryRoadDeluxe.Pairing.Card(partner)
  step("cards")
  if type(b) ~= "table" or type(p) ~= "table" then
    return refused(type(b) ~= "table" and 11 or 12, base, partner, "no card record")
  end
  if VictoryRoadDeluxe.Pairing.TeamSetRefused(SYSTEM, partner, partner_set) then
    return refused(SET_IN_TEAM, base, partner, "set " .. partner_set)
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
  fusion.base_set, fusion.partner_set = base_set, partner_set
  local w = mx { op = "put", fusion = without_empty_lists(fusion) }
  pcall(Scene.ended, "new fusion")
  step("put")
  if VRFW.now_ms() - started >= SLOW_SET_MS then
    info(string.format("set %s + %s slow: %s", hex(base), hex(partner), table.concat(steps, ", ")))
  end
  if type(w) ~= "table" or w.Err then
    return refused(22, base, partner, type(w) == "table" and ("framework code " .. tostring(w.Err) .. " (5 same card, 7 write error)") or "the framework did not read the record")
  end
  if plays(base) ~= base_set then
    warn(string.format("set %s + %s: the base does not play set %d now: its Mix slot is not written, the pair holds once it holds the carrier",
      hex(base), hex(partner), base_set))
  elseif fusion_carrier() ~= 0 and not VictoryRoadDeluxe.SpiritSlots.MixSet(base, fusion_carrier()) then
    warn(string.format("set %s + %s: the Mix slot refused the miximax carrier: the pair is stored, not held", hex(base), hex(partner)))
  end
  publish_locks(store().fusions)
  CHECK = nil
  local kept = {}
  for _, m in ipairs(type(fusion.moves) == "table" and fusion.moves or {}) do kept[#kept + 1] = hex(m) end
  info(string.format("fusion %s (%s) set %d + %s (%s) set %d stored, partner moves [%s]", hex(base), tostring(fusion.base),
    base_set, hex(partner), tostring(fusion.partner), partner_set, table.concat(kept, ", ")))
  -- one more miximax made with the create option (scripts: `script:signal:VictoryRoadDeluxe.miximax_created`)
  local sent, why = pcall(VRFW.signal, CREATED_SIGNAL)
  if not sent then warn("signal " .. CREATED_SIGNAL .. " not sent: " .. tostring(why)) end
  return 0
end

-- The base's learner when the pair rule partner_needs_learned_move holds, else nil.
local function learner_of(base)
  local card = needs_move_to_learn() and VictoryRoadDeluxe.Pairing.Card(base) or nil
  return type(card) == "table" and learner(card) or nil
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

--- CMND_VICTORYROADDELUXE_MIXIMAX_CANDIDATES(base[, base set]) -> code, n, allowed, refused: the bank pick of the
--- partner of base card `base`'s set (nil = the set he plays now) in one answer (Pairing.Pick): code 0 when some saved
--- card may be his partner (else the Set code: 1, 11, 15, 19, 23, 24), the allowed handles and the refused ones grouped
--- by the sentence of their reason, packed (a code that refuses the base himself: his sentence, with no cards, and after it the set of his that was asked). A card is never refused for what one set of his does (his set grid refuses
--- those sets, VictoryRoadDeluxe.Miximax.Sets). The base is read once, the partners come from the club index, the stored
--- pairs are read once into one Pairing.Checker, the framework's rule is asked once for every character, and the skill
--- board answers once which of the cards the pair check lets through can teach the base a move (SkillBoard.Teachers):
--- no game read per partner, and a partner costs a few table reads (a bank of thousands of cards used to cost more than
--- the script's whole budget: owner log 2026-12-01). The refusal order: the pair check, then no move to learn, then the
--- framework's rule.
function VictoryRoadDeluxe.Miximax.Candidates(b, s)
  local base = u32(b)
  local base_set = s ~= nil and set_number(s) or plays(base)
  if mx { op = "status" } == nil then return 1, 0, "", "" end
  local card = VictoryRoadDeluxe.Pairing.Card(base)
  if type(card) ~= "table" then return 11, 0, "", "" end
  if mx { op = "has_head", chara = card.chara } == false then return 24, 0, "", "" end
  card.set = base_set
  CHECK = nil
  local checker = VictoryRoadDeluxe.Pairing.Checker(VictoryRoadDeluxe.Pairing.Rules(SYSTEM), card, check_pairs(base, base_set))
  local who = learner_of(base)
  local refusals = VictoryRoadDeluxe.Pairing.Refusals(SYSTEM)
  -- [handle] = true for a candidate nothing refused yet
  local open = {}
  local view = VictoryRoadDeluxe.Pairing.CandidateRows(SYSTEM, base, function(p) return open[p.hdl] == true end)
  local rows = VictoryRoadDeluxe.Pairing.Rows(view)
  -- the pair check of every candidate; the ones it lets through have their board moves read when the rule needs them
  local through = {}
  for _, row in ipairs(rows) do
    local check, other = checker({ hdl = row[1], param = row[2], chara = row[3], rarity = row[6] or 0 })
    if BASE_REFUSALS[10 + check] then
      info(string.format("candidates %s set %d: no miximax (code %d, pair of %s)", hex(base), base_set, 10 + check, hex(other)))
      refusals.refuse_base(check, base, other)
      return 10 + check, 0, "", refusals.packed(), base_set
    end
    if check ~= 0 then
      refusals.add_check(check, row[1], other)
    else
      open[row[1]] = true
      if who then through[#through + 1] = row[1] end
    end
  end
  if #through > 0 then
    local teachers = teachers_of(base, through)
    for _, h in ipairs(through) do
      if not teachers[h] then
        open[h] = nil
        refusals.add("no_move", h)
      end
    end
  end
  local allows = framework_allows(card, VictoryRoadDeluxe.Pairing.Characters(view))
  for _, row in ipairs(rows) do
    if open[row[1]] and allows[row[3]] ~= true then
      open[row[1]] = nil
      refusals.add("no_pair", row[1])
    end
  end
  local n, allowed, refused = VictoryRoadDeluxe.Pairing.Pick(SYSTEM, base, view, refusals)
  if n == 0 then return 23, 0, "", refused end
  return 0, n, allowed, refused
end

--- CMND_VICTORYROADDELUXE_MIXIMAX_PARTNER_MOVES(base, partner) -> n, n x (move, refusal): the partner's board rows in
--- row order (the move rows of his player page; an empty row answers 0, 0) and the refusal code of each for the base
--- (lib/miximax_learnable: 0 = he may learn it by a miximax, 1 he has it, 2 a real skill, 3 the partner's level has not opened its slot). The partner bank's move step reads it (VRFW.bank_pick spec.moves).
function VictoryRoadDeluxe.Miximax.PartnerMoves(b, p)
  local base, partner = VictoryRoadDeluxe.Pairing.Card(b), u32(p)
  if not base then return 0 end
  local who = learner(base)
  local out = { 0 }
  for _, row in ipairs(partner_rows(partner)) do
    local move = row[1]
    out[#out + 1] = move
    out[#out + 1] = move ~= 0 and Learnable.refusal(who, move, row[2]) or Learnable.ALLOWED
    out[1] = out[1] + 1
  end
  return table.unpack(out)
end

-- the fusion record ({ f, overdrive }) of card `card`'s set `set` when it runs (nil = the set card, shadow record or match
-- copy `card` plays now: his saved owner's when he is a copy), nil = none
local function record_of(card, set)
  local l = mx { op = "fusion_of", hdl = u32(card), set = set ~= nil and set_number(set) or nil }
  if type(l) == "table" and type(l.f) == "table" then return l end
  return nil
end

-- The stored fusion of base card `card`'s set `set` (nil = the set he plays now), running or off; nil for his own card.
local function stored_of(card, set)
  card = u32(card)
  set = set ~= nil and set_number(set) or plays(card)
  if set == 0 then return nil end
  for _, f in ipairs(store().fusions or {}) do
    if u32(f.base_hdl) == card and set_number(f.base_set) == set then return f end
  end
  return nil
end

--- (base[, base set]) -> partner handle, partner character of the miximax of base card `base`'s set (nil = the set he
--- plays now) while it runs; 0, 0 = none.
function VictoryRoadDeluxe.Miximax.Get(base, set)
  local l = record_of(base, set)
  if not l then return 0, 0 end
  return u32(l.f.partner_hdl), u32(l.f.partner_chara)
end

-- The kind of build `set` of card `card` when it is one of his extra builds ("miximax", "change"), nil for a set.
local function extra_kind(card, set)
  local ok, text = pcall(VRFW.call_export, "VRFW", "TeamLoadout.SetList", card)
  for line in tostring(ok and text or ""):gmatch("[^\n]+") do
    local slot, kind = line:match("^(%d+)\t([^\t]*)\t")
    if tonumber(slot) == set then return kind ~= "set" and kind or nil end
  end
  return nil
end

-- The stored text of build `set` of card `card` keeps no carrier `carrier` on its Mix slot: true when written.
local function text_without_carrier(card, set, carrier)
  local ok, text, match = pcall(VRFW.call_export, "VRFW", "TeamLoadout.BuildGet", card, set)
  if not ok or type(text) ~= "string" or text == "" then return false end
  local okm, mix = pcall(VRFW.call_script, "VictoryRoadDeluxe.PlayerSets.Mix", text, card)
  if not okm or u32(mix or 0) ~= carrier then return false end
  local okw, new, new_match = pcall(VRFW.call_script, "VictoryRoadDeluxe.PlayerSets.WithMix", text, card, 0)
  if not okw or new == nil then return false end
  local okp, put = pcall(VRFW.call_export, "VRFW", "TeamLoadout.BuildPut", card, set, new, new_match or match or "")
  return okp and put == true
end

-- The saved handles that play set `set` of card `card` now: the card (or the build a menu dresses him in) and his copies
-- in the worn team (shadow records, each with a Mix slot of its own).
local function playing(card, set)
  local out = {}
  if plays(card) == set then out[1] = card end
  local ok, rows = pcall(VRFW.call_export, "VRFW", "TeamLoadout.WornSets")
  rows = ok and rows or {}
  local bank = card                                  -- the card itself when a copy is asked for
  for _, r in ipairs(rows) do
    if u32(r[1]) == card then bank = u32(r[2]) end
  end
  for _, r in ipairs(rows) do
    local h = u32(r[1])
    if h ~= card and u32(r[2]) == bank and r[3] == set then out[#out + 1] = h end
  end
  return out
end

--- (base[, base set]) -> true when the miximax of base card `base`'s set (nil = the set he plays now) is undone, and
--- the slot of his «Miximax: <partner>» extra build that held it (-1 = none). The set keeps everything but the pair and
--- its carrier on the Mix slot (emptied on every copy of him that plays that set and in the set's text). That extra build
--- becomes a normal set (owner 2026-12-30): a menu caller turns it through VictoryRoadDeluxe.card_builds.keep_extra, a
--- script through TeamLoadout.ExtraKeep.
function VictoryRoadDeluxe.Miximax.Clear(base, set)
  base = u32(base)
  set = set ~= nil and set_number(set) or plays(base)
  local carrier = fusion_carrier()
  local ok = mx { op = "clear", hdl = base, set = set } == true
  local own_build, mix = -1, "kept"
  if ok then
    for _, h in ipairs(carrier ~= 0 and playing(base, set) or {}) do
      if VictoryRoadDeluxe.SpiritSlots.MixGet(h) == carrier then
        mix = VictoryRoadDeluxe.SpiritSlots.MixSet(h, 0) == true and "emptied on " .. hex(h) or "NOT emptied on " .. hex(h)
      end
    end
    if carrier ~= 0 and text_without_carrier(base, set, carrier) then
      mix = mix == "kept" and "emptied in the set" or mix .. " and in the set"
    end
    if extra_kind(base, set) == SYSTEM then own_build = set end
  end
  publish_locks(store().fusions)
  CHECK = nil
  info(string.format("clear %s set %d: %s, carrier %s%s", hex(base), set, ok and "undone" or "no such miximax", mix,
    own_build >= 0 and ", his miximax build stays as a set" or ""))
  return ok, own_build
end

--- (card, set) -> base, partner, ... (two card handles per miximax) of every miximax build `set` of card `card` holds as
--- the base's set or the partner's set: what deleting that set loses (owner 2026-12-21, the delete question names it).
function VictoryRoadDeluxe.Miximax.OnSet(card, set)
  card, set = u32(card), set_number(set)
  local out = {}
  for _, p in ipairs(pairs_of(store().fusions)) do
    if set > 0 and ((p.base == card and p.base_set == set) or (p.partner == card and p.partner_set == set)) then
      out[#out + 1], out[#out + 2] = p.base, p.partner
    end
  end
  return table.unpack(out)
end

--- (card, set) -> base, own build, ... (two values per miximax undone): build `set` of card `card` is being
--- deleted, so every miximax it holds as the base's or the partner's set is undone first (VictoryRoadDeluxe.Miximax.Clear;
--- owner 2026-12-21: no miximax stays on a set that is gone, a later set of the same number never finds it). The own
--- build is the base's «Miximax: <partner>» build of a pair the partner's set ends, kept as a set (-1 = none).
function VictoryRoadDeluxe.Miximax.SetGone(card, set)
  card, set = u32(card), set_number(set)
  local out = {}
  for _, p in ipairs(pairs_of(store().fusions)) do
    if set > 0 and ((p.base == card and p.base_set == set) or (p.partner == card and p.partner_set == set)) then
      local _, own_build = VictoryRoadDeluxe.Miximax.Clear(p.base, p.base_set)
      if p.base == card and p.base_set == set then own_build = -1 end   -- the set itself is the one being deleted
      out[#out + 1], out[#out + 2] = p.base, own_build
      info(string.format("set %d of %s goes: the miximax of %s set %d undone", set, hex(card), hex(p.base), p.base_set))
    end
  end
  return table.unpack(out)
end

--- () -> held, team, team text: the sets a new pair may not take, for the partner pick's set grid. `held` = { { base,
--- base_set, partner, partner_set }, ... } of every held miximax (a partner set of another base, a base set); `team` =
--- { { card, set }, ... } of the sets that play in the active team when the pair rule partner_set_in_team_pickable
--- refuses them, and the text id of the sentence a press on one shows (Pairing.TeamSetsRefused).
function VictoryRoadDeluxe.Miximax.Sets()
  local out = {}
  for _, p in ipairs(pairs_of(store().fusions)) do
    if p.partner ~= 0 and held(p.base, p.base_set) then
      out[#out + 1] = { p.base, p.base_set, p.partner, p.partner_set }
    end
  end
  local team, text = VictoryRoadDeluxe.Pairing.TeamSetsRefused(SYSTEM)
  return out, team, text
end

-- The text key that says why a stored fusion is off, by its validity code (pairing.lua PairValidity).
local OFF_TEXT = { [2] = "create_refused_2", [4] = "create_refused_7", [6] = "create_refused_6" }

local function text_of(key)
  local ok, s = pcall(VRFW.text, "VictoryRoadDeluxe." .. key)
  return ok and type(s) == "string" and s or ""
end

--- () -> base, partner, base set, partner set, ... (four values per fusion) of every stored fusion that names no set of
--- its base or no set of its partner (stored before a miximax belonged to sets, with the player himself) whose two
--- cards are in the bank: the bank moves each onto new sets (owner 2026-12-15, VictoryRoadDeluxe.Miximax.SetsPut).
function VictoryRoadDeluxe.Miximax.Unset()
  local out = {}
  for _, f in ipairs(store().fusions or {}) do
    local base, partner = u32(f.base_hdl), u32(f.partner_hdl)
    local base_set, partner_set = set_number(f.base_set), set_number(f.partner_set)
    if base ~= 0 and partner ~= 0 and (base_set == 0 or partner_set == 0) then
      out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4] = base, partner, base_set, partner_set
    end
  end
  return table.unpack(out)
end

--- (base, old base set, base set, partner set) -> true when kept: the fusion of base card `base`'s set `old` now names
--- his set `base_set` and its partner's set `partner_set` (0 = still none: moved at a later bank). The bank's move of a
--- fusion stored before sets (VictoryRoadDeluxe.Miximax.Unset); the pair is never lost: the old entry goes only once the
--- new one is stored.
function VictoryRoadDeluxe.Miximax.SetsPut(base, old, base_set, partner_set)
  base, old, base_set, partner_set = u32(base), set_number(old), set_number(base_set), set_number(partner_set)
  local f = nil
  for _, x in ipairs(store().fusions or {}) do
    if u32(x.base_hdl) == base and set_number(x.base_set) == old then f = x break end
  end
  if f == nil or base_set < 1 then return false end
  f.base_set, f.partner_set = base_set, partner_set
  local w = mx { op = "put", fusion = without_empty_lists(f) }
  if type(w) ~= "table" or w.Err then
    warn(string.format("fusion %s: sets %d / %d not kept (%s)", hex(base), base_set, partner_set, type(w) == "table" and tostring(w.Err) or "no answer"))
    return false
  end
  if old ~= base_set and mx { op = "clear", hdl = base, set = old } ~= true then
    warn(string.format("fusion %s: the entry of set %d stays beside the one of set %d", hex(base), old, base_set))
  end
  -- the set that holds it now (worn by the caller) holds the carrier, whatever the copy had
  if old ~= base_set and plays(base) == base_set and fusion_carrier() ~= 0 then
    VictoryRoadDeluxe.SpiritSlots.MixSet(base, fusion_carrier())
  end
  publish_locks(store().fusions)
  CHECK = nil
  info(string.format("fusion %s: moved to his set %d, partner %s set %d", hex(base), base_set, hex(f.partner_hdl), partner_set))
  return true
end

--- (base) -> true when emptied: the Mix slot of what base card `base` wears now holds the miximax carrier while that set
--- holds no fusion (a fusion just moved off it onto a set of his, VictoryRoadDeluxe.Miximax.SetsPut): it is emptied, so
--- no carrier stays there without effect.
function VictoryRoadDeluxe.Miximax.LooseCarrier(base)
  base = u32(base)
  local carrier = fusion_carrier()
  if carrier == 0 or stored_of(base) ~= nil or VictoryRoadDeluxe.SpiritSlots.MixGet(base) ~= carrier then return false end
  local done = VictoryRoadDeluxe.SpiritSlots.MixSet(base, 0) == true
  info(string.format("fusion %s: the carrier left on set %d %s", hex(base), plays(base), done and "emptied" or "NOT emptied"))
  return done
end

-- (card[, set]) -> exists, partner param, move 1, move 2, partner chara, best match, partner handle, off reason, inactive
-- label, partner-in-team reason ("" unless the partner plays, with the set the pair locks, in the worn team beside the
-- base: the match gives no fusion then), partner element (0 unknown): the miximax of card `card`'s set `set` (nil = the
-- set he plays now). The screens ask once per player shown, never per frame.
function VictoryRoadDeluxe.Miximax.FusionGet(card, set)
  card = u32(card)
  local l = record_of(card, set)
  local f = l and l.f or stored_of(card, set)
  if not f then return false, 0, 0, 0, 0, false, 0 end
  local mv = type(f.moves) == "table" and f.moves or {}
  local best = f.best_match == true or (l ~= nil and u32(l.overdrive) ~= 0)
  local code = LAST[base_key(f.base_hdl, f.base_set)] or 0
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

--- (card, move) -> the partner card of the miximax of the set card `card` plays (his running fusion or his saved
--- owner's, else his stored one, as FusionGet) when that fusion passes him `move`, 0 when it does not: an inherited move keeps the partner's
--- level (hissatsu_levels records.lua level_owner). Asked only for a move his own list and board do not hold.
function VictoryRoadDeluxe.Miximax.MoveLender(card, move)
  card, move = u32(card), u32(move)
  if card == 0 or move == 0 then return 0 end
  local l = record_of(card)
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

--- (card[, set]) -> ok, favoured mask, g0 .. g8, kind, pe, pe favoured: the stats the running miximax of card `card`'s
--- set (nil = the set he plays now) adds.
function VictoryRoadDeluxe.Miximax.Gains(card, set)
  card = u32(card)
  if not StatTransfer.Owned() then return false end
  local okm, adds = pcall(VictoryRoadDeluxe.SpiritSlots.MixAddsStats, card)
  if okm and adds == false then gains_said(card, "the Mix slot holds a change mode"); return false end
  local l = record_of(card, set)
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

--- (card) -> true while the match player who plays with card `card` (a match copy) wears a miximax.
function VictoryRoadDeluxe.Miximax.Running(card)
  card = u32(card)
  local ok, players = pcall(VRFW.extra_slot.players)
  for hdl, p in pairs(ok and type(players) == "table" and players or {}) do
    if u32(p.fusion or 0) ~= 0 and VRFW.players.card_of(hdl) == card then return true end
  end
  return false
end

-- the stat transfer and the PE of a fusion that starts in the match
local function on_fusion_start(ev)
  local a = ev and ev.actor
  if not a or not a.handle or not StatTransfer.Owned() then return end
  -- the actor's card is a match copy; its saved owner's set he plays holds the stored pair
  local chara = VRFW.players.card_of(a.handle)
  local l = record_of(chara)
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

-- CMND_VICTORYROADDELUXE_MIXIMAX_SCENE(base[, set]) -> ok, event, partnerHdl, finalEvent, effectsOk | false, why: the
-- scene of the miximax of base card `base`'s set (nil = the set he plays now)
function VictoryRoadDeluxe.Miximax.Scene(b, set)
  local base = u32(b)
  local l = record_of(base, set)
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
  return true, Scene.EVENT, u32(l.f.partner_hdl), final, effects
end

-- CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_STATE() -> pending, base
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
--- the miximax of the set owned card `base` plays, { partner = card (VRFW.share.card_ref), partner_chara, move, moves = {
--- partner moves he gains }, since }; nil when that set holds none.
function VictoryRoadDeluxe.Miximax.Share(base)
  local f = stored_of(base)
  if not f then return nil end
  local moves = {}
  for i, m in ipairs(type(f.moves) == "table" and f.moves or {}) do moves[i] = VRFW.share.id_ref("move", m) end
  return { partner = VRFW.share.card_ref(f.partner_card), partner_chara = VRFW.share.id_ref("chara", f.partner_chara),
    move = VRFW.share.id_ref("move", f.move), moves = #moves > 0 and moves or nil, since = f.since }
end
