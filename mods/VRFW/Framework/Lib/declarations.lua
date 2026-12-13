--- Advanced: Library: reads and validates mod declaration files against their schemas.

local M = {}

local Id = VRFW.ids

--- Internal: "0x…" / decimal text / a number -> the id; any other text -> its crc32 (a game key name); rules: Id.parse
function M.id_of(v)
  return Id.parse(v, { hash_names = true })
end

--- Internal: each item of list `list` (an `ids` field: names such as VR.Chronicle.Destroyers, "0x…" or numbers) as its id
--- (M.id_of); an empty list when `list` is nil.
function M.ids_of(list)
  local out = {}
  for i, v in ipairs(list or {}) do out[i] = M.id_of(v) end
  return out
end

-- The type of the files that declare the kinds: each [[add]] names a type by `id` and gives its entries.
local SCHEMA_TYPE = "VRFW.Framework.DeclSchema"
-- The type of the options file at a mod's (or a part's) root: its [defaults.<name>] tables are the mod's defaults.
local OPTION_TYPE = "VRFW.Option"

-- the declaration schemas read so far, by type (false: no active mod declares it); one schema is read per type asked
-- (VRFW.files.decl_schema: the first mod in load order that declares the type wins), never every mod's schema files
local SCHEMAS = {}
local function schema_of(type_name)
  local s = SCHEMAS[type_name]
  if s ~= nil then return s or nil end
  local found = VRFW.files.decl_schema(type_name)
  if not found then
    SCHEMAS[type_name] = false
    return nil
  end
  s = found.schema
  s.kind, s.version = type_name, tonumber(s.version) or 1
  s.mod, s.file = found.mod, found.file
  s.where = string.format("mods/%s/%s", tostring(found.mod), tostring(found.file))
  SCHEMAS[type_name] = s
  return s
end

-- the type's short name without its namespace and family dots (`VRFW.Menu.Scene` gives `MenuScene`)
local function flat_name(kind)
  return ((kind:match("^[^.]+%.(.+)$") or kind):gsub("%.", ""))
end

-- the entry of the schema that [[add]] writes: the only entry, else the one named like the type's flat short name, else like its last word
local function main_entry(schema)
  local only, n = nil, 0
  for entry in pairs(schema.entry) do only, n = entry, n + 1 end
  if n == 1 then return only end
  local flat, last = flat_name(schema.kind), schema.kind:match("([^.]+)$")
  if schema.entry[flat] then return flat end
  if schema.entry[last] then return last end
  return nil
end

--- Internal: The declaration schema of type `type_name` (`VRFW.Menu.Scene`): { kind, version, entry = { [Name] = fields }, main, where }.
function M.schema(type_name)
  local s = schema_of(type_name)
  if not s then return nil, type_name .. ": no " .. SCHEMA_TYPE .. " of an active mod declares it" end
  s.main = main_entry(s)
  return s
end

-- `bank_tab` gives `BankTab`
local function pascal(word)
  return (word:gsub("_*([^_]+)", function(w) return w:sub(1, 1):upper() .. w:sub(2) end))
end

