--- Advanced: Library: reads and validates mod declaration files against their schemas.

local M = {}

local Id = VRFW.ids

--- Internal: "0x…" / decimal text / a number -> the id; any other text -> its crc32 (a game key name); rules: Id.parse
function M.id_of(v)
  return Id.parse(v, { hash_names = true })
end

-- The type of the files that declare the kinds: each [[add]] names a type by `id` and gives its entries.
local SCHEMA_TYPE = "VRFW.Framework.DeclSchema"
-- The file keys a v2 declaration file holds besides its records: its type, its format version and its language.
local FILE_KEYS = { type = true, schema = true, language = true, switch = true }
-- The verbs of a v2 file; this reader takes [[add]] only.
local VERBS = { add = true, edit = true, remove = true }
-- The type of the game files a thing owns: its records sit in the thing's own file and the loader serves them.
local GAME_FILE_TYPE = "VRFW.Game.File"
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

local function is_int(v) return type(v) == "number" and v == math.floor(v) end

-- `bank_tab` gives `BankTab`
local function pascal(word)
  return (word:gsub("_*([^_]+)", function(w) return w:sub(1, 1):upper() .. w:sub(2) end))
end

--- Internal: where an entry is written in a v2 file: { table = "add" } for the type's main entry ([[add]]), else the record
--- under the type's namespace { record = "MenuSceneShot", table = "VRFW.MenuSceneShot", single } (a family path such as
--- `VRFW.Menu.SceneShot` is the same record), or { file_root = true } for the file's top-level keys. A v1 bare header
--- (`entry_table = "match"`) is the record named by the type and the header (`MatchEquipmentMatch`). Its bare header
--- (`[[match]]`, as the type's docs write it) is read too: { bare = "match" }.
local function place_of(schema, entry)
  local spec = schema.entry[entry] or {}
  if spec.file_root == true then return { file_root = true, single = true } end
  if entry == schema.main then return { table = "add" } end
  local prefix = schema.kind:match("^([^.]+)") or ""
  local named = type(spec.entry_table) == "string" and spec.entry_table ~= "" and spec.entry_table or nil
  local record, bare = entry, nil
  if named and not named:find(".", 1, true) then
    record = flat_name(schema.kind) .. pascal(named)
    bare = named
  elseif named then
    record = (named:match("^[^.]+%.(.+)$") or named):gsub("%.", "")
  end
  return { record = record, table = prefix .. "." .. record, bare = bare, single = spec.single == true }
end

-- The places of every entry of `schema`, worked out once per schema: { by_entry = { [entry] = place }, by_record = { [record] = entry } }.
-- A type is read from thousands of files (every embedded declaration is one), so no reader works a place out per file.
local function places(schema)
  local p = schema.places
  if p then return p end
  p = { by_entry = {}, by_record = {} }
  for entry in pairs(schema.entry) do
    local pl = place_of(schema, entry)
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

--- Internal: The entries of `schema` that the parsed v2 file `data` writes records of, as a set ([entry] = true); the
--- readers only check those, never every entry of the schema against every file.
function M.present(schema, data)
  local out = {}
  if type(data) ~= "table" then return out end
  local p = places(schema)
  if schema.main and data.add ~= nil then out[schema.main] = true end
  for entry, pl in pairs(p.by_entry) do
    if pl.bare and data[pl.bare] ~= nil then out[entry] = true end
  end
  local ns = data[schema.kind:match("^([^.]+)") or ""]
  if type(ns) ~= "table" then return out end
  for k, v in pairs(ns) do
    local entry = type(k) == "string" and p.by_record[k] or nil
    if entry then
      out[entry] = true
    elseif type(k) == "string" and type(v) == "table" then
      -- a family table (`VRFW.Menu.SceneShot` is record `MenuSceneShot`)
      for sub in pairs(v) do
        local e = type(sub) == "string" and p.by_record[k .. sub] or nil
        if e then out[e] = true end
      end
    end
  end
  return out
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

--- Advanced: The records of entry `entry` of schema `schema` in the parsed v2 file `data`, as a list (nil when the file has
--- none); `named` also gives each record's `id` under the entry's v1 key (`name`), for the readers of the v1 words.
function M.records(schema, data, entry, named)
  local pl = M.place(schema, entry)
  if pl.file_root or type(data) ~= "table" then return nil end
  local cur = pl.record and record_in(data[schema.kind:match("^([^.]+)") or ""], pl.record) or data[pl.table]
  if cur == nil and pl.bare then cur = data[pl.bare] end
  if type(cur) ~= "table" then return nil end
  local list = pl.single and { cur } or cur
  local spec = schema.entry[entry] or {}
  local id_key = named and type(spec.id) == "table" and type(spec.id.v1_key) == "string" and spec.id.v1_key or nil
  for _, r in ipairs(id_key and list or {}) do
    if type(r) == "table" and r[id_key] == nil then r[id_key] = r.id end
  end
  return list
end

local COND_KEYS = { config = true, option = true, default = true, equals = true, ["not"] = true, above = true, below = true }

local function check_when(v)
  local list = v
  if type(v) == "table" and (v.config ~= nil or v.option ~= nil) then list = { v } end
  if type(list) ~= "table" then return nil, "a condition { config = \"a.b\" or option = \"<mod>.<row>\", default = …, equals / not / above / below = … } or a list of them" end
  for i, c in ipairs(list) do
    if type(c) ~= "table" then return nil, string.format("condition #%d: not a table", i) end
    local by_config = type(c.config) == "string" and c.config ~= ""
    local by_option = type(c.option) == "string" and c.option ~= ""
    if by_config == by_option then
      return nil, string.format("condition #%d: one of config = \"<dotted path of the mod's config>\" or option = \"<mod>.<row>\" is required", i)
    end
    for k in pairs(c) do
      if not COND_KEYS[k] then return nil, string.format("condition #%d: unknown key `%s` (config, option, default, equals, not, above, below)", i, tostring(k)) end
    end
    if (c.above ~= nil and type(c.above) ~= "number") or (c.below ~= nil and type(c.below) ~= "number") then
      return nil, string.format("condition #%d: above / below take a number", i)
    end
  end
  return list
end

local function is_listed(spec, word)
  if type(spec.values) ~= "table" then return true end
  for _, w in ipairs(spec.values) do
    if w == word then return true end
  end
  return false
end

local function one_of(spec)
  return "one of " .. table.concat(spec.values, ", ")
end

-- The named item sub-kinds (VRFW.Item.SubKind, docs/framework/item-sub-kinds.md): "<mod>.<name>" -> value, read once.
local SUB_KIND_TYPE, SUB_KIND_MAX = "VRFW.Item.SubKind", 0xFFFF
local sub_kinds = nil

local function named_sub_kinds()
  if sub_kinds ~= nil then return sub_kinds end
  sub_kinds = {}
  local schema = M.schema(SUB_KIND_TYPE)
  if schema then
    for _, d in ipairs(M.load(schema, function(_) end)) do
      sub_kinds[d.key] = d.v.value
    end
  end
  return sub_kinds
end

--- Internal: An item sub-kind as written (a number 0-65535 or the "<mod>.<name>" of a VRFW.Item.SubKind): its value, or nil + why.
function M.sub_kind(v)
  if is_int(v) then
    if v < 0 or v > SUB_KIND_MAX then return nil, string.format("item sub-kind %d out of 0-%d", v, SUB_KIND_MAX) end
    return v
  end
  if type(v) ~= "string" then return nil, "an item sub-kind: a number or a <mod>.<name> of " .. SUB_KIND_TYPE end
  local n = named_sub_kinds()[v]
  if n == nil then return nil, string.format("%s: no such item sub-kind (declare it with %s)", v, SUB_KIND_TYPE) end
  return n
end

-- one value against its field spec: the value to keep, or nil + why (exported as M.check_value)
-- spec.values: the texts allowed; spec.allow_empty: "" is valid for a text with `values`; spec.names: the words an int
-- may be written as (word -> number)
local function check_value(spec, v)
  local t = spec.type
  if t == "int" then
    -- an int key with a `names` table may be written as one of its words
    if type(v) == "string" and type(spec.names) == "table" then
      if not is_int(spec.names[v]) then return nil, "a whole number or a word of its names" end
      v = spec.names[v]
    end
    if not is_int(v) then return nil, "a whole number" end
    if (spec.min and v < spec.min) or (spec.max and v > spec.max) then
      return nil, string.format("%s..%s", tostring(spec.min or "-"), tostring(spec.max or "-"))
    end
    return v
  elseif t == "number" then
    if type(v) ~= "number" or v ~= v then return nil, "a number" end
    if (spec.min and v < spec.min) or (spec.max and v > spec.max) then
      return nil, string.format("%s..%s", tostring(spec.min or "-"), tostring(spec.max or "-"))
    end
    return v
  elseif t == "bool" then
    if type(v) ~= "boolean" then return nil, "true / false" end
    return v
  elseif t == "string" then
    if type(v) ~= "string" then return nil, "a text" end
    if not (v == "" and spec.allow_empty) and not is_listed(spec, v) then return nil, one_of(spec) end
    return v
  elseif t == "name" then
    if type(v) ~= "string" or not v:match("^[a-z0-9_]+$") then return nil, "a name (a-z 0-9 _)" end
    if not is_listed(spec, v) then return nil, one_of(spec) end
    return v
  elseif t == "ints" then
    if type(v) ~= "table" then return nil, "a list of whole numbers" end
    local out = {}
    for i, x in ipairs(v) do
      if not is_int(x) or (spec.min and x < spec.min) or (spec.max and x > spec.max) then
        return nil, string.format("item %d: a whole number %s..%s", i, tostring(spec.min or "-"), tostring(spec.max or "-"))
      end
      out[#out + 1] = x
    end
    return out
  elseif t == "numbers" then
    if type(v) ~= "table" then return nil, "a list of numbers" end
    local out = {}
    for i, x in ipairs(v) do
      if type(x) ~= "number" or x ~= x or (spec.min and x < spec.min) or (spec.max and x > spec.max) then
        return nil, string.format("item %d: a number %s..%s", i, tostring(spec.min or "-"), tostring(spec.max or "-"))
      end
      out[#out + 1] = x
    end
    return out
  elseif t == "strings" then
    if type(v) ~= "table" then return nil, "a list of texts" end
    local out = {}
    for i, x in ipairs(v) do
      if type(x) ~= "string" or x == "" or not is_listed(spec, x) then
        return nil, string.format("item %d: %s", i, spec.values and one_of(spec) or "a text")
      end
      out[#out + 1] = x
    end
    return out
  elseif t == "ids" then
    if type(v) ~= "table" then return nil, "a list of names or ids" end
    local out = {}
    for i, x in ipairs(v) do
      local id = M.id_of(x)
      if not id then return nil, string.format("item %d: a name or an id (0x…)", i) end
      out[#out + 1] = id
    end
    return out
  elseif t == "sub_kind" then
    return M.sub_kind(v)
  elseif t == "sub_kinds" then
    if type(v) ~= "table" then return nil, "a list of item sub-kinds" end
    local out = {}
    for i, x in ipairs(v) do
      local n, why = M.sub_kind(x)
      if n == nil then return nil, string.format("item %d: %s", i, why) end
      out[#out + 1] = n
    end
    return out
  elseif t == "when" then
    return check_when(v)
  elseif t == "table" then
    if type(v) ~= "table" then return nil, "a table { key = value, … }" end
    if type(spec.fields) == "table" then
      for k, x in pairs(v) do
        local fs = spec.fields[k]
        if type(fs) ~= "table" then return nil, string.format("unknown key `%s`", tostring(k)) end
        local ok, why = check_value(fs, x)
        if ok == nil then return nil, string.format("%s: %s", tostring(k), why) end
      end
    end
    return v
  elseif t == "lists" then
    if type(v) ~= "table" then return nil, "a list of lists" end
    for i, inner in ipairs(v) do
      if type(inner) ~= "table" then return nil, string.format("item %d: a list of whole numbers", i) end
      for _, x in ipairs(inner) do
        if not is_int(x) or (spec.min and x < spec.min) or (spec.max and x > spec.max) then return nil, string.format("item %d: a list of whole numbers", i) end
      end
    end
    return v
  elseif t == "records" then
    if type(v) ~= "table" then return nil, "a list of tables" end
    for i, rec in ipairs(v) do
      if type(rec) ~= "table" then return nil, string.format("item %d: a table", i) end
      if type(spec.fields) == "table" then
        for k, x in pairs(rec) do
          local fs = spec.fields[k]
          if type(fs) ~= "table" then return nil, string.format("item %d: unknown key `%s`", i, tostring(k)) end
          local ok, why = check_value(fs, x)
          if ok == nil then return nil, string.format("item %d: %s: %s", i, tostring(k), why) end
        end
      end
    end
    return v
  elseif t == "any" then
    return v
  end
  return nil, "the schema's type `" .. tostring(t) .. "` is unknown"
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

-- one record against its entry's fields: (value table, given keys) or (nil, why); `id` is kept under the entry's v1 key
local function check_record(spec, raw)
  local v, given = {}, {}
  local id_spec = type(spec.id) == "table" and spec.id or nil
  local id_key = id_spec and type(id_spec.v1_key) == "string" and id_spec.v1_key or "id"
  for k, x in pairs(raw) do
    local fs, key = spec[k], k
    if k == "id" and id_spec then fs, key = id_spec, id_key end
    if type(fs) ~= "table" then return nil, "unknown key `" .. tostring(k) .. "`" end
    local val, why = check_value(fs, x)
    if val == nil then return nil, string.format("%s: %s", tostring(k), why) end
    v[key], given[key] = val, true
  end
  for k, fs in pairs(spec) do
    local key = (k == "id" and id_spec) and id_key or k
    if type(fs) == "table" and v[key] == nil then
      if fs.required then return nil, tostring(k) .. " is required" end
      v[key] = fs.default
    end
  end
  return v, given
end

--- Internal: Every declaration of `schema` from the active mods: the files of its type wherever they sit (mod layout v2).
function M.load(schema, warn)
  local out, skipped = {}, 0
  local ok, files = pcall(VRFW.files.declarations, schema.kind)
  if not ok or type(files) ~= "table" then return out, skipped end
  -- the file's top-level keys the entries' records use; the rest belong to a file_root entry, else are unknown
  local prefix = schema.kind:match("^([^.]+)") or ""
  local heads, root_entry = {}, nil
  for entry, pl in pairs(places(schema).by_entry) do
    if pl.file_root then root_entry = entry elseif pl.record then heads[prefix] = true; if pl.bare then heads[pl.bare] = true end else heads[pl.table] = true end
  end
  for _, f in ipairs(files) do
    local data = f.data or {}
    local where = string.format("mods/%s/%s", tostring(f.mod), tostring(f.file))
    if tonumber(data.schema) ~= nil and tonumber(data.schema) ~= schema.version then
      warn(string.format("%s: schema %s of %s is not %d: file left out", where, tostring(data.schema), schema.kind, schema.version))
    else
      local root = {}
      for k, x in pairs(data) do
        if VERBS[k] and not heads[k] then
          warn(string.format("%s: [[%s]] is not read for %s (only [[add]] of %s): left out", where, tostring(k), schema.kind, tostring(schema.main)))
        elseif not FILE_KEYS[k] and not heads[k] then
          if root_entry then root[k] = x else warn(string.format("%s: unknown key `%s` (only type, schema, language and the entries' records)", where, tostring(k))) end
        end
      end
      -- only the entries this file writes (and the file's own keys), never every entry of the schema
      local present = M.present(schema, data)
      if root_entry then present[root_entry] = true end
      for entry in pairs(present) do
        local spec = schema.entry[entry]
        local pl = M.place(schema, entry)
        local arr
        if pl.file_root then
          if next(root) ~= nil then arr = { root } end
        else
          arr = M.records(schema, data, entry)
        end
        if type(arr) == "table" then
          for i, raw in ipairs(arr) do
            local w = pl.file_root and (where .. ": file") or pl.single and string.format("%s: [%s]", where, pl.table) or string.format("%s: [[%s]] #%d", where, pl.table, i)
            local v, given = nil, nil
            if type(raw) == "table" then v, given = check_record(spec, raw) else given = "not a table" end
            if not v then
              warn(w .. ": " .. tostring(given) .. ": left out")
            elseif v.when and not M.holds(f.mod, v.when) then
              skipped = skipped + 1
            else
              out[#out + 1] = { mod = f.mod, live = f.live or f.mod, file = f.file, entry = entry, index = i, where = w, v = v, given = given,
                key = v.name and (tostring(f.mod) .. "." .. v.name) or nil }
            end
          end
        end
      end
      -- the namespace table only holds records (`VRFW` of [[VRFW.X]]): another record below it is no declaration of this kind
      if type(data[prefix]) == "table" then
        for name in pairs(data[prefix]) do
          -- the game files a thing owns ([[VRFW.Game.File]]) are served by the loader, never read by the type
          local owned = type(data[prefix][name]) == "table" and GAME_FILE_TYPE:sub(1, #prefix + #tostring(name) + 2) == prefix .. "." .. tostring(name) .. "."
            and data[prefix][name][GAME_FILE_TYPE:sub(#prefix + #tostring(name) + 3)] ~= nil
          local known = owned
          for record in pairs(owned and {} or places(schema).by_record) do
            if record:sub(1, #tostring(name)) == tostring(name) then known = true break end
          end
          if not known then warn(string.format("%s: [[%s.%s]] is not a declaration of %s: left out", where, prefix, tostring(name), schema.kind)) end
        end
      end
    end
  end
  -- (the kinds of one file come in no fixed order; each kind keeps load order, file order and declaration order)
  return out, skipped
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
        tostring(d.v and (d.v.name or d.v.id) or "?"), tostring(why)))
    end
  end
  return failed
end

--- Advanced: Every record of entry `entry` (the schema's main entry when nil) of type `type_name` from the active mods
--- (mod layout v2), unchecked, in load order: { { mod, file, record, index } }; a record's `id` is also given under the
--- entry's v1 key (`name`). Answers the list, and the reason when the type has no schema.
function M.entries(type_name, entry)
  local out = {}
  local schema, why = M.schema(type_name)
  if not schema then return out, why end
  entry = entry or schema.main
  if not (entry and schema.entry[entry]) then return out, type_name .. ": no entry " .. tostring(entry) end
  local ok, files = pcall(VRFW.files.declarations, type_name)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    for i, r in ipairs(M.records(schema, f.data, entry, true) or {}) do
      if type(r) == "table" then out[#out + 1] = { mod = f.mod, live = f.live or f.mod, file = f.file, record = r, index = i } end
    end
  end
  return out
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

--- Advanced: Checks one value against a field spec; answers the value to keep, or nil and the reason.
M.check_value = check_value

return M
