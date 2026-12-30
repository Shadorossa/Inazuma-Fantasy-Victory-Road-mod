-- Picker library: the build of lib/picker_items.lua (derived table, module form): parts { table, givers }.
local u32 = VRFW.ids.unsigned
local log, warn = VRFW.logger("picker_items")

-- The non-zero ids of `column` in the rows `rows`, in order.
local function ids_of(rows, column)
  local ids = {}
  for _, row in ipairs(rows) do
    local id = u32(row[column] or 0)
    if id ~= 0 then
      ids[#ids + 1] = id
    end
  end
  return ids
end

-- The game's items of `item_table` no giver table lists, none when a table cannot be read.
local function unobtainable(item_table, givers)
  local given = {}
  for _, source in ipairs(givers) do
    local ok, rows = pcall(VRFW.table.rows, source.table, { source.column })
    if not ok or type(rows) ~= "table" then
      warn("giver table " .. tostring(source.table) .. " not readable (" .. tostring(rows) .. "): nothing hidden")
      return {}
    end
    for _, id in ipairs(ids_of(rows, source.column)) do
      given[id] = true
    end
  end
  local ok, rows = pcall(VRFW.table.game_rows, item_table, { "id" })
  if not ok or type(rows) ~= "table" then
    warn("the game's " .. item_table .. " not readable (" .. tostring(rows) .. "): nothing hidden")
    return {}
  end
  local out = {}
  for _, id in ipairs(ids_of(rows, "id")) do
    if not given[id] then
      out[#out + 1] = id
    end
  end
  log(string.format("%s: %d item(s) of the game nothing gives: no missing tile, not in the totals", item_table, #out))
  return out
end

return function(parts)
  return { ids = ids_of(VRFW.table.rows(parts.table, { "id" }), "id"), unobtainable = unobtainable(parts.table, parts.givers) }
end
