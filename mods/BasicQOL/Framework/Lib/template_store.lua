-- Team templates of one save slot: the list 1..count, the game's docks holding some of them, the others stored.
-- Pure helpers over the words of team sets and the stored file format (team_templates.bin, byte-compatible with 0.3.1).
local B = VRFW.bytes

local S = {}

local band, bor, lshift = bit32.band, bit32.bor, bit32.lshift
local SQUAD_LAYOUT = VRFW.squads.layout()
local TEAM = VRFW.game.fields({
  name = "TeamInfo.Name", members = "TeamInfo.Members", aura_slots = "TeamInfo.AuraSlots", counters = "TeamInfo.Counters",
  position = "TeamSetMember.Position",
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
-- Bytes of the identity (chara_param, get order) of every member slot of one set.
S.IDENT_LEN = S.TEAMS * S.MEMBERS * 8

-- The stored file: magic, version, build key, slot, count, fingerprint, docks, then one tagged record per template.
S.MAGIC = "BQTMPLS\0"
S.VERSION = 1
S.HEADER_LEN = 40 + S.DOCKS * 2
S.ZERO_SHA1 = string.rep("\0", 20)
local TAG = { EMPTY = 0, STORED = 1, DOCKED = 2 }

-- The member position byte the game counts in its place groups (RecountTeamInfo).
local POSITION = { COACH = 0x13, SUPPORT_FIRST = 0x10, SUPPORT_SPAN = 2, BENCH_FIRST = 0x14, BENCH_SPAN = 8 }
local GROUP = { PITCH = 1, COACH = 2, SUPPORT = 3, BENCH = 4 }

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
  local c = { slot = st.slot, docks = {}, templates = {}, fingerprint = st.fingerprint, sha1 = st.sha1 }
  for d = 0, S.DOCKS - 1 do c.docks[d] = st.docks[d] end
  for i, t in ipairs(st.templates) do
    c.templates[i] = { content = t.content, set = t.set, idents = t.idents }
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

-- The place group the game counts a member of position byte `pos` in.
local function group_of(pos)
  if pos == POSITION.COACH then return GROUP.COACH end
  if band(pos - POSITION.SUPPORT_FIRST, 0xFF) <= POSITION.SUPPORT_SPAN then return GROUP.SUPPORT end
  if band(pos - POSITION.BENCH_FIRST, 0xFF) <= POSITION.BENCH_SPAN then return GROUP.BENCH end
  return GROUP.PITCH
end

--- Writes the member counters of every team of set `d`, as the game's recount does.
function S.recount(w, d)
  local position_word = (TEAM.position - (TEAM.position % 4)) / 4
  local position_byte = TEAM.position % 4
  for t = 0, S.TEAMS - 1 do
    local c = { 0, 0, 0, 0, 0 }
    for k = 0, S.MEMBERS - 1 do
      local i = wi(d, S.member_off(t, k))
      if w[i] ~= 0 then
        c[1] = c[1] + 1
        local g = group_of(B.byte_of_word(w[i + position_word], position_byte)) + 1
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

--- The words of a new template: `w` with the TeamInfo of an unused set (`from`, set `from_d`), or without names and members.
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
      for i = 0, S.NAME_LEN / 4 - 1 do
        v[wi(0, t * S.TEAM_SIZE + S.NAME_OFFSET) + i] = 0
      end
    end
  end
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

-- The { param, get_order } of handle `h` through `resolve` (false = no live record), once per handle.
local function cached_ident(cache, resolve, h)
  local c = cache[h]
  if c == nil then
    local a, b = resolve(h)
    c = a and { a, b or 0 } or false
    cache[h] = c
  end
  return c
end

--- The identity bytes of every member slot of the `n` sets of `w`, and how many members have no live record.
function S.idents_of(w, resolve, n)
  local p, i, missing, cache = {}, 0, 0, {}
  for d = 0, n - 1 do
    for t = 0, S.TEAMS - 1 do
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, d, t, k)
        local par, ord = 0, 0
        if h ~= 0 then
          local c = cached_ident(cache, resolve, h)
          if c then par, ord = c[1], c[2] else missing = missing + 1 end
        end
        i = i + 1
        p[i] = B.word_text(par) .. B.word_text(ord)
      end
    end
  end
  return table.concat(p), missing
end

--- The (chara_param, get order) of every member slot the identity bytes `idents` of one set record, empty slots left out.
function S.ident_pairs(idents)
  local out = {}
  for i = 0, S.TEAMS * S.MEMBERS - 1 do
    local par, ord = B.read_word(idents, i * 8) or 0, B.read_word(idents, i * 8 + 4) or 0
    if par ~= 0 and ord ~= 0 then out[#out + 1] = { par, ord } end
  end
  return out
end

--- Empties every member of the `n` sets of `w` that is no longer the character `idents` recorded; answers the dropped members.
function S.validate(w, idents, resolve, n)
  local dropped, cache = {}, {}
  for d = 0, n - 1 do
    for t = 0, S.TEAMS - 1 do
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, d, t, k)
        if h ~= 0 then
          local off = ((d * S.TEAMS + t) * S.MEMBERS + k) * 8
          local wp, wo = B.read_word(idents, off) or 0, B.read_word(idents, off + 4) or 0
          local ok = false
          if wp ~= 0 or wo ~= 0 then
            local c = cached_ident(cache, resolve, h)
            ok = c and c[1] == wp and c[2] == wo or false
          end
          if not ok then
            S.clear_member(w, d, t, k)
            dropped[#dropped + 1] = { set = d, team = t, slot = k, handle = h, param = wp, order = wo }
          end
        end
      end
    end
    S.recount(w, d)
  end
  return dropped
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

local function u16_text(v)
  return string.char(band(v, 0xFF), band(math.floor(v / 256), 0xFF))
end

local function read_u16(s, off)
  local a, b = s:byte(off + 1, off + 2)
  return a + b * 256
end

--- The file bytes of `st` (`sha1`: the 20-byte build key, `fp`: the fingerprint of the docks).
function S.encode(st, sha1, fp)
  local p = {
    S.MAGIC, B.word_text(S.VERSION), B.padded(sha1 or "", 20),
    string.char(st.slot, 0), u16_text(#st.templates), B.word_text(fp or 0),
  }
  for d = 0, S.DOCKS - 1 do p[#p + 1] = u16_text(st.docks[d]) end
  for _, t in ipairs(st.templates) do
    if t.content == "stored" then
      p[#p + 1] = string.char(TAG.STORED)
      p[#p + 1] = t.set
      p[#p + 1] = t.idents
    elseif t.content == "docked" then
      p[#p + 1] = string.char(TAG.DOCKED)
    else
      p[#p + 1] = string.char(TAG.EMPTY)
    end
  end
  local body = table.concat(p)
  return body .. B.word_text(VRFW.crc32(body))
end

-- The body (without its crc) of a file; nil and why when the magic or the crc is wrong.
local function checked_body(data)
  if type(data) ~= "string" or #data < S.HEADER_LEN + 4 or data:sub(1, #S.MAGIC) ~= S.MAGIC then
    return nil, "not a team template file (magic)"
  end
  local body = data:sub(1, #data - 4)
  if VRFW.crc32(body) ~= B.read_word(data, #data - 4) then
    return nil, "crc mismatch (file damaged)"
  end
  return body
end

-- Why a file of build key `fsha` and slot `fslot` does not belong to `slot` / `sha1`; nil when it does.
local function owner_problem(fsha, fslot, slot, sha1)
  if sha1 and fsha ~= sha1 and fsha ~= S.ZERO_SHA1 then
    return "written for another nie.exe (SHA-1 differs)"
  end
  if slot and fslot ~= slot then
    return string.format("belongs to slot %d, not %d", fslot, slot)
  end
  return nil
end

--- The state of file bytes `data`; nil and why when the file is damaged or belongs to another slot / build.
function S.decode(data, slot, sha1)
  local body, bad = checked_body(data)
  if not body then return nil, bad end
  local ver = B.read_word(data, 8)
  if ver ~= S.VERSION then return nil, "unknown version " .. tostring(ver) end
  local fsha, fslot = data:sub(13, 32), data:byte(33)
  local problem = owner_problem(fsha, fslot, slot, sha1)
  if problem then return nil, problem end
  local count = read_u16(data, 34)
  if count < S.MIN_COUNT or count > S.MAX_COUNT then return nil, "template count " .. count .. " not supported" end
  local st = { slot = fslot, docks = {}, templates = {}, fingerprint = B.read_word(data, 36), sha1 = fsha }
  for d = 0, S.DOCKS - 1 do st.docks[d] = read_u16(data, 40 + d * 2) end
  local p, blen = S.HEADER_LEN, #body
  for i = 1, count do
    if p + 1 > blen then return nil, "truncated" end
    local tag = body:byte(p + 1)
    p = p + 1
    if tag == TAG.EMPTY then
      st.templates[i] = { content = "empty" }
    elseif tag == TAG.DOCKED then
      st.templates[i] = { content = "docked" }
    elseif tag == TAG.STORED then
      if p + S.SET_SIZE + S.IDENT_LEN > blen then return nil, "truncated" end
      st.templates[i] = { content = "stored", set = body:sub(p + 1, p + S.SET_SIZE), idents = body:sub(p + S.SET_SIZE + 1, p + S.SET_SIZE + S.IDENT_LEN) }
      p = p + S.SET_SIZE + S.IDENT_LEN
    else
      return nil, "bad template tag " .. tostring(tag)
    end
  end
  if p ~= blen then return nil, "trailing bytes" end
  if not S.is_consistent(st) then return nil, "inconsistent (docked templates)" end
  return st
end

--- The numbers of the templates stored in `old` that `new` neither stores nor docks.
function S.lost(old, new)
  local out = {}
  for i, t in ipairs(old.templates) do
    local n = new.templates[i]
    if t.content == "stored" and (n == nil or n.content == "empty") then out[#out + 1] = i end
  end
  return out
end

--- Puts the templates of `disk` that the running state lost back into it (same docks only); answers their numbers.
function S.heal(st, disk)
  local restored = {}
  for d = 0, S.DOCKS - 1 do
    if st.docks[d] ~= disk.docks[d] then return restored end
  end
  for _, i in ipairs(S.lost(disk, st)) do
    while #st.templates < i do st.templates[#st.templates + 1] = { content = "empty" } end
    local t = disk.templates[i]
    st.templates[i] = { content = "stored", set = t.set, idents = t.idents }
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
