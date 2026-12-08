-- Team loadouts: the store of what each player carries in each team (docs/framework/team-loadout.md) and of each card's
-- builds (docs/framework/build-store.md). The menu side (Features/Docks/Patches/all/018_team_loadout.lua) reads the
-- players and writes them; this script keeps, per save slot: each team slot's record (card, appearance), each team's
-- saved sets of each player, and each card's builds (saved builds below the first extra slot, extra builds from it up).

TeamLoadout = TeamLoadout or {}

local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("team_loadout")
local Keys = VRFW.save.card_keys
local Shape = require "lib/team_loadout/shape"

-- version 4 keyed every player by card id (docs/framework/card-id.md); version 5 keeps team slots (card, appearance)
-- and build kinds with extra builds (player builds v2 phase 2); version 6 keeps the builds as the cards' sets and every
-- team slot names the set it plays (docs/plans/bank-sets.md)
local FILE_VERSION = 6
local PARTY = "vrfw_team_loadout_party"
local FIRST_TEAM = 0 -- the team of a squad that plays (the others are the bench pages of that squad)
local EXTRA_FIRST_KEY = "limits.extra_build_first"

-- The first extra build slot ([config.limits] extra_build_first); nil and why when the config gives no whole number >= 1.
local function extra_first()
  local n = tonumber(VRFW.config(EXTRA_FIRST_KEY, nil))
  if n == nil or n < 1 or n ~= math.floor(n) then
    return nil, "[config.limits] extra_build_first is not a whole number >= 1"
  end
  return n
end

