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

--- Internal: Writes rows `picked` (indices into `rows` from M.read, in the new order; an index past rows.n names a record the caller added to rows.words) as list `list`: their records move to the front of the view's record array in that order, the other records are cleared as the rebuild clears them, and the count becomes #picked. Answers true, or false and why.
function M.write(list, rows, picked)
  local records = list - VIEW_LIST + VIEW_RECORDS
  local blank = {}
  for w = 1, RECORD_WORDS do blank[w] = 0 end
  local pointers = {}
  for i = 1, math.max(rows.n, #picked) do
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

--- Internal: Keeps the rows of list `list` whose item is in `set` (item id -> true), in the built order, when the list
--- is the picker of `own` (item id -> true: it holds at least one of them). Answers the kept count and the row count;
--- nil for no list, nil and why for another picker's list; false and why for a list not laid out as a picker's or not
--- writable.
function M.keep(list, set, own)
  local rows, why = M.read(list)
  if not rows then
    if why then return false, why end
    return nil
  end
  local kept, own_rows = {}, 0
  for i, item in ipairs(rows.items) do
    if own[item] then own_rows = own_rows + 1 end
    if set[item] then kept[#kept + 1] = i end
  end
  if own_rows == 0 then
    return nil, string.format("a list of %d row(s) without the picker's items is another picker's", rows.n)
  end
  local ok, err = M.write(list, rows, kept)
  if not ok then return false, err end
  return #kept, rows.n
end

-- A row record's first word is the inventory handle the picker hands its script (UpdateItemEquipLine, the row's
-- call 0x1076010 reads word 1, else word 2 when it is 0).
local HANDLE_WORD = 1

--- Internal: Puts a lead row before the first row of list `list` when the list is the picker of `own` (item id -> true:
--- it holds at least one of them): a copy of the first row's record whose handle is `handle`, a value no inventory
--- handle takes, so the screen's script draws and runs that tile itself. Answers the row count with it; nil for no
--- list, nil and why for another picker's list; false and why for a full list, one not laid out as a picker's or not
--- writable.
function M.lead(list, handle, own)
  local rows, why = M.read(list)
  if not rows then
    if why then return false, why end
    return nil
  end
  local own_rows = 0
  for _, item in ipairs(rows.items) do
    if own[item] then own_rows = own_rows + 1 end
  end
  if own_rows == 0 then
    return nil, string.format("a list of %d row(s) without the picker's items is another picker's", rows.n)
  end
  if rows.n >= MAX_ROWS then
    return false, string.format("list 0x%X is full (%d rows): no lead row", list, rows.n)
  end
  local words = {}
  for w, v in ipairs(rows.words[1]) do words[w] = v end
  words[HANDLE_WORD] = handle
  rows.words[rows.n + 1] = words
  local picked = { rows.n + 1 }
  for i = 1, rows.n do picked[#picked + 1] = i end
  local ok, err = M.write(list, rows, picked)
  if not ok then return false, err end
  return #picked
end

--- Internal: The members the item build resolved for the picker tabs of `items_type` (`VRFW.Menu.KitTabItems`,
--- `VRFW.Menu.EmblemTabItems`; docs/framework/kit-tabs.md): tab key -> { [item id] = true }, and the set of the tab keys
--- whose mod has every module mod switched off (`modules_off`: an empty tab the player chose, not a fault).
function M.tab_items(items_type)
  local out, modules_off = {}, {}
  for _, f in ipairs(VRFW.files.declarations(items_type)) do
    for _, d in ipairs(type(f.data) == "table" and type(f.data.add) == "table" and f.data.add or {}) do
      if type(d.id) == "string" and type(d.items) == "table" then
        local set = out[d.id] or {}
        for _, item in ipairs(d.items) do set[u32(item)] = true end
        out[d.id] = set
        if d.modules_off == true then modules_off[d.id] = true end
      end
    end
  end
  return out, modules_off
end

return M
