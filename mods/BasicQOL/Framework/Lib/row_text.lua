-- Game table rows as comparable texts: two rows with the same cells give the same text (kit looks, formation layouts).
--- Library: comparable texts of game table rows for BasicQOL's scripts.

local M = {}

--- Joins the cells of a row (and the parts of a joined key) into one text.
M.SEPARATOR = "\1"

--- A table cell (a number, a text or a nested row) as text.
function M.cell(value)
  if type(value) ~= "table" then
    return tostring(value)
  end
  local parts = {}
  for i = 1, #value do
    parts[i] = M.cell(value[i])
  end
  for key, inner in pairs(value) do
    if type(key) == "string" then
      parts[#parts + 1] = key .. "=" .. M.cell(inner)
    end
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

--- The texts of the cells of `row`, leaving out column `skip` (nil keeps every column).
function M.cells(row, columns, skip)
  local cells = {}
  for i = 1, columns do
    if i ~= skip then
      cells[#cells + 1] = M.cell(row[i])
    end
  end
  return cells
end

--- Joins `parts` with the separator, `times` separators between two parts (1 when nil).
function M.join(parts, times)
  return table.concat(parts, string.rep(M.SEPARATOR, times or 1))
end

return M
