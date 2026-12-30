-- The months of the advent calendar as its screen reads them (docs/framework/mod-layout-v2.md section 9k). The game's save
-- keeps 7 months; the screen reads a list of VRFW's own, of the same form, with every month since the first big card
-- (Features/AdventCalendar/Code/advent_months.toml, Scripts/advent_months.lua). Both scripts of the calendar read a month
-- and the date of a cell through this module.
--- Library: the months and the dates of the advent calendar.

local Memory = VRFW.memory

local List = {}

--- The months the own list holds: the size the native pieces of Code/advent_months.toml read.
List.MONTHS = 48

-- The calendar block, the save's and the own list: 8 bytes, then the months.
local ROOT_CALENDAR, HEAD, SAVE_MONTHS, SIZE = 0x6AF8, 8, 7, 0x50
local CLAIMED, PRIZES, SEED, YEAR, MONTH, USED = 0, 8, 0x48, 0x4C, 0x4E, 0x4F

-- CMenuAdventCalendar: its rows of days, and its pooled cells (row, used, day: 3 bytes each) by the name of their layer.
local ROWS, ROWS_END, ROW_SIZE = 0x330, 0x338, 12
local ROW_Y, ROW_YEAR, ROW_MONTH, ROW_DAYS, ROW_FIRST_DAY = 0, 4, 6, 8, 9
local CELL_SIZE, CELL_USED, CELL_DAY = 3, 1, 2
local TODAY_YEAR, TODAY_MONTH, TODAY_DAY = 0x570, 0x572, 0x573
local POOLS = {
  { layer = 0x68332988, at = 0x438, count = 60 },   -- calendar01_10_box_small
  { layer = 0x3A1635D7, at = 0x4F0, count = 20 },   -- calendar01_11_box_medium: a Sunday
  { layer = 0x13DE97E8, at = 0x530, count = 5 },    -- calendar01_12_box_update: a big card
}

--- True once the screen reads the own list (Scripts/advent_months.lua); until then it reads the save's months.
List.in_use = false

--- The number of a month: one more each month, across the years.
function List.number(year, month) return year * 12 + month - 1 end

--- The year and the month (1 to 12) of month number `number`.
function List.year_month(number) return math.floor(number / 12), number % 12 + 1 end

--- The days of month number `number`.
function List.days(number)
  local year, month = List.year_month(number)
  if month == 2 then
    return (year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)) and 29 or 28
  end
  return (month == 4 or month == 6 or month == 9 or month == 11) and 30 or 31
end

--- The address of the own list, and its size in bytes.
function List.own()
  local size = HEAD + List.MONTHS * SIZE
  return Memory.buffer("advent_list.months", size), size
end

--- The calendar block of the save, nil before the game made it.
function List.save()
  local root = Memory.read("ptr", VRFW.game.symbol("Game.Root"))
  local block = root and root ~= 0 and Memory.read("ptr", root + ROOT_CALENDAR)
  return block and block ~= 0 and block or nil
end

