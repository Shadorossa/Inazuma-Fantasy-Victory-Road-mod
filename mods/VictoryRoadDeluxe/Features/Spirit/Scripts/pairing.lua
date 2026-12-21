-- vrfw: library = true
-- Pair rules of the Mix slot systems (miximax, change mode): which base and partner cards may pair, read from the
-- `VictoryRoadDeluxe.Character.Pairing` declarations ([VictoryRoadDeluxe.PairRules.<system>]).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
local Pairing = {}
VictoryRoadDeluxe.Pairing = Pairing

local band, rshift = bit32.band, bit32.rshift
local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info = VRFW.logger("pairing")

local PAIRING_TYPE = "VictoryRoadDeluxe.Character.Pairing"
-- Every other pairing system starts from this one.
local DEFAULT_SYSTEM = "default"
-- the handle kinds of a saved card and of its match copy (bits 12..15 of a card handle)
local SAVED_KINDS = { [0] = true, [7] = true }
-- a check slower than this is logged with its parts
local SLOW_CHECK_MS = 20

-- the answers of PairCheck (the create screens show a text per code)
local CHECK = { ok = 0, no_base = 1, no_partner = 2, same_card = 3, same_character = 4, base_rarity = 5, partner_rarity = 6,
  partner_taken = 7, partner_is_base = 8, base_is_partner = 9 }
-- the reason a partner card gets for each PairCheck answer; the rule key notice_<reason> names the sentence a press on
-- him shows in the bank (partner_taken: the lock notice of the system that holds him)
local REASON = { [CHECK.same_card] = "same_character", [CHECK.same_character] = "same_character",
  [CHECK.partner_rarity] = "partner_rarity", [CHECK.partner_taken] = "partner_taken", [CHECK.partner_is_base] = "partner_is_base" }
-- the same for the base: the rule key notice_<reason> is what the board says when his own state refuses every partner
local BASE_REASON = { [CHECK.base_is_partner] = "base_is_partner" }
-- the run states of PairValidity
local VALID = { ok = 0, partner_gone = 2, partner_claimed = 4, partner_rarity = 6 }

local DECLARATIONS = nil
local RULES = nil
local CHARA_OF_PARAM = {}

--- Every mod's pairing declarations, read once per session (never inside a store command).
function Pairing.Declarations()
  if DECLARATIONS then return DECLARATIONS end
  local ok, files = pcall(VRFW.files.declarations, PAIRING_TYPE)
  DECLARATIONS = ok and type(files) == "table" and files or {}
  return DECLARATIONS
end

--- The `[VictoryRoadDeluxe.<name>.<system>]` tables of every declaration, later files over earlier ones.
function Pairing.Tables(name)
  local out = {}
  for _, f in ipairs(Pairing.Declarations()) do
    local d = type(f) == "table" and type(f.data) == "table" and f.data.VictoryRoadDeluxe or nil
    for system, keys in pairs(type(d) == "table" and type(d[name]) == "table" and d[name] or {}) do
      if type(system) == "string" and type(keys) == "table" then
        local t = out[system] or {}
        for k, v in pairs(keys) do t[k] = v end
        t.from = tostring(f.mod or "?")
        out[system] = t
      end
    end
  end
  return out
end

-- The declarations come from the mods' files only: they are read while the script loads, never in a slot load on the
-- game thread.
Pairing.Declarations()

--- The rules of pairing system `system`: the default system's keys, then the system's own.
function Pairing.Rules(system)
  RULES = RULES or Pairing.Tables("PairRules")
  local r = {}
  for _, t in ipairs({ RULES[DEFAULT_SYSTEM] or {}, RULES[tostring(system)] or {} }) do
    for k, v in pairs(t) do r[k] = v end
  end
  return r
end

local function text_of(key)
  local ok, s = pcall(VRFW.text, "VictoryRoadDeluxe." .. key)
  return ok and type(s) == "string" and s or ""
end

--- The inactive label and the partner-in-team reason of `system`, both empty when its partner may sit in a team.
function Pairing.PartnerInTeamTexts(system)
  if Pairing.Rules(system).partner_may_be_in_team ~= false then return "", "" end
  return text_of("pair_inactive_label"), text_of("pair_partner_in_team")
end