-- Where version 5 keeps its orphans, for the store's reclaim of a personal avatar's entries.
local function orphan_spots(d)
  local o = type(d.orphans) == "table" and d.orphans or {}
  local first = extra_first()
  local spots = {}
  for _, store in ipairs({ "teams", "sets" }) do
    for key, kept in pairs(type(o[store]) == "table" and o[store] or {}) do
      local live = type(d[store]) == "table" and d[store][key] or nil
      if type(live) == "table" then
        spots[#spots + 1] = { live, kept, store == "teams" and Shape.appearances_of_record or nil }
      end
    end
  end
  if first ~= nil then
    spots[#spots + 1] = { d.builds, o.builds, function(library) return Shape.saved_library(library, first) end }
  end
  if type(d.active) == "table" and type(d.active.members) == "table" then
    spots[#spots + 1] = { list = d.active.members, orphans = o.members }
  end
  return spots
end

-- The build field's key (defined below, read by the 5 -> 6 migration).
local build_field

-- The appearance list of a decoded team entry (a version 5 list, kept as it is).
local function appearance_list(value)
  if type(value) ~= "table" then return nil end
  local out = {}
  for _, a in ipairs(value) do
    out[#out + 1] = type(a) == "table" and { record = type(a.record) == "string" and a.record or nil,
      build = tonumber(a.build) } or {}
  end
  return #out > 0 and out or nil
end

local DOC = VRFW.save.doc.new("vrfw_team_loadouts.json", {
  version = FILE_VERSION,
  stage = true,
  card_keys = true,
  log = "team_loadout",
  orphans = orphan_spots,
  default = function() return { version = FILE_VERSION, seeded = false, teams = {}, sets = {}, builds = {}, orphans = {} } end,
  -- Version 1 kept no saved sets (they start empty); version 2 kept no build library: the saved sets are copied into it;
  -- version 3 keyed the players by handle; version 4 kept one record per card and team and no build kinds; version 5
  -- kept each team slot's dock build in its record and the saved builds apart.
  migrate = function(d, slot)
    local from = tonumber(d.version)
    if from ~= 1 and from ~= 2 and from ~= 3 and from ~= 4 and from ~= 5 then
      return nil, "version " .. tostring(d.version) .. " is unknown"
    end
    local first, fwhy = extra_first()
    if not first then
      warn(string.format("slot %s: vrfw_team_loadouts.json version %d not migrated: %s", tostring(slot), from, fwhy))
      return nil, "waiting"
    end
    local copied, moved, lost = 0, 0, 0
    if from < 4 then
      local club, why = Keys.club()
      if not club then
        info(string.format("slot %s: vrfw_team_loadouts.json version %d waits for the slot's cards (%s)", tostring(slot), from, tostring(why)))
        return nil, "waiting"
      end
      if from == 1 then d.sets = {} end
      d.sets = type(d.sets) == "table" and d.sets or {}
      if from < 3 then
        d.builds, copied = Shape.library_from_sets(d, first)
        d.choices = {}
      end
      moved, lost = Shape.by_card_ids(d, club, Keys.rekey, u32)
    end
    if from < 5 then
      local st = Shape.to_v5(d, first)
      info(string.format("slot %s: vrfw_team_loadouts.json version %d -> 5 (%d saved set(s) copied into the build libraries; %d player entries keyed by card id, %d kept as orphans; %d dock record(s) as team slot appearance 1, %d saved build(s), %d moved below slot %d, %d kept aside, %d build choice(s) dropped)",
        tostring(slot), from, copied, moved, lost, st.records, st.builds, st.renumbered, first, st.aside, st.choices))
    else
      d.teams = type(d.teams) == "table" and d.teams or {}
    end
    local s6 = Shape.to_v6(d, first, build_field())
    d.version = FILE_VERSION
    info(string.format("slot %s: vrfw_team_loadouts.json version %d -> %d (%d team slot build(s) as sets, %d saved build(s) as sets, %d kept aside)",
      tostring(slot), from, FILE_VERSION, s6.team_sets, s6.saved_sets, s6.aside))
    return d
  end,
  decode = function(d)
    local teams = {}
    for key, team in pairs(type(d.teams) == "table" and d.teams or {}) do
      local out = {}
      for card, value in pairs(type(team) == "table" and team or {}) do out[card] = appearance_list(value) end
      if next(out) ~= nil then teams[key] = out end
    end
    d.teams = teams
    d.sets = type(d.sets) == "table" and d.sets or {}
    d.builds = type(d.builds) == "table" and d.builds or {}
    d.orphans = type(d.orphans) == "table" and d.orphans or {}
    d.seeded = d.seeded == true
    if type(d.active) ~= "table" or type(d.active.key) ~= "string" then
      d.active = nil
    end
    d.version = FILE_VERSION
    return d
  end,
})

local function hex(handle)
  return string.format("%08X", u32(handle))
end

-- The store key of saved card `handle`: his card id; nil for a card without one (a match copy, a stale handle).
local function card(handle)
  return Keys.of(handle)
end

-- The store key of a handle hex word of the menu; nil when it names no card.
local function card_of_word(word)
  return card(tonumber(tostring(word), 16))
end

local function integer(v)
  return VRFW.value.integer(v, nil)
end

-- An appearance number (a whole number >= 1, 1 when nil); nil for another value.
local function appearance_of(k)
  if k == nil then return 1 end
  local n = integer(k)
  return (n ~= nil and n >= 1) and n or nil
end

local first_warned = false
-- The document of the active slot, the slot and the first extra build slot; nil on no slot, a slot a mode reserved,
-- a file whose migration waits, or no extra build limit in the config.
local function slot_doc()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then
    return nil
  end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then
    return nil
  end
  local first, why = extra_first()
  if first == nil then
    if not first_warned then warn(why .. ": the team loadouts are not used") end
    first_warned = true
    return nil
  end
  local doc = DOC:get(slot)
  -- a file whose migration waits for the slot's cards answers nothing until they are in memory
  if type(doc) ~= "table" or DOC:is_waiting(slot) then
    return nil
  end
  return doc, slot, first
end

-- The VRFW.State key of the team set in use (the one a lineup shows, else the one a team list shows, else the active
-- one; -1 = none) and the signal of a roster write, sent when it changes (Features/Docks/Code/team_loadout.toml).
local WORN_SET_STATE, ROSTER_SIGNAL = "VRFW.team_loadout.worn_set", "VRFW.team_roster"
local published = nil   -- "set:members" last published

-- Per save slot, memory only (a restart or a slot load forgets them): the team set a lineup screen shows, while the
-- players wear that team's builds, and the team set a team list shows (its builds are not worn).
local SHOWN, VIEWED = {}, {}
-- The menu feed of the shown team set (-1 = none), sent when SHOW changes it: a lineup screen hears that another screen
-- let its team go without asking CMND_VRFW_TEAM_LOADOUT_SHOWN on a timer (owner log 2026-12-06: ~4 reads a second).
local SHOWN_FEED = "VRFW.team_loadout_shown"
-- Per save slot, memory only: the member handles ACTIVATE was given ({ key, set, members, base_key, base }, hex words):
-- a card's later appearances play under handles of their own (shadow records, docs/framework/shadow-records.md) that a
-- card id cannot name, so STATE answers the handles the menu passed while the worn team is the same.
local HANDLES = {}

-- The team set a team list shows on the active slot; nil when none, or while a lineup shows a team (the worn one wins).
local function viewed_set()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or SHOWN[slot] ~= nil then
    return nil
  end
  return VIEWED[slot]
end

-- Publishes the team set in use (a team list's shown set, else the worn team set of document `doc`, nil = none) and
-- signals a roster write when it or the worn members changed.
local function publish_worn(doc)
  local a = doc ~= nil and doc.active or nil
  local set = viewed_set()
  if set == nil then
    set = a ~= nil and integer(a.set) or -1
  end
  local now = tostring(set) .. ":" .. table.concat(a ~= nil and a.members or {}, ",")
  if now == published then return end
  published = now
  local ok, e = pcall(VRFW.state.set, WORN_SET_STATE, set)
  if not ok then warn("worn team set not published: " .. tostring(e)) end
  local sent, serr = pcall(VRFW.signal, ROSTER_SIGNAL)
  if not sent then warn("signal " .. ROSTER_SIGNAL .. " not sent: " .. tostring(serr)) end
end

local function save(doc, slot, what)
  local ok, why = DOC:put(doc, slot)
  if not ok then
    warn(string.format("slot %d: %s not kept (%s)", slot, what, tostring(why)))
  end
  return ok
end

-- The words of a comma list, empty entries left out.
local function words(text)
  local out = {}
  for w in tostring(text or ""):gmatch("[^,]+") do
    out[#out + 1] = w
  end
  return out
end

-- The member handles of team `team` (the playing team when nil) of team set `set` as hex words; nil when the party cannot be read.
local function members_of(set, team)
  set, team = integer(set), integer(team) or FIRST_TEAM
  if set == nil or set < 0 or team < 0 then
    return nil
  end
  local okp, party = pcall(VRFW.game.global, PARTY)
  if not okp or party == nil then
    return nil
  end
  local squad = VRFW.squads.squad(set, party)
  if squad == nil then
    return nil
  end
  local out = {}
  for _, m in ipairs(VRFW.squads.members(squad, team)) do
    out[#out + 1] = hex(m.handle)
  end
  return out
end

-- The mods' rewriters of their texts in the store ([[VRFW.TeamLoadout.Field]]), read once: { { mod, field, rewrite, library } }.
local FIELD_TYPE = "VRFW.TeamLoadout.Field"
local REWRITERS = nil
local function rewriters()
  if REWRITERS ~= nil then return REWRITERS end
  REWRITERS = {}
  local schema, why = VRFW.declarations.schema(FIELD_TYPE)
  if not schema then
    warn(tostring(why) .. ": no mod rewrites its team loadout texts")
    return REWRITERS
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    REWRITERS[#REWRITERS + 1] = { mod = d.mod, field = d.v.field, rewrite = d.v.rewrite, library = d.v.library == true }
  end
  return REWRITERS
end

local BUILD_FIELD = false
-- The build field: the record line key whose texts are the builds (the [[VRFW.TeamLoadout.Field]] declared with
-- `library = true`, the first in load order); nil when no mod declares one.
function build_field()
  if BUILD_FIELD ~= false then return BUILD_FIELD end
  BUILD_FIELD = nil
  for _, r in ipairs(rewriters()) do
    if r.library and type(r.field) == "string" then
      if BUILD_FIELD == nil then
        BUILD_FIELD = r.field
      else
        warn(string.format("%s also declares a build field (%s): %s stays the build field", tostring(r.mod), r.field, BUILD_FIELD))
      end
    end
  end
  return BUILD_FIELD
end

-- Card ids `ids` as the handles they hold now, "h,h,..." (a card that left the bank is left out).
local function live_hexes(ids, live)
  local list = {}
  for _, id in ipairs(ids or {}) do
    if live[id] then list[#list + 1] = hex(live[id]) end
  end
  return table.concat(list, ",")
end

-- CMND_VRFW_TEAM_LOADOUT_STATE () -> usable, seeded, worn team key ("" = none), its team set (-1 = none), its members
-- "h,h,...", the active team key whose other players still wear its builds while the worn team is shown ("" = none),
-- those players "h,h,..."
function TeamLoadout.State()
  local doc = slot_doc()
  if doc == nil then
    return false, false, "", -1, "", "", ""
  end
  local a = doc.active
  if a == nil then
    return true, doc.seeded, "", -1, "", "", ""
  end
  local base = a.base or {}
  local ok, slot = pcall(VRFW.slots.active)
  local given = ok and HANDLES[slot] or nil
  if given ~= nil and given.key == a.key and given.set == (integer(a.set) or -1) and given.base_key == (base.key or "") then
    return true, doc.seeded, a.key, given.set, given.members, given.base_key, given.base
  end
  local live = Keys.handles()
  return true, doc.seeded, a.key, integer(a.set) or -1, live_hexes(a.members, live), base.key or "",
    live_hexes(base.members, live)
end

-- CMND_VRFW_TEAM_LOADOUT_MEMBERS (team set[, team]) -> the member handles of that team (the playing team when nil) as "h,h,..."; nil when unreadable
function TeamLoadout.Members(set, team)
  local list = members_of(set, team)
  if list == nil then
    return nil
  end
  return table.concat(list, ",")
end

-- The card ids of a handle list "h,h,...".
local function card_ids(list)
  local ids = {}
  for _, word in ipairs(words(list)) do ids[#ids + 1] = card_of_word(word) end
  return ids
end

-- CMND_VRFW_TEAM_LOADOUT_ACTIVATE (team key, team set, members "h,h,..." (a card once per appearance), seeded[, base key,
-- base members "h,h,..."]) -> true when kept: the team whose builds its members wear, and the active team whose other
-- players still wear its builds meanwhile (none when no base key)
function TeamLoadout.Activate(key, set, members, seeded, base_key, base_members)
  local doc, slot = slot_doc()
  if doc == nil or type(key) ~= "string" or key == "" then
    return false
  end
  local before = doc.active and doc.active.key or ""
  local base = nil
  if type(base_key) == "string" and base_key ~= "" and base_key ~= key then
    base = { key = base_key, members = card_ids(base_members) }
  end
  doc.active = { key = key, set = integer(set) or -1, members = card_ids(members), base = base }
  HANDLES[slot] = { key = key, set = doc.active.set, members = tostring(members or ""), base_key = base and base_key or "",
    base = base and tostring(base_members or "") or "" }
  if seeded == true then
    doc.seeded = true
  end
  if before ~= key then
    info(string.format("slot %d: active team %s (was %s), %d member(s)", slot, key, before == "" and "none" or before, #doc.active.members))
  end
  publish_worn(doc)
  return save(doc, slot, "active team " .. key)
end

-- CMND_VRFW_TEAM_LOADOUT_SHOW (team set, -1 = none) -> true when kept: the team the players wear while a lineup shows it
function TeamLoadout.Show(set)
  local ok, slot = pcall(VRFW.slots.active)
  local n = integer(set)
  if not ok or type(slot) ~= "number" or slot == 0 or n == nil then
    return false
  end
  local was = SHOWN[slot]
  SHOWN[slot] = n >= 0 and n or nil
  VRFW.menu_feed.set(SHOWN_FEED, { SHOWN[slot] or -1 })
  -- a lineup let its team go over a team list: the list's team set is the one in use again at once
  if was ~= nil and SHOWN[slot] == nil and VIEWED[slot] ~= nil then
    publish_worn(slot_doc())
  end
  return true
end

-- CMND_VRFW_TEAM_LOADOUT_VIEW (team set, -1 = none) -> true when kept: the team set a team list shows, published as the
-- team set in use (the roles its staff slots give, its roster places) while no lineup shows one; its builds are not worn
function TeamLoadout.View(set)
  local ok, slot = pcall(VRFW.slots.active)
  local n = integer(set)
  if not ok or type(slot) ~= "number" or slot == 0 or n == nil then
    return false
  end
  VIEWED[slot] = n >= 0 and n or nil
  publish_worn(slot_doc())
  return true
end

-- CMND_VRFW_TEAM_LOADOUT_SHOWN () -> the team set a lineup shows (the players wear its builds), -1 when none
function TeamLoadout.Shown()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok then
    return -1
  end
  return SHOWN[slot] or -1
end

-- CMND_VRFW_TEAM_LOADOUT_RELEASE () -> true when kept: no team is active (the active set holds none)
function TeamLoadout.Release()
  local doc, slot = slot_doc()
  if doc == nil or doc.active == nil then
    return false
  end
  local before = doc.active.key
  doc.active = nil
  info(string.format("slot %d: active team %s released", slot, tostring(before)))
  publish_worn(doc)
  return save(doc, slot, "release of " .. tostring(before))
end

-- CMND_VRFW_TEAM_LOADOUT_GET (team key, charaStHdl[, appearance]) -> the record that team slot plays (its extra build in
-- the build field when it plays one); nil when it has none
function TeamLoadout.Get(key, handle, appearance)
  local doc, _, first = slot_doc()
  local h, k = handle ~= nil and card(handle) or nil, appearance_of(appearance)
  if doc == nil or type(key) ~= "string" or h == nil or k == nil then
    return nil
  end
  return (Shape.record_of(doc, key, h, k, build_field(), first))
end

-- CMND_VRFW_TEAM_LOADOUT_PUT (team keys "k,k,...", charaStHdl, record[, appearance]) -> how many teams keep the record
-- now; a team slot that plays an extra build keeps the build field's line in that build
function TeamLoadout.Put(keys, handle, record, appearance)
  local doc, slot, first = slot_doc()
  local h, k, count = handle ~= nil and card(handle) or nil, appearance_of(appearance), 0
  if doc == nil or h == nil or k == nil or type(record) ~= "string" or record == "" then
    return 0
  end
  local field = build_field()
  for _, key in ipairs(words(keys)) do
    Shape.put(doc, key, h, k, record, field, first)
    count = count + 1
  end
  if count == 0 or not save(doc, slot, "record of " .. h) then
    return 0
  end
  return count
end

-- CMND_VRFW_TEAM_LOADOUT_PUT_RECORDS (team key, records "<hex handle>\31<record>" joined by "\30", VRFW.team_loadout.pack)
-- -> how many records team `key` keeps now (team slot appearance 1 of each card); the document is written once for
-- all of them (a pasted team: one PUT per member re-encoded the whole document each time)
function TeamLoadout.PutRecords(key, packed)
  local doc, slot, first = slot_doc()
  if doc == nil or type(key) ~= "string" or key == "" or type(packed) ~= "string" then
    return 0
  end
  local field, count = build_field(), 0
  for entry in packed:gmatch("[^\30]+") do
    local word, record = entry:match("^(%x+)\31(.+)$")
    local h = word ~= nil and card_of_word(word) or nil
    if h ~= nil then
      Shape.put(doc, key, h, 1, record, field, first)
      count = count + 1
    end
  end
  if count == 0 or not save(doc, slot, count .. " record(s) of " .. key) then
    return 0
  end
  return count
end

-- CMND_VRFW_TEAM_LOADOUT_DROP (team key[, charaStHdl[, appearance]]) -> how many records were dropped; no handle drops
-- the whole team and its saved sets, no appearance every appearance of the card (the later ones move down one)
function TeamLoadout.Drop(key, handle, appearance)
  local doc, slot = slot_doc()
  local team = doc ~= nil and type(key) == "string" and doc.teams[key] or nil
  if team == nil then
    return 0
  end
  local count = 0
  if handle == nil or handle == 0 then
    for _, list in pairs(team) do
      for _, a in ipairs(list) do if a.record ~= nil then count = count + 1 end end
    end
    doc.teams[key] = nil
    doc.sets[key] = nil
  elseif card(handle) ~= nil then
    count = Shape.drop(doc, key, card(handle), appearance ~= nil and appearance_of(appearance) or nil)
  end
  if count > 0 and save(doc, slot, "drop in " .. key) then
    info(string.format("slot %d: %s: %d record(s) dropped", slot, key, count))
    return count
  end
  return 0
end

-- The build library of player `h` (card id) ({ [slot text] = build }); made when `make` (nil `h`: none).
local function library_of(doc, h, make)
  if h == nil then return nil end
  local library = doc.builds[h]
  if library == nil and make then
    library = {}
    doc.builds[h] = library
  end
  return library
end

-- The kept teams whose key starts with `prefix` and is not in `alive` ({ [key] = true }), sorted.
local function gone_teams(doc, prefix, alive)
  local seen, out = {}, {}
  for _, store in ipairs({ doc.teams, doc.sets }) do
    for key in pairs(store) do
      if not seen[key] and not alive[key] and key:sub(1, #prefix) == prefix then
        seen[key] = true
        out[#out + 1] = key
      end
    end
  end
  table.sort(out)
  return out
end

-- Team `key`'s field `field` values and saved sets into its cards' libraries; answers how many were added and false when
-- a library had no free saved slot for one of them (the team then stays).
local function keep_in_libraries(doc, key, field, no_build, first)
  local kept, fits = 0, true
  for h, list in pairs(doc.teams[key] or {}) do
    for _, a in ipairs(list) do
      local value = Shape.field_value(a.record, field)
      if value ~= nil and value ~= no_build then
        local r = Shape.library_add(library_of(doc, h, true), value, "", first)
        if r == true then kept = kept + 1 elseif r == nil then fits = false end
      end
    end
  end
  for h, sets in pairs(doc.sets[key] or {}) do
    local added, full = Shape.library_add_sets(library_of(doc, h, true), sets, first)
    kept = kept + added
    if full > 0 then fits = false end
  end
  return kept, fits
end

-- CMND_VRFW_TEAM_LOADOUT_KEEP_GONE (live team keys "k,k,...", key prefix, field key[, a value that is no build]) -> kept,
-- gone. A kept team whose key starts with the prefix and is not listed (a deleted or replaced dock; never the active
-- team) goes: the sets its team slots played stay on the cards; a build line a record still holds (one that found no
-- set slot at the version 6 migration) and the team's saved sets become sets of the card (once per text). A team whose
-- builds do not all find a free set slot stays, so no build is lost.
function TeamLoadout.KeepGone(live, prefix, field, no_build)
  local doc, save_slot, first = slot_doc()
  if doc == nil or type(prefix) ~= "string" or prefix == "" or type(field) ~= "string" then
    return 0, 0
  end
  local alive = {}
  for _, key in ipairs(words(live)) do alive[key] = true end
  if next(alive) == nil then
    return 0, 0
  end
  if doc.active ~= nil then
    alive[doc.active.key] = true
    if doc.active.base ~= nil then alive[doc.active.base.key] = true end
  end
  local gone = gone_teams(doc, prefix, alive)
  if #gone == 0 then
    return 0, 0
  end
  local kept, dropped = 0, {}
  for _, key in ipairs(gone) do
    local n, fits = keep_in_libraries(doc, key, field, no_build, first)
    kept = kept + n
    if fits then
      doc.teams[key], doc.sets[key] = nil, nil
      dropped[#dropped + 1] = key
    else
      warn(string.format("slot %d: gone team %s kept: a card's saved builds are full", save_slot, key))
    end
  end
  for h, library in pairs(doc.builds) do
    if next(library) == nil then doc.builds[h] = nil end
  end
  if not save(doc, save_slot, #gone .. " gone team(s)") then
    return 0, 0
  end
  info(string.format("slot %d: %d gone team(s) dropped (%s), %d build(s) kept in the cards' libraries", save_slot, #dropped,
    table.concat(dropped, ", "), kept))
  return kept, #dropped
end

-- Saved sets: numbered slots of each player in each team; the commands read and write those of the active team.

local function active_key(doc)
  return doc ~= nil and doc.active ~= nil and doc.active.key or nil
end

-- The saved sets of player `h` (card id) in team `key` ({ [slot text] = { text, match } }); made when `make` (nil `h`: none).
local function sets_of(doc, key, h, make)
  if h == nil then return nil end
  local team = doc.sets[key]
  if team == nil and make then
    team = {}
    doc.sets[key] = team
  end
  local sets = team ~= nil and team[h] or nil
  if sets == nil and make then
    sets = {}
    team[h] = sets
  end
  return sets
end

-- Drops the empty tables of player `h` (card id) in team `key`.
local function prune(doc, key, h)
  local team = doc.sets[key]
  if team ~= nil and team[h] ~= nil and next(team[h]) == nil then
    team[h] = nil
  end
  if team ~= nil and next(team) == nil then
    doc.sets[key] = nil
  end
end

-- A slot number (a whole number >= 0); nil otherwise.
local function slot_of(value)
  local n = integer(value)
  return (n ~= nil and n >= 0) and n or nil
end

-- A set slot number (a whole number from the first set slot to below the first extra slot); nil otherwise.
local function set_slot_of(value, first)
  local n = slot_of(value)
  return Shape.is_set_slot(n, first) and n or nil
end

-- The lowest slot of `sets` ({ [slot text] = { text, match } }) below `below` whose match is listed in `matches`; -1 when none.
local function find_in(sets, matches, below)
  if sets == nil or type(matches) ~= "string" then
    return -1
  end
  local wanted = {}
  for m in matches:gmatch("[^\n]+") do
    wanted[m] = true
  end
  local best = -1
  for s, set in pairs(sets) do
    local n = slot_of(tonumber(s))
    local m = type(set) == "table" and set.match or ""
    if n ~= nil and (below == nil or n < below) and (best < 0 or n < best) and wanted[m] then
      best = n
    end
  end
  return best
end

-- CMND_VRFW_TEAM_LOADOUT_SET_GET (charaStHdl, slot) -> the text and match of that saved set in the active team; nil when the slot is empty
function TeamLoadout.SetGet(handle, slot)
  local doc = slot_doc()
  local key, n = active_key(doc), slot_of(slot)
  if key == nil or n == nil or handle == nil then
    return nil
  end
  local sets = sets_of(doc, key, card(handle), false)
  local set = sets ~= nil and sets[tostring(n)] or nil
  if type(set) ~= "table" then
    return nil
  end
  return set.text, set.match
end

-- CMND_VRFW_TEAM_LOADOUT_SET_PUT (charaStHdl, slot, text, match) -> true when kept in the active team; an empty text empties the slot
function TeamLoadout.SetPut(handle, slot, text, match)
  local doc, save_slot = slot_doc()
  local key, n = active_key(doc), slot_of(slot)
  local h = handle ~= nil and card(handle) or nil
  if key == nil or n == nil or h == nil or type(text) ~= "string" then
    return false
  end
  local sets = sets_of(doc, key, h, true)
  sets[tostring(n)] = text ~= "" and { text = text, match = type(match) == "string" and match or "" } or nil
  prune(doc, key, h)
  return save(doc, save_slot, string.format("saved set %d of %s in %s", n, h, key))
end

-- Text `text` of player `h` (card id) through rewriter `r`: the new text and match, or nil when it keeps the text.
local function rewritten(r, text, h)
  local ok, new, match = pcall(VRFW.call_export, r.mod, r.rewrite, text, h)
  if not ok then
    warn(string.format("%s.%s failed (%s): text kept", tostring(r.mod), tostring(r.rewrite), tostring(new)))
    return nil
  end
  if type(new) ~= "string" or new == "" or new == text then return nil end
  return new, type(match) == "string" and match or nil
end

-- Record `record` ("<key>=<value>" lines) with the value of line `field` through rewriter `r`; nil when unchanged.
local function rewritten_record(r, record, h)
  local prefix, lines, changed = r.field .. "=", {}, false
  for line in tostring(record):gmatch("[^\n]+") do
    if line:sub(1, #prefix) == prefix then
      local new = rewritten(r, line:sub(#prefix + 1), h)
      if new then line, changed = prefix .. new, true end
    end
    lines[#lines + 1] = line
  end
  return changed and table.concat(lines, "\n") or nil
end

-- A list of sets or builds ({ [slot] = { text, match } }) of player `h` through rewriter `r`: how many changed.
local function rewrite_sets(r, sets, h)
  local n = 0
  for _, set in pairs(type(sets) == "table" and sets or {}) do
    if type(set) == "table" and type(set.text) == "string" then
      local new, match = rewritten(r, set.text, h)
      if new then
        set.text, set.match, n = new, match or set.match, n + 1
      end
    end
  end
  return n
end

--- Hands every stored text of the active slot to the mods' rewriters ([[VRFW.TeamLoadout.Field]]): the field's lines of
--- every team slot's record, and with `library` the saved sets and every build of the card (saved and extra). Answers
--- how many texts changed.
function TeamLoadout.Rewrite()
  local list = rewriters()
  if #list == 0 then return 0 end
  local doc, save_slot = slot_doc()
  if doc == nil then return 0 end
  local changed = 0
  for _, r in ipairs(list) do
    for _, team in pairs(doc.teams) do
      for h, appearances in pairs(team) do
        for _, a in ipairs(appearances) do
          local new = type(a.record) == "string" and rewritten_record(r, a.record, h) or nil
          if new then a.record, changed = new, changed + 1 end
        end
      end
    end
    if r.library then
      for _, team in pairs(doc.sets) do
        for h, sets in pairs(team) do changed = changed + rewrite_sets(r, sets, h) end
      end
      for h, library in pairs(doc.builds) do changed = changed + rewrite_sets(r, library, h) end
    end
  end
  if changed > 0 then
    save(doc, save_slot, changed .. " rewritten text(s)")
    info(string.format("slot %d: %d stored text(s) rewritten by the mods' field rewriters", save_slot, changed))
  end
  return changed
end

-- A stored text goes stale only when the installed mods change (a move whose mod is gone), and they do not change while
-- the game runs: the texts of a slot are rewritten at its first save after a slot load (or an import), not at every save
-- (the walk over every record and set cost 50-117 ms per save in the 2026-11-24 log).
local rewritten_slot = nil
VRFW.on("save:slot_load", function()
  rewritten_slot = nil
  placing = {}
  SHOWN, VIEWED, HANDLES = {}, {}, {}
  published = nil
  publish_worn(slot_doc())
end)

VRFW.on("save:before", function()
  local _, slot = slot_doc()
  if slot == nil or slot == rewritten_slot then return end
  local ok, why = pcall(TeamLoadout.Rewrite)
  if ok then
    rewritten_slot = slot
  else
    warn("field rewrite failed: " .. tostring(why))
  end
end)

-- CMND_VRFW_TEAM_LOADOUT_SET_FIND (charaStHdl, matches one per line) -> the first slot of the active team whose match is listed; -1 when none
function TeamLoadout.SetFind(handle, matches)
  local doc = slot_doc()
  local key = active_key(doc)
  return find_in(key ~= nil and handle ~= nil and sets_of(doc, key, card(handle), false) or nil, matches)
end

-- CMND_VRFW_TEAM_LOADOUT_SET_IMPORT (lines "handle hex<TAB>slot<TAB>text<TAB>match") -> written, kept, saved.
-- Each set goes to every team that keeps a record of the player (the active team when none); a slot that holds a set keeps it.
function TeamLoadout.SetImport(pack)
  rewritten_slot = nil   -- an imported text may name moves this install does not have
  local doc, save_slot = slot_doc()
  local active = active_key(doc)
  if active == nil or type(pack) ~= "string" then
    return 0, 0, false
  end
  local written, kept, teams_of = 0, 0, {}
  for line in pack:gmatch("[^\n]+") do
    local word, s, text, match = line:match("^(%x+)\t(%d+)\t([^\t]+)\t([^\t]*)$")
    local n = slot_of(tonumber(s))
    local h = word ~= nil and card_of_word(word) or nil
    if h ~= nil and n ~= nil then
      local keys = teams_of[h]
      if keys == nil then
        keys = {}
        for key, team in pairs(doc.teams) do
          if team[h] ~= nil then
            keys[#keys + 1] = key
          end
        end
        if #keys == 0 then
          keys[1] = active
        end
        teams_of[h] = keys
      end
      for _, key in ipairs(keys) do
        local sets = sets_of(doc, key, h, true)
        if sets[tostring(n)] ~= nil then
          kept = kept + 1
        else
          sets[tostring(n)] = { text = text, match = match }
          written = written + 1
        end
      end
    end
  end
  if written == 0 then
    return 0, kept, true
  end
  local ok = save(doc, save_slot, written .. " imported saved set(s)")
  if ok then
    info(string.format("slot %d: %d saved set(s) imported into their teams, %d slot(s) already held one", save_slot, written, kept))
  end
  return written, kept, ok
end

-- Builds: each card's sets (slots from 1 to below the first extra slot) and extra builds (miximax, change, from it up);
-- every team slot names the build it plays (docs/framework/build-store.md, docs/plans/bank-sets.md).

-- CMND_VRFW_PLAYER_BUILD_FIELD () -> the build field's record key, nil when no mod declares one
function TeamLoadout.BuildField()
  return build_field()
end

-- CMND_VRFW_PLAYER_BUILD_GET (charaStHdl, slot) -> the text and match of that build of the card (set or extra); nil when the slot is empty
function TeamLoadout.BuildGet(handle, slot)
  local doc, n = slot_doc(), slot_of(slot)
  if doc == nil or n == nil or handle == nil then
    return nil
  end
  local library = library_of(doc, card(handle), false)
  local build = library ~= nil and library[tostring(n)] or nil
  if type(build) ~= "table" then
    return nil
  end
  return build.text, build.match
end

-- CMND_VRFW_PLAYER_BUILD_PUT (charaStHdl, slot, text, match) -> true when kept. A set slot takes the text (an empty
-- text deletes the set, as PLAYER_SET_DELETE; an empty slot gets a new set); an extra build keeps its kind, partner and
-- name and takes the text (an empty text deletes it, as PLAYER_BUILD_EXTRA_DELETE); an empty extra slot is refused
-- (extra builds are made by PLAYER_BUILD_EXTRA_CREATE).
function TeamLoadout.BuildPut(handle, slot, text, match)
  local doc, save_slot, first = slot_doc()
  local n = slot_of(slot)
  local h = handle ~= nil and card(handle) or nil
  if doc == nil or n == nil or h == nil or type(text) ~= "string" then
    return false
  end
  local build = Shape.build_of(doc, h, n, first)
  if text == "" then
    if build == nil then return false end
    local delete = build.kind == Shape.SET and Shape.set_delete or Shape.extra_delete
    delete(doc, h, n, first)
  elseif build ~= nil and build.kind ~= Shape.SET then
    build.text, build.match = text, type(match) == "string" and match or ""
  elseif not Shape.library_set_at(library_of(doc, h, true), n, text, match, first) then
    if next(doc.builds[h]) == nil then doc.builds[h] = nil end
    return false
  end
  return save(doc, save_slot, string.format("build %d of %s", n, h))
end

-- True when no team slot of card `h` plays set `slot` (a set in no team: «Guardadas»).
local function in_no_team(doc, h, slot)
  return #Shape.build_teams(doc, h, slot) == 0
end

-- CMND_VRFW_PLAYER_BUILD_FIND (charaStHdl, matches one per line) -> the first set slot of the card in no team whose match is listed; -1 when none
function TeamLoadout.BuildFind(handle, matches)
  local doc, _, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  local loose = {}
  for s, b in pairs(h ~= nil and library_of(doc, h, false) or {}) do
    local n = set_slot_of(tonumber(s), first)
    if n ~= nil and in_no_team(doc, h, n) then loose[s] = b end
  end
  return find_in(loose, matches, first)
end

-- CMND_VRFW_PLAYER_BUILD_LIST (charaStHdl) -> the card's sets no team slot plays «Guardadas», "n,n,..." from the lowest, and how many
function TeamLoadout.BuildList(handle)
  local doc, _, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  local out = {}
  for _, s in ipairs(h ~= nil and Shape.set_list(doc, h, first) or {}) do
    if in_no_team(doc, h, s.slot) then out[#out + 1] = tostring(s.slot) end
  end
  return table.concat(out, ","), #out
end

-- CMND_VRFW_PLAYER_BUILD_IMPORT (lines "handle hex<TAB>slot<TAB>text<TAB>match") -> written, kept, saved: each build
-- becomes a new set of its card (after his highest set) unless a set holds that text already; the slot is not kept
function TeamLoadout.BuildImport(pack)
  local doc, save_slot, first = slot_doc()
  if doc == nil or type(pack) ~= "string" then
    return 0, 0, false
  end
  local written, kept = 0, 0
  for line in pack:gmatch("[^\n]+") do
    local word, s, text, match = line:match("^(%x+)\t(%d+)\t([^\t]+)\t([^\t]*)$")
    local library = word ~= nil and s ~= nil and library_of(doc, card_of_word(word), true) or nil
    if library ~= nil then
      if Shape.library_add(library, text, match, first) == true then written = written + 1 else kept = kept + 1 end
    end
  end
  for h, library in pairs(doc.builds) do
    if next(library) == nil then doc.builds[h] = nil end
  end
  if written == 0 then
    return 0, kept, true
  end
  local ok = save(doc, save_slot, written .. " imported build(s)")
  if ok then
    info(string.format("slot %d: %d build(s) imported as sets, %d were there already or found no free set slot", save_slot, written, kept))
  end
  return written, kept, ok
end

-- CMND_VRFW_PLAYER_SET_CREATE (charaStHdl[, text, match]) -> the new set's slot (or -1) and why: a set after the card's
-- highest set, the empty build unless `text` names one
function TeamLoadout.SetCreate(handle, text, match)
  local doc, save_slot, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  if h == nil then
    return -1, "no usable store or card"
  end
  local slot, why = Shape.set_create(doc, h, type(text) == "string" and text or "", match, first)
  if slot == nil then
    return -1, why
  end
  if not save(doc, save_slot, string.format("set %d of %s", slot, h)) then
    return -1, "not kept"
  end
  info(string.format("slot %d: set %d of %s made", save_slot, slot, h))
  return slot, "made"
end

-- The build each card's next placement into a team plays, as the menus name it (the menu side's TL.place_set):
-- { [charaStHdl] = build slot }. It lives until that placement or until the menu forgets it.
local placing = {}

-- CMND_VRFW_PLAYER_SET_PLACING (charaStHdl, slot) -> true: the next placement of the card plays build `slot` (a set or
-- an extra build); a slot below 0 or nil forgets it
function TeamLoadout.SetPlacing(handle, slot)
  local h, n = u32(handle), tonumber(slot)
  if h == 0 then
    return false
  end
  placing[h] = (n ~= nil and n >= 0) and math.floor(n) or nil
  return true
end

--- VRFW.placing_set(handle): the build slot (a set or an extra build) the menus named for the next placement of card
--- `handle` into a team (the bank's set card it is placed from); nil when none was named (his own card, a placement
--- that does not come from a set card). A placement check of a script reads it while the placement runs.
function VRFW.placing_set(handle)
  return placing[u32(handle)]
end

-- CMND_VRFW_PLAYER_SET_DELETE (charaStHdl, slot) -> true when deleted, and how many team slots got a new empty set
function TeamLoadout.SetDelete(handle, slot)
  local doc, save_slot, first = slot_doc()
  local h, n = handle ~= nil and card(handle) or nil, slot_of(slot)
  if doc == nil or h == nil or n == nil then
    return false, 0
  end
  local deleted, renewed = Shape.set_delete(doc, h, n, first)
  if not deleted or not save(doc, save_slot, string.format("delete of set %d of %s", n, h)) then
    return false, 0
  end
  info(string.format("slot %d: set %d of %s deleted, %d team slot(s) got a new empty set", save_slot, n, h, renewed))
  return true, renewed
end

-- Team slots { { key, appearance } } as "<key>\31<appearance>" joined by "\30".
local function team_slots_text(list)
  local out = {}
  for _, t in ipairs(list) do out[#out + 1] = t.key .. "\31" .. tostring(t.appearance) end
  return table.concat(out, "\30")
end

-- CMND_VRFW_PLAYER_SET_LIST (charaStHdl) -> every build of the card, its sets by slot then its extra builds by slot, as
-- lines "slot<TAB>kind<TAB>name<TAB>made<TAB>team slots<TAB>partner card id<TAB>partner handle hex" (empty when none:
-- the automatic name, no team, no partner, a partner not in the bank; made 0 for an extra build), and how many. The
-- team slots are "<team key>\31<appearance>" joined by "\30": the kept team slots that name the build (a menu keeps
-- the ones whose team holds him now).
function TeamLoadout.SetList(handle)
  local doc, _, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  if h == nil then
    return "", 0
  end
  local lines = {}
  local function line(slot, kind, name, made, partner)
    local partner_handle = partner ~= nil and Keys.handle(partner) or nil
    lines[#lines + 1] = table.concat({ tostring(slot), tostring(kind), type(name) == "string" and name or "",
      tostring(made or 0), team_slots_text(Shape.build_teams(doc, h, slot)), partner or "",
      partner_handle ~= nil and hex(partner_handle) or "" }, "\t")
  end
  for _, s in ipairs(Shape.set_list(doc, h, first)) do line(s.slot, s.kind, s.name, s.made, nil) end
  for _, b in ipairs(Shape.extra_list(doc, h, first)) do line(b.slot, b.kind, b.name, 0, b.partner) end
  return table.concat(lines, "\n"), #lines
end

-- Extra builds (from the first extra slot up): made by a fusion (miximax, change mode), usable in any team.

-- CMND_VRFW_PLAYER_BUILD_EXTRA_CREATE (charaStHdl, kind, partner charaStHdl or 0, text, match) -> the slot (or -1) and
-- "made" / "exists" (that kind with that partner already has a build: its slot) or why it was refused
function TeamLoadout.ExtraCreate(handle, kind, partner, text, match)
  local doc, save_slot, first = slot_doc()
  if doc == nil or handle == nil then
    return -1, "no usable store"
  end
  local h = card(handle)
  local p = (partner ~= nil and partner ~= 0) and card(partner) or nil
  if partner ~= nil and partner ~= 0 and p == nil then
    return -1, "the partner card has no card id"
  end
  local slot, how = Shape.extra_create(doc, h, kind, p, text, match, first)
  if slot == nil then
    return -1, how
  end
  if how == "made" and not save(doc, save_slot, string.format("extra build %d of %s", slot, h)) then
    return -1, "not kept"
  end
  if how == "made" then
    info(string.format("slot %d: extra build %d of %s made (%s, partner %s)", save_slot, slot, h, kind, tostring(p)))
  end
  return slot, how
end

-- CMND_VRFW_PLAYER_BUILD_EXTRA_DELETE (charaStHdl, slot) -> true when deleted, and how many team slots got a new empty set
function TeamLoadout.ExtraDelete(handle, slot)
  local doc, save_slot, first = slot_doc()
  local h, n = handle ~= nil and card(handle) or nil, slot_of(slot)
  if doc == nil or h == nil or n == nil then
    return false, 0
  end
  local deleted, renewed = Shape.extra_delete(doc, h, n, first)
  if not deleted or not save(doc, save_slot, string.format("delete of extra build %d of %s", n, h)) then
    return false, 0
  end
  info(string.format("slot %d: extra build %d of %s deleted, %d team slot(s) got a new empty set", save_slot, n, h, renewed))
  return true, renewed
end

-- CMND_VRFW_PLAYER_BUILD_EXTRA_FIND (charaStHdl, kind, partner charaStHdl or 0) -> the slot of that card's extra build of
-- that kind and partner; -1 when none
function TeamLoadout.ExtraFind(handle, kind, partner)
  local doc, _, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  local p = (partner ~= nil and partner ~= 0) and card(partner) or nil
  if h == nil or (partner ~= nil and partner ~= 0 and p == nil) then
    return -1
  end
  return Shape.extra_find(doc, h, kind, p, first) or -1
end

-- CMND_VRFW_PLAYER_BUILD_EXTRA_LIST (charaStHdl) -> the card's extra builds from the lowest slot as lines
-- "slot<TAB>kind<TAB>partner card id<TAB>partner handle hex<TAB>name" (empty when none: no partner, a partner not in the
-- bank, the automatic name), and how many
function TeamLoadout.ExtraList(handle)
  local doc, _, first = slot_doc()
  local h = doc ~= nil and handle ~= nil and card(handle) or nil
  if h == nil then
    return "", 0
  end
  local lines = {}
  for _, b in ipairs(Shape.extra_list(doc, h, first)) do
    local partner_handle = b.partner ~= nil and Keys.handle(b.partner) or nil
    lines[#lines + 1] = table.concat({ tostring(b.slot), tostring(b.kind), b.partner or "",
      partner_handle ~= nil and hex(partner_handle) or "", type(b.name) == "string" and b.name or "" }, "\t")
  end
  return table.concat(lines, "\n"), #lines
end

-- CMND_VRFW_PLAYER_BUILD_RENAME (charaStHdl, slot, name) -> true when kept: the set's or extra build's own name ("" = its
-- automatic one)
function TeamLoadout.BuildRename(handle, slot, name)
  local doc, save_slot, first = slot_doc()
  local h, n = handle ~= nil and card(handle) or nil, slot_of(slot)
  local build = doc ~= nil and h ~= nil and n ~= nil and Shape.build_of(doc, h, n, first) or nil
  if build == nil or type(name) ~= "string" or name:find("[\t\n]") then
    return false
  end
  build.name = name ~= "" and name or nil
  return save(doc, save_slot, string.format("name of build %d of %s", n, h))
end

-- The team key of a REF command: the key, or the active team for "".
local function ref_key(doc, key)
  return (type(key) == "string" and key ~= "") and key or active_key(doc)
end

-- CMND_VRFW_PLAYER_BUILD_REF_GET (team key | "" = the active team, charaStHdl[, appearance]) -> the build slot that team
-- slot plays (a set or an extra build); -1 when it names none yet
function TeamLoadout.BuildRefGet(key, handle, appearance)
  local doc = slot_doc()
  key = doc ~= nil and ref_key(doc, key) or nil
  local h, k = handle ~= nil and card(handle) or nil, appearance_of(appearance)
  local a = key ~= nil and h ~= nil and k ~= nil and Shape.appearance(doc, key, h, k, false) or nil
  return a ~= nil and a.build or -1
end

-- CMND_VRFW_PLAYER_BUILD_REF_PUT (team key | "", charaStHdl, appearance, slot | -1 = a new empty set) -> true when kept;
-- the slot must be a set or an extra build of the card. The build it played before stays on the card.
function TeamLoadout.BuildRefPut(key, handle, appearance, slot)
  local doc, save_slot, first = slot_doc()
  key = doc ~= nil and ref_key(doc, key) or nil
  local h, k, n = handle ~= nil and card(handle) or nil, appearance_of(appearance), integer(slot)
  if key == nil or h == nil or k == nil or n == nil then
    return false
  end
  if n < 0 then
    n = Shape.set_create(doc, h, "", "", first)
    if n == nil then return false end
  elseif Shape.build_of(doc, h, n, first) == nil then
    return false
  end
  Shape.appearance(doc, key, h, k, true).build = n
  if not save(doc, save_slot, string.format("build of %s (appearance %d) in %s", h, k, key)) then
    return false
  end
  info(string.format("slot %d: %s appearance %d in %s plays build %d", save_slot, h, k, key, n))
  return true
end

--- The [exports] function TeamLoadout.WornSets(): what each member of the team whose builds the players wear (the active
--- team) plays, in member order: { { handle, card, set }, ... } (handle = the member's saved handle, a shadow record's
--- too; card = his bank card; set = the build slot his team slot plays, 0 = his own card when it names none). Empty
--- when no team is active or the store is not readable.
function TeamLoadout.WornSets()
  local doc = slot_doc()
  local out = {}
  if doc == nil or doc.active == nil then
    return out
  end
  local _, _, key, _, members = TeamLoadout.State()
  local seen = {}
  for _, word in ipairs(words(members)) do
    local h = u32(tonumber(word, 16) or 0)
    local c = card(h)
    if c ~= nil then
      local k = (seen[c] or 0) + 1
      seen[c] = k
      local a = Shape.appearance(doc, key, c, k, false)
      local set = a ~= nil and integer(a.build) or nil
      out[#out + 1] = { h, Keys.handle(c) or h, (set ~= nil and set >= 0) and set or 0 }
    end
  end
  return out
end

--- The [exports] function TeamLoadout.PlacingSet(handle): the build slot the menus named for the next placement of card
--- `handle` (VRFW.placing_set, for another mod's placement check); nil when none was named.
function TeamLoadout.PlacingSet(handle)
  return VRFW.placing_set(handle)
end

-- A match of any mode: the match's fusion check gets what each member of the worn team plays; one that plays another
-- team set than the active one did not pass a screen that writes the sets.
VRFW.on("match:start_request", function()
  local sets = TeamLoadout.WornSets()
  local ok, kept, n = pcall(VRFW.extra_slot.member_sets, sets)
  if not ok or kept ~= true then
    warn(string.format("match start: the members' sets did not reach the match (%s): every member counts as his own card", tostring(kept)))
  else
    info(string.format("match start: %d member set(s) handed to the match", tonumber(n) or 0))
  end
  local doc = slot_doc()
  local a = doc ~= nil and doc.active or nil
  if a == nil then
    return
  end
  local okp, party = pcall(VRFW.game.global, PARTY)
  local now = okp and party ~= nil and VRFW.squads.active(party) or nil
  local written = integer(a.set) ~= nil and VRFW.squads.physical_index(a.set) or nil
  if now ~= nil and written ~= nil and now ~= written then
    warn(string.format("match start: the party's active stored team set is %d, the sets written last are those of %s (team set %d, stored %d); no screen of this mode wrote them",
      now, a.key, a.set, written))
  end
end)

CardHolders = CardHolders or {}
--- The [exports] function CardHolders.TeamLoadouts() ([[VRFW.CardHolder]] of Features/CharacterBank/card_holders.toml): the card ids
--- of every team slot the active slot's teams keep (a card twice in a team once); nil and why when the store is not readable.
function CardHolders.TeamLoadouts()
  local doc = slot_doc()
  if doc == nil then return nil, "the team loadouts of this slot are not readable" end
  local seen, out = {}, {}
  for _, team in pairs(doc.teams) do
    for card in pairs(team) do
      if not seen[card] then
        seen[card] = true
        out[#out + 1] = card
      end
    end
  end
  return out
end
