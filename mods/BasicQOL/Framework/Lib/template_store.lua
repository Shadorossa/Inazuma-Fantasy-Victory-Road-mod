-- Team templates of one save slot: the list 1..count, the game's docks holding some of them, the others stored.
-- Pure helpers over the words of team sets and the stored document (team_templates.json: each member place by card id,
-- so a fold of cards follows it; the framework makes it once from the team_templates.bin of 0.3.x / 0.4.x,
-- VRFW.save.older_store, docs/mods/basicqol.md B4).
local B = VRFW.bytes

local S = {}

local band, bor, bnot, lshift = bit32.band, bit32.bor, bit32.bnot, bit32.lshift
local SQUAD_LAYOUT = VRFW.squads.layout()
local TEAM = VRFW.game.fields({
  name = "TeamInfo.Name", members = "TeamInfo.Members", aura_slots = "TeamInfo.AuraSlots", counters = "TeamInfo.Counters",
  position = "TeamSetMember.Position", coach = "TeamInfo.Coach", captain_character = "TeamInfo.CaptainCharacter",
  captain_handle = "TeamInfo.CaptainHandle",
})
if SQUAD_LAYOUT == nil or TEAM == nil then
  error("team templates: the game profile lacks the squad or TeamInfo fields (Profiles structs.toml)")
end