-- What each member of the worn (active) team plays ({ handle, card, set } rows, TeamLoadout.WornSets), nil when it is
-- not readable (logged with `who`, the card asked about).
local function worn_rows(who)
  local ok, rows = pcall(VRFW.call_export, "VRFW", "TeamLoadout.WornSets")
  if not ok or type(rows) ~= "table" then
    info(string.format("%s: the worn team's sets are not readable (%s)", who, tostring(rows)))
    return nil
  end
  return rows
end

--- True when card `partner` plays with set `set` (a build slot of his card, 0 = his own card) in the team whose builds
--- the players wear, and card `base` plays in it too: the match gives `base` no fusion then (the framework's fusion
--- check reads the same sets, docs/framework/extra-slot.md). Another set of the partner in that team does not count.
function Pairing.PartnerSetInTeam(base, partner, set)
  base, partner, set = u32(base), u32(partner), math.max(0, math.floor(tonumber(set) or 0))
  if base == 0 or partner == 0 then return false end
  local rows = worn_rows("partner " .. hex(partner))
  if not rows then return false end
  local has_base, has_partner = false, false
  for _, r in ipairs(rows) do
    local card = type(r) == "table" and u32(r[2]) or 0
    has_base = has_base or card == base
    has_partner = has_partner or (card == partner and (tonumber(r[3]) or 0) == set)
  end
  return has_base and has_partner
end

