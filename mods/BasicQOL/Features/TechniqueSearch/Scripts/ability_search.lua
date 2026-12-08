-- Technique search and «Habilidades» rail filter of the ability list (Features/TechniqueSearch/Patches/ability_list_menu/900_technique_search.lua):
-- after each build of the list, the rows the menu judged as not matching leave; rows it has not judged yet stay and wait
-- in `pending` with their owned and equipped copies. A build that leaves rows to judge is told to the menu with the
-- menu feed BasicQOL.ability_search ([1] = the build's serial), so the menu never asks for pending rows every frame.
local Memory = VRFW.memory
local BUILD_FEED = "BasicQOL.ability_search"

-- CMenuListViewAbility: rows at +0x19F10 (16 bytes each, item id at +4), count at +0x26710 (docs/game/ui/miximax-partner-bank.md §6)
local LIST = { ENTRIES = 0x19F10, ENTRY_SIZE = 0x10, ENTRY_ITEM = 0x4, COUNT = 0x26710, CAPACITY = 0xC80 }
local WORDS = 4      -- u32 words of a row
local ITEM_WORD = 2  -- the word of the item id (+4)
local OWNED_WORD = 3 -- the copies owned (+8), as the game's «every copy equipped» check reads it
local EQUIPPED_WORD = 4  -- the copies equipped: the low u16 of +0xC
local U16 = 0x10000

local search = { on = false, view = 0, decided = {}, pending = {}, serial = 0 }

local function live()
  return VRFW.is_on("BasicQOL.AbilityListBuild")
end

-- the rows of the list as WORDS columns of u32 (row r of column w = word w of row r); nil when not readable
local function read_columns(view, n)
  local columns = {}
  for w = 1, WORDS do
    columns[w] = Memory.read_array("u32", view + LIST.ENTRIES + 4 * (w - 1), n, LIST.ENTRY_SIZE)
    if type(columns[w]) ~= "table" then
      return nil
    end
  end
  return columns
end

-- keeps rows `kept` (row numbers, in order) at the head of the list, zero-fills the rest
local function write_rows(view, columns, n, kept)
  for w = 1, WORDS do
    local column = {}
    for k, r in ipairs(kept) do
      column[k] = columns[w][r]
    end
    for k = #kept + 1, n do
      column[k] = 0
    end
    if Memory.write_array("u32", view + LIST.ENTRIES + 4 * (w - 1), column, LIST.ENTRY_SIZE) == false then
      return false
    end
  end
  return Memory.write("u32", view + LIST.COUNT, #kept) ~= false
end

VRFW.on("hook:BasicQOL.AbilityListBuild:post", function(ev)
  local view = ev.args[1]
  if not Memory.is_pointer(view) then
    return nil
  end
  local n = Memory.read("u32", view + LIST.COUNT)
  if type(n) ~= "number" or n == 0 or n > LIST.CAPACITY then
    return nil
  end
  local columns = read_columns(view, n)
  if columns == nil then
    VRFW.warn(string.format("ability search: list 0x%X not readable: its %d rows stay", view, n))
    return nil
  end
  if not search.on or (search.view ~= 0 and search.view ~= view) then
    return nil
  end
  search.view = view
  search.serial = search.serial + 1
  search.pending = {}
  local kept = {}
  for r = 1, n do
    local item = columns[ITEM_WORD][r]
    local decided = search.decided[item]
    if decided == nil then
      search.pending[#search.pending + 1] = { item, columns[OWNED_WORD][r], columns[EQUIPPED_WORD][r] % U16 }
    end
    if decided ~= false then
      kept[#kept + 1] = r
    end
  end
  if #kept < n and not write_rows(view, columns, n, kept) then
    VRFW.warn(string.format("ability search: list 0x%X not writable: its %d rows stay", view, n))
  end
  if #search.pending > 0 then
    VRFW.menu_feed.set(BUILD_FEED, { search.serial })
  end
  return nil
end)

-- Returns live and starts a new search: nothing is judged yet, so the next build keeps every row until the menu judges it.
function BasicQOL.AbilitySearchStart()
  search = { on = true, view = 0, decided = {}, pending = {}, serial = search.serial + 1 }
  return live()
end

-- -> live: no search; the next build keeps the game's rows
function BasicQOL.AbilitySearchStop()
  search = { on = false, view = 0, decided = {}, pending = {}, serial = search.serial + 1 }
  return live()
end

-- Returns the build serial and the rows the menu has not judged as one "item:owned:equipped,..." text, because a
-- command call carries 32 values at most.
function BasicQOL.AbilitySearchPending()
  local rows = {}
  for i, row in ipairs(search.pending) do
    rows[i] = string.format("%.0f:%.0f:%.0f", row[1], row[2], row[3])
  end
  return search.serial, table.concat(rows, ",")
end

-- Takes the matching items as one "item,item" text, judges every pending item with it and returns how many it judged.
function BasicQOL.AbilitySearchDecide(matching)
  local matches = {}
  if type(matching) == "string" then
    for item in matching:gmatch("%d+") do
      matches[tonumber(item)] = true
    end
  end
  for _, row in ipairs(search.pending) do
    search.decided[row[1]] = matches[row[1]] == true
  end
  return #search.pending
end
