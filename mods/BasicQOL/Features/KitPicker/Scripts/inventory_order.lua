-- vrfw: memory_kb = 16384, after = "emblem_picker.lua"
-- Inventory order: reads the belong and item tables at load; a sort re-orders up to 0x898 rows.
-- Inventory order (docs/mods/basicqol.md, B3): the kit and emblem tabs of the inventory list their items by series and
-- by the team's number in that series, and the collectibles and consumables tabs by the groups of
-- options.toml [config.item_type_order]. The equip pickers keep the game's order; the alphabetical sort stays retail.
local Memory = VRFW.memory
local Catalogue = VRFW.catalogue
local u32 = VRFW.ids.unsigned
local log, warn = VRFW.logger("inventory_order")

-- The game's item list (game profile [struct.ItemCollection]): its row count, its row pointer array, the item id inside
-- one record and the most rows it holds; nil and the missing name when the profile lacks one (the game's order stays).
local LIST, missing = VRFW.game.fields({ count = "ItemCollection.Count", rows = "ItemCollection.Rows",
  item = "ItemCollectionRecord.Item", capacity = "Item.CollectionCapacity" })
if LIST == nil then
  warn("game profile field " .. tostring(missing) .. " missing: the inventory keeps the game's order")
end
-- The sort the player picks for alphabetical order: the game's order is kept.
local SORT_ALPHABETICAL = 5
-- Sorts after every real key.
local LAST = 0x7FFFFFFF
-- A team with no number in a series sorts after the numbered ones, by its place in the belong table.
local NO_NUMBER = 0x1000000
-- The series types a kit or emblem can carry in item_config.
local SERIES_TYPES = 9

-- Item id -> sort key ({ series, team number } for kits and emblems; { group, place, catalog number } for typed items).
local kits, emblems, typed = {}, {}, {}
local grouped = {}
local series_ready, typed_ready = false, false

-- Item id -> its first series type in item_config.
local function first_series_of_items()
  local first = {}
  for id, types in pairs(Catalogue.item_series()) do
    for k = 1, SERIES_TYPES do
      if types[k] then
        first[id] = k
        break
      end
    end
  end
  return first
end

-- Uniform and emblem id -> { { team index, first series of its era } ... } of the teams that use it.
local function owners_by_item(teams)
  local by_uniform, by_emblem = {}, {}
  local function add(map, id, team_index, series)
    if id ~= 0 then
      map[id] = map[id] or {}
      table.insert(map[id], { team_index, series })
    end
  end
  for team_index, team in ipairs(teams) do
    for era, id in pairs(team.kits) do
      add(by_uniform, id, team_index, Catalogue.first_type_of_era(era) or LAST)
    end
    for era, id in pairs(team.emblems) do
      add(by_emblem, id, team_index, Catalogue.first_type_of_era(era) or LAST)
    end
  end
  return by_uniform, by_emblem
end

-- A mod's item, which the game's table does not have, sorts beside the last game item with the same or a lower icon.
local function place_mod_items(table_id, rows, map)
  local ok, game_rows = pcall(VRFW.table.game_rows, table_id)
  if not ok then
    warn("the game's own " .. table_id .. " is not readable (" .. tostring(game_rows) .. "): mod items sort by series")
    return
  end
  local in_game = {}
  for _, row in ipairs(game_rows) do
    in_game[u32(row.id)] = true
  end
  local game_items, mod_items = {}, {}
  for at, row in ipairs(rows) do
    local id = u32(row.id)
    if id ~= 0 then
      local list = in_game[id] and game_items or mod_items
      list[#list + 1] = { id = id, icon = tonumber(row.icon_index) or 0, at = at }
    end
  end
  if #game_items == 0 then
    return
  end
  table.sort(game_items, function(a, b)
    if a.icon ~= b.icon then
      return a.icon < b.icon
    end
    return a.at < b.at
  end)
  for _, item in ipairs(mod_items) do
    local low, high = 0, #game_items
    while low < high do
      local middle = math.floor((low + high + 1) / 2)
      if game_items[middle].icon <= item.icon then
        low = middle
      else
        high = middle - 1
      end
    end
    if low == 0 then
      map[item.id] = { 0, 0 }
    elseif low == #game_items and item.icon > game_items[low].icon then
      map[item.id] = { LAST, LAST }
    else
      map[item.id] = map[game_items[low].id]
    end
  end
end

local function build_series_keys()
  local teams = Catalogue.teams()
  if #Catalogue.series_types() == 0 then
    error("belong_team_config has no team_number_<series> column")
  end
  local by_uniform, by_emblem = owners_by_item(teams)
  local first_series = first_series_of_items()
  local function number_in(team_index, series)
    local number = teams[team_index].numbers[series]
    if number and number > 0 then
      return number
    end
    return NO_NUMBER + team_index
  end
  -- The item's own series (else the earliest of its teams), then the lowest number of its teams in that series.
  local function key_of(owners, id)
    local series = first_series[id]
    if series == nil then
      series = LAST
      for _, owner in ipairs(owners or {}) do
        series = math.min(series, owner[2])
      end
    end
    local best = LAST
    if series ~= LAST then
      for _, owner in ipairs(owners or {}) do
        best = math.min(best, number_in(owner[1], series))
      end
    end
    return { series, best }
  end
  local function keys_of(table_id, map, owners)
    local rows = VRFW.table.rows(table_id)
    for _, row in ipairs(rows) do
      local id = u32(row.id)
      if id ~= 0 then
        map[id] = key_of(owners(row, id), id)
      end
    end
    place_mod_items(table_id, rows, map)
  end
  keys_of("item/item_fashion", kits, function(row) return by_uniform[u32(row.uniform)] end)
  keys_of("item/item_emblem", emblems, function(_, id) return by_emblem[id] end)
  series_ready = true
end

-- The groups of [config.item_type_order]: category -> sub_category -> { group, place }, and whole categories -> group.
local function group_rules(groups)
  local by_sub, by_category = {}, {}
  for group, rule in ipairs(groups) do
    local category = tonumber(rule.category)
    if category == nil then
      warn(string.format("[config.item_type_order] group %d (%s) has no category: skipped", group, tostring(rule.name)))
    elseif type(rule.sub_categories) == "table" and #rule.sub_categories > 0 then
      by_sub[category] = by_sub[category] or {}
      for place, sub in ipairs(rule.sub_categories) do
        local n = tonumber(sub)
        if n and by_sub[category][n] == nil then
          by_sub[category][n] = { group, place }
        end
      end
    elseif by_category[category] == nil then
      by_category[category] = group
    end
  end
  return by_sub, by_category
end

local function build_typed_keys()
  local groups = VRFW.config("item_type_order.groups", {})
  local tables = VRFW.config("item_type_order.tables", {})
  if #groups == 0 or #tables == 0 then
    error("options.toml [config.item_type_order] has no tables or groups")
  end
  local by_sub, by_category = group_rules(groups)
  local no_group = #groups + 1
  for _, table_id in ipairs(tables) do
    local ok, rows = pcall(VRFW.table.rows, table_id)
    if not ok or type(rows) ~= "table" then
      warn("item table " .. tostring(table_id) .. " is not readable (" .. tostring(rows) .. ")")
    else
      for _, row in ipairs(rows) do
        local id = u32(row.id)
        if id ~= 0 and typed[id] == nil then
          local category, sub = tonumber(row.category) or -1, tonumber(row.sub_category) or -1
          local catalog = tonumber(row.catalog_no) or LAST
          local hit = by_sub[category] and by_sub[category][sub]
          if hit then
            typed[id] = { hit[1], hit[2], catalog }
          elseif by_category[category] then
            typed[id] = { by_category[category], sub, catalog }
          else
            typed[id] = { no_group, category * 0x10000 + sub, catalog }
          end
          grouped[id] = typed[id][1] ~= no_group or nil
        end
      end
    end
  end
  typed_ready = next(typed) ~= nil
end

local ok, why = pcall(build_series_keys)
if not ok then
  warn("kit and emblem order off: " .. tostring(why))
end
ok, why = pcall(build_typed_keys)
if not ok then
  warn("item type order off: " .. tostring(why))
end
log(string.format("kit and emblem order %s, item type order %s", series_ready and "on" or "off",
  typed_ready and "on" or "off"))

--- The kit and emblem order keys (item id -> { series, team number }; nil maps when the order is off) and the sorts
--- that keep the game's order, for the pickers' albums (picker_album.lua).
function BasicQOL.item_order()
  return { kits = series_ready and kits or nil, emblems = series_ready and emblems or nil,
    keep_sorts = { SORT_ALPHABETICAL } }
end

-- The key map that sorts the whole list: every item a kit, every item an emblem, or every item typed and one grouped.
local function map_of(items)
  local all_kits, all_emblems, all_typed, any_grouped = series_ready, series_ready, typed_ready, false
  for _, item in ipairs(items) do
    all_kits = all_kits and kits[item] ~= nil
    all_emblems = all_emblems and emblems[item] ~= nil
    all_typed = all_typed and typed[item] ~= nil
    any_grouped = any_grouped or grouped[item] == true
  end
  return (all_kits and kits) or (all_emblems and emblems) or (all_typed and any_grouped and typed) or nil
end

local function before(a, b)
  for k = 1, #a.key do
    if a.key[k] ~= b.key[k] then
      return a.key[k] < b.key[k]
    end
  end
  return a.at < b.at
end

-- After the game sorts an inventory list: its rows are put in the key order (stable on the game's order).
local function on_sorted(event)
  local list, sort = event.args[1], event.args[2]
  if LIST == nil or sort == SORT_ALPHABETICAL or type(list) ~= "number" or list == 0 then
    return nil
  end
  local count = Memory.read("u32", list + LIST.count)
  if count == nil or count < 2 or count > LIST.capacity then
    return nil
  end
  local rows = Memory.read_array("ptr", list + LIST.rows, count)
  if not rows then
    return nil
  end
  local items = {}
  for i = 1, count do
    items[i] = Memory.read("u32", rows[i] + LIST.item) or 0
  end
  local map = map_of(items)
  if not map then
    return nil
  end
  local order = {}
  for i = 1, count do
    order[i] = { key = map[items[i]], at = i }
  end
  table.sort(order, before)
  local sorted, moved = {}, false
  for i, entry in ipairs(order) do
    sorted[i] = rows[entry.at]
    moved = moved or entry.at ~= i
  end
  if moved and not Memory.write_array("ptr", list + LIST.rows, sorted) then
    warn(string.format("inventory list 0x%X is not writable", list))
  end
  return nil
end

if series_ready or typed_ready then
  VRFW.on("hook:BasicQOL.InventoryOrder:post", on_sorted)
end
