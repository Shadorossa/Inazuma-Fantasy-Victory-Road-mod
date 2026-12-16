-- BasicQOL's scripts of the kit and emblem pickers (docs/mods/basicqol.md).
-- Kit picker data: builds the away twins from the uniform tables (about 1,900 rows) at load.
-- Kit picker data (docs/mods/basicqol.md, B3): the away twin of each kit, the series tabs of the kit and emblem
-- pickers, and the save adjust that takes the updates' away kit items out of a save (the away look stays in the picker).
BasicQOL = BasicQOL or {}

local RowText = require "lib/row_text"
local Catalogue = VRFW.catalogue
local SaveKits = VRFW.save.kits
local u32 = VRFW.ids.unsigned
local log, warn = VRFW.logger("kit_picker")

local UNIFORM_TABLE = "character/uniform"
local MODEL_TABLE = "character/uniform_model_info"
-- The model rows of a uniform: one field player look (type 0) and one keeper look (type 1).
local FIELD_LOOK, KEEPER_LOOK = 0, 1
local LOOKS_PER_UNIFORM = 2

-- The column of `name` in the model table.
local function column_of(columns, name)
  for i, column in ipairs(columns) do
    if column == name then
      return i
    end
  end
  error(MODEL_TABLE .. " has no " .. name .. " column")
end

