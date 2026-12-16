-- vrfw: order = 190
-- Emblem picker tabs (docs/framework/emblem-grid.md): the mods' declared tabs and one tab per declared series, the
-- emblems each one lists, the names a series tab gives its emblems (the series' team that wears one, the series) and
-- the picker list's filter by them.
-- - A mod tab lists the mod's item table rows, its crests and the new crest items the item build resolved for it.
-- - A series tab lists the new crests the item build resolved for it (VRFW.Menu.EmblemTabItems).
-- The tabs are read by VRFW.picker_list.tabs (shared with kit_tabs.lua): this file keeps only the emblem tabs' own set rules.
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

-- What the members of every mod tab come from, read at the first tab: the mods' item_emblem table rows and crests.
local sources = nil
local function read_sources()
  if sources == nil then
    sources = { tables = table_emblems(), crests = mod_crests() }
  end
  return sources
end

local function count(set)
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

-- One mod tab's emblems: the mod's table rows, crests and crest items.
local function members(d, ctx)
  local src = read_sources()
  local set, tables, crests, items = {}, src.tables[d.mod] or {}, src.crests[d.mod] or {}, ctx.items[d.key] or {}
  for id in pairs(tables) do set[id] = true end
  for id in pairs(crests) do set[id] = true end
  for id in pairs(items) do set[id] = true end
  return set, string.format("%d item table row(s), %d crest(s), %d crest item(s)", count(tables), count(crests), count(items))
end

-- The emblems of `set` the emblem table holds (only those are listed), and how many it lacks.
local function known(set)
  local ids, listed, unknown = Catalogue.emblem_ids() or {}, {}, 0
  for id in pairs(set) do
    if ids[id] then listed[id] = true else unknown = unknown + 1 end
  end
  return listed, unknown
end

-- The tabs (VRFW.picker_list.tabs, shared with kit_tabs.lua).
local Tabs = PickerList.tabs({
  type_name = "VRFW.Menu.EmblemTab", items_type = ITEMS_TYPE, word = "emblem", info = info, warn = warn,
  members = members, known = known,
})

--- CMND_VRFW_EMBLEM_TABS() -> array of { key, mod, icon, icon_off, emblems } in bar order.
function EmblemTabs.List()
  return Tabs:list()
end

--- CMND_VRFW_EMBLEM_TAB_NAMES(key, emblem) -> the name text of the team of series tab `key` that wears `emblem` and
--- the name text of the series (each 0 when none: the picker then names the emblem as anywhere else).
function EmblemTabs.Names(key, emblem)
  if type(emblem) ~= "number" then return 0, 0 end
  return Tabs:names(Tabs:get(key), emblem)
end

--- CMND_VRFW_EMBLEM_TAB_SELECT(key) -> the emblem count of the tab; "" selects no tab (0).
function EmblemTabs.Select(key)
  return Tabs:select(key)
end

--- CMND_VRFW_EMBLEM_KEY(emblem) -> the key name of emblem id `emblem` (its crest texture's name), "" when unknown.
function EmblemTabs.Key(emblem)
  return Catalogue.emblem_key(emblem) or ""
end

-- The rebuilt list keeps the rows of the active tab's emblems, in the built order (VRFW.picker_list), and gets the
-- missing emblems (picker_missing.lua).
local function on_built(ev)
  if Tabs.active ~= nil then
    Tabs:keep(ev.args[1], Catalogue.emblem_ids() or {})
  end
  -- the missing rows are picker_missing.lua's: that script runs in its own VM, with the albums handed to it
  VRFW.call_script("PickerMissing.apply", "emblem", ev.args[1], ev.args[2], Tabs.active and Tabs.active.set)
  return nil
end

VRFW.on("hook:VRFW.EquipPickerListBuilt:post", on_built)

-- The tabs and their emblem sets are read once, when the script loads, so the picker's commands answer from them.
Tabs:preload()