local function used_months(block, count)
  local out = {}
  for i = 0, count - 1 do
    local at = block + HEAD + i * SIZE
    if Memory.read("u8", at + USED) ~= 0 and Memory.read("u8", at + MONTH) ~= 0 then
      out[#out + 1] = { at = at, number = List.number(Memory.read("u16", at + YEAR), Memory.read("u8", at + MONTH)) }
    end
  end
  return out
end

--- The months of the save: { { at = address, number = month number }, … }.
function List.save_months()
  local block = List.save()
  return block and used_months(block, SAVE_MONTHS) or {}
end

--- The months the screen reads, as List.save_months answers them.
function List.shown_months()
  if not List.in_use then return List.save_months() end
  return used_months(List.own(), List.MONTHS)
end

--- The claimed days of the month at `at`: bit n = day n.
function List.claimed(at) return Memory.read("u32", at + CLAIMED) end

--- Marks the days `bits` of the month at `at` as the claimed ones.
function List.set_claimed(at, bits) Memory.write("u32", at + CLAIMED, bits) end

--- The row of the prize table the claimed day `day` of the month at `at` gave.
function List.prize(at, day) return Memory.read("u16", at + PRIZES + day * 2) end

--- Notes the row of the prize table day `day` of the month at `at` gave.
function List.set_prize(at, day, row) Memory.write("u16", at + PRIZES + day * 2, row) end

--- The seed the screen draws the month at `at` with.
function List.seed(at) return Memory.read("u32", at + SEED) end

--- Writes the own list again: `months` in order, each { number, claimed, seed, prizes = { [day] = row } }.
function List.write(months)
  local block, size = List.own()
  Memory.write_bytes(block, string.rep("\0", size))
  for i, m in ipairs(months) do
    local at = block + HEAD + (i - 1) * SIZE
    local year, month = List.year_month(m.number)
    List.set_claimed(at, m.claimed)
    for day, row in pairs(m.prizes) do List.set_prize(at, day, row) end
    Memory.write("u32", at + SEED, m.seed)
    Memory.write("u16", at + YEAR, year)
    Memory.write("u8", at + MONTH, month)
    Memory.write("u8", at + USED, 1)
  end
end

--- Today as the calendar menu `menu` has it: month number, day.
function List.today(menu)
  return List.number(Memory.read("u16", menu + TODAY_YEAR), Memory.read("u8", menu + TODAY_MONTH)), Memory.read("u8", menu + TODAY_DAY)
end

--- The rows of days of the calendar menu `menu`: { { number, first, days, y }, … }; the days after the end of the
--- month are the next one's.
function List.rows(menu)
  local out, at, last = {}, Memory.read("ptr", menu + ROWS), Memory.read("ptr", menu + ROWS_END)
  if not at or at == 0 or not last then return out end
  while at < last do
    out[#out + 1] = {
      number = List.number(Memory.read("u16", at + ROW_YEAR), Memory.read("u8", at + ROW_MONTH)),
      first = Memory.read("u8", at + ROW_FIRST_DAY), days = Memory.read("u8", at + ROW_DAYS), y = Memory.read("f32", at + ROW_Y),
    }
    at = at + ROW_SIZE
  end
  return out
end

-- The date a cell shows as the game works it out: a day before the first one of its row is of the next month.
local function date_at(menu, at)
  local rows = Memory.read("ptr", menu + ROWS)
  local index, day = Memory.read("u8", at), Memory.read("u8", at + CELL_DAY)
  if not rows or rows == 0 or not index or not day then return nil end
  local row = rows + index * ROW_SIZE
  local number = List.number(Memory.read("u16", row + ROW_YEAR), Memory.read("u8", row + ROW_MONTH))
  return day < Memory.read("u8", row + ROW_FIRST_DAY) and number + 1 or number, day
end

--- The date of cell `cell` of layer `layer` (its name's crc32) of the calendar menu `menu`: month number, day; nil for no such cell.
function List.date(menu, layer, cell)
  for _, pool in ipairs(POOLS) do
    if pool.layer == layer and cell < pool.count then return date_at(menu, menu + pool.at + cell * CELL_SIZE) end
  end
  return nil
end

--- The cell that shows the first day of month number `number` from day `day` on: its layer and instance; nil when none is
--- in view. The day the calendar starts with has no cell of its own.
function List.cell_of(menu, number, day)
  local best, layer, instance
  for _, pool in ipairs(POOLS) do
    for cell = 0, pool.count - 1 do
      local at = menu + pool.at + cell * CELL_SIZE
      if Memory.read("u8", at + CELL_USED) ~= 0 then
        local of, shown = date_at(menu, at)
        if of == number and shown >= day and (best == nil or shown < best) then
          best, layer, instance = shown, pool.layer, cell
        end
      end
    end
  end
  return layer, instance
end

return List
