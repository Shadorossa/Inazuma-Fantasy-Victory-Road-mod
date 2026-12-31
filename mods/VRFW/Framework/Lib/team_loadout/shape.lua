--- Advanced: Library: the shape of the team loadout store (document vrfw_team_loadouts.json, docs/framework/build-store.md)
--- and its migrations. Pure functions over the document table: no engine call, no file access.
---
--- Version 7: { version, seeded, active = { key, set, members = { card id, one per appearance }, base = { key, members }
---   | nil (while a lineup shows another team: the active team whose other players still wear its builds) },
---   teams = { [team key] = { [card id] = { { record = text, build = slot | nil }, ... one per appearance } } },
---   builds = { [card id] = { [slot] = { kind, text, match, name = text | nil, partner = card id | nil, made = n } } },
---   orphans = the entries earlier versions could not key by card id, as they were }
--- A team slot is (card id, appearance): appearance k is the k-th time the card stands in the team, renumbered when the
--- team's order changes. Its `build` names the build of the card it plays (docs/plans/bank-sets.md): a player set
--- (kind `set`, slots 1 to below the first extra slot, numbered after the card's highest set) or an extra build (kinds
--- `miximax`, `change`, from the first extra slot up, never renumbered). Its `record` keeps the other fields' lines;
--- the build field's line lives in the build, so one build played by several team slots is one build. `made` orders a
--- card's sets by creation.
local M = {}

--- Advanced: The build kinds: `extra` = it lives from the first extra slot up; `partner` = it names a partner card.
M.KINDS = {
  set = { extra = false, partner = false },
  miximax = { extra = true, partner = true },
  change = { extra = true, partner = true },
}
--- Advanced: The kind of a player set (a build of the card below the first extra slot).
M.SET = "set"
--- Advanced: The kind version 5 gave a saved build («Guardadas»); version 6 turns each into a set.
M.SAVED_V5 = "dock"
--- Advanced: The lowest set slot.
M.FIRST_SET = 1

local function slot_number(s)
  local n = tonumber(s)
  return (n ~= nil and n >= 0 and n == math.floor(n)) and n or nil
end

--- Advanced: True when build slot `slot` is an extra build slot (`first` = the first extra slot).
function M.is_extra(slot, first)
  local n = slot_number(slot)
  return n ~= nil and n >= first
end

-- ------------------------------------------------------------------------------------------ record lines

--- Advanced: The value of field `field` in record text `record` ("<field key>=<value>" lines); nil when it has none.
function M.field_value(record, field)
  for line in tostring(record or ""):gmatch("[^\n]+") do
    local key, value = line:match("^([^=]+)=(.*)$")
    if key == field then
      return value
    end
  end
  return nil
end

