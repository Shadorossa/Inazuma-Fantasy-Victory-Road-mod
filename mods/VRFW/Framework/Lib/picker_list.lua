-- Advanced: The equip picker's item list as the post hook VRFW.EquipPickerListBuilt sees it: read its rows, write back a kept or reordered subset of them.
local M = {}

local Memory = VRFW.memory
local u32 = VRFW.ids.unsigned

-- The item list (ItemListSort's first argument): its row count, its row pointers, and the item id of a row.
local LIST_COUNT, LIST_ROWS, ROW_ITEM = 0x8, 0x10, 0x8
-- The picker view holds the list at + 0x1E0 and the rows' records (0x28 bytes each) from + 0x46BC (rebuild 0x1076400).
local VIEW_LIST, VIEW_RECORDS, RECORD_SIZE, MAX_ROWS = 0x1E0, 0x46BC, 0x28, 0x898
local RECORD_WORDS = math.floor(RECORD_SIZE / 4)
local ITEM_WORD = math.floor(ROW_ITEM / 4) + 1

--- Internal: The rows of picker list `list`: { n, words = { record words per row }, items = { item id per row } }; nil for no list or an empty one; nil and why for a list not laid out as the picker's.
function M.read(list)
  if type(list) ~= "number" or list == 0 then return nil end
  local n = Memory.read("u32", list + LIST_COUNT)
  if n == nil or n == 0 or n > MAX_ROWS then return nil end
  local rows = Memory.read_array("ptr", list + LIST_ROWS, n)
  if not rows then return nil, string.format("list 0x%X: row pointers not readable", list) end
  local records = list - VIEW_LIST + VIEW_RECORDS
  local out = { n = n, words = {}, items = {} }
  for i = 1, n do
    local at = rows[i] - records
    if at < 0 or at % RECORD_SIZE ~= 0 or at >= MAX_ROWS * RECORD_SIZE then
      return nil, string.format("row %d of list 0x%X is not a record of its view", i, list)
    end
    local words = Memory.read_array("u32", rows[i], RECORD_WORDS)
    if not words then return nil, string.format("row %d of list 0x%X not readable", i, list) end
    out.words[i] = words
    out.items[i] = u32(words[ITEM_WORD])
  end
  return out
end

--- Internal: Writes rows `picked` (indices into `rows` from M.read, in the new order) as list `list`: their records move to the front of the view's record array in that order, the other records are cleared as the rebuild clears them, and the count becomes #picked. Answers true, or false and why.
function M.write(list, rows, picked)
  local records = list - VIEW_LIST + VIEW_RECORDS
  local blank = {}
  for w = 1, RECORD_WORDS do blank[w] = 0 end
  local pointers = {}
  for i = 1, rows.n do
    local record = records + (i - 1) * RECORD_SIZE
    pointers[i] = record
    local from = picked[i]
    if not Memory.write_array("u32", record, from and rows.words[from] or blank) then
      return false, string.format("list 0x%X not writable at record %d", list, i)
    end
  end
  if not (Memory.write_array("ptr", list + LIST_ROWS, pointers) and Memory.write("u32", list + LIST_COUNT, #picked)) then
    return false, string.format("list 0x%X not writable", list)
  end
  return true
end

return M
