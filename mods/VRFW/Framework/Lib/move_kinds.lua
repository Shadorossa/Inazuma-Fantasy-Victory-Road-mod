--- Advanced: Library: the kinds of a special move (`shoot`, `dribble`, `block`, `shoot_block`, `catch`, ...): its skill table
--- category and flags against the `[move_kinds]` table of the passive block schema (the one source of the kind words).

local M = {}

--- Advanced: The path of the game's skill table (one row per special move).
M.SKILL_TABLE = "skill/skill"
local SKILL_TABLE = M.SKILL_TABLE
local COLUMNS = { "skill_id", "category", "skill_effect_bit_flag", "consume_tp", "cmd_opt_idx" }
-- The option rows of the skill table (`m_skillOptionInfoList`): a move's `cmd_opt_idx` (0-based) points at one; its
-- `is_technic` marks the game's real skills (the grey `rh*` moves).
local OPTION_TABLE, TECHNIC_COLUMN = "skill/skill_option_info", "is_technic"
-- read on a worker thread from the first script that loads this library: the first miximax partner list of a session read
-- it in its frame (233 ms of a 456 ms frame, owner log 2026-12-16)
VRFW.table.read_ahead(OPTION_TABLE)

--- Advanced: The name of the row list of the game's skill table.
M.SKILL_LIST = "m_skillInfoList"

local _, warn = VRFW.logger("move_kinds")
local u32 = VRFW.ids.unsigned

local KINDS = nil   -- { { name, category, flag } }, the kinds with a flag first
local MOVES = nil   -- [skill id] = { category, flags, tension, option }
local TECHNIC = nil -- [option row, 0-based] = true for the real skills' option rows

-- the kind words of the schema, read once
local function kinds()
  if KINDS then return KINDS end
  KINDS = {}
  local schema, why = VRFW.declarations.schema(VRFW.passives.BLOCK_TYPE)
  local list = schema and type(schema.move_kinds) == "table" and schema.move_kinds or nil
  if not list then
    warn(tostring(why or "no [move_kinds]") .. ": no move has a kind")
    return KINDS
  end
  for name, d in pairs(list) do
    if type(d) == "table" and tonumber(d.category) then
      KINDS[#KINDS + 1] = { name = name, category = tonumber(d.category), flag = tonumber(d.flag) }
    end
  end
  -- a kind with a flag is more precise than its category alone; names keep the order stable
  table.sort(KINDS, function(a, b)
    if (a.flag ~= nil) ~= (b.flag ~= nil) then return a.flag ~= nil end
    return a.name < b.name
  end)
  return KINDS
end

--- Advanced: The rows of the game's skill table with only the columns named in `names` (the whole rows are megabytes
--- of Lua tables), and each column's position by name.
function M.rows(names)
  local position, wanted = {}, {}
  for i, name in ipairs(VRFW.table.columns(SKILL_TABLE)) do position[name] = i end
  for _, name in ipairs(names) do wanted[#wanted + 1] = position[name] end
  return VRFW.table.raw(VRFW.table.source(SKILL_TABLE), M.SKILL_LIST, wanted), position
end

-- the category and flags of every move of the skill table, read once
local function moves()
  if MOVES then return MOVES end
  MOVES = {}
  local ok, rows, position = pcall(M.rows, COLUMNS)
  if not ok then
    warn(SKILL_TABLE .. " not readable (" .. tostring(rows) .. "): no move has a kind")
    return MOVES
  end
  for _, r in ipairs(rows or {}) do
    local id = r[position.skill_id or 0]
    if id then
      MOVES[u32(id)] = { category = tonumber(r[position.category or 0]) or 0, flags = u32(r[position.skill_effect_bit_flag or 0] or 0),
        tension = tonumber(r[position.consume_tp or 0]) or 0, option = tonumber(r[position.cmd_opt_idx or 0]) }
    end
  end
  return MOVES
end

-- whether kind `k` holds for a move of the skill table (its category, and its flag when the kind has one)
local function holds(k, m)
  return k.category == m.category and (k.flag == nil or bit32.band(m.flags, k.flag) ~= 0)
end

-- the option rows of the real skills, read once
local function technic_rows()
  if TECHNIC then return TECHNIC end
  TECHNIC = {}
  local ok, rows = pcall(VRFW.table.rows, OPTION_TABLE, { TECHNIC_COLUMN })
  if not ok then
    warn(OPTION_TABLE .. " not readable (" .. tostring(rows) .. "): no move is a real skill")
    return TECHNIC
  end
  for i, r in ipairs(rows or {}) do
    local v = r[TECHNIC_COLUMN]
    if v == true or (tonumber(v) or 0) ~= 0 then TECHNIC[i - 1] = true end
  end
  return TECHNIC
end

--- True when move `skill` is one of the game's real skills (the grey `rh*` moves: its option row's `is_technic`,
--- skill/skill_option_info); false for any other move and for a move the table does not hold.
function M.real_skill(skill)
  local m = moves()[u32(tonumber(skill) or 0)]
  return m ~= nil and m.option ~= nil and technic_rows()[m.option] == true
end

--- The kind words of move `skill` that hold, the most precise first (empty when the move is unknown).
function M.of(skill)
  local m = moves()[u32(tonumber(skill) or 0)]
  local out = {}
  if not m then return out end
  for _, k in ipairs(kinds()) do
    if holds(k, m) then out[#out + 1] = k.name end
  end
  return out
end

--- True when move `skill` is a row of the skill table (false for a move whose mod is no longer installed); true for
--- every move while the table cannot be read, so nothing is ever taken off on a doubt.
function M.exists(skill)
  local all = moves()
  return next(all) == nil or all[u32(tonumber(skill) or 0)] ~= nil
end

local SET_KEY = false -- false = not computed yet; nil = the table is not readable

--- The key of the set of moves of the skill table (`<count>:<crc32 of the sorted ids>`), the same for every start whose
--- mods give the same moves: a reader that stored it beside data it cleaned of missing moves knows that data holds no
--- missing move while the key is unchanged. nil while the table cannot be read (M.exists then answers true for every move).
function M.set_key()
  if SET_KEY ~= false then return SET_KEY end
  local ids = {}
  for id in pairs(moves()) do ids[#ids + 1] = id end
  if #ids == 0 then
    SET_KEY = nil
    return nil
  end
  table.sort(ids)
  for i, id in ipairs(ids) do ids[i] = string.format("%08X", id) end
  SET_KEY = string.format("%d:%08X", #ids, u32(VRFW.crc32(table.concat(ids, ","))))
  return SET_KEY
end

--- The tension cost of move `skill` in the skill table (`consume_tp`, before any passive changes it), or nil when the move is unknown.
function M.tension_cost(skill)
  local m = moves()[u32(tonumber(skill) or 0)]
  return m and m.tension or nil
end

--- The set ([skill id] = true) of the moves of the skill table that have kind word `kind`. One walk over the table:
--- call it at script load and look moves up in the set from handlers (M.of in a loop over many players is too slow).
function M.moves_of_kind(kind)
  local set = {}
  for _, k in ipairs(kinds()) do
    if k.name == kind then
      for skill, m in pairs(moves()) do
        if holds(k, m) then set[skill] = true end
      end
    end
  end
  return set
end

return M
