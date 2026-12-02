-- Advanced: VRFW.table_files: the game's table files as a script reads them (any mod's scripts; read VRFW.table_files.<name>).

local GAMEDATA = "data/common/gamedata/"

local M = {
  FORMATION_CONFIG = GAMEDATA .. "formation/formation_config",
  CHARA_PARAM = GAMEDATA .. "character/chara_param",
  AURA_SKILL_CONFIG = GAMEDATA .. "skill/aura_skill_config",
  SOCCER_COMMAND_EFFECT_CONFIG = GAMEDATA .. "soccer/soccer_command_effect_config",
  CHARA_NAME_TAG = GAMEDATA .. "character/chara_name_tag",
  MAP_NAME_TAG = GAMEDATA .. "map/map_name_tag",
  MAP_DATA = "data/common/map/map_data",
  MENU_CHARA_MODEL_POSE_CONFIG = GAMEDATA .. "menu/menu_chara_model_pose_config",
  GROWTH_TABLE_CONFIG = GAMEDATA .. "character/growth_table_config",
  TEAM_CONFIG = GAMEDATA .. "team/team_config",
}

local KEYS = {}   -- stem -> the key answered

--- Advanced: The file key of the table file `path` names without its extension (a game path, a glob, or a bare file name):
--- `path` with the game tables' extension.
function M.key(path)
  return path .. ".cfg.bin"
end

--- Advanced: The file key of table stem `stem`; nil when unknown.
function M.file_name(stem)
  local known = KEYS[stem]
  if known ~= nil then
    return known
  end
  local plain = stem .. ".cfg.bin"
  local ok, keys = pcall(VRFW.table.keys, plain)
  local key = (ok and type(keys) == "table" and #keys > 0) and plain or (stem .. "_*.cfg.bin")
  if ok then
    KEYS[stem] = key
  end
  return key
end

--- Advanced: The file key of the data/common table named by bare file stem `stem` (as a shop rule names it): the
--- versioned files' glob of its folder (`<folder>/<stem>_*.cfg.bin`), else its one unversioned file; nil, why.
function M.common_key(stem)
  local plain = "^" .. stem:gsub("%p", "%%%0")
  for _, key in ipairs(VRFW.table.keys("data/common/*/" .. stem .. "_*.cfg.bin")) do
    local dir, file = key:match("^(.*)/([^/]+)$")
    if file and file:match(plain .. "_[%d%.]+%.cfg%.bin$") then
      return dir .. "/" .. stem .. "_*.cfg.bin"
    end
  end
  local exact = VRFW.table.keys("data/common/*/" .. stem .. ".cfg.bin")
  if #exact > 0 then
    return exact[1]
  end
  return nil, "no table file " .. stem
end

--- Advanced: The rows of list `list` of table `id` by column `names`: rows, column places.
function M.read(id, list, names)
  if type(VRFW.table) ~= "table" or type(VRFW.table.raw) ~= "function" then return nil, "no table service" end
  local okc, cols = pcall(VRFW.table.columns, id)
  if not okc or type(cols) ~= "table" then return nil, tostring(cols) end
  local position = {}
  for i, name in ipairs(cols) do position[name] = i end
  local at, wanted = {}, {}
  for _, name in ipairs(names) do
    local i = position[name]
    if i == nil then return nil, id .. ": no column " .. tostring(name) end
    at[name] = i
    wanted[#wanted + 1] = i
  end
  local oks, key = pcall(VRFW.table.source, id)
  if not oks or type(key) ~= "string" then return nil, tostring(key) end
  local okr, rows = pcall(VRFW.table.raw, key, list, wanted)
  if not okr or type(rows) ~= "table" then return nil, tostring(rows) end
  return rows, at
end

local Id = VRFW.ids
local _, warn = VRFW.logger("table_files")

local u32 = Id.unsigned
local GAMES = nil

-- a cell of VRFW.table.raw: a value, or a table whose first item is the value
local function cell(v)
  if type(v) == "table" then return v[1] end
  return v
end

-- [game id] = { [difficulty] = team, first = team, levels = { [difficulty] = level } } of soccer_game_info.
-- Only the cells it needs are read (VRFW.table.raw with column numbers): the whole entries of the file (every column of
-- thousands of difficulty rows) ran a small script VM out of memory (a walk scene built on a training field map).
local function read_games()
  local out = {}
  local key = VRFW.table.source("soccer/soccer_game_info")
  local info = VRFW.table.raw(key, "SOCCER_GAME_INFO", { 1 })
  local refs = VRFW.table.raw(key, "SOCCER_GAME_INFO_REF_DIFFICULTY", { 1, 2 })
  local diffs = VRFW.table.raw(key, "SOCCER_GAME_DIFFICULTY", { 1, 2, 3 })
  if type(info) ~= "table" or type(refs) ~= "table" or type(diffs) ~= "table" or #refs ~= #info then
    error("soccer_game_info: the game rows and their difficulty refs do not match")
  end
  for i, g in ipairs(info) do
    local first, count = tonumber(cell(refs[i][1])) or 0, tonumber(cell(refs[i][2])) or 0
    local t = { levels = {} }
    for k = first + 1, first + count do
      local d = diffs[k]
      local difficulty, team = d and (tonumber(cell(d[1])) or 0), d and u32(cell(d[2]) or 0)
      if team and team ~= 0 then
        if t[difficulty] == nil then t[difficulty], t.levels[difficulty] = team, tonumber(cell(d[3])) end
        if t.first == nil then t.first = team end
      end
    end
    out[u32(cell(g[1]) or 0)] = t
  end
  return out
end

-- the games' table, built once per VM and kept between starts (it is game data only)
local function games()
  if GAMES then return GAMES end
  local ok, t = pcall(VRFW.derived, "soccer_game_rows", nil, read_games)
  if ok and type(t) == "table" then
    GAMES = t
  else
    GAMES = {}
    warn("soccer_game_info not readable (" .. tostring(t) .. ")")
  end
  return GAMES
end

--- Internal: Builds (or reads from the start cache) the games' table; a script calls it at load so a match call stays short.
function M.prepare_games()
  games()
end

--- Advanced: The team of game `game` at `difficulty`; nil when none.
function M.team(game, difficulty)
  local t = games()[u32(game or 0)]
  if t then
    if t[difficulty] then return t[difficulty], "row" end
    if t.first then return t.first, "first row" end
  end
  return 0, "none"
end

--- Internal: The level of game `game` at `difficulty`; nil when none.
function M.level(game, difficulty)
  local t = games()[u32(game or 0)]
  local l = t and t.levels[difficulty]
  return (l and l > 0) and math.floor(l) or nil
end

return M