-- The looks of one model row: every cell but the type (`full`) and its first two cells (`main`, the body and colours).
local function look_of(row, columns, type_column)
  local cells = RowText.cells(row, #columns, type_column)
  return { full = RowText.join(cells), main = RowText.join({ cells[1] or "", cells[2] or "" }) }
end

-- Uniform id -> { [FIELD_LOOK] = look, [KEEPER_LOOK] = look } of every uniform with both looks.
local function uniform_looks()
  local models = VRFW.table.rows(MODEL_TABLE)
  local columns = VRFW.table.columns(MODEL_TABLE)
  local type_column = column_of(columns, "type_id")
  local looks = {}
  for _, row in ipairs(VRFW.table.rows(UNIFORM_TABLE)) do
    local slice = row.model_info
    if row.name_id and type(slice) == "table" and slice.count == LOOKS_PER_UNIFORM and slice.start >= 0
        and slice.start + LOOKS_PER_UNIFORM <= #models then
      local by_type = {}
      for k = slice.start + 1, slice.start + LOOKS_PER_UNIFORM do
        local look_type = models[k][type_column]
        if look_type == FIELD_LOOK or look_type == KEEPER_LOOK then
          by_type[look_type] = look_of(models[k], columns, type_column)
        end
      end
      if by_type[FIELD_LOOK] and by_type[KEEPER_LOOK] then
        looks[u32(row.name_id)] = by_type
      end
    end
  end
  return looks
end

-- Uniform id of each kit item -> its item key (VRFW.kits.items: the first item of a uniform wins), in key order.
local function kit_items()
  local key_of, ordered = {}, {}
  for _, kit in ipairs(VRFW.kits.items()) do
    key_of[kit.uniform] = kit.key
    ordered[#ordered + 1] = kit.uniform
  end
  return key_of, ordered
end

local function push(map, key, value)
  map[key] = map[key] or {}
  table.insert(map[key], value)
end

-- The smallest id of `candidates`, preferring the ones that are kit items.
local function best_twin(candidates, uniform, key_of)
  local others, kits = {}, {}
  for _, candidate in ipairs(candidates) do
    if candidate ~= uniform then
      others[#others + 1] = candidate
      if key_of[candidate] ~= nil then
        kits[#kits + 1] = candidate
      end
    end
  end
  local best
  for _, candidate in ipairs(#kits > 0 and kits or others) do
    if best == nil or candidate < best then
      best = candidate
    end
  end
  return best, others
end

-- Uniform -> away twin. The away kit of a club swaps the field player and keeper looks of its home kit, so a kit's
-- twin is the uniform whose looks are its own looks swapped (all cells, else body and colours only). Every other
-- candidate maps back to the kit it was found for.
local function build_twins()
  local key_of, ordered = kit_items()
  local looks = uniform_looks()
  local by_full, by_main = {}, {}
  for id, look in pairs(looks) do
    push(by_full, RowText.join({ look[FIELD_LOOK].full, look[KEEPER_LOOK].full }, 2), id)
    push(by_main, RowText.join({ look[FIELD_LOOK].main, look[KEEPER_LOOK].main }, 2), id)
  end
  local twins, found = {}, {}
  for _, uniform in ipairs(ordered) do
    local look = looks[uniform]
    if look then
      local candidates = by_full[RowText.join({ look[KEEPER_LOOK].full, look[FIELD_LOOK].full }, 2)] or {}
      if #candidates == 0 then
        candidates = by_main[RowText.join({ look[KEEPER_LOOK].main, look[FIELD_LOOK].main }, 2)] or {}
      end
      local best, others = best_twin(candidates, uniform, key_of)
      if best then
        twins[uniform] = best
        found[#found + 1] = { uniform, others }
      end
    end
  end
  for _, pair in ipairs(found) do
    for _, other in ipairs(pair[2]) do
      if twins[other] == nil then
        twins[other] = pair[1]
      end
    end
  end
  log(string.format("%d kit(s) have an away twin", #found))
  return twins
end

local twins = nil

-- The twin map, built once; an unreadable table leaves every kit without a twin (logged).
local function twin_map()
  if twins == nil then
    local ok, built = pcall(build_twins)
    if ok then
      twins = built
    else
      warn("kit twins not built (" .. tostring(built) .. "): no kit has an away version")
      twins = {}
    end
  end
  return twins
end

-- Built while the framework starts (the game tables are served by then), not on the first picker frame.
twin_map()

--- CMND_BASICQOL_KIT_AWAY_TWIN (uniform): the away twin of a kit, or the kit of a twin; 0 when it has none.
function BasicQOL.KitAwayTwin(uniform)
  if type(uniform) ~= "number" then
    return 0
  end
  return twin_map()[u32(uniform)] or 0
end

--- CMND_BASICQOL_KIT_CREST (uniform): the emblem key of the crest of the team that wears the kit, else of the team
--- that wears its home or away twin (VRFW.catalogue.uniform_crest); "" when no team wears either.
function BasicQOL.KitCrest(uniform)
  if type(uniform) ~= "number" then
    return ""
  end
  uniform = u32(uniform)
  local crest = Catalogue.uniform_crest(uniform)
  if crest == 0 then
    crest = Catalogue.uniform_crest(twin_map()[uniform] or 0)
  end
  return crest ~= 0 and Catalogue.emblem_key(crest) or ""
end

-- The series of the game with at least one item of `items` (item id -> anything), in the series table's order.
local function series_with(items)
  local has_item = {}
  for item, types in pairs(Catalogue.item_series()) do
    if items[item] then
      for series_type in pairs(types) do
        has_item[series_type] = true
      end
    end
  end
  local tabs = {}
  for _, series in ipairs(Catalogue.series()) do
    if has_item[series.ty] then
      tabs[#tabs + 1] = { id = series.id, ty = series.ty }
    end
  end
  return tabs
end

--- CMND_BASICQOL_EMBLEM_TABS: the series with at least one emblem, as { id, ty } in the series table's order.
function BasicQOL.EmblemTabs()
  -- emblem_ids is a set (emblem -> true): walked with ipairs it gave no emblem, so the bar had only «Todos»
  return series_with(Catalogue.emblem_ids() or {})
end

--- CMND_BASICQOL_KIT_TABS: the series with at least one kit, as { id, ty } in the series table's order.
function BasicQOL.KitTabs()
  local kits = SaveKits.items()
  return series_with(kits and kits.by_id or {})
end

BasicQOL.SaveAdjust = BasicQOL.SaveAdjust or {}

-- The away kit items of the game updates: { by_item = { [item id] = removal entry }, count }; nil, why.
local away_items_found = nil
local function away_items()
  if away_items_found then
    return away_items_found
  end
  local keep = {}
  for _, key in ipairs(VRFW.config("away_kit.keep", {})) do
    keep[key] = true
  end
  local items, why = SaveKits.items()
  if not items then
    return nil, why
  end
  local map = twin_map()
  local found = { by_item = {}, count = 0 }
  for key, kit in pairs(items.by_key) do
    local home = SaveKits.home_of(items, key)
    if home and not keep[key] and kit.uniform ~= 0 and home.uniform ~= 0 and kit.uniform ~= home.uniform
        and (map[home.uniform] == kit.uniform or map[kit.uniform] == home.uniform) then
      found.by_item[kit.id] = SaveKits.entry(items, key)
      found.count = found.count + 1
    end
  end
  away_items_found = found
  return found
end

--- The away kit items of the game updates (item id -> true), which the kit picker shows as their home kit's away look;
--- nil and why when the kit list is not readable.
function BasicQOL.away_kit_items()
  local found, why = away_items()
  if not found then
    return nil, why
  end
  local out = {}
  for item in pairs(found.by_item) do
    out[item] = true
  end
  return out
end

--- Save adjust `remove_away_kits`: available while the game has away kit items of updates.
function BasicQOL.SaveAdjust.can_remove_away_kits()
  local ok, found = pcall(away_items)
  return ok and found ~= nil and found.count > 0
end

--- Save adjust `remove_away_kits`: takes those items out of the save; the teams wearing one go back to its home kit.
function BasicQOL.SaveAdjust.remove_away_kits(tree, event)
  local found, why = away_items()
  if not found then
    return { error = why }
  end
  if found.count == 0 then
    return { error = "no away kit item in the kit list" }
  end
  local report, not_removed = SaveKits.remove(tree, found.by_item)
  if not report then
    return { error = not_removed }
  end
  local line = string.format("remove_away_kits (slot %s): %d away kit item(s) removed of %d known (%s)",
    tostring(event and event.slot), report.stacks, found.count, SaveKits.summary(report))
  log(line)
  return { count = report.stacks, log = line }
end