--- The partner sets `system` refuses for a new pair because they play in the worn (active) team (its rule
--- partner_set_in_team_pickable = false; owner install 190): { { card, set }, ... } (set = a build slot of his card, 0 =
--- his own card), and the text id of the sentence a press on one shows (notice_partner_set_in_team, 0 = none). Empty
--- when the rule lets them be picked or the team is not readable. Another set of the same card stays free.
function Pairing.TeamSetsRefused(system)
  local r = Pairing.Rules(system)
  if r.partner_set_in_team_pickable ~= false then return {}, 0 end
  local out = {}
  for _, row in ipairs(worn_rows("team sets of " .. tostring(system)) or {}) do
    local card = type(row) == "table" and u32(row[2]) or 0
    if card ~= 0 then out[#out + 1] = { card, math.max(0, math.floor(tonumber(row[3]) or 0)) } end
  end
  return out, Id.parse(tostring(r.notice_partner_set_in_team or ""), { hash_names = true }) or 0
end

--- True when set `set` of card `card` plays in the worn team and `system` refuses such a set for a new pair.
function Pairing.TeamSetRefused(system, card, set)
  card, set = u32(card), math.max(0, math.floor(tonumber(set) or 0))
  for _, row in ipairs((Pairing.TeamSetsRefused(system))) do
    if row[1] == card and row[2] == set then return true end
  end
  return false
end

local function listed(list, v)
  for _, x in ipairs(type(list) == "table" and list or {}) do
    if u32(x) == v then return true end
  end
  return false
end

local function chara_of(param)
  local chara = CHARA_OF_PARAM[param]
  if chara ~= nil then return chara end
  local ok, c = pcall(VRFW.character.card, param)
  if not ok or type(c) ~= "table" then return 0 end
  chara = u32(c.base)
  CHARA_OF_PARAM[param] = chara
  return chara
end

--- The character (chara_base id) of card `param`, 0 when the card is unknown.
function Pairing.CharacterOf(param)
  return chara_of(u32(param))
end

--- The pairing system whose Mix slot moves have aura type `aura_type` (its [VictoryRoadDeluxe.PartnerLock.<system>]
--- status_aura_type), nil when no system names it.
local SYSTEM_OF_AURA_TYPE = nil
function Pairing.SystemOfAuraType(aura_type)
  -- the declarations never change while the game runs, so the map is built once (a picker asks once per row)
  if not SYSTEM_OF_AURA_TYPE then
    SYSTEM_OF_AURA_TYPE = {}
    for system, lock in pairs(Pairing.Tables("PartnerLock")) do
      if lock.status_aura_type then SYSTEM_OF_AURA_TYPE[VRFW.aura_type(lock.status_aura_type)] = system end
    end
  end
  return SYSTEM_OF_AURA_TYPE[aura_type]
end

-- card `hdl`'s record as { hdl, param, chara, rarity }, nil without one; `in_memory`: only a record the game holds
local function card_of(hdl, in_memory)
  local ok, r = pcall(VRFW.character.record, hdl)
  if not ok or type(r) ~= "table" or (in_memory and not r.addr) then return nil end
  local param = u32(r.param)
  if param == 0 then return nil end
  return { hdl = hdl, param = param, chara = chara_of(param), rarity = tonumber(r.rarity) or 0 }
end

--- The saved card `hdl` as { hdl, param, chara, rarity }, or nil when it is not a saved card.
function Pairing.Card(hdl)
  hdl = u32(hdl)
  if hdl == 0 or not SAVED_KINDS[band(rshift(hdl, 12), 0xF)] then return nil end
  return card_of(hdl, true)
end

--- Any card handle with a record (a saved card, or a player the user does not own: album, scout, a rival) in the same
--- shape as Pairing.Card, nil without a record: who the card is, for the checks that do not need him saved.
function Pairing.AnyCard(hdl)
  hdl = u32(hdl)
  if hdl == 0 then return nil end
  return card_of(hdl, false)
end

-- the u32 values of `list` as a set
local function set_of(list)
  local out = {}
  for _, x in ipairs(type(list) == "table" and list or {}) do out[u32(x)] = true end
  return out
end

-- The key of set `set` of card `card` (a build slot of his card, 0 = his own card) in the pair checks.
local function set_key(card, set)
  return u32(card) .. ":" .. math.max(0, math.floor(tonumber(set) or 0))
end

--- The pair check of the set `b.set` of base card `b` (a Pairing.Card shape with `set`, a build slot of his card, 0 =
--- his own card; nil = no such card) under the rules `r` (Pairing.Rules), beside the stored `pairs` ({ base, base_set,
--- partner, partner_set } each), as a function of the partner card `p` (a Pairing.Card shape, nil = no such card) and
--- his set `p_set` answering code, the base in the way. A pair belongs to a set on both sides (owner 2026-12-15): with
--- no `p_set` only the card is checked (a set of his may still be free: his set grid refuses the others), never refused
--- for what one set of his does. The rules and the stored pairs are read once here, so a partner costs a few table reads
--- (a candidate list asks thousands); no game read. A partner set stopped by several stored pairs gets the first one in
--- store order and, within one pair, the first of: partner taken, partner is a base, base is a partner.
function Pairing.Checker(r, b, pairs)
  if not b then return function() return CHECK.no_base, 0 end end
  local base, base_chara, own = b.hdl, b.chara, set_key(b.hdl, b.set)
  local same_character = r.same_character == true
  local base_rarity_denied = set_of(r.base_rarities_denied)[b.rarity] == true
  local partner_rarity_denied = set_of(r.partner_rarities_denied)
  local one_partner, base_may_be_partner = r.one_partner_per_base ~= false, r.base_may_be_partner == true
  -- [card:set] = { store index, base } of the first stored pair that stops that set; the same for the base's set
  local taken, is_base, base_taken = {}, {}, nil
  for i, o in ipairs(type(pairs) == "table" and pairs or {}) do
    local ob, os = u32(o.base), set_key(o.base, o.base_set)
    local op = set_key(o.partner, o.partner_set)
    if os ~= own then
      if one_partner and taken[op] == nil then taken[op] = { i, ob } end
      if not base_may_be_partner then
        if is_base[os] == nil then is_base[os] = { i, ob } end
        if op == own and base_taken == nil then base_taken = { i, ob } end
      end
    end
  end
  return function(p, p_set)
    if not p then return CHECK.no_partner, 0 end
    local partner = p.hdl
    if base == partner then return CHECK.same_card, 0 end
    if not same_character and base_chara ~= 0 and base_chara == p.chara then return CHECK.same_character, 0 end
    if base_rarity_denied then return CHECK.base_rarity, 0 end
    if partner_rarity_denied[p.rarity] then return CHECK.partner_rarity, 0 end
    local code, first = CHECK.ok, nil
    local key = p_set ~= nil and set_key(partner, p_set) or nil
    local t, s = key and taken[key], key and is_base[key]
    if t then code, first = CHECK.partner_taken, t end
    if s and (not first or s[1] < first[1]) then code, first = CHECK.partner_is_base, s end
    if base_taken and (not first or base_taken[1] < first[1]) then code, first = CHECK.base_is_partner, base_taken end
    return code, first and first[2] or 0
  end
end

--- May set `partner_set` of card `partner` pair with set `base_set` of card `base` (build slots of their cards, 0 = his
--- own card) under `system`, beside the stored `pairs` ({ base, base_set, partner, partner_set } each): code, the base in
--- the way.
function Pairing.Check(system, base, partner, pairs, base_set, partner_set)
  local started = VRFW.now_ms()
  base, partner = u32(base), u32(partner)
  local b = Pairing.Card(base)
  if b then b.set = base_set end
  local p = b and Pairing.Card(partner) or nil
  local spent = VRFW.now_ms() - started
  if spent >= SLOW_CHECK_MS then
    info(string.format("pair check %s + %s (%s) took %d ms", hex(base), hex(partner), tostring(system), spent))
  end
  return Pairing.Checker(Pairing.Rules(system), b, pairs)(p, math.max(0, math.floor(tonumber(partner_set) or 0)))
end

--- The run state of each stored pair of `system` ({ base, base_set, partner, partner_set, partner_chara } each), in
--- store order (the first pair that claims a partner set keeps it).
function Pairing.Validity(system, pairs)
  local r = Pairing.Rules(system)
  local out, claimed = {}, {}
  for i, o in ipairs(type(pairs) == "table" and pairs or {}) do
    local partner, want = u32(o.partner), u32(o.partner_chara)
    local p = Pairing.Card(partner)
    local key, owner = set_key(partner, o.partner_set), set_key(o.base, o.base_set)
    local code = VALID.ok
    if not p or (want ~= 0 and p.chara ~= 0 and p.chara ~= want) then
      code = VALID.partner_gone
    elseif listed(r.partner_rarities_denied, p.rarity) then
      code = VALID.partner_rarity
    elseif r.one_partner_per_base ~= false and claimed[key] and claimed[key] ~= owner then
      code = VALID.partner_claimed
    else
      claimed[key] = claimed[key] or owner
    end
    out[i] = code
  end
  return out
end

-- the hex digits of one packed handle or text id in a Pairing.Pick answer
local PACKED_DIGITS = 8

-- The club index: every saved card as a row { handle, param, character, element, position, rarity } in character order, then
-- card order, then save order, with the row range of each character, and the same for the first card of each
-- character. A candidate list is then the index less one character's range (the base's), so a picker page costs its
-- own rows only. Built by a job after a save load and again, in the background, at every picker opening, so the walk
-- of the whole club never runs inside a command (a call builds it at once only when there is none, as after a hot
-- reload). A card the club gained or lost since the last build shows from the next opening; Create checks the pair
-- against the club as it is.
local INDEX_JOB = "pairing club index"
-- the multiplier that packs a card id and its save position into one sort key (positions below 2^20, ids below 2^32)
local POSITION_SPAN = 1048576
local INDEX = nil
-- True from a slot load until the club index of that save is asked for again (Pairing's slot load and menu handlers).
local index_wanted = false

-- the saved cards' handle and card columns, empty when they cannot be read
local function club_columns()
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "rarity" })
  if not ok or type(columns) ~= "table" then return {}, {}, {} end
  return columns.handle or {}, columns.param or {}, columns.rarity or {}
