--- Advanced: Library: the shape of the team loadout store (document vrfw_team_loadouts.json, docs/framework/build-store.md)
--- and its migrations. Pure functions over the document table: no engine call, no file access.
---
--- Version 5: { version, seeded, active = { key, set, members = { card id, one per appearance }, base = { key, members }
---   | nil (while a lineup shows another team: the active team whose other players still wear its builds) },
---   teams = { [team key] = { [card id] = { { record = text, build = slot | nil }, ... one per appearance } } },
---   sets = { [team key] = { [card id] = { [slot] = { text, match } } } },
---   builds = { [card id] = { [slot] = { kind, text, match, name = text | nil, partner = card id | nil } } },
---   orphans = the entries earlier versions could not key by card id, as they were }
--- A team slot is (card id, appearance): appearance k is the k-th time the card stands in the team, renumbered when the
--- team's order changes. Its `record` is the dock record (the dock build is its build field's line); `build` names an
--- extra build of the card it plays instead. Build slots below the first extra slot are the card's saved builds (kind
--- `dock`); from it up are its extra builds (kinds `miximax`, `change`), never renumbered.
local M = {}

--- Advanced: The build kinds: `extra` = it lives from the first extra slot up; `partner` = it names a partner card.
M.KINDS = {
  dock = { extra = false, partner = false },
  miximax = { extra = true, partner = true },
  change = { extra = true, partner = true },
}
--- Advanced: The kind of a saved build (a dock's build kept in the card's library).
M.SAVED = "dock"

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

-- ------------------------------------------------------------------------------------------ saved builds

--- Advanced: Adds build `text` (with `match`) to card library `library` ({ [slot text] = build }) as a saved build unless
--- a saved build holds that text already: at slot `wanted` when it is a free saved slot, else after the highest saved
--- slot, else at the lowest free saved slot (`first` = the first extra slot). Answers true when added, false when the
--- text was there or empty, nil when every saved slot is taken.
function M.library_add(library, text, match, wanted, first)
  if type(text) ~= "string" or text == "" then
    return false
  end
  local top = -1
  for s, b in pairs(library) do
    local n = slot_number(s)
    if n ~= nil and n < first then
      if b.text == text then return false end
      top = math.max(top, n)
    end
  end
  local at = slot_number(wanted)
  if at == nil or at >= first or library[tostring(at)] ~= nil then
    at = top + 1
  end
  if at >= first then
    at = nil
    for n = 0, first - 1 do
      if library[tostring(n)] == nil then at = n break end
    end
    if at == nil then return nil end
  end
  library[tostring(at)] = { kind = M.SAVED, text = text, match = type(match) == "string" and match or "" }
  return true
end

--- Advanced: Adds the saved sets `sets` ({ [slot text] = { text, match } }) of one player to his library, from the
--- lowest slot, each at its own slot number when free; answers how many were added and how many found no free slot.
function M.library_add_sets(library, sets, first)
  local slots, added, full = {}, 0, 0
  for s in pairs(sets or {}) do
    if slot_number(s) ~= nil then slots[#slots + 1] = slot_number(s) end
  end
  table.sort(slots)
  for _, n in ipairs(slots) do
    local set = sets[tostring(n)]
    if type(set) == "table" then
      local r = M.library_add(library, set.text, set.match, n, first)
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

--- Advanced: The record team slot (card `card`, appearance `k`) of team `key` plays: its dock record, with the build
--- field `field` holding the text of the extra build it names (when it names one). Answers the record (nil when the slot
--- holds none) and the extra build slot it names (nil = its dock build).
function M.record_of(doc, key, card, k, field, first)
  local a = M.appearance(doc, key, card, k, false)
  if a == nil then return nil, nil end
  local extra = a.build ~= nil and M.extra_of(doc, card, a.build, first) or nil
  if extra == nil or field == nil then
    return a.record, nil
  end
  return M.with_field(a.record, field, extra.text), a.build
end

--- Advanced: Keeps record `record` for team slot (card `card`, appearance `k`) of team `key`. A slot that plays an extra
--- build keeps the build field's line in that build (shared by every team slot that plays it) and its own dock build
--- line as it was; the other lines go into its record.
function M.put(doc, key, card, k, record, field, first)
  local a = M.appearance(doc, key, card, k, true)
  local extra = a.build ~= nil and M.extra_of(doc, card, a.build, first) or nil
  if extra ~= nil and field ~= nil then
    local value = M.field_value(record, field)
    if value ~= nil and value ~= "" then extra.text = value end
    record = M.with_field(record, field, M.field_value(a.record, field))
  end
  a.record = record
  prune_team(doc, key, card)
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

--- Advanced: Every team slot of card `card` that plays extra build `slot` goes back to its dock build; answers how many.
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

--- Advanced: Deletes extra build `slot` of card `card`; the team slots that played it go back to their dock builds.
--- Answers true and how many team slots fell back, or false when it is no extra build of the card.
function M.extra_delete(doc, card, slot, first)
  if M.extra_of(doc, card, slot, first) == nil then return false, 0 end
  doc.builds[card][tostring(slot)] = nil
  if next(doc.builds[card]) == nil then doc.builds[card] = nil end
  return true, M.refs_clear(doc, card, tonumber(slot))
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
  return { kind = M.SAVED, text = entry.text, match = type(entry.match) == "string" and entry.match or "" }
end

--- Advanced: A version 4 build library ({ [slot text] = { text, match } }, an orphan one) as version 5 saved builds; nil
--- when none is left or one of its builds finds no saved slot (the orphan then stays as it was).
function M.saved_library(library, first)
  local out = {}
  for s, entry in pairs(type(library) == "table" and library or {}) do
    local b, n = M.saved_build(entry), slot_number(s)
    if b ~= nil and n ~= nil and n < first and out[tostring(n)] == nil then
      out[tostring(n)] = b
    elseif b ~= nil and M.library_add(out, b.text, b.match, nil, first) == nil then
      return nil
    end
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
      local r = M.library_add(out, h.entry.text, h.entry.match, nil, first)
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

return M
