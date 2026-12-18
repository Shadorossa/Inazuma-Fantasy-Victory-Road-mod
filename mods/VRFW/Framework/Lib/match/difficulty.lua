--- Advanced: Library of match difficulty rows by level, read from the mods' [defaults.match_difficulty] tables.
local M = {}

-- the defaults table of the options files that holds the rows
local DEFAULTS = "match_difficulty"

local ROWS = nil
local AT_LEVEL = nil
local LEVEL_OF = nil

--- Advanced: Every difficulty row, by its id: the rows of every active mod's [defaults.match_difficulty] merged by id
--- (a later mod's keys over an earlier one's). Read once; do not change the table. Call: at load or in a handler.
function M.rows()
  if ROWS ~= nil then
    return ROWS
  end
  ROWS = {}
  for _, f in ipairs(VRFW.declarations.defaults(DEFAULTS)) do
    local md = f.data.MatchDifficulty
    if type(md) == "table" then
      for id, t in pairs(md) do
        if type(t) == "table" then
          ROWS[id] = ROWS[id] or {}
          for k, x in pairs(t) do ROWS[id][k] = x end
        end
      end
    end
  end
  return ROWS
end

local function indexes()
  if AT_LEVEL ~= nil then
    return
  end
  AT_LEVEL, LEVEL_OF = {}, {}
  for _, m in pairs(M.rows()) do
    local row, level = tonumber(m.Difficulty), tonumber(m.Level)
    if row and level then
      row, level = math.floor(row), math.floor(level)
      LEVEL_OF[row] = level
      if m.Enabled ~= false then
        AT_LEVEL[level] = AT_LEVEL[level] or {}
        table.insert(AT_LEVEL[level], row)
      end
    end
  end
  for _, list in pairs(AT_LEVEL) do table.sort(list) end
end

--- Internal: The difficulty rows of level `level`, as an array.
function M.rows_at_level(level)
  indexes()
  return AT_LEVEL[level] or {}
end

--- Internal: The level of difficulty row `row`.
function M.level_of(row)
  indexes()
  return LEVEL_OF[row]
end

local AT_CONTEXT = nil

--- Advanced: Whether difficulty row `difficulty` exists in context `context` (`route`, `gate`, `chain`, `free_match`): some enabled row declares it there, as the menus' VRFW.match_difficulty.exists answers. Call: at load or in a handler.
function M.exists(context, difficulty)
  if AT_CONTEXT == nil then
    AT_CONTEXT = {}
    for _, m in pairs(M.rows()) do
      local row = tonumber(m.Difficulty)
      if row and m.Enabled ~= false then
        for _, name in ipairs(type(m.Contexts) == "table" and m.Contexts or {}) do
          AT_CONTEXT[name] = AT_CONTEXT[name] or {}
          AT_CONTEXT[name][math.floor(row)] = true
        end
      end
    end
  end
  return AT_CONTEXT[context] ~= nil and AT_CONTEXT[context][math.floor(tonumber(difficulty) or -1)] == true
end

return M
