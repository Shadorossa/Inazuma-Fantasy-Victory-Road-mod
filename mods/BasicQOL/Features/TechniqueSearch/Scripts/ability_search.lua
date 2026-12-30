-- vrfw: budget = 500000, memory_kb = 8192
-- BasicQOL's scripts of the technique search (docs/mods/basicqol.md).
-- Technique search of the ability list (Features/TechniqueSearch/ability_search.toml): copies at most 3200 rows once per build.
-- Technique search and «Habilidades» rail filter of the ability list (Features/TechniqueSearch/Patches/ability_list_menu/900_technique_search.lua):
-- after each build of the list, the rows the menu judged as not matching leave; rows it has not judged yet stay and wait
-- in `pending` with their owned and equipped copies. A build that leaves rows to judge is told to the menu with the
-- menu feed BasicQOL.ability_search ([1] = the build's serial), so the menu never asks for pending rows every frame.
-- While a search is on, the list's groups (docs/framework/ability-list-groups.md) wait for it and are made of what it leaves.
local Memory = VRFW.memory
local BUILD_FEED = "BasicQOL.ability_search"

-- The move list view and its rows (game profile structs AbilityListView / AbilityListRow; a struct name answers its size); nil and the missing name when
-- the profile lacks one (the search then leaves the list as the game built it).
local F, missing = VRFW.game.fields({ entries = "AbilityListView.Entries", count = "AbilityListView.Count",
  row_size = "AbilityListRow", item = "AbilityListRow.Item", owned = "AbilityListRow.Owned", equipped = "AbilityListRow.Equipped" })
if F == nil then
  VRFW.error("ability_search: game profile field " .. tostring(missing) .. " missing: the technique search filter is off")
end
local WORD = 4  -- bytes of a u32 column
local floor = math.floor
local LIST = F and { ENTRIES = F.entries, ENTRY_SIZE = F.row_size, COUNT = F.count, CAPACITY = floor((F.count - F.entries) / F.row_size) }
local WORDS = F and floor(F.row_size / WORD)            -- u32 words of a row
local ITEM_WORD = F and floor(F.item / WORD) + 1        -- the word of the item id
local OWNED_WORD = F and floor(F.owned / WORD) + 1      -- the copies owned
local EQUIPPED_WORD = F and floor(F.equipped / WORD) + 1  -- the copies equipped: the low u16 of its word
local U16 = 0x10000

local search = { on = false, view = 0, decided = {}, pending = {}, serial = 0 }

local function live()
  return VRFW.is_on("BasicQOL.AbilityListBuild")
end

-- the rows of the list as WORDS columns of u32 (row r of column w = word w of row r); nil when not readable
local function read_columns(view, n)
  local columns = {}
  for w = 1, WORDS do
    columns[w] = Memory.read_array("u32", view + LIST.ENTRIES + WORD * (w - 1), n, LIST.ENTRY_SIZE)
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
    if Memory.write_array("u32", view + LIST.ENTRIES + WORD * (w - 1), column, LIST.ENTRY_SIZE) == false then
      return false
    end
  end
  return Memory.write("u32", view + LIST.COUNT, #kept) ~= false
end

-- takes the rows judged as not matching out of the list of `view`
local function filter_rows(view)
  local n = Memory.read("u32", view + LIST.COUNT)
  if type(n) ~= "number" or n == 0 or n > LIST.CAPACITY then
    return
  end
  local columns = read_columns(view, n)
  if columns == nil then
    VRFW.warn(string.format("ability search: list 0x%X not readable: its %d rows stay", view, n))
    return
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
end

VRFW.on("hook:BasicQOL.AbilityListBuild:post", function(ev)
  local view = ev.args[1]
  if LIST == nil or not search.on or not Memory.is_pointer(view) then
    return nil
  end
  if search.view == 0 or search.view == view then
    filter_rows(view)
  end
  VRFW.native.ability_list_groups_apply(view)
  return nil
end)

-- a new search state: the list's groups wait for the search while it is on
local function begin(on)
  search = { on = on, view = 0, decided = {}, pending = {}, serial = search.serial + 1 }
  VRFW.native.ability_list_groups_wait(on and live())
  return live()
end

-- Returns live and starts a new search: nothing is judged yet, so the next build keeps every row until the menu judges it.
function BasicQOL.AbilitySearchStart()
  return begin(true)
end

-- -> live: no search; the next build keeps the game's rows
function BasicQOL.AbilitySearchStop()
  return begin(false)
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
