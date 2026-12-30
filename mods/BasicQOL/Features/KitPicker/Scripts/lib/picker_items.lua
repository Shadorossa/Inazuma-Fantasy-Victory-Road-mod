-- Picker library: the items of a game item table, in its order, and the ones the player cannot obtain. Read once per table
-- (derived table `picker_items.<table>`, kept between starts while what it reads does not change).
local M = {}

local read = {}   -- item table -> its answer

--- Library: `item_table` as { ids = its items in the table's order, unobtainable = { item, ... } }: the items of the game's
--- own table that no table of [config.emblem_picker] givers lists (shop goods, match prizes, tournament rewards, the
--- common prize table; read with the mods' changes, so a mod that sells or awards one makes it obtainable). None is
--- unobtainable when a table cannot be read; a mod's item never is.
function M.of(item_table)
  if read[item_table] == nil then
    read[item_table] = VRFW.derived("picker_items." .. item_table:gsub("/", "."),
      { table = item_table, givers = VRFW.config("emblem_picker.givers", {}) }, "lib/picker_items_build")
  end
  return read[item_table]
end

return M
