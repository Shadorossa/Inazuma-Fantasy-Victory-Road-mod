-- The missing rows of the «Nameplate» screen (docs/mods/basicqol.md «Missing nameplates»): when the game has built and
-- sorted one of its two lists, a row is added for each nameplate or medal the player lacks, at its place in the game's
-- order. The game then lays the list out, focuses the one in use and draws every row itself. Nothing runs per frame.

--- Internal: The missing nameplates and medals, answered by CMND_BASICQOL_NAME_PLATE_MISSING.
BasicQOL.NamePlates = BasicQOL.NamePlates or {}

local Memory = VRFW.memory
local info, warn = VRFW.logger("name_plates")

local OPTION = "locked_name_plates"
-- Where the rows of both lists start (game profile [struct.NamePlateListView]).
local ROWS_AT = VRFW.game.field("NamePlateListView.Rows")
-- The virtual function that answers the row count: `mov eax, [rcx + the count's place]; ret`.
local COUNT_SLOT, COUNT_CODE = 67, { [1] = 0x8B, [2] = 0x81, [7] = 0xC3 }
local WORD, POINTER = 4, 8
-- The bits of the row's last word that hold the sort number.
local SORT_MASK = 0xFFFF
-- The two lists: the words of a row, whose first is the item and last the sort number (every word between, the item too).
local LISTS = {
  { kind = "plates", hook = "BasicQOL.NamePlateListBuilt", words = 2 },
  { kind = "titles", hook = "BasicQOL.UserTitleListBuilt", words = 3 },
}

for _, list in ipairs(LISTS) do
  list.all, list.missing = VRFW.name_plates.list(list.kind), {}
end

-- Where list object `at` keeps its row count, read from its own getter; nil when that is not the function expected.
local function count_place(at)
  local vtable = Memory.read_pointer(at)
  local getter = vtable and Memory.read_pointer(vtable + COUNT_SLOT * POINTER)
  local code = getter and Memory.read_array("u8", getter, 7)
  if not code then return nil end
  for i, byte in pairs(COUNT_CODE) do
    if code[i] ~= byte then return nil end
  end
  return code[3] + code[4] * 0x100 + code[5] * 0x10000 + code[6] * 0x1000000
end

-- The rows of list object `at`, each { item, sort, words }, the place of their count and how many fit; nil and why when
-- the object is not laid out as expected.
local function read_rows(list, at)
  local count_at = ROWS_AT and count_place(at)
  if not count_at then return nil, "its row count was not found" end
  local size = list.words * WORD
  local room = (count_at - ROWS_AT) / size
  local count = Memory.read("u32", at + count_at)
  if room < 1 or room ~= math.floor(room) or count == nil or count > room then return nil, "its rows are not where expected" end
  local rows = {}
  for i = 1, count do
    local words = Memory.read_array("u32", at + ROWS_AT + (i - 1) * size, list.words)
    if not words then return nil, "row " .. i .. " is not readable" end
    rows[i] = { item = VRFW.ids.unsigned(words[1]), sort = words[list.words] % (SORT_MASK + 1), words = words }
  end
  return rows, count_at, room
end

-- Adds to `rows` the items of `list` they lack, up to `room` rows, in the game's order; answers how many did not fit.
local function add_missing(list, rows, room)
  local held, left_out = {}, 0
  for _, row in ipairs(rows) do held[row.item] = true end
  for _, entry in ipairs(list.all) do
    if not held[entry.item] then
      if #rows < room then
        local words = {}
        for w = 1, list.words - 1 do words[w] = entry.item end
        words[list.words] = entry.sort
        rows[#rows + 1] = { item = entry.item, sort = entry.sort, words = words }
        list.missing[entry.item] = true
      else
        left_out = left_out + 1
      end
    end
  end
  for i, row in ipairs(rows) do row.at = i end
  table.sort(rows, function(a, b)
    if a.sort ~= b.sort then return a.sort < b.sort end
    return a.at < b.at
  end)
  return left_out
end

local function on_built(list, at)
  list.missing = {}
  if (tonumber(VRFW.option(OPTION)) or 0) == 0 or type(at) ~= "number" or at == 0 then return end
  local rows, count_at, room = read_rows(list, at)
  if rows == nil then
    warn(list.kind .. ": the missing ones are not shown: " .. count_at)
    return
  end
  local own = #rows
  local left_out = add_missing(list, rows, room)
  if #rows == own then return end
  local words = {}
  for _, row in ipairs(rows) do
    for _, word in ipairs(row.words) do words[#words + 1] = word end
  end
  if not (Memory.write_array("u32", at + ROWS_AT, words) and Memory.write("u32", at + count_at, #rows)) then
    list.missing = {}
    warn(list.kind .. ": the list is not writable: the missing ones are not shown")
    return
  end
  info(string.format("%s: %d owned, %d missing", list.kind, own, #rows - own))
  if left_out > 0 then
    warn(string.format("%s: the list holds %d rows: %d missing one(s) left out ([limits] name_plate_rows)", list.kind, room, left_out))
  end
end

for _, list in ipairs(LISTS) do
  VRFW.on("hook:" .. list.hook, function(ev)
    on_built(list, ev.args[1])
    return nil
  end)
end

--- CMND_BASICQOL_NAME_PLATE_MISSING(item) -> whether the shown list holds nameplate or medal `item` without the player
--- having it; one bought since the list was built is his.
function BasicQOL.NamePlates.Missing(item)
  item = VRFW.ids.unsigned(tonumber(item) or 0)
  for _, list in ipairs(LISTS) do
    if list.missing[item] then return (VRFW.item.held(item) or 0) == 0 end
  end
  return false
end
