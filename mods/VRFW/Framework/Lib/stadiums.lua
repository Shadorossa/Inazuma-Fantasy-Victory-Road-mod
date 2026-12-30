-- Advanced: Stadium sets: named lists of stadium maps declared once (type VRFW.Stadium.Set), read by any mod (docs/internal/types/stadium.md).

local SET_TYPE = "VRFW.Stadium.Set"

local M = {}

local sets_by_name = nil

-- Every declared set: name -> its maps in declaration order, each map once (the mods in load order).
local function sets()
  if sets_by_name then return sets_by_name end
  sets_by_name = {}
  local seen = {}
  local ok, files = pcall(VRFW.files.declarations, SET_TYPE)
  for _, file in ipairs(ok and type(files) == "table" and files or {}) do
    local records = type(file.data) == "table" and file.data.add or nil
    for _, record in ipairs(type(records) == "table" and records or {}) do
      if type(record) == "table" and type(record.set) == "string" and type(record.stadiums) == "table" then
        local maps = sets_by_name[record.set] or {}
        local known = seen[record.set] or {}
        sets_by_name[record.set], seen[record.set] = maps, known
        for _, map in ipairs(record.stadiums) do
          if type(map) == "string" and map ~= "" and not known[map] then
            known[map] = true
            maps[#maps + 1] = map
          end
        end
      end
    end
  end
  return sets_by_name
end

--- Advanced: The stadium maps of set `name` (`<mod>.<set>`) in declaration order, as a new list; empty when no mod declares the set.
function M.set(name)
  local maps = {}
  for index, map in ipairs(sets()[name] or {}) do maps[index] = map end
  return maps
end

--- Advanced: True when stadium map `map` is in set `name`.
function M.has(name, map)
  for _, member in ipairs(sets()[name] or {}) do
    if member == map then return true end
  end
  return false
end

--- Advanced: One stadium map of set `name` drawn with generator `rng` (its `below(n)` answers a whole number from 0 to n - 1); nil when the set is empty.
function M.draw(name, rng)
  local maps = sets()[name] or {}
  if #maps == 0 then return nil end
  return maps[rng:below(#maps) + 1]
end

local STADIUM_TYPE = "VRFW.Stadium"
local series_by_map = nil

-- The series type of series name `name` (VR.Series.IE2, <Mod>.Series.<Section>); nil, with a warning, for no known series.
local function series_type(name, where)
  local known, number = pcall(VRFW.character.series_of, name)
  number = known and tonumber(number) or nil
  if number == nil then
    local _, warn = VRFW.logger("stadiums")
    warn(string.format("%s: `series` names no series: %s", where, name))
  end
  return number
end

-- The declared season of every stadium: map -> series type. The sets that name a series first, then the stadiums' own files
-- (a stadium's own word wins), each in load order.
local function all_series()
  if series_by_map then return series_by_map end
  series_by_map = {}
  local function each(type_name, maps_of)
    local ok, files = pcall(VRFW.files.declarations, type_name)
    for _, file in ipairs(ok and type(files) == "table" and files or {}) do
      local records = type(file.data) == "table" and file.data.add or nil
      for _, record in ipairs(type(records) == "table" and records or {}) do
        if type(record) == "table" and type(record.series) == "string" then
          local number = series_type(record.series, tostring(file.mod) .. "/" .. tostring(file.file))
          for _, map in ipairs(number ~= nil and maps_of(record) or {}) do series_by_map[map] = number end
        end
      end
    end
  end
  each(SET_TYPE, function(record) return type(record.stadiums) == "table" and record.stadiums or {} end)
  each(STADIUM_TYPE, function(record) return { record.map } end)
  return series_by_map
end

--- Advanced: The season of every stadium that declares one, as a new table: map -> series type (`VRFW.character.game_series` / `declared_series` give the types); a stadium's own `series`, else the one of a set that names it.
function M.series()
  local out = {}
  for map, number in pairs(all_series()) do out[map] = number end
  return out
end

-- The game's stadium gimmick table: one row per special-conditions field, the map id in its first column.
local GIMMICK_TABLE = "data/common/gamedata/soccer/soccer_studium_gimmick_config"
local GIMMICK_ROWS = "STUDIUM_GIMMICK_INFO"
local GIMMICK_MAP_COLUMN = 1

-- Every map id of the gimmick table, each once in the table's order; empty, why when the table is not readable.
local function read_gimmick_maps()
  local ok, rows = pcall(VRFW.table.raw, VRFW.table_files.file_name(GIMMICK_TABLE), GIMMICK_ROWS, { GIMMICK_MAP_COLUMN })
  if not ok or type(rows) ~= "table" then return {}, tostring(rows) end
  local maps, seen = {}, {}
  for _, row in ipairs(rows) do
    local map = type(row[1]) == "number" and VRFW.ids.unsigned(row[1]) or 0
    if map ~= 0 and not seen[map] then
      seen[map] = true
      maps[#maps + 1] = map
    end
  end
  return maps
end

local gimmick_maps = nil

--- Advanced: The special-conditions fields: the map ids (numbers) of the game's stadium gimmick table, each once in the
--- table's order, as a new list; empty, why when the table is not readable. The index is kept between starts (VRFW.derived).
function M.gimmick_maps()
  if not gimmick_maps then
    -- a failed build raises, so an unreadable table is never kept as an empty index
    local ok, maps = pcall(VRFW.derived, "stadium_gimmicks", nil, function()
      local read, why = read_gimmick_maps()
      if why then error("stadium gimmick table not readable: " .. why) end
      return read
    end)
    if not ok then return {}, tostring(maps) end
    gimmick_maps = maps
  end
  local maps = {}
  for index, map in ipairs(gimmick_maps) do maps[index] = map end
  return maps
end

return M