--- Advanced: Record text `record` with field `field` holding `value` (its line added when it has none; nil `value` takes
--- the line out); nil when no line is left.
function M.with_field(record, field, value)
  local lines, prefix, found = {}, field .. "=", false
  for line in tostring(record or ""):gmatch("[^\n]+") do
    if line:sub(1, #prefix) == prefix then
      found = true
      if value ~= nil then lines[#lines + 1] = prefix .. value end
    else
      lines[#lines + 1] = line
    end
  end
  if not found and value ~= nil then
    lines[#lines + 1] = prefix .. value
  end
  return #lines > 0 and table.concat(lines, "\n") or nil
end

-- ------------------------------------------------------------------------------------------ player sets

--- Advanced: True when build slot `slot` is a set slot (from M.FIRST_SET to below `first`, the first extra slot).
function M.is_set_slot(slot, first)
  local n = slot_number(slot)
  return n ~= nil and n >= M.FIRST_SET and n < first
end

-- The slot a new set of library `library` takes: the one after its highest set, else the lowest free set slot (the
-- highest set sits at the last slot); nil when every set slot is taken.
local function next_set_slot(library, first)
  local top = M.FIRST_SET - 1
  for s in pairs(library) do
    if M.is_set_slot(s, first) then top = math.max(top, slot_number(s)) end
  end
  if top + 1 < first then return top + 1 end
  for n = M.FIRST_SET, first - 1 do
    if library[tostring(n)] == nil then return n end
  end
  return nil
end

-- The creation number of the next set of library `library` (one after the highest `made`).
local function next_made(library)
  local top = 0
  for _, b in pairs(library) do
    if type(b) == "table" and type(b.made) == "number" and b.made > top then top = b.made end
  end
  return top + 1
end

--- Advanced: Adds a set to card library `library` ({ [slot text] = build }): build text `text` ("" = the empty build),
--- `match`, after the card's highest set (`first` = the first extra slot). Answers its slot, nil when every set slot is
--- taken.
function M.library_new_set(library, text, match, first)
  local at = next_set_slot(library, first)
  if at == nil then return nil end
  library[tostring(at)] = { kind = M.SET, text = type(text) == "string" and text or "",
    match = type(match) == "string" and match or "", made = next_made(library) }
  return at
end

--- Advanced: Set slot `slot` of card library `library` holds build text `text` (`match`): a set there keeps its name and
--- creation number, an empty slot gets a new set. False when `slot` is no set slot.
function M.library_set_at(library, slot, text, match, first)
  if not M.is_set_slot(slot, first) then return false end
  local b = library[tostring(slot)]
  if type(b) ~= "table" then
    b = { kind = M.SET, made = next_made(library) }
    library[tostring(slot)] = b
  end
  b.text, b.match = type(text) == "string" and text or "", type(match) == "string" and match or ""
  return true
end

--- Advanced: Adds build `text` (with `match`) to card library `library` as a new set unless a set holds that text
--- already. Answers true when added, false when the text was there or empty, nil when every set slot is taken.
function M.library_add(library, text, match, first)
  if type(text) ~= "string" or text == "" then
    return false
  end
  for s, b in pairs(library) do
    if M.is_set_slot(s, first) and type(b) == "table" and b.text == text then return false end
  end
  return M.library_new_set(library, text, match, first) ~= nil or nil
end

--- Advanced: Adds the saved sets `sets` ({ [slot text] = { text, match } }) of one player to his library as sets, from
--- the lowest slot; answers how many were added and how many found no free slot.
function M.library_add_sets(library, sets, first)
  local slots, added, full = {}, 0, 0
  for s in pairs(sets or {}) do
    if slot_number(s) ~= nil then slots[#slots + 1] = slot_number(s) end
  end
  table.sort(slots)
  for _, n in ipairs(slots) do
    local set = sets[tostring(n)]
    if type(set) == "table" then
      local r = M.library_add(library, set.text, set.match, first)
      if r == true then added = added + 1 elseif r == nil then full = full + 1 end
    end
  end
  return added, full
end

-- ------------------------------------------------------------------------------------------ team slots

--- Advanced: The appearance list of card `card` in team table `team` ({ [card id] = { appearance } }); made when `make`.
function M.appearances(team, card, make)
  if type(team) ~= "table" or card == nil then return nil end
  local list = team[card]
  if list == nil and make then
    list = {}
    team[card] = list
  end
  return list
end

--- Advanced: Appearance `k` (from 1) of card `card` in team `key` of `doc`: { record, build }; made when `make` (the
--- appearances before it are made empty). nil when there is none.
function M.appearance(doc, key, card, k, make)
  k = slot_number(k) or 1
  if k < 1 or card == nil then return nil end
  local team = doc.teams[key]
  if team == nil then
    if not make then return nil end
    team = {}
    doc.teams[key] = team
  end
  local list = M.appearances(team, card, make)
  if list == nil then return nil end
  if make then
    for i = #list + 1, k do list[i] = {} end
  end
  return list[k]
end

-- Drops the empty tables of card `card` in team `key`.
local function prune_team(doc, key, card)
  local team = doc.teams[key]
  if team == nil then return end
  local list = team[card]
  if list ~= nil then
    while #list > 0 and list[#list].record == nil and list[#list].build == nil do list[#list] = nil end
    if #list == 0 then team[card] = nil end
  end
  if next(team) == nil then doc.teams[key] = nil end
end

--- Advanced: The extra build `slot` of card `card` when it is one: the build table; nil otherwise.
function M.extra_of(doc, card, slot, first)
  local library = card ~= nil and doc.builds[card] or nil
  local b = library ~= nil and slot ~= nil and library[tostring(slot)] or nil
  if type(b) ~= "table" or not M.is_extra(slot, first) then return nil end
  return b
end

--- Advanced: The set `slot` of card `card` when it is one: the build table; nil otherwise.
function M.set_of(doc, card, slot, first)
  local library = card ~= nil and doc.builds[card] or nil
  local b = library ~= nil and slot ~= nil and library[tostring(slot)] or nil
  if type(b) ~= "table" or not M.is_set_slot(slot, first) then return nil end
  return b
end

--- Advanced: The build `slot` of card `card` (a set or an extra build): the build table; nil when it has none.
function M.build_of(doc, card, slot, first)
  return M.set_of(doc, card, slot, first) or M.extra_of(doc, card, slot, first)
end

--- Advanced: Makes a new set of card `card` (build text `text`, "" = the empty build) after his highest set. Answers its
--- slot, or nil and why.
function M.set_create(doc, card, text, match, first)
  if card == nil then return nil, "the card has no card id" end
  local library = doc.builds[card] or {}
  local at = M.library_new_set(library, text, match, first)
  if at == nil then return nil, "every set slot of the card is taken" end
  doc.builds[card] = library
  return at
end

--- Advanced: The record team slot (card `card`, appearance `k`) of team `key` plays: its record with the build field
--- `field` holding the text of the build it names (no line for the empty build). Answers the record (nil when the slot
--- holds none) and the build slot it names (nil when it names none yet).
function M.record_of(doc, key, card, k, field, first)
  local a = M.appearance(doc, key, card, k, false)
  if a == nil then return nil, nil end
  local b = a.build ~= nil and M.build_of(doc, card, a.build, first) or nil
  if b == nil or field == nil then
    return a.record, a.build
  end
  return M.with_field(a.record, field, b.text ~= "" and b.text or nil), a.build
end

--- Advanced: Keeps record `record` for team slot (card `card`, appearance `k`) of team `key`. The build field's line goes
--- into the build the slot plays (shared by every team slot that plays it); a slot that names none yet gets a new set
--- once its line holds something (docs/plans/bank-sets.md §7 Q2), while it holds the empty build ("", his pure card)
--- it keeps naming none (owner 2026-12-21). The other lines go into its record. Answers the slot of the build, nil when
--- it names none or the card has no free set slot (the record then keeps the line).
function M.put(doc, key, card, k, record, field, first)
  local a = M.appearance(doc, key, card, k, true)
  if field ~= nil then
    local value = M.field_value(record, field)
    local b = a.build ~= nil and M.build_of(doc, card, a.build, first) or nil
    if b == nil and value == "" then
      a.build = nil
      record = M.with_field(record, field, nil)
    elseif b == nil and value ~= nil then
      a.build = M.set_create(doc, card, value, "", first)
      b = a.build ~= nil and M.build_of(doc, card, a.build, first) or nil
    end
    if b ~= nil then
      if value ~= nil and (value ~= "" or b.kind == M.SET) then b.text = value end
      record = M.with_field(record, field, nil)
    end
  end
  a.record = record
  prune_team(doc, key, card)
  return a.build
end

--- Advanced: Takes appearance `k` of card `card` out of team `key` (the later ones move down one); nil `k` takes every
--- appearance. Answers how many appearances went.
function M.drop(doc, key, card, k)
  local team = doc.teams[key]
  local list = team ~= nil and team[card] or nil
  if list == nil then return 0 end
  local n = 0
  if k == nil then
    n = #list
    team[card] = nil
  elseif list[k] ~= nil then
    n = 1
    table.remove(list, k)
  end
  prune_team(doc, key, card)
  return n
end

--- Advanced: Puts the team slots of card `card` in team `key` in the order `order`: place i takes the record and build of
--- old appearance order[i]; 0 = a member who had none here, who takes the first one nobody else claims. The unclaimed ones
--- go last. Answers true; false when the team keeps nothing of the card.
function M.reorder(doc, key, card, order)
  local list = M.appearances(doc.teams[key], card)
  if list == nil then return false end
  local claimed, free, out = {}, {}, {}
  for _, k in ipairs(order) do claimed[k] = true end
  for k, a in ipairs(list) do
    if not claimed[k] then free[#free + 1] = a end
  end
  for i, k in ipairs(order) do out[i] = (k > 0 and list[k] or k == 0 and table.remove(free, 1)) or {} end
  for _, a in ipairs(free) do out[#out + 1] = a end
  doc.teams[key][card] = out
  prune_team(doc, key, card)
  return true
end

-- ------------------------------------------------------------------------------------------ extra builds

--- Advanced: The extra build of card `card` of kind `kind` with partner `partner`: its slot; nil when it has none.
function M.extra_find(doc, card, kind, partner, first)
  local best = nil
  for s, b in pairs(card ~= nil and doc.builds[card] or {}) do
    local n = slot_number(s)
    if n ~= nil and n >= first and type(b) == "table" and b.kind == kind and b.partner == partner then
      if best == nil or n < best then best = n end
    end
  end
  return best
end

--- Advanced: Makes an extra build of card `card`: kind `kind` (one of M.KINDS with `extra`), partner card id `partner`
--- (a kind with `partner` needs one), build text `text`, `match`. It takes the slot after the highest extra slot of the
--- card (`first` when it has none), so a slot number is never given twice. One build per (kind, partner): a second one
--- answers the slot of the first. Answers the slot and "made" / "exists", or nil and why.
function M.extra_create(doc, card, kind, partner, text, match, first)
  local spec = M.KINDS[kind]
  if card == nil then return nil, "the card has no card id" end
  if spec == nil or not spec.extra then return nil, "kind " .. tostring(kind) .. " is no extra build kind" end
  if spec.partner and type(partner) ~= "string" then return nil, "a " .. kind .. " build needs a partner card" end
  if partner == card then return nil, "a card is not its own partner" end
  if type(text) ~= "string" or text == "" then return nil, "an extra build needs its build text" end
  if not spec.partner then partner = nil end
  local had = M.extra_find(doc, card, kind, partner, first)
  if had ~= nil then return had, "exists" end
  local library = doc.builds[card] or {}
  doc.builds[card] = library
  local at = first
  for s in pairs(library) do
    local n = slot_number(s)
    if n ~= nil and n >= at then at = n + 1 end
  end
  library[tostring(at)] = { kind = kind, text = text, match = type(match) == "string" and match or "", partner = partner }
  return at, "made"
end

--- Advanced: Every team slot of card `card` that plays build `slot` names no set any more: it plays his pure card
--- and stays in its team (owner 2026-12-21, replaces the new empty set of docs/plans/bank-sets.md §7 Q4); answers how
--- many.
function M.refs_clear(doc, card, slot)
  local n = 0
  for key, team in pairs(doc.teams) do
    for _, a in ipairs(team[card] or {}) do
      if a.build == slot then
        a.build = nil
        n = n + 1
      end
    end
    prune_team(doc, key, card)
  end
  return n
end

-- Takes build `slot` out of card `card`'s library; the team slots that played it play his pure card.
local function build_delete(doc, card, slot)
  doc.builds[card][tostring(slot)] = nil
  local n = M.refs_clear(doc, card, tonumber(slot))
  if next(doc.builds[card]) == nil then doc.builds[card] = nil end
  return n
end

--- Advanced: Deletes extra build `slot` of card `card`; the team slots that played it play his pure card. Answers
--- true and how many team slots played it, or false when it is no extra build of the card.
function M.extra_delete(doc, card, slot, first)
  if M.extra_of(doc, card, slot, first) == nil then return false, 0 end
  return true, build_delete(doc, card, slot)
end

--- Advanced: Turns extra build `slot` of card `card` into a set (its fusion is undone, the build stays): same text, match
--- and own name, and the team slots that played it play the set. Answers the set's slot; nil when it is no extra build of
--- the card or every set slot is taken (nothing changes).
function M.extra_to_set(doc, card, slot, first)
  local b = M.extra_of(doc, card, slot, first)
  if b == nil then return nil end
  local library = doc.builds[card]
  local at = M.library_new_set(library, b.text, b.match, first)
  if at == nil then return nil end
  library[tostring(at)].name = b.name
  library[tostring(slot)] = nil
  for _, t in ipairs(M.build_teams(doc, card, tonumber(slot))) do
    doc.teams[t.key][card][t.appearance].build = at
  end
  return at
end

--- Advanced: Deletes set `slot` of card `card`; the team slots that played it play his pure card. Answers true and
--- how many team slots played it, or false when it is no set of the card.
function M.set_delete(doc, card, slot, first)
  if M.set_of(doc, card, slot, first) == nil then return false, 0 end
  return true, build_delete(doc, card, slot)
end

--- Advanced: The team slots of card `card` that play build `slot`: { { key, appearance } } by team key, then appearance.
function M.build_teams(doc, card, slot)
  local out = {}
  for key, team in pairs(doc.teams) do
    for k, a in ipairs(team[card] or {}) do
      if a.build == slot then out[#out + 1] = { key = key, appearance = k } end
    end
  end
  table.sort(out, function(a, b)
    if a.key ~= b.key then return a.key < b.key end
    return a.appearance < b.appearance
  end)
  return out
end

--- Advanced: Gives team slot appearance `a` ({ record, build }) of card `card` build text `text` (`match`), a build an
--- earlier version kept in its record: an empty set only that team slot plays takes it, a team slot with no set or with
--- an empty set other team slots play too gets a new set, and a team slot that plays a build with content keeps it (the
--- text becomes a set of the card no team plays, unless one holds it already). Answers "worn", "kept", or nil when
--- every set slot of the card is taken.
function M.adopt_build(doc, card, a, text, match, first)
  local b = a.build ~= nil and M.build_of(doc, card, a.build, first) or nil
  local library = doc.builds[card] or {}
  if b ~= nil and (b.kind ~= M.SET or b.text ~= "") then
    if M.library_add(library, text, match, first) == nil then return nil end
    doc.builds[card] = library
    return "kept"
  end
  if b ~= nil and #M.build_teams(doc, card, a.build) == 1 then
    M.library_set_at(library, a.build, text, match, first)
    return "worn"
  end
  local at = M.library_new_set(library, text, match, first)
  if at == nil then return nil end
  doc.builds[card] = library
  a.build = at
  return "worn"
end

--- Advanced: The sets of card `card` by slot: { { slot, kind, name, made, text } }.
function M.set_list(doc, card, first)
  local out = {}
  for s, b in pairs(card ~= nil and doc.builds[card] or {}) do
    if M.is_set_slot(s, first) and type(b) == "table" then
      out[#out + 1] = { slot = slot_number(s), kind = b.kind, name = b.name, made = b.made, text = b.text }
    end
  end
  table.sort(out, function(a, b) return a.slot < b.slot end)
  return out
end

--- Advanced: The extra builds of card `card` from the lowest slot: { { slot, kind, partner, name } }.
function M.extra_list(doc, card, first)
  local out = {}
  for s, b in pairs(card ~= nil and doc.builds[card] or {}) do
    local n = slot_number(s)
    if n ~= nil and n >= first and type(b) == "table" then
      out[#out + 1] = { slot = n, kind = b.kind, partner = b.partner, name = b.name }
    end
  end
  table.sort(out, function(a, b) return a.slot < b.slot end)
  return out
end

-- ------------------------------------------------------------------------------------------ migrations

--- Advanced: Version 2 -> 3: every saved set of a player in any team goes into his card's build library once (the same
--- text is kept once); a set keeps its slot number when that slot is free. Answers the libraries and how many were copied.
function M.library_from_sets(d, first)
  local builds, copied = {}, 0
  local keys = {}
  for key in pairs(d.sets or {}) do keys[#keys + 1] = key end
  table.sort(keys)
  for _, key in ipairs(keys) do
    for h, sets in pairs(d.sets[key] or {}) do
      local library = builds[h] or {}
      builds[h] = library
      copied = copied + M.library_add_sets(library, sets, first)
      if next(library) == nil then builds[h] = nil end
    end
  end
  return builds, copied
end

--- Advanced: Version 3 -> 4: every player key (a handle hex) becomes his card id through `rekey` (VRFW.save.card_keys.rekey)
--- and `club` (handle -> card id); an entry whose handle the slot no longer knows is kept in `orphans` under the same
--- path, never dropped. Answers how many entries moved and how many became orphans.
function M.by_card_ids(d, club, rekey, u32)
  local orphans = { teams = {}, sets = {}, builds = {}, choices = {}, members = {} }
  local moved, lost = 0, 0
  local function rekeyed(map, into)
    local out, m, l = rekey(map, club, into)
    moved, lost = moved + m, lost + l
    return out
  end
  for _, store in ipairs({ "teams", "sets", "choices" }) do
    local out = {}
    for key, team in pairs(type(d[store]) == "table" and d[store] or {}) do
      orphans[store][key] = {}
      out[key] = rekeyed(team, orphans[store][key])
      if next(orphans[store][key]) == nil then orphans[store][key] = nil end
    end
    d[store] = out
  end
  d.builds = rekeyed(d.builds, orphans.builds)
  if type(d.active) == "table" and type(d.active.members) == "table" then
    local ids = {}
    for _, word in ipairs(d.active.members) do
      local id = club[u32(tonumber(tostring(word), 16) or 0)]
      if id then ids[#ids + 1] = id else orphans.members[#orphans.members + 1] = word end
    end
    d.active.members = ids
  end
  d.orphans = orphans
  return moved, lost
end

--- Advanced: A version 4 dock record (one text per card and team) as a version 5 appearance list.
function M.appearances_of_record(record)
  if type(record) ~= "string" or record == "" then return nil end
  return { { record = record } }
end

--- Advanced: A version 4 build library entry ({ text, match }) as a version 5 saved build; nil for no build.
function M.saved_build(entry)
  if type(entry) ~= "table" or type(entry.text) ~= "string" or entry.text == "" then return nil end
  return { kind = M.SAVED_V5, text = entry.text, match = type(entry.match) == "string" and entry.match or "" }
end

-- The entries of `library` ({ [slot text] = entry }) for which `keep(slot, entry)` holds, from the lowest slot:
-- { { slot, entry } }.
local function by_slot(library, keep)
  local out = {}
  for s, entry in pairs(type(library) == "table" and library or {}) do
    local n = slot_number(s)
    if n ~= nil and keep(n, entry) then out[#out + 1] = { slot = n, entry = entry } end
  end
  table.sort(out, function(a, b) return a.slot < b.slot end)
  return out
end

--- Advanced: A version 4 build library ({ [slot text] = { text, match } }, an orphan one) as version 6 sets, from its
--- lowest slot; nil when none is left or one of its builds finds no set slot (the orphan then stays as it was).
function M.saved_library(library, first)
  local out = {}
  for _, e in ipairs(by_slot(library, function(_, entry) return M.saved_build(entry) ~= nil end)) do
    if M.library_new_set(out, e.entry.text, e.entry.match, first) == nil then return nil end
  end
  return next(out) ~= nil and out or nil
end

--- Advanced: Version 4 -> 5 (player builds v2 phase 2): each dock record becomes appearance 1 of its card in its team
--- (it plays its dock build); each library build becomes a saved build of kind `dock` at its slot. A library slot at or
--- above `first` (none is expected: the libraries were filled from slots 0-999) moves to a free saved slot, or, when
--- the card has none, to `orphans.saved` as it was. The build choices (no longer read since 2026-11-23) go; the old file
--- keeps them. Answers { records, builds, renumbered, aside, choices }.
function M.to_v5(d, first)
  local stats = { records = 0, builds = 0, renumbered = 0, aside = 0, choices = 0 }
  local teams = {}
  for key, team in pairs(type(d.teams) == "table" and d.teams or {}) do
    local out = {}
    for card, record in pairs(type(team) == "table" and team or {}) do
      local list = M.appearances_of_record(record)
      if list ~= nil then
        out[card] = list
        stats.records = stats.records + 1
      end
    end
    if next(out) ~= nil then teams[key] = out end
  end
  d.teams = teams
  local builds = {}
  d.orphans = type(d.orphans) == "table" and d.orphans or {}
  for card, library in pairs(type(d.builds) == "table" and d.builds or {}) do
    local out, high = {}, {}
    for s, entry in pairs(type(library) == "table" and library or {}) do
      local b = M.saved_build(entry)
      local n = slot_number(s)
      if b ~= nil and n ~= nil and n < first then
        out[tostring(n)] = b
        stats.builds = stats.builds + 1
      elseif b ~= nil then
        high[#high + 1] = { slot = tostring(s), entry = entry }
      end
    end
    table.sort(high, function(a, b) return (tonumber(a.slot) or 0) < (tonumber(b.slot) or 0) end)
    for _, h in ipairs(high) do
      local r = M.library_add(out, h.entry.text, h.entry.match, first)
      if r == nil then
        d.orphans.saved = d.orphans.saved or {}
        d.orphans.saved[card] = d.orphans.saved[card] or {}
        d.orphans.saved[card][h.slot] = h.entry
        stats.aside = stats.aside + 1
      else
        stats.renumbered = stats.renumbered + 1
        if r == true then stats.builds = stats.builds + 1 end
      end
    end
    if next(out) ~= nil then builds[card] = out end
  end
  d.builds = builds
  for _, team in pairs(type(d.choices) == "table" and d.choices or {}) do
    for _ in pairs(type(team) == "table" and team or {}) do stats.choices = stats.choices + 1 end
  end
  d.choices = nil
  return stats
end

-- Team key order of the migration: by the number a key ends with when two keys share the rest («team:2» before
-- «team:10»), else as text.
local function key_less(a, b)
  local pa, na = a:match("^(.-)(%d+)$")
  local pb, nb = b:match("^(.-)(%d+)$")
  if pa ~= nil and pa == pb and tonumber(na) ~= tonumber(nb) then return tonumber(na) < tonumber(nb) end
  return a < b
end

-- The keys of table `t`, sorted by `less`.
local function sorted_keys(t, less)
  local out = {}
  for k in pairs(type(t) == "table" and t or {}) do out[#out + 1] = k end
  table.sort(out, less)
  return out
end

-- Version 5 -> 6, one team slot `a` of card `card`: its dock build line (field `field`) becomes a new set of `library`.
-- A slot that plays an extra build keeps it and its dock build becomes a set no team plays. Answers "set", "kept"
-- (an empty slot, or an extra build and no dock line), or "aside" (no free set slot: the line stays in the record, as version 5 read it).
local function slot_to_v6(a, library, field, first)
  if a.record == nil and a.build == nil then return "kept" end
  local value = M.field_value(a.record, field)
  local plays_extra = a.build ~= nil and M.is_extra(a.build, first) and library[tostring(a.build)] ~= nil
  if plays_extra and (value == nil or value == "") then
    a.record = M.with_field(a.record, field, nil)
    return "kept"
  end
  local at = M.library_new_set(library, value or "", "", first)
  if at == nil then return "aside" end
  if not plays_extra then a.build = at end
  a.record = M.with_field(a.record, field, nil)
  return "set"
end

--- Advanced: Version 5 -> 6 (bank sets, docs/plans/bank-sets.md §3.3): every team slot's dock build (its line of build
--- field `field`) becomes a set of its card, one set per team slot, in team key order, and the slot plays it; a slot
--- that plays an extra build keeps it and its dock build becomes a set no team plays. Then every saved build
--- («Guardadas») becomes a set no team plays, from its lowest slot. Extra builds stay at their slots. A build that finds
--- no free set slot stays where version 5 kept it (a team slot's line in its record, a saved build in
--- `orphans.saved_v5`). Without a build field (no mod declares one) only the saved builds move. Answers { team_sets,
--- saved_sets, aside }.
function M.to_v6(d, first, field)
  local stats = { team_sets = 0, saved_sets = 0, aside = 0 }
  local old = type(d.builds) == "table" and d.builds or {}
  local builds = {}
  local function library(card)
    builds[card] = builds[card] or {}
    return builds[card]
  end
  for card, lib in pairs(old) do
    for _, e in ipairs(by_slot(lib, function(n, b) return n >= first and type(b) == "table" end)) do
      library(card)[tostring(e.slot)] = e.entry
    end
  end
  if field ~= nil then
    for _, key in ipairs(sorted_keys(d.teams, key_less)) do
      for _, card in ipairs(sorted_keys(d.teams[key])) do
        for _, a in ipairs(d.teams[key][card]) do
          local how = slot_to_v6(a, library(card), field, first)
          if how == "set" then stats.team_sets = stats.team_sets + 1 elseif how == "aside" then stats.aside = stats.aside + 1 end
        end
      end
    end
  end
  d.orphans = type(d.orphans) == "table" and d.orphans or {}
  for card, lib in pairs(old) do
    for _, e in ipairs(by_slot(lib, function(n, b) return n < first and M.saved_build(b) ~= nil end)) do
      if M.library_new_set(library(card), e.entry.text, e.entry.match, first) ~= nil then
        stats.saved_sets = stats.saved_sets + 1
      else
        d.orphans.saved_v5 = d.orphans.saved_v5 or {}
        d.orphans.saved_v5[card] = d.orphans.saved_v5[card] or {}
        d.orphans.saved_v5[card][tostring(e.slot)] = e.entry
        stats.aside = stats.aside + 1
      end
    end
  end
  for card, lib in pairs(builds) do
    if next(lib) == nil then builds[card] = nil end
  end
  d.builds = builds
  return stats
end


--- Advanced: Version 6 -> 7 (player sets as one system, docs/plans/mods/victoryroaddeluxe-player-sets.md §4.2): every
--- team's saved sets (`sets[team][card]`, kept for online play) become sets of their card that no team plays, once per
--- text (a text the card has as a set already adds nothing), teams in key order, each from its lowest slot. A set that
--- finds no free set slot stays in `orphans.sets_v6` as it was. The `sets` table goes. Answers { sets, known, aside }.
function M.to_v7(d, first)
  local stats = { sets = 0, known = 0, aside = 0 }
  local old = type(d.sets) == "table" and d.sets or {}
  d.builds = type(d.builds) == "table" and d.builds or {}
  d.orphans = type(d.orphans) == "table" and d.orphans or {}
  for _, key in ipairs(sorted_keys(old, key_less)) do
    for _, card in ipairs(sorted_keys(old[key])) do
      local sets = old[key][card]
      for _, e in ipairs(by_slot(sets, function(_, set) return type(set) == "table" end)) do
        local library = d.builds[card] or {}
        local r = M.library_add(library, e.entry.text, e.entry.match, first)
        if r == true then
          d.builds[card] = library
          stats.sets = stats.sets + 1
        elseif r == false then
          stats.known = stats.known + 1
        else
          d.orphans.sets_v6 = d.orphans.sets_v6 or {}
          d.orphans.sets_v6[key] = d.orphans.sets_v6[key] or {}
          d.orphans.sets_v6[key][card] = d.orphans.sets_v6[key][card] or {}
          d.orphans.sets_v6[key][card][tostring(e.slot)] = e.entry
          stats.aside = stats.aside + 1
        end
      end
    end
  end
  d.sets = nil
  return stats
end

return M