--- Internal: where an entry is written in a v2 file: { table = "add", own = <entry> } for the type's main entry ([[add]],
--- else the list of its own name `[[<Prefix>.<entry>]]`), else the record
--- under the type's namespace { record = "MenuSceneShot", table = "VRFW.MenuSceneShot", single } (a family path such as
--- `VRFW.Menu.SceneShot` is the same record), or { file_root = true } for the file's top-level keys. A v1 bare header
--- (`entry_table = "match"`) is the record named by the type and the header (`MatchEquipmentMatch`). Its bare header
--- (`[[match]]`, as the type's docs write it) is read too: { bare = "match" }. An entry with `main_with = "<key>"` shares
--- [[add]] with the main entry: the records that write that key are its own ({ with = key }), the main entry keeps the
--- others ({ without = { keys } }). The same places as vrfw_base::mods::decl_schema::DeclSchema::record_paths.
local function place_of(schema, entry)
  local spec = schema.entry[entry] or {}
  if spec.file_root == true then return { file_root = true, single = true } end
  if entry == schema.main then
    local without = {}
    for _, other in pairs(schema.entry) do
      if type(other) == "table" and type(other.main_with) == "string" then without[#without + 1] = other.main_with end
    end
    return { table = "add", own = entry, without = without }
  end
  local with = type(spec.main_with) == "string" and spec.main_with or nil
  local prefix = schema.kind:match("^([^.]+)") or ""
  local named = type(spec.entry_table) == "string" and spec.entry_table ~= "" and spec.entry_table or nil
  local record, bare = entry, nil
  if named and not named:find(".", 1, true) then
    record = flat_name(schema.kind) .. pascal(named)
    bare = named
  elseif named then
    record = (named:match("^[^.]+%.(.+)$") or named):gsub("%.", "")
  end
  return { record = record, table = prefix .. "." .. record, bare = bare, single = spec.single == true, with = with }
end

-- whether record `r` of a shared [[add]] list is of the entry placed at `pl` (its `with` key written, none of `without`)
local function fits(pl, r)
  if type(r) ~= "table" then return false end
  if pl.with and r[pl.with] == nil then return false end
  for _, key in ipairs(pl.without or {}) do
    if r[key] ~= nil then return false end
  end
  return true
end

-- whether a key of `fields` declares a card
local function has_cards(fields)
  for _, fs in pairs(fields) do
    if type(fs) == "table" and (fs.type == "card" or fs.type == "cards" or (type(fs.fields) == "table" and has_cards(fs.fields))) then return true end
  end
  return false
end

-- The places of every entry of `schema`, worked out once per schema: { by_entry = { [entry] = place }, by_record = { [record] = entry } }.
-- A type is read from thousands of files (every embedded declaration is one), so no reader works a place out per file.
local function places(schema)
  local p = schema.places
  if p then return p end
  p = { by_entry = {}, by_record = {} }
  for entry, spec in pairs(schema.entry) do
    local pl = place_of(schema, entry)
    pl.has_cards = type(spec) == "table" and has_cards(spec)
    p.by_entry[entry] = pl
    if pl.record then p.by_record[pl.record] = entry end
  end
  schema.places = p
  return p
end

--- Internal: The place of entry `entry` of `schema` (see above), worked out once per schema.
function M.place(schema, entry)
  return places(schema).by_entry[entry] or place_of(schema, entry)
end

-- the record `record` under namespace table `ns`: `ns[record]`, or one family table deeper (`ns.Menu.SceneShot` for `MenuSceneShot`)
local function record_in(ns, record)
  if type(ns) ~= "table" then return nil end
  if ns[record] ~= nil then return ns[record] end
  for family, sub in pairs(ns) do
    if type(family) == "string" and type(sub) == "table" and #record > #family and record:sub(1, #family) == family and sub[record:sub(#family + 1)] ~= nil then
      return sub[record:sub(#family + 1)]
    end
  end
  return nil
end

--- Advanced: The path inside the mod of file field `path` of the mod file `file`: relative to that TOML, or `:<path>` from
--- the mod's root (the file field forms of docs/framework/mod-layout-v2.md §5); nil when it leaves the mod folder or names
--- another mod's file (`<Mod>:<path>`).
function M.beside(file, path)
  if type(file) ~= "string" or type(path) ~= "string" then return nil end
  local parts = {}
  local from_root = path:sub(1, 1) == ":"
  if from_root then
    path = path:sub(2)
  elseif path:match("^[%w_]+:") and not path:match("^%a:[/\\]") then
    return nil
  else
    for p in file:gsub("\\", "/"):gmatch("[^/]+") do parts[#parts + 1] = p end
    parts[#parts] = nil
  end
  for p in path:gsub("\\", "/"):gmatch("[^/]+") do
    if p == ".." then
      if #parts == 0 then return nil end
      parts[#parts] = nil
    elseif p ~= "." then
      parts[#parts + 1] = p
    end
  end
  return table.concat(parts, "/")
end

--- Advanced: The records a type without a schema names by v1 header `word` (`keyed` of `VRFW.Game.Table` is
--- `[[VRFW.Game.TableKeyed]]`) in the parsed v2 file `data`, as a list (nil when the file has none).
function M.type_records(type_name, data, word)
  local cur = type(data) == "table" and record_in(data[type_name:match("^([^.]+)") or ""], flat_name(type_name) .. pascal(word)) or nil
  return type(cur) == "table" and cur or nil
end

-- Writes as card ids the cards of `rec` (a record of a file of mod `mod`) that its keys `fields` declare: a `card` key, a
-- `cards` list, and those of the items of a `records` key. A card written by readable id (c01000010@fabled) or by a pin
-- of the mod reads as its card id, as the checked reading gives it.
local function read_cards(fields, rec, mod)
  for k, fs in pairs(fields) do
    local v, kind = rec[k], type(fs) == "table" and fs.type or nil
    if kind == "card" and type(v) == "string" and v ~= "" then
      rec[k] = VRFW.card_id(v, mod)
    elseif kind == "cards" and type(v) == "table" then
      rec[k] = VRFW.card_ids(v, mod)
    elseif kind == "records" and type(fs.fields) == "table" and type(v) == "table" then
      for _, item in ipairs(v) do
        if type(item) == "table" then read_cards(fs.fields, item, mod) end
      end
    end
  end
end

--- Advanced: The records of entry `entry` of schema `schema` in the declaration file `file` (one item of
--- VRFW.files.declarations: its `mod` and parsed v2 `data`), as a list (nil when the file has none); a `card` field, or
--- a `cards` list, reads by the pins of the file's mod.
function M.records(schema, file, entry)
  local pl = M.place(schema, entry)
  local data = type(file) == "table" and file.data or nil
  if pl.file_root or type(data) ~= "table" then return nil end
  local ns = data[schema.kind:match("^([^.]+)") or ""]
  local cur = pl.record and record_in(ns, pl.record) or data[pl.table]
  if cur == nil and pl.own then cur = record_in(ns, pl.own) end
  if cur == nil and pl.bare then cur = data[pl.bare] end
  if cur == nil and pl.with then cur = data.add end
  if type(cur) ~= "table" then return nil end
  local list = pl.single and { cur } or cur
  if cur == data.add and (pl.with or #(pl.without or {}) > 0) then
    local own = {}
    for _, r in ipairs(cur) do
      if fits(pl, r) then own[#own + 1] = r end
    end
    list = own
  end
  local spec = schema.entry[entry] or {}
  for _, r in ipairs(pl.has_cards and list or {}) do
    if type(r) == "table" then read_cards(spec, r, file.mod) end
  end
  return list
end

-- the current value of a mod option row (`<mod>.<row>`); a key naming a former id falls back to `mod`'s own row
local function option_value(key, mod)
  local ok, v = pcall(VRFW.option, key)
  if (not ok or v == nil) and mod ~= nil then
    ok, v = pcall(VRFW.option, tostring(mod) .. "." .. (key:match("([^.]+)$") or key))
  end
  if not ok then return nil end
  return v
end

--- Internal: True when `mod` meets `conds`.
function M.holds(mod, conds)
  for _, c in ipairs(conds or {}) do
    local v
    if c.option ~= nil then
      v = option_value(c.option, mod)
    else
      local ok, value = pcall(VRFW.files.config, c.config, mod)
      if ok then v = value end
    end
    if v == nil then v = c.default end
    if c.equals ~= nil then
      if v ~= c.equals then return false end
    elseif c["not"] ~= nil then
      if v == c["not"] then return false end
    elseif c.above ~= nil or c.below ~= nil then
      local n = tonumber(v)
      if not n then return false end
      if c.above ~= nil and not (n > c.above) then return false end
      if c.below ~= nil and not (n < c.below) then return false end
    elseif v == nil or v == false or v == 0 then
      return false
    end
  end
  return true
end

--- Internal: Every declaration of `schema` from the active mods: the files of its type wherever they sit (mod layout v2),
--- each record checked against its entry in Rust (VRFW.files.checked_declarations, the same rules as this library); a
--- record whose `when` does not hold is counted, a bad record is left out with a warning. Answers the list and that count.
function M.load(schema, warn)
  local ok, decls, skipped, notes = pcall(VRFW.files.checked_declarations, schema.kind)
  if not ok then
    warn(string.format("%s: declarations not read (%s)", tostring(schema.kind), tostring(decls)))
    return {}, 0
  end
  for _, line in ipairs(notes) do warn(line) end
  return decls or {}, skipped
end

--- Advanced: Calls `read(d)` for each checked declaration `d` of `decls` (the list M.load answers), in order. A row whose
--- reading raises an error is left out with a warning that names its file, its entry and the error, so one row that
--- cannot be read never stops the rows after it or the script that reads them. Answers the number of rows left out.
function M.each(decls, warn, read)
  local failed = 0
  for _, d in ipairs(decls or {}) do
    local ok, why = pcall(read, d)
    if not ok then
      failed = failed + 1
      warn(string.format("%s: [[%s]] %s: the row could not be read (%s): left out", tostring(d.where), tostring(d.entry),
        tostring(d.v and (d.v.id or d.v.name) or "?"), tostring(why)))
    end
  end
  return failed
end

--- Advanced: Every record of entry `entry` (the schema's main entry when nil) of type `type_name` from the active mods
--- (mod layout v2), unchecked, in load order: { { mod, file, record, index } }. Answers the list, and the reason when
--- the type has no schema.
function M.entries(type_name, entry)
  local out = {}
  local schema, why = M.schema(type_name)
  if not schema then return out, why end
  entry = entry or schema.main
  if not (entry and schema.entry[entry]) then return out, type_name .. ": no entry " .. tostring(entry) end
  local ok, files = pcall(VRFW.files.declarations, type_name)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    for i, r in ipairs(M.records(schema, f, entry) or {}) do
      if type(r) == "table" then out[#out + 1] = { mod = f.mod, live = f.live or f.mod, file = f.file, record = r, index = i } end
    end
  end
  return out
end

--- Advanced: The record table `record` of every active mod's file of type `type_name` written as a namespaced table
--- (`[<Prefix>.<record>]` / `[[<Prefix>.<record>]]`, also inside an embed block) rather than under `[[add]]`, unchecked,
--- in load order: { { mod, live, file, value } } (`value` the table or the list of tables; with `record` nil, the whole
--- `[<Prefix>]` namespace table, for a file that writes several record tables). A file without that table is
--- left out; the second answer lists why, one line per file.
function M.tables(type_name, record)
  local out, notes = {}, {}
  local ok, files = pcall(VRFW.files.declarations, type_name)
  if not ok then
    notes[1] = string.format("%s: declarations not read (%s)", type_name, tostring(files))
    return out, notes
  end
  local prefix = type_name:match("^([^.]+)") or ""
  for _, f in ipairs(type(files) == "table" and files or {}) do
    local data = type(f.data) == "table" and f.data or {}
    local where = string.format("mods/%s/%s", tostring(f.mod), tostring(f.file))
    local value = data[prefix]
    if record ~= nil then value = record_in(value, record) end
    if type(value) ~= "table" then
      notes[#notes + 1] = string.format("%s: no [%s%s] table: file left out", where, prefix,
        record ~= nil and "." .. record or "")
    else
      out[#out + 1] = { mod = f.mod, live = f.live or f.mod, file = f.file, value = value }
    end
  end
  return out, notes
end

--- Advanced: The one declaration `reference` (`<mod>.<id>`) of type `type_name` (its main entry): the record with all its
--- fields, then { mod, file, record, index }; nil, why when no active mod declares it (a later declaration in load order wins).
function M.find(type_name, reference)
  local mod, id = tostring(reference or ""):match("^([^.]+)%.(.+)$")
  if not mod then return nil, "not a <mod>.<id> reference: " .. tostring(reference) end
  local entries, why = M.entries(type_name)
  local found = nil
  for _, e in ipairs(entries) do
    if e.mod == mod and e.record.id == id then found = e end
  end
  if not found then return nil, why or (type_name .. ": no declaration " .. reference) end
  return found.record, found
end

--- Advanced: The defaults table `name` (`[defaults.<name>]` of the options files) of every active mod in load order, or
--- of mod `mod` only: { { mod, file, data } }, the mods without that table left out.
function M.defaults(name, mod)
  local out = {}
  -- only that table of each options file reaches Lua (the whole files cost 10-17 ms per script VM in a match frame)
  local ok, files = pcall(VRFW.files.declarations, OPTION_TYPE, "defaults." .. tostring(name))
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local all = type(f.data) == "table" and f.data.defaults or nil
    local t = type(all) == "table" and all[name] or nil
    if type(t) == "table" and (mod == nil or f.mod == mod) then out[#out + 1] = { mod = f.mod, file = f.file, data = t } end
  end
  return out
end

return M
