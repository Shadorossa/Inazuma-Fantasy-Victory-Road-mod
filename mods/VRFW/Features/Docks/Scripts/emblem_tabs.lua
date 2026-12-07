-- Emblem picker tabs of the mods (docs/framework/emblem-grid.md): the declared tabs, the emblems each one lists (its
-- `emblems`, else the mod's item table rows, its crests and the new crest items the item build resolved for the tab,
-- VRFW.Menu.EmblemTabItems) and the picker list's filter by them.
EmblemTabs = EmblemTabs or {}

local D = VRFW.declarations
local PickerList = VRFW.picker_list
local Catalogue = VRFW.catalogue
local u32 = VRFW.ids.unsigned

local info, warn = VRFW.logger("emblem_tabs")

-- the types of the game table edits and of the mods' crests, and the game table edit record that adds rows to a keyed table
local TABLE_TYPE, CREST_TYPE, KEYED_RECORD = "VRFW.Game.Table", "VRFW.Emblem", "keyed"
-- the type of the new crest items the item build resolves for each tab (build_picker_tabs.rs)
local ITEMS_TYPE = "VRFW.Menu.EmblemTabItems"
local EMBLEM_TABLE = "item/item_emblem"
-- The name text the team build gives a mod's crest (`VRFW.Emblem`): crc32 of its `key` (default `<mod>.<id>`) and this suffix.
local CREST_NAME_SUFFIX = "_emblem"

local TABS = nil       -- the declared tabs in bar order: { key, mod, icon, icon_off, set = { [emblem] = true }, count }
local BY_KEY = {}
local ACTIVE = nil     -- The picker's list is kept to this tab.

-- The key paths of the keyed record's `table` and its rows' `key`, in both spellings of its header
-- ([[VRFW.GameTableKeyed]] and [[VRFW.Game.TableKeyed]]): the walk reads only those, never the whole table files.
local function keyed_paths()
  local ns, family, rest = TABLE_TYPE:match("^([^.]+)%.([^.]+)%.(.+)$")
  local record = rest:gsub("%.", "") .. KEYED_RECORD:sub(1, 1):upper() .. KEYED_RECORD:sub(2)
  local out = {}
  for _, header in ipairs({ ns .. "." .. family .. record, ns .. "." .. family .. "." .. record }) do
    out[#out + 1] = header .. ".table"
    out[#out + 1] = header .. ".add.key"
  end
  return out
end

-- Mod -> { [emblem] = true } of the emblem rows the mods' own item tables add.
local function table_emblems()
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, TABLE_TYPE, keyed_paths())
  if not ok or type(files) ~= "table" then return out end
  for _, f in ipairs(files) do
    for _, keyed in ipairs(D.type_records(TABLE_TYPE, f.data, KEYED_RECORD) or {}) do
      if keyed.table == EMBLEM_TABLE and type(keyed.add) == "table" then
        for _, row in ipairs(keyed.add) do
          local id = D.id_of(row.key)
          if id and id ~= 0 then
            out[f.mod] = out[f.mod] or {}
            out[f.mod][u32(id)] = true
          end
        end
      end
    end
  end
  return out
end

-- Mod -> { [emblem] = true } of the mods' crests (`VRFW.Emblem`, found by their name text).
local function mod_crests()
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, CREST_TYPE, { "add.id", "add.key" })
  if not ok or type(files) ~= "table" then return out end
  local marks = {}
  for _, f in ipairs(files) do
    for _, crest in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
      local seed = (type(crest.key) == "string" and crest.key ~= "") and crest.key or (type(crest.id) == "string" and (f.mod .. "." .. crest.id))
      if seed then marks[u32(D.id_of(seed .. CREST_NAME_SUFFIX))] = f.mod end
    end
  end
  if next(marks) == nil then return out end
  local okr, rows = pcall(VRFW.table.rows, EMBLEM_TABLE)
  if not okr or type(rows) ~= "table" then
    warn("emblem table not readable (" .. tostring(rows) .. "): no mod crest joins a tab")
    return out
  end
  for _, row in ipairs(rows) do
    local mod = marks[u32(row.name_text)]
    local id = u32(row.id or row[1])
    if mod and id ~= 0 then
      out[mod] = out[mod] or {}
      out[mod][id] = true
    end
  end
  return out
end

local function count(set)
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