end

local function build_index()
  local handles, params, rarities = club_columns()
  -- a game whose save is not applied yet holds no saved card: the index is asked for again at the next menu
  if #handles == 0 then
    index_wanted = true
    return
  end
  -- [param] = { character, element, position } | false; [character] = sort keys; the characters met
  local cards, keys_of, characters = {}, {}, {}
  for n, handle in ipairs(handles) do
    local h, param = u32(handle), u32(params[n])
    local card = cards[param]
    if card == nil then
      local ok, c = pcall(VRFW.character.card, param)
      local chara = ok and type(c) == "table" and u32(c.base) or 0
      card = chara ~= 0 and { chara, tonumber(c.element) or 0, tonumber(c.position) or 0 } or false
      cards[param] = card
    end
    if h ~= 0 and card then
      local keys = keys_of[card[1]]
      if not keys then
        keys = {}
        keys_of[card[1]] = keys
        characters[#characters + 1] = card[1]
      end
      keys[#keys + 1] = param * POSITION_SPAN + n
    end
    VRFW.job.step()
  end
  -- plain numeric sorts: no Lua comparator runs per comparison
  table.sort(characters)
  local rows, range, firsts, first_range = {}, {}, {}, {}
  for _, chara in ipairs(characters) do
    local keys = keys_of[chara]
    table.sort(keys)
    local lo = #rows + 1
    for _, k in ipairs(keys) do
      local n = k % POSITION_SPAN
      local param = (k - n) / POSITION_SPAN
      local card = cards[param]
      rows[#rows + 1] = { u32(handles[n]), param, chara, card[2], card[3], tonumber(rarities[n]) or 0 }
    end
    range[chara] = { lo, #rows }
    firsts[#firsts + 1] = rows[lo]
    first_range[chara] = { #firsts, #firsts }
    VRFW.job.step()
  end
  INDEX = { all = { rows = rows, range = range }, firsts = { rows = firsts, range = first_range } }
end

-- the club index: the last one built, else built now (the rest of a running build, or a whole one)
local function club_index()
  if INDEX == nil and VRFW.job.running(INDEX_JOB) then VRFW.job.finish(INDEX_JOB) end
  if INDEX == nil then build_index() end
  return INDEX or { all = { rows = {}, range = {} }, firsts = { rows = {}, range = {} } }
end

--- The partner candidates of `base` under `system`: every saved card of another character than the base's (one card per
--- character when the system's rule one_card_per_character says so), in character order, as a list for Pairing.Pick:
--- each row { handle, param, character, element, position, rarity }; `allowed(card)` says whether that pair may be
--- made, `card` the row as a Pairing.Card ({ hdl, param, chara,
--- rarity }, as the index last read it: Create checks the pair against the club as it is).
--- `own`: the row range of the base's own character among every saved card.
function Pairing.CandidateRows(system, base, allowed)
  local index = club_index()
  local list = Pairing.Rules(system).one_card_per_character == true and index.firsts or index.all
  local b = Pairing.Card(base)
  local skip = b and list.range[b.chara] or nil
  local skipped = skip and (skip[2] - skip[1] + 1) or 0
  -- a picker opening refreshes the index for the next one, off this call
  VRFW.job.start(INDEX_JOB, build_index)
  return { rows = list.rows, skip_from = skip and skip[1] or nil, skipped = skipped, total = #list.rows - skipped,
           allowed = allowed, own = { rows = index.all.rows, range = b and index.all.range[b.chara] or nil } }
end

-- the rows of the candidate list `view`, in its order
local function view_rows(view)
  local out = {}
  for i = 1, view.total do
    out[i] = view.rows[(view.skip_from and i >= view.skip_from) and i + view.skipped or i]
  end
  return out
end

--- The rows of the candidate list `view` (Pairing.CandidateRows), in its order: { handle, param, character, element,
--- position, rarity } each, the handle already a u32.
function Pairing.Rows(view)
  return view_rows(view)
end

--- The handles of the candidate list `view` (Pairing.CandidateRows), in its order.
function Pairing.Handles(view)
  local out = {}
  for i, row in ipairs(view_rows(view)) do out[i] = row[1] end
  return out
end

--- The distinct characters of the candidate list `view`, in its order (one framework call can then answer them all).
function Pairing.Characters(view)
  local out, seen = {}, {}
  for _, row in ipairs(view_rows(view)) do
    if not seen[row[3]] then
      seen[row[3]] = true
      out[#out + 1] = row[3]
    end
  end
  return out
end

local PACKED_FORMAT = "%0" .. PACKED_DIGITS .. "X"
-- `v` (a u32 already: an index handle or a text id) as PACKED_DIGITS hex digits
local function packed(v)
  return string.format(PACKED_FORMAT, v)
end

--- True when the pair check's answer `code` refuses the partner (not the base himself).
function Pairing.RefusesPartner(code)
  return REASON[code] ~= nil
end

--- The refused partners of one bank pick under `system`, one group per sentence a press on them shows: `add(reason,
--- hdl, base, by)` files card `hdl` (`partner_taken`: he is the partner of card `base` under system `by`, default
--- `system`: a sentence of his own with both names), `add_check(code, hdl, base)` files him with the reason of the
--- pair check's answer, `counts()` answers «reason n, …» for the log and `packed()` the groups: text id, the
--- characters of its {1} and {2} (0 = none), the number of cards and their handles, 8 hex digits each.
function Pairing.Refusals(system)
  local rules, locks = Pairing.Rules(system), nil
  local R, groups, by_reason, counts, reasons = {}, {}, {}, {}, {}
  local function group(notice, first, second)
    local g = { text = Id.parse(tostring(notice or ""), { hash_names = true }) or 0, first = first, second = second, cards = {} }
    groups[#groups + 1] = g
    return g
  end
  local function character(hdl)
    local card = Pairing.Card(hdl)
    return card and card.chara or 0
  end
  function R.add(reason, hdl, base, by)
    if not counts[reason] then
      counts[reason], reasons[#reasons + 1] = 0, reason
    end
    counts[reason] = counts[reason] + 1
    local g = by_reason[reason]
    if reason == REASON[CHECK.partner_taken] then
      locks = locks or Pairing.Tables("PartnerLock")
      g = group((locks[by or system] or {}).lock_notice, character(hdl), character(base))
    elseif not g then
      g = group(rules["notice_" .. reason], 0, 0)
      by_reason[reason] = g
    end
    g.cards[#g.cards + 1] = packed(hdl)
  end
  function R.add_check(code, hdl, base)
    R.add(REASON[code], hdl, base)
  end
  --- The check answer `code` refuses the base `hdl` himself (every partner alike): one group without cards, its sentence
  --- with his name and the name of `other`, the base of the pair he is in. No group when the rules give no sentence.
  function R.refuse_base(code, hdl, other)
    local notice = BASE_REASON[code] and rules["notice_" .. BASE_REASON[code]]
    if notice then group(notice, character(hdl), character(other)) end
  end
  function R.counts()
    local out = {}
    for i, reason in ipairs(reasons) do out[i] = reason .. " " .. counts[reason] end
    return #out > 0 and table.concat(out, ", ") or "none"
  end
  function R.packed()
    local out = {}
    for _, g in ipairs(groups) do
      if g.text ~= 0 then
        out[#out + 1] = packed(u32(g.text)) .. packed(g.first) .. packed(g.second) .. packed(#g.cards) .. table.concat(g.cards)
      end
    end
    return table.concat(out)
  end
  return R
end

--- The bank pick of `base`'s partner under `system` for the candidate list `view`, in ONE command answer (a bank holds
--- thousands of cards and a command per page cost hundreds of calls on one frame): the number of allowed cards, the
--- allowed handles packed as 8 hex digits each, and the refused cards (`refusals`, a Pairing.Refusals the caller filed
--- the list's refused cards in; the base's own character is filed here). Logs one line: the counts per reason.
function Pairing.Pick(system, base, view, refusals)
  local allowed, n = {}, 0
  for _, row in ipairs(view_rows(view)) do
    if view.allowed({ hdl = row[1], param = row[2], chara = row[3], rarity = row[6] or 0 }) then
      n = n + 1
      allowed[n] = packed(row[1])
    end
  end
  local own = view.own
  if own.range then
    for i = own.range[1], own.range[2] do refusals.add_check(CHECK.same_character, own.rows[i][1]) end
  end
  info(string.format("partners of %s (%s): %d allowed; refused: %s", hex(base), tostring(system), n, refusals.counts()))
  return n, table.concat(allowed), refusals.packed()
end

-- Every slot load drops the club index of the save before it: a slot switch fires its load only before the game reads
-- the file, so the index is built again over the next frames once the game holds the save (at once after the read, else
-- from the first menu opened after it).
VRFW.on("save:slot_load", function(ev)
  if not ev then return end
  INDEX = nil
  VRFW.job.cancel(INDEX_JOB)
  index_wanted = ev.after_load ~= true
  if not index_wanted then VRFW.job.start(INDEX_JOB, build_index) end
end)
VRFW.on("menu:open:post", function()
  if not index_wanted then return nil end
  index_wanted = false
  VRFW.job.start(INDEX_JOB, build_index)
  return nil
end)

-- a game reset forgets the characters and the club index it read; the declarations and the rules stay (the mods' files
-- do not change while the game runs). A reset that keeps the game (ev.game_kept = 1) loads the same club back and no
-- save:slot_load follows: the index stays.
VRFW.on("game:reset", function(ev)
  if ev ~= nil and ev.game_kept == 1 then return end
  CHARA_OF_PARAM, INDEX, index_wanted = {}, nil, false
  VRFW.job.cancel(INDEX_JOB)
end)
