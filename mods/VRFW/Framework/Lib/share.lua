-- Advanced: Shared files: each kind of data a player shares (a team, a build, ...) has its own extension, declared in the
-- registry VRFW.Framework.ShareKind; a file is the [share] header (the mods it needs, a checksum) and one table of the
-- mod's data (docs/framework/share-files.md). Each script VM gets its own copy: a list and its entry and read calls run
-- in the same script.
--- Library: shared files written to and read from the player's export folders.

local M = {}

local info, _, err = VRFW.logger("share files")

local u32 = VRFW.ids.unsigned

-- The files of an area listed last, by "area|kind" (the entry and read calls use them).
local listed_by_area = {}

-- The list label of each file seen, by "area|kind|file": { modified, label } (label false: not a file of the kind). A
-- list parses only the files that are new or changed since (each parse reads the whole file, its members' data too).
local labels = {}

-- The parse of the file read last: { key, modified, doc, checked }. An import reads its file for the check and again
-- for the apply; the second read takes this one.
local last_read = nil

-- The registry rows, read once: { [kind] = { extension, area, name, form } }.
local kinds = nil

--- Advanced: The registry row of shared data kind `kind`: { extension, area, name, form }; nil when it is not declared.
function M.kind(kind)
  kinds = kinds or VRFW.files.share_kinds()
  return kinds[kind]
end

--- Advanced: The file extension of kind `kind` without the dot (`vrtm`); nil when the kind is not declared.
function M.extension(kind)
  local row = M.kind(kind)
  return row and row.extension or nil
end

--- Advanced: The default area of kind `kind` (the folder of modloader_exports its files go to); nil when not declared.
function M.area(kind)
  local row = M.kind(kind)
  return row and row.area or nil
end

--- Advanced: The folder the player sees for `area` (where its files are written and read).
function M.shown_folder(area)
  return VRFW.files.user_root_name .. "/" .. tostring(area or "")
end

--- Advanced: True and the slot when the active save slot is a reserved one (no file leaves or enters it).
function M.reserved_slot()
  local slot = VRFW.slots.active()
  local ok, reserved = pcall(VRFW.slots.reserved, slot)
  return ok and reserved == true, slot
end

--- Advanced: Adds mod `mod_id` (with its version) and the part names `parts` to the needed mods `needed`.
function M.need(needed, mod_id, version, parts)
  local need = needed[mod_id] or { version = version, parts = {} }
  for _, part in ipairs(parts) do need.parts[part] = true end
  needed[mod_id] = need
end

--- Advanced: A reference to id `id` of id kind `kind` with the mod it comes from; that mod joins `needed` under part `part`.
function M.reference(needed, kind, part, id)
  local entry = { id = u32(id), origin = "game" }
  local ok, origin = pcall(VRFW.ids.origin, kind, id)
  if ok and type(origin) == "table" and type(origin.origin) == "string" and origin.origin ~= "game" then
    entry.origin = origin.origin
    if type(origin.key) == "string" then entry.key = origin.key end
    M.need(needed, origin.origin, origin.version, { part })
  end
  return entry
end

-- The [[share.requires]] rows of `needed`, sorted by mod id.
local function requires_of(needed)
  local ids = {}
  for mod_id in pairs(needed) do ids[#ids + 1] = mod_id end
  table.sort(ids)
  local out = {}
  for _, mod_id in ipairs(ids) do
    local parts = {}
    for part in pairs(needed[mod_id].parts) do parts[#parts + 1] = part end
    table.sort(parts)
    out[#out + 1] = { id = mod_id, version = needed[mod_id].version and tostring(needed[mod_id].version) or nil, parts = parts }
  end
  return out
end

--- Advanced: Writes one file. rules = { kind, body, name, file_stem, needed, exporter[, area][, ticket] }: true, file, area;
--- false, why. The area defaults to the kind's; with `ticket` (a save the player picked, VRFW.file_pick) the file goes
--- where the player chose (area nil).
function M.write(rules)
  local reserved, slot = M.reserved_slot()
  if reserved then return false, "reserved save slot " .. tostring(slot) end
  local extension = M.extension(rules.kind)
  if not extension then return false, "kind " .. tostring(rules.kind) .. " is not a shared data kind" end
  local fields = {
    name = rules.name,
    author = "",
    created = VRFW.time.stamp(),
    exporter = rules.exporter,
    requires = requires_of(rules.needed or {}),
  }
  local text, why = VRFW.files.share_compose(rules.kind, fields, rules.body)
  if not text then return false, tostring(why) end
  local written, write_error, area
  if rules.ticket ~= nil then
    written, write_error = VRFW.files.picked_write(rules.ticket, text)
  else
    area = rules.area or M.area(rules.kind)
    local stem = VRFW.files.user_clean(rules.name ~= "" and rules.name or rules.file_stem)
    written, write_error = VRFW.files.user_write(area, stem .. "_" .. VRFW.time.file_stamp() .. "." .. extension, text, "new")
  end
  if not written then
    err("export " .. tostring(rules.kind) .. ": " .. tostring(write_error))
    return false, tostring(write_error)
  end
  info(string.format("exported %s «%s» -> %s/%s", tostring(rules.kind), tostring(rules.name), tostring(area or "picked"), written))
  return true, written, area
end

-- The parsed document of `file` in `area` when it is a file of `kind`; nil, why otherwise.
local function parse(area, kind, file)
  local text, why = VRFW.files.user_read(area, file)
  if not text then return nil, why end
  return VRFW.files.share_parse(text, kind)
end

--- Advanced: Lists the files of `kind` in `area` (nil: the kind's), newest first: count, area.
function M.list(kind, area)
  area = area or M.area(kind)
  local listed = {}
  listed_by_area[tostring(area) .. "|" .. kind] = listed
  local extension = M.extension(kind)
  if not area or not extension then return 0, area end
  local ok, files = pcall(VRFW.files.user_list, area, "*." .. extension)
  if not ok or type(files) ~= "table" then return 0, area end
  local found = {}
  for _, entry in ipairs(files) do
    if not entry.dir then found[#found + 1] = { file = entry.name, modified = tonumber(entry.modified) or 0 } end
  end
  table.sort(found, function(a, b)
    if a.modified ~= b.modified then return a.modified > b.modified end
    return a.file < b.file
  end)
  for _, entry in ipairs(found) do
    local key = tostring(area) .. "|" .. kind .. "|" .. entry.file
    local seen = labels[key]
    if seen == nil or seen.modified ~= entry.modified then
      local doc = parse(area, kind, entry.file)
      local label = false
      if doc then
        local created = tostring(doc.share.created or ""):sub(1, 16)
        local name = tostring(doc.share.name or entry.file)
        label = created ~= "" and (name .. " · " .. created) or name
      end
      seen = { modified = entry.modified, label = label }
      labels[key] = seen
    end
    if seen.label then
      entry.label = seen.label
      listed[#listed + 1] = entry
    end
  end
  info("import list: " .. #listed .. " " .. kind .. " file(s) in " .. M.shown_folder(area))
  return #listed, area
end

-- Listed entry `index` (0-based) of `kind` in `area`: { file, modified, label }; nil when none.
local function listed_entry(kind, index, area)
  local listed = listed_by_area[tostring(area) .. "|" .. kind] or {}
  return listed[VRFW.value.integer(index, -1) + 1]
end

--- Advanced: The file name and label of listed entry `index` (0-based) of `kind` in `area` (nil: the kind's); nil when none.
function M.entry(kind, index, area)
  local entry = listed_entry(kind, index, area or M.area(kind))
  if not entry then return nil end
  return entry.file, entry.label
end

-- The parsed document of listed entry `entry` of `kind` in `area` and whether its checksum holds (VRFW.files.share_parse);
-- the file read last is not parsed again while it is unchanged (a failed read is never kept).
local function parse_listed(area, kind, entry)
  local key = tostring(area) .. "|" .. kind .. "|" .. entry.file
  if last_read ~= nil and last_read.key == key and last_read.modified == entry.modified then
    return last_read.doc, last_read.checked
  end
  local doc, checked = parse(area, kind, entry.file)
  last_read = doc ~= nil and { key = key, modified = entry.modified, doc = doc, checked = checked } or nil
  return doc, checked
end

-- The ids of the active mods.
local function active_mods()
  local out = {}
  local ok, declarations = pcall(VRFW.files.declarations, "mod.toml")
  if ok and type(declarations) == "table" then
    for _, declaration in ipairs(declarations) do
      if type(declaration.mod) == "string" then out[declaration.mod] = true end
    end
  end
  return out
end

-- The id of `reference` (a table of M.reference) for the active mods `mods`: id, or 0 and the unresolved name.
-- A reference of a mod that is not active is 0 without a name: that mod is already named in the file's requires.
local function resolve_with(mods, id_kind, reference)
  if type(reference) ~= "table" then return 0 end
  local id = u32(reference.id)
  if reference.origin == nil or reference.origin == "game" then return id end
  if not mods[reference.origin] then return 0 end
  local ok, origin = pcall(VRFW.ids.origin, id_kind, id)
  if ok and type(origin) == "table" and origin.origin == reference.origin then return id end
  if type(reference.key) == "string" then
    local ok_key, resolved = pcall(VRFW.ids.resolve, id_kind, reference.key)
    if ok_key and type(resolved) == "number" then return u32(resolved) end
  end
  return 0, tostring(reference.key or string.format("%s:%08X", tostring(reference.origin), id))
end

--- Advanced: The id of one `reference` of id kind `id_kind` for the active mods: id, or 0 and the unresolved name.
function M.resolve(id_kind, reference)
  return resolve_with(active_mods(), id_kind, reference)
end

-- The read result of parsed document `doc` of file `file`; `checked` is whether its checksum holds, or why the file
-- was refused when `doc` is nil (the two answers of VRFW.files.share_parse).
local function read_doc(kind, file, doc, checked)
  if not doc then
    err("import " .. tostring(file) .. ": " .. tostring(checked))
    return nil, tostring(checked)
  end
  local mods = active_mods()
  local missing = {}
  if type(doc.share.requires) == "table" then
    for _, required in ipairs(doc.share.requires) do
      if type(required) == "table" and type(required.id) == "string" and not mods[required.id] then
        missing[#missing + 1] = required.id
      end
    end
  end
  local function resolve(id_kind, reference)
    local id, unresolved = resolve_with(mods, id_kind, reference)
    if unresolved then missing[#missing + 1] = unresolved end
    return id
  end
  return {
    body = doc[kind],
    file = file,
    missing = missing,
    resolve = resolve,
    checksum_ok = checked == true,
    migrated = doc.share.migrated == true,
  }
end

--- Advanced: Reads listed entry `index` of `kind` in `area` (nil: the kind's): { body, file, checksum_ok, migrated,
--- missing, resolve(id kind, reference) -> id or 0 }; nil, why. A migrated file was converted by a migration and the
--- player has not been told yet: tell once, then call M.seal.
function M.read(kind, index, area)
  local reserved, slot = M.reserved_slot()
  if reserved then return nil, "reserved save slot " .. tostring(slot) end
  area = area or M.area(kind)
  local entry = listed_entry(kind, index, area)
  if not entry then return nil, "no listed file " .. tostring(index) end
  return read_doc(kind, entry.file, parse_listed(area, kind, entry))
end

--- Advanced: Reads the file of open pick `ticket` (VRFW.file_pick): the same result as M.read; nil, why.
function M.read_picked(kind, ticket)
  local reserved, slot = M.reserved_slot()
  if reserved then return nil, "reserved save slot " .. tostring(slot) end
  local text, file = VRFW.files.picked_read(ticket)
  if not text then return nil, tostring(file) end
  return read_doc(kind, file, VRFW.files.share_parse(text, kind))
end

--- Advanced: Marks listed entry `index` of `kind` in `area` (nil: the kind's) as told: a migrated file loses its mark
--- and gets a new checksum, so it is told once. True when the file was sealed, false when it had no mark; nil, why.
function M.seal(kind, index, area)
  local reserved, slot = M.reserved_slot()
  if reserved then return nil, "reserved save slot " .. tostring(slot) end
  area = area or M.area(kind)
  local file = M.entry(kind, index, area)
  if not file then return nil, "no listed file " .. tostring(index) end
  local text, read_error = VRFW.files.user_read(area, file)
  if not text then return nil, tostring(read_error) end
  local sealed, why = VRFW.files.share_seal(text, kind)
  if not sealed then
    if why then return nil, tostring(why) end
    return false
  end
  local written, write_error = VRFW.files.user_write(area, file, sealed, "replace")
  if not written then return nil, tostring(write_error) end
  -- the file changed: its parse and label are read again
  last_read = nil
  labels[tostring(area) .. "|" .. kind .. "|" .. file] = nil
  info("sealed the migrated file " .. M.shown_folder(area) .. "/" .. file)
  return true
end

-- The mods' providers of per-member information ([[VRFW.Share.MemberInfo]]), read once: { { mod, kinds = { [kind] = true },
-- field, provide, apply, not_applied } }.
local MEMBER_INFO_TYPE = "VRFW.Share.MemberInfo"
local member_info_providers = nil
local function providers()
  if member_info_providers ~= nil then return member_info_providers end
  member_info_providers = {}
  local ok, schema, why = pcall(VRFW.declarations.schema, MEMBER_INFO_TYPE)
  if not ok or not schema then
    err(tostring(why or schema) .. ": no mod adds member information to shared files")
    return member_info_providers
  end
  for _, d in ipairs(VRFW.declarations.load(schema, err)) do
    local kinds = {}
    for _, kind in ipairs(d.v.kinds) do kinds[kind] = true end
    member_info_providers[#member_info_providers + 1] = { mod = d.mod, kinds = kinds, field = d.v.field, provide = d.v.provide,
      apply = d.v.apply, not_applied = d.v.not_applied }
  end
  return member_info_providers
end

-- The marker key of the id and card references a provider answers (M.id_ref, M.card_ref).
local REF = "ref"
local CARD_REF = "card"

--- Advanced: In a [[VRFW.Share.MemberInfo]] provider's answer: id `id` of id kind `kind` (chara, move, passive, item …),
--- written to the file as a reference (M.reference: the id and, when a mod made it, that mod and its key); 0 for no id.
function M.id_ref(kind, id)
  id = u32(id or 0)
  if id == 0 then return 0 end
  return { [REF] = tostring(kind), id = id }
end

--- Advanced: In a [[VRFW.Share.MemberInfo]] provider's answer: owned card `card_id` (docs/framework/card-id.md), written
--- to the file as the member of the file that is that card ({ team, member }) or else as the card's character and get
--- order ({ chara = reference, order }); 0 for no card.
function M.card_ref(card_id)
  if type(card_id) ~= "string" or card_id == "" then return 0 end
  return { [REF] = CARD_REF, card = card_id }
end

-- The chara_param id and get order of card id `card_id`; nil when it is not one.
local function card_id_parts(card_id)
  local param, order = tostring(card_id):match("^(%x+):(%d+)$")
  if not param then return nil end
  return u32(tonumber(param, 16)), tonumber(order)
end

-- `value` with every marker of M.id_ref / M.card_ref turned into its file form; the mods the references come from join
-- `context.needed` under part `part`.
local function resolve_refs(value, part, context)
  if type(value) ~= "table" then return value end
  if value[REF] == CARD_REF then
    local member = context.member_of and context.member_of(value.card)
    if member then return member end
    local param, order = card_id_parts(value.card)
    if not param then return 0 end
    return { chara = M.reference(context.needed, "chara", part, param), order = order }
  end
  if type(value[REF]) == "string" and value.id ~= nil then
    return M.reference(context.needed, value[REF], part, value.id)
  end
  local out = {}
  for k, v in pairs(value) do out[k] = resolve_refs(v, part, context) end
  return out
end

--- Advanced: What the mods add to member `handle` (charaStHdl) of a shared file of kind `kind` ([[VRFW.Share.MemberInfo]]
--- providers that list `kind`):
--- { [field] = value }, nil when no mod adds any. `context` (optional) = { needed, member_of(card id) -> the file's own
--- form of a card that is a member of it, or nil }: the references the answers hold (M.id_ref, M.card_ref) are written
--- with it, and their mods join `needed`. An import writes back only what a provider's `apply` takes (M.member_apply).
function M.member_info(kind, handle, context)
  context = context or {}
  context.needed = context.needed or {}
  local out = nil
  for _, p in ipairs(providers()) do
    if p.kinds[kind] then
      local ok, value = pcall(VRFW.call_export, p.mod, p.provide, u32(handle))
      if not ok then
        err(string.format("%s.%s failed (%s): member information left out", tostring(p.mod), tostring(p.provide), tostring(value)))
      elseif value ~= nil and not (type(value) == "table" and next(value) == nil) then
        out = out or {}
        out[p.field] = resolve_refs(value, p.field, context)
      end
    end
  end
  return out
end

--- Advanced: Applies member information `info` (a member's `info` table as a read file holds it) to the importer's owned
--- card `handle`, through each [[VRFW.Share.MemberInfo]] provider of `kind` that declares `apply` and has an answer in
--- `info`: the answers not applied, { { field, why, notice } } (`notice` = the provider's `not_applied` text key, or nil);
--- empty when each one was applied or none applies. A provider without `apply` never writes its information back.
function M.member_apply(kind, handle, info)
  local refused = {}
  if type(info) ~= "table" then return refused end
  for _, p in ipairs(providers()) do
    local answer = info[p.field]
    if p.kinds[kind] and p.apply ~= nil and answer ~= nil then
      local ok, applied, why = pcall(VRFW.call_export, p.mod, p.apply, u32(handle), answer)
      if not ok then
        err(string.format("%s.%s failed (%s): member information not applied", tostring(p.mod), tostring(p.apply), tostring(applied)))
        applied, why = false, "failed"
      end
      if applied ~= true then
        refused[#refused + 1] = { field = p.field, why = tostring(why or "refused"), notice = p.not_applied }
      end
    end
  end
  return refused
end

--- Advanced: M.seal for the file of open pick `ticket` (VRFW.file_pick): the same answers.
function M.seal_picked(kind, ticket)
  local reserved, slot = M.reserved_slot()
  if reserved then return nil, "reserved save slot " .. tostring(slot) end
  return VRFW.files.picked_seal(ticket, kind)
end

return M