local function load()
  if TABS then return TABS end
  TABS = {}
  local schema, why = D.schema("VRFW.Menu.EmblemTab")
  if not schema then
    warn(why .. ": the emblem picker has no mod tabs")
    return TABS
  end
  local decls = D.load(schema, warn)
  if #decls == 0 then
    info("no mod declares an emblem tab")
    return TABS
  end
  local from_items, modules_off = PickerList.tab_items(ITEMS_TYPE)
  local from_tables, from_crests = table_emblems(), mod_crests()
  local known = Catalogue.emblem_ids() or {}
  for _, d in ipairs(decls) do
    local v, set, source = d.v, {}, nil
    if d.given.emblems then
      for _, name in ipairs(v.emblems) do
        local id = D.id_of(name)
        if id then set[u32(id)] = true end
      end
      source = "its emblems list"
    else
      local tables, crests, items = from_tables[d.mod] or {}, from_crests[d.mod] or {}, from_items[d.key] or {}
      for id in pairs(tables) do set[id] = true end
      for id in pairs(crests) do set[id] = true end
      for id in pairs(items) do set[id] = true end
      source = string.format("%d item table row(s), %d crest(s), %d crest item(s)", count(tables), count(crests), count(items))
    end
    local unknown = 0
    for id in pairs(set) do
      if not known[id] then unknown = unknown + 1 end
    end
    for id in pairs(known) do
      if set[id] then set[id] = "known" end
    end
    local listed = {}
    for id, state in pairs(set) do
      if state == "known" then listed[id] = true end
    end
    local n = count(listed)
    if n == 0 and modules_off[d.key] then
      info(string.format("%s: tab %s: the module mods of %s are switched off: left out", d.where, d.key, d.mod))
    elseif n == 0 then
      warn(string.format("%s: no emblem to list (%s, %d not in the emblem table): left out", d.where, source, unknown))
    elseif BY_KEY[d.key] then
      warn(string.format("%s: tab %s is declared twice: left out", d.where, d.key))
    else
      local tab = { key = d.key, mod = d.mod, order = v.order or 0, icon = u32(D.id_of(v.icon)),
        icon_off = u32(D.id_of(v.icon_off or v.icon)), set = listed, count = n }
      TABS[#TABS + 1] = tab
      BY_KEY[d.key] = tab
      info(string.format("tab %s: %d emblem(s) (%s, %d not in the emblem table)", d.key, n, source, unknown))
    end
  end
  table.sort(TABS, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
  return TABS
end

--- CMND_VRFW_EMBLEM_TABS() -> array of { key, mod, icon, icon_off, emblems } in bar order.
function EmblemTabs.List()
  local out = {}
  for i, tab in ipairs(load()) do
    out[i] = { key = tab.key, mod = tab.mod, icon = tab.icon, icon_off = tab.icon_off, emblems = tab.count }
  end
  return out
end

--- CMND_VRFW_EMBLEM_TAB_SELECT(key) -> the emblem count of the tab; "" selects no tab (0).
function EmblemTabs.Select(key)
  load()
  ACTIVE = type(key) == "string" and BY_KEY[key] or nil
  if type(key) == "string" and key ~= "" and ACTIVE == nil then
    warn("select: no tab " .. key)
  end
  return ACTIVE and ACTIVE.count or 0
end

--- CMND_VRFW_EMBLEM_KEY(emblem) -> the key name of emblem id `emblem` (its crest texture's name), "" when unknown.
function EmblemTabs.Key(emblem)
  return Catalogue.emblem_key(emblem) or ""
end

-- The rebuilt list keeps the rows of the active tab's emblems, in the built order (VRFW.picker_list).
local function on_built(ev)
  local tab = ACTIVE
  if tab == nil then return nil end
  local kept, rows = PickerList.keep(ev.args[1], tab.set, Catalogue.emblem_ids() or {})
  if kept == nil then
    if rows then info(string.format("filter: tab %s: %s: list left as built", tab.key, rows)) end
  elseif kept == false then
    warn(string.format("filter: tab %s: %s", tab.key, rows))
  else
    info(string.format("filter: tab %s (mod %s): %d of %d emblem(s) kept", tab.key, tab.mod, kept, rows))
  end
  return nil
end

VRFW.on("hook:VRFW.EquipPickerListBuilt:post", on_built)

-- The tabs and their emblem sets are read once, when the script loads, so the picker's commands answer from them.
local loaded, why = pcall(load)
if not loaded then
  TABS = nil
  warn("tabs not read at load (" .. tostring(why) .. "): read again at the first use")
end