S.DOCKS = 11
S.FIRST_DOCK = 2
S.LAST_DOCK = S.FIRST_DOCK + S.DOCKS - 1
S.MIN_COUNT = S.DOCKS
-- The template count the file format holds (a 16-bit count; options.toml [config.team_templates] count picks within).
S.MAX_COUNT = 999
S.SET_SIZE = SQUAD_LAYOUT.set_size
S.SET_COUNT = SQUAD_LAYOUT.set_count
S.TEAM_SIZE = SQUAD_LAYOUT.team_size
S.TEAMS = 3
S.MEMBERS = SQUAD_LAYOUT.member_count
S.MEMBER_LIST = SQUAD_LAYOUT.members
S.MEMBER_STRIDE = SQUAD_LAYOUT.member_size
S.NAME_OFFSET = TEAM.name
S.NAME_LEN = TEAM.members - TEAM.name
S.ACTIVE_OFF = SQUAD_LAYOUT.active
S.PARTY_SET_DATA = SQUAD_LAYOUT.sets
-- The teams whose members carry the dock's organized flag bit (the 11-a-side and 5-a-side teams).
S.FLAG_TEAMS = 2
-- Words of one team set, and of the TeamInfo records a swap copies (the set's story flag after them stays).
S.WPD = S.SET_SIZE / 4
S.TEAM_WORDS = S.TEAMS * S.TEAM_SIZE / 4
-- Member places of one set (the card list of a stored template holds one card id per place).
S.PLACES = S.TEAMS * S.MEMBERS
-- The stored document (JSON): its format version, and the content names of a template in it.
S.DOC_VERSION = 2
local CONTENT = { empty = true, docked = true, stored = true }

--- Result codes of the template commands.
S.code = {
  OK = 0, BAD_ARGS = 1, NOT_READY = 2, BLOCKED_MODE = 3, BUSY = 4, ONLINE = 6, EXCEPTION = 7, FIRST_SLOT = 8, NO_FREE_DOCK = 11,
}

--- `n` clamped to the counts the format holds; `default` when `n` is no number.
function S.clamp_count(n, default)
  n = math.floor(tonumber(n) or default)
  return math.max(S.MIN_COUNT, math.min(S.MAX_COUNT, n))
end

--- A fresh state: templates 1..docks in the docks, the others empty.
function S.fresh(slot, count)
  local st = { slot = slot, docks = {}, templates = {}, fingerprint = 0 }
  for i = 1, S.clamp_count(count, S.MAX_COUNT) do
    st.templates[i] = { content = "empty" }
  end
  for d = 0, S.DOCKS - 1 do
    st.docks[d] = d + 1
    st.templates[d + 1].content = "docked"
  end
  return st
end

--- Grows the list to `count`; only trailing empty templates are removed. Answers the new count.
function S.resize(st, count)
  local want = S.clamp_count(count, #st.templates)
  while #st.templates < want do
    st.templates[#st.templates + 1] = { content = "empty" }
  end
  while #st.templates > want and st.templates[#st.templates].content == "empty" do
    st.templates[#st.templates] = nil
  end
  return #st.templates
end

--- A copy whose templates can change without touching `st` (the byte strings are shared).
function S.copy(st)
  local c = { slot = st.slot, docks = {}, templates = {}, fingerprint = st.fingerprint }
  for d = 0, S.DOCKS - 1 do c.docks[d] = st.docks[d] end
  for i, t in ipairs(st.templates) do
    c.templates[i] = { content = t.content, set = t.set, cards = t.cards, hex = t.hex }
  end
  return c
end

--- How many templates are stored (not docked, not empty).
function S.stored_count(st)
  local n = 0
  for _, t in ipairs(st.templates) do
    if t.content == "stored" then n = n + 1 end
  end
  return n
end

--- The dock (0-based) holding template `n`; nil when it is stored or empty.
function S.dock_of(st, n)
  for d = 0, S.DOCKS - 1 do
    if st.docks[d] == n then return d end
  end
  return nil
end

--- True when every dock holds a different docked template and no other template is marked docked.
function S.is_consistent(st)
  local n = #st.templates
  if n < S.MIN_COUNT or n > S.MAX_COUNT then return false end
  local seen = {}
  for d = 0, S.DOCKS - 1 do
    local t = st.docks[d]
    if type(t) ~= "number" or t < 1 or t > n or seen[t] or st.templates[t].content ~= "docked" then return false end
    seen[t] = true
  end
  for i, t in ipairs(st.templates) do
    if t.content == "docked" and not seen[i] then return false end
  end
  return true
end

--- The byte offset of member `k` of team `t` inside a set.
function S.member_off(t, k)
  return t * S.TEAM_SIZE + S.MEMBER_LIST + k * S.MEMBER_STRIDE
end

--- The word index (1-based) of byte offset `off` of set `d` of a word list.
function S.wi(d, off)
  return d * S.WPD + off / 4 + 1
end
local wi = S.wi

--- The handle of member `k` of team `t` of set `d`.
function S.member_handle(w, d, t, k)
  return w[wi(d, S.member_off(t, k))]
end

--- Replaces handle `from` by `to` in the team fields after the member list of team `t` (aura slots .. counters).
function S.replace_team_field(w, d, t, from, to)
  local any = false
  for off = t * S.TEAM_SIZE + TEAM.aura_slots, t * S.TEAM_SIZE + TEAM.counters - 4, 4 do
    if w[wi(d, off)] == from then
      w[wi(d, off)] = to
      any = true
    end
  end
  return any
end

--- Empties member `k` of team `t` of set `d`; answers the handle it held.
function S.clear_member(w, d, t, k)
  local i = wi(d, S.member_off(t, k))
  local h = w[i]
  w[i] = 0
  w[i + 1] = 0
  if h ~= 0 then S.replace_team_field(w, d, t, h, 0) end
  return h
end

-- The word of a member record that holds its position byte, and the byte inside that word.
local POSITION_BYTE = TEAM.position % 4
local POSITION_WORD = (TEAM.position - POSITION_BYTE) / 4

-- The lowest position no place holds (`held`: { [position] = true }), one of the place group of `position` first.
local function free_position(held, position)
  local group, lowest = VRFW.squads.place_group(position), nil
  for p = 0, S.MEMBERS - 1 do
    if not held[p] then
      if VRFW.squads.place_group(p) == group then return p end
      lowest = lowest or p
    end
  end
  return lowest
end

--- Gives every member place of every team of set `d` its own position, as the game's load does: a team's places hold
--- the positions 0 .. members - 1 once each (0 the keeper, 0x13 the coach), empty places too. The game looks a position
--- up among all of them: with a repeated one an empty place hides the keeper, and with no 0x13 the first player shows
--- as the coach. Players keep theirs before empty places. Answers how many places changed.
function S.settle_positions(w, d)
  local changed = 0
  for t = 0, S.TEAMS - 1 do
    local held, homeless = {}, {}
    for _, filled in ipairs({ true, false }) do
      for k = 0, S.MEMBERS - 1 do
        local i = wi(d, S.member_off(t, k))
        if (w[i] ~= 0) == filled then
          local position = B.byte_of_word(w[i + POSITION_WORD], POSITION_BYTE)
          if position < S.MEMBERS and not held[position] then
            held[position] = true
          else
            homeless[#homeless + 1] = { at = i + POSITION_WORD, position = position }
          end
        end
      end
    end
    for _, place in ipairs(homeless) do
      local position = free_position(held, place.position)
      held[position] = true
      w[place.at] = bor(band(w[place.at], bnot(lshift(0xFF, POSITION_BYTE * 8))), lshift(position, POSITION_BYTE * 8))
      changed = changed + 1
    end
  end
  return changed
end

--- Writes the member counters of every team of set `d`, as the game's recount does.
function S.recount(w, d)
  for t = 0, S.TEAMS - 1 do
    local c = { 0, 0, 0, 0, 0 }
    for k = 0, S.MEMBERS - 1 do
      local i = wi(d, S.member_off(t, k))
      if w[i] ~= 0 then
        c[1] = c[1] + 1
        local g = VRFW.squads.place_group(B.byte_of_word(w[i + POSITION_WORD], POSITION_BYTE)) + 1
        c[g] = c[g] + 1
      end
    end
    local cw = wi(d, t * S.TEAM_SIZE + TEAM.counters)
    w[cw] = bor(band(c[1], 0xFF), lshift(band(c[2], 0xFF), 8), lshift(band(c[3], 0xFF), 16), lshift(band(c[4], 0xFF), 24))
    w[cw + 1] = bor(band(w[cw + 1], 0x00FFFF00), band(c[5], 0xFF), lshift(t, 24))
  end
end

--- The handle and slot of every member of the flagged teams of set `d`: { { team, slot, handle } }.
function S.flag_members(w, d)
  local v = {}
  for t = 0, S.FLAG_TEAMS - 1 do
    for k = 0, S.MEMBERS - 1 do
      local h = S.member_handle(w, d, t, k)
      if h ~= 0 then v[#v + 1] = { t, k, h } end
    end
  end
  return v
end

--- A copy of word list `w`.
function S.copy_words(w)
  local c = {}
  for i = 1, #w do c[i] = w[i] end
  return c
end

-- True when no team of set `d` has a member.
local function set_has_no_members(w, d)
  for t = 0, S.TEAMS - 1 do
    for k = 0, S.MEMBERS - 1 do
      if S.member_handle(w, d, t, k) ~= 0 then return false end
    end
  end
  return true
end

--- True when set `d` was never used: no member and no name.
function S.unused_set(w, d)
  if not set_has_no_members(w, d) then return false end
  local first = wi(d, S.NAME_OFFSET)
  for i = 0, S.NAME_LEN / 4 - 1 do
    if w[first + i] ~= 0 then return false end
  end
  return true
end

--- The first unused set of the `n` sets of `w` (0-based); nil when every set is used.
function S.find_unused_set(w, n)
  for d = 0, n - 1 do
    if S.unused_set(w, d) then return d end
  end
  return nil
end

--- The words of a new template: `w` with the TeamInfo of an unused set (`from`, set `from_d`), or without names, members, captain and coach.
function S.new_template(w, from, from_d)
  local v = S.copy_words(w)
  if from then
    for i = 0, S.TEAM_WORDS - 1 do
      v[wi(0, 0) + i] = from[wi(from_d, 0) + i]
    end
  else
    for t = 0, S.TEAMS - 1 do
      for k = 0, S.MEMBERS - 1 do
        S.clear_member(v, 0, t, k)
      end
      for _, off in ipairs({ TEAM.coach, TEAM.captain_character, TEAM.captain_handle }) do
        v[wi(0, t * S.TEAM_SIZE + off)] = 0
      end
      for i = 0, S.NAME_LEN / 4 - 1 do
        v[wi(0, t * S.TEAM_SIZE + S.NAME_OFFSET) + i] = 0
      end
    end
  end
  S.settle_positions(v, 0)
  S.recount(v, 0)
  return v
end

--- The crc32 of every team name and member handle of the docks: a consistency hint for the log, never an identity.
function S.fingerprint(w)
  local p, n = {}, 0
  for d = 0, S.DOCKS - 1 do
    for t = 0, S.TEAMS - 1 do
      local base = wi(d, t * S.TEAM_SIZE + S.NAME_OFFSET)
      n = n + 1
      p[n] = B.text_of_words(w, base, base + S.NAME_LEN / 4 - 1)
      for k = 0, S.MEMBERS - 1 do
        n = n + 1
        p[n] = B.word_text(S.member_handle(w, d, t, k))
      end
    end
  end
  return VRFW.crc32(table.concat(p))
end

-- `f(key)` once per key: `cache[key]` keeps the answer (false for nil).
local function cached(cache, f, key)
  local c = cache[key]
  if c == nil then
    c = f(key) or false
    cache[key] = c
  end
  return c
end

--- The card id text of member place `k` of team `t` of set `d` in a card list ("" when the place names no card).
function S.card_at(cards, d, t, k)
  local c = cards[(d * S.TEAMS + t) * S.MEMBERS + k + 1]
  return type(c) == "string" and c or ""
end

--- The card id of every member place of the `n` sets of `w` (`card_of(handle)`: the card id the handle plays now, nil
--- when none; "" for an empty place), and how many members name no card.
function S.cards_of(w, card_of, n)
  local out, missing, cache = {}, 0, {}
  for d = 0, n - 1 do
    for t = 0, S.TEAMS - 1 do
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, d, t, k)
        local c = ""
        if h ~= 0 then
          c = cached(cache, card_of, h) or ""
          if c == "" then missing = missing + 1 end
        end
        out[#out + 1] = c
      end
    end
  end
  return out, missing
end

--- The chara_param id and get order of card id text `id`; nil for a personal avatar's id or another text.
function S.card_parts(id)
  local p, o = tostring(id):match("^(%x%x%x%x%x%x%x%x):(%d+)$")
  if not p then return nil end
  return tonumber(p, 16), tonumber(o)
end

--- Puts every member of the `n` sets of `w` on the card `cards` records for its place (card id texts, "" for none). A
--- member whose handle still plays its card (`card_of(handle)`) stays; one whose card holds another handle now
--- (`handle_of(card id)`: a card the box brought back, a copy a fold of cards turned into that card) takes that handle,
--- in its place and in the team fields (captain, aura places); one whose card the slot no longer has, that names no
--- card, or whose card already stands in that team is emptied. Answers the emptied members and how many took a handle.
function S.follow(w, cards, card_of, handle_of, n)
  local dropped, moved, plays, holds = {}, 0, {}, {}
  for d = 0, n - 1 do
    for t = 0, S.TEAMS - 1 do
      local new, taken = {}, {}
      -- the members still on their card first, so a card that moved never takes a place one of them holds
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, d, t, k)
        local card = S.card_at(cards, d, t, k)
        if h ~= 0 and card ~= "" and cached(plays, card_of, h) == card then
          new[k] = h
          taken[h] = true
        end
      end
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, d, t, k)
        if h ~= 0 and new[k] == nil then
          local card = S.card_at(cards, d, t, k)
          local to = card ~= "" and cached(holds, handle_of, card) or false
          if to and to ~= 0 and not taken[to] then
            new[k] = to
            taken[to] = true
            moved = moved + 1
          else
            new[k] = 0
            dropped[#dropped + 1] = { set = d, team = t, slot = k, handle = h, card = card }
          end
        end
      end
      -- one pass over the words, so two members trading handles never undo each other
      local map = {}
      for k, v in pairs(new) do
        local i = wi(d, S.member_off(t, k))
        if w[i] ~= v then
          if map[w[i]] == nil then map[w[i]] = v end
          w[i] = v
          if v == 0 then w[i + 1] = 0 end
        end
      end
      for off = t * S.TEAM_SIZE + TEAM.aura_slots, t * S.TEAM_SIZE + TEAM.counters - 4, 4 do
        local v = map[w[wi(d, off)]]
        if v ~= nil then w[wi(d, off)] = v end
      end
    end
    S.settle_positions(w, d)
    S.recount(w, d)
  end
  return dropped, moved
end

--- The refusal code of a template change in state `f` ({ slot, blocked_mode, job_pending, online }); nil when it may run.
function S.check_fence(f)
  if f.slot < 2 then return S.code.FIRST_SLOT end
  if f.blocked_mode == nil then return S.code.NOT_READY end
  if f.blocked_mode then return S.code.BLOCKED_MODE end
  if f.job_pending == nil then return S.code.NOT_READY end
  if f.job_pending then return S.code.BUSY end
  if f.online then return S.code.ONLINE end
  return nil
end

-- The hex text of byte string `b`.
local function hex_of(b)
  return B.hex_text(b)
end

-- True when `hex` is the hex text of one team set.
local function is_set_hex(hex)
  return type(hex) == "string" and #hex == S.SET_SIZE * 2 and not hex:find("[^%x]")
end

-- The card id list of document entry `list` (one text per member place); nil when it is not one.
local function card_list(list)
  if type(list) ~= "table" or #list ~= S.PLACES then return nil end
  local out = {}
  for i = 1, S.PLACES do
    if type(list[i]) ~= "string" then return nil end
    out[i] = list[i]
  end
  return out
end

--- The document text of `st` (`fp`: the fingerprint of the docks). A stored template
--- keeps its team set as hex (cached on the template) and the card id of each member place (`members`, "" for none).
function S.encode(st, fp)
  local docks, templates = {}, {}
  for d = 0, S.DOCKS - 1 do docks[d + 1] = st.docks[d] end
  for i, t in ipairs(st.templates) do
    if t.content == "stored" then
      t.hex = t.hex or hex_of(t.set)
      templates[i] = { content = "stored", set = t.hex, members = t.cards }
    else
      templates[i] = { content = t.content == "docked" and "docked" or "empty" }
    end
  end
  local text, why = VRFW.json.encode({
    version = S.DOC_VERSION, slot = st.slot,
    fingerprint = fp or 0, docks = docks, templates = templates,
  })
  if not text then error("team templates: document not encoded (" .. tostring(why) .. ")") end
  return text
end

-- The template of document entry `e` (number `i`); nil and why when it is not one.
local function template_of(e, i)
  if type(e) ~= "table" or not CONTENT[e.content] then return nil, "template " .. i .. ": no content" end
  if e.content ~= "stored" then return { content = e.content } end
  if not is_set_hex(e.set) then return nil, "template " .. i .. ": bad team set" end
  local cards = card_list(e.members)
  if not cards then return nil, "template " .. i .. ": bad member list" end
  return { content = "stored", set = B.from_hex_text(e.set), cards = cards, hex = e.set:upper() }
end

--- The state of document text `text`; nil and why when it is damaged or belongs to another slot. A document of
--- another game build is read: the size of each team set tells whether this game can use it.
function S.decode(text, slot)
  if type(text) ~= "string" then return nil, "no document" end
  local d, bad = VRFW.json.decode(text)
  if type(d) ~= "table" then return nil, "not a JSON document (" .. tostring(bad) .. ")" end
  if d.version ~= S.DOC_VERSION then return nil, "unknown version " .. tostring(d.version) end
  if type(d.slot) ~= "number" then return nil, "no slot" end
  if slot and d.slot ~= slot then return nil, string.format("belongs to slot %d, not %d", d.slot, slot) end
  if type(d.docks) ~= "table" or #d.docks ~= S.DOCKS or type(d.templates) ~= "table" then return nil, "no docks or templates" end
  local count = #d.templates
  if count < S.MIN_COUNT or count > S.MAX_COUNT then return nil, "template count " .. count .. " not supported" end
  local st = { slot = d.slot, docks = {}, templates = {}, fingerprint = tonumber(d.fingerprint) or 0 }
  for k = 1, S.DOCKS do
    if type(d.docks[k]) ~= "number" then return nil, "bad dock " .. (k - 1) end
    st.docks[k - 1] = d.docks[k]
  end
  for i = 1, count do
    local t, why = template_of(d.templates[i], i)
    if not t then return nil, why end
    st.templates[i] = t
  end
  if not S.is_consistent(st) then return nil, "inconsistent (docked templates)" end
  return st
end

--- The record text of the team set `set` (bytes) a rival replaced, with the card id of each member place (`cards`).
function S.encode_rival(set, cards)
  local text, why = VRFW.json.encode({ version = 1, set = hex_of(set), members = cards })
  if not text then error("team templates: rival record not encoded (" .. tostring(why) .. ")") end
  return text
end

--- The team set bytes and member card ids of rival record text `text`; nil and why when it is not one.
function S.decode_rival(text)
  local d, bad = VRFW.json.decode(text)
  if type(d) ~= "table" then return nil, "not a JSON document (" .. tostring(bad) .. ")" end
  if d.version ~= 1 then return nil, "unknown version " .. tostring(d.version) end
  if not is_set_hex(d.set) then return nil, "bad team set" end
  local cards = card_list(d.members)
  if not cards then return nil, "bad member list" end
  return B.from_hex_text(d.set), cards
end

--- The numbers of the templates stored in `old` that `new` neither stores nor docks; `emptied` ({ [number] = true },
--- may be nil) names the templates the player emptied on purpose (a delete or a move), which are not lost.
function S.lost(old, new, emptied)
  local out = {}
  for i, t in ipairs(old.templates) do
    local n = new.templates[i]
    if t.content == "stored" and (n == nil or n.content == "empty") and not (emptied and emptied[i]) then
      out[#out + 1] = i
    end
  end
  return out
end

--- Puts the templates of `disk` that the running state lost back into it (same docks only; `emptied` as S.lost);
--- answers their numbers.
function S.heal(st, disk, emptied)
  local restored = {}
  for d = 0, S.DOCKS - 1 do
    if st.docks[d] ~= disk.docks[d] then return restored end
  end
  for _, i in ipairs(S.lost(disk, st, emptied)) do
    while #st.templates < i do st.templates[#st.templates + 1] = { content = "empty" } end
    local t = disk.templates[i]
    st.templates[i] = { content = "stored", set = t.set, cards = t.cards, hex = t.hex }
    restored[#restored + 1] = i
  end
  return restored
end

--- A list of template numbers as text ("2, 15").
function S.numbers_text(list)
  local v = {}
  for i, n in ipairs(list) do v[i] = tostring(n) end
  return table.concat(v, ", ")
end

return S
