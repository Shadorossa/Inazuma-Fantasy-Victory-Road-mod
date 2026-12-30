-- vrfw: order = 1060
-- Every month of the advent calendar (docs/framework/mod-layout-v2.md section 9k). The game's save remembers the claimed days
-- of 7 months and its screen shows no more; here the screen reads a list of VRFW's own with every month since the first
-- big card (Lib/advent_list.lua, the native pieces of Code/advent_months.toml), and the game's own code draws it, claims a
-- day of it and claims all of it. What the months hold is kept with the save slot, in advent_calendar.json: the months the
-- game is about to forget are noted before it does, and a claimed day goes out in the same write of the save as its prize.
-- The save's 7 months get the days claimed in them, as the game writes them, and nothing else: without VRFW the calendar is
-- the game's again. A day nobody remembers (older than the first save with this list) can be claimed.
-- The month panel (Patches/advent_calendar_menu/100_month_panel.lua) hears the feed VRFW.advent_months = { month under the
-- cursor or in view, month of today (both from 1), year * 12 + month - 1 of the first one, then one state a month: 0 = claimed,
-- 1 = days left, 2 = still to come } and moves the calendar through CMND_VRFW_ADVENT_*.

local List = require "lib/advent_list"
local Memory = VRFW.memory

--- Internal: The months of the advent calendar in the script VM, answered by CMND_VRFW_ADVENT_*.
VRFW.advent_months = VRFW.advent_months or {}

local M = VRFW.advent_months
local info, warn = VRFW.logger("advent_months")

local ADD_HOOK, CARD_HOOK = "AdventMonths.AddMonths", "AdventMonths.CardFocus"
local SCROLL_HOOK = "AdventMonths.Scrolled"
local CELL_HOOK, PRESS_HOOK, ALL_HOOK = "AdventDays.CellFocus", "AdventDays.CellPress", "AdventDays.ReceiveAll"
local FEED = "VRFW.advent_months"
local CLAIMED, DAYS_LEFT, TO_COME = 0, 1, 2

-- The list of the big cards ({ rows, count }), sorted by nobody: the first one is the earliest.
local CARDS_COUNT, CARD_SIZE, CARD_YEAR, CARD_MONTH, CARD_DAY = 8, 0x34, 0xC, 0xE, 0x10

-- CMenuAdventCalendar and the free cursor menu under it.
local VIEW_W, VIEW_H, CURSOR_X, CURSOR_Y = 0x234, 0x238, 0x288, 0x28C
local SCROLL_X, SCROLL_Y, HEIGHT, LEFT_COUNT = 0x29C, 0x2A0, 0x54C, 0x575
local COUNT_CAP = 255          -- the count of the days to claim is one byte
local ALL_DAYS = 0xFFFFFFFF

-- The patches of Code/advent_months.toml in the order they are written: the keys with the year, right for the save's months
-- too; the stubs that read the address of the own list; last its length, so no stop between them reads past the save's months.
local PIECES = {
  "Key.DayPrize", "Key.SundayCell", "Key.SmallCell", "Key.RowDays", "Key.RowLastDay", "Key.ReceiveAll", "Key.Press",
  "Key.RowsDay", "Key.RowsSunday", "Key.RowsPrize", "Key.RowsBigCard",
  "CardYear.Foot", "CardYear.Rows", "CardYear.PressMonth", "CardYear.ReceiveAllMonth", "CardYear.FocusMonth",
  "CardYear.Prizes", "CardYear.Info",
  "CountCap", "Full.ReceiveAll", "Full.Press", "Full.BigCard",
}
local LIST_PIECES = { "DayPrize", "Foot", "SundayCell", "SmallCell", "Count", "BigFocus", "Icons", "ReceiveAll", "Press",
  "Claim", "Focus", "Rows" }
local LIST_ENDS = {
  "Bound.DayPrize", "Bound.Foot", "Bound.SundayCell", "Bound.SmallCell", "Bound.BigFocus", "Bound.Icons", "Bound.IconsBig",
  "Bound.Press", "Bound.Claim", "Bound.Focus", "Bound.Cards", "Months.Rows", "Months.ReceiveAll", "Months.Count", "NoShift",
}
local ADDRESS_AT = 2           -- the byte of a list stub its address goes to

local CONFIG = VRFW.config("advent_months")

-- ---- what the months hold, kept with the save slot ----

local kept = {}                -- month number -> { claimed = bits, seed, prizes = { [day] = row } }
local slot, events             -- the slot `kept` is of (nil: one VRFW keeps nothing in) and the slot events seen then
local remembers = false        -- whether a month that is not kept was never claimed; false: nobody can tell
local changed = false          -- kept holds something the document does not

local DOC = VRFW.save.doc.new("advent_calendar.json", {
  version = 1,
  stage = true,
  log = "advent_months",
  default = function() return { version = 1, months = {} } end,
})

local function month_key(number)
  return string.format("%04d-%02d", List.year_month(number))
end

-- The document as `kept` holds it.
local function read_document(doc)
  for key, m in pairs(type(doc.months) == "table" and doc.months or {}) do
    local year, month = tostring(key):match("^(%d%d%d%d)%-(%d%d)$")
    if year and type(m) == "table" and tonumber(m.claimed) and tonumber(m.seed) then
      local prizes = {}
      for day, row in pairs(type(m.prizes) == "table" and m.prizes or {}) do
        prizes[tonumber(day) or 0] = tonumber(row)
      end
      kept[List.number(tonumber(year), tonumber(month))] = { claimed = m.claimed, seed = m.seed, prizes = prizes }
    else
      warn(string.format("slot %s: month %s of the document is unusable: left out", tostring(slot), tostring(key)))
    end
  end
end

local function document()
  local months = {}
  for number, m in pairs(kept) do
    local prizes = {}
    for day, row in pairs(m.prizes) do prizes[tostring(day)] = row end
    months[month_key(number)] = { claimed = m.claimed, seed = m.seed, prizes = prizes }
  end
  return { version = 1, months = months }
end

-- Adds to `m` the days claimed in the month at `at`, each with its prize.
local function add_claimed(m, at)
  local claimed = List.claimed(at)
  if bit32.bor(m.claimed, claimed) == m.claimed then return end
  for day = 1, 31 do
    if bit32.extract(claimed, day) == 1 and bit32.extract(m.claimed, day) == 0 then m.prizes[day] = List.prize(at, day) end
  end
  m.claimed, changed = bit32.bor(m.claimed, claimed), true
end

-- The months the save holds now join the kept ones: before the game empties the oldest, and before each write of the save.
local function note_save()
  for _, month in ipairs(List.save_months()) do
    if kept[month.number] == nil then
      kept[month.number], changed = { claimed = 0, seed = List.seed(month.at), prizes = {} }, true
    end
    add_claimed(kept[month.number], month.at)
  end
end

-- The days claimed on the screen join the kept ones, and those of a month the save holds go to it, as the game writes them.
local function note_shown()
  for _, month in ipairs(List.shown_months()) do
    if kept[month.number] ~= nil then add_claimed(kept[month.number], month.at) end
  end
  for _, month in ipairs(List.save_months()) do
    local m, before = kept[month.number], List.claimed(month.at)
    if m ~= nil and bit32.bor(before, m.claimed) ~= before then
      for day = 1, 31 do
        if bit32.extract(m.claimed, day) == 1 and bit32.extract(before, day) == 0 and m.prizes[day] then
          List.set_prize(month.at, day, m.prizes[day])
        end
      end
      List.set_claimed(month.at, bit32.bor(before, m.claimed))
    end
  end
end

-- The own list again with months `first` to `last`; one nobody remembers shows as never claimed, or as claimed in a slot
-- whose claims VRFW does not keep, where its prizes would come back at each start.
local function show_months(first, last)
  local months = {}
  for number = first, last do
    if kept[number] == nil and remembers then
      kept[number], changed = { claimed = 0, seed = number * 2654435761 % 4294967296, prizes = {} }, true
    end
    local m = kept[number] or { claimed = ALL_DAYS, seed = number, prizes = {} }
    months[#months + 1] = { number = number, claimed = m.claimed, seed = m.seed, prizes = m.prizes }
  end
  List.write(months)
end

-- What the loaded slot kept; the list shows it at once, so it never holds another slot's days.
local function load_slot()
  slot, events = VRFW.slots.usable(), VRFW.slots.event_seq()
  kept, changed, remembers = {}, false, false
  if slot ~= nil then
    local doc, key = DOC:get(slot)
    remembers = DOC.waiting ~= key      -- a file that could not be read is left as it is
    if remembers then
      read_document(doc)
    else
      warn(string.format("slot %d: the claimed days cannot be read: the months the game forgot show as claimed", slot))
    end
  end
  note_save()
  local first, last
  for number in pairs(kept) do
    first, last = math.min(first or number, number), math.max(last or number, number)
  end
  if first ~= nil then show_months(math.max(first, last - List.MONTHS + 1), last) else List.write({}) end
end

local REPLACED = { switched = true, deleted = true, new_game = true, reset = true }

-- Whether `kept` is still what the game has loaded: not after a new game or another slot.
local function still_loaded()
  if VRFW.slots.usable() ~= slot then return false end
  for n = (events or 0) + 1, VRFW.slots.event_seq() do
    if REPLACED[VRFW.slots.event(n)] then return false end
  end
  return true
end

VRFW.on("save:loaded", function()
  if List.in_use then load_slot() end
  return nil
end)

VRFW.on("save:before", function()
  if not List.in_use then return nil end
  if not still_loaded() then
    load_slot()
  else
    note_save()
    note_shown()
  end
  if slot == nil or not remembers or not changed then return nil end
  local ok, why = DOC:put(document(), slot)
  if ok then
    changed = false
  else
    warn(string.format("slot %d: the claimed days were not kept (%s): tried again at the next save", slot, tostring(why)))
  end
  return nil
end)

-- ---- the open calendar ----

local menu                     -- CMenuAdventCalendar while it is open
local first_month              -- the month number of the first one shown
local current                  -- the month number under the cursor
local move                     -- the running scroll: { number, day, y, warp }
local rows                     -- the rows of days of the open calendar (List.rows), read at its first scroll

-- What is left of a month up to today: its unclaimed days.
local function days_left(month, today, day)
  if month.number > today then return 0 end
  local last, claimed, left = month.number == today and day or List.days(month.number), List.claimed(month.at), 0
  for d = 1, last do left = left + 1 - bit32.extract(claimed, d) end
  return left
end

local function publish()
  if menu == nil or first_month == nil then return end
  local today, day = List.today(menu)
  local out = { (current or today) - first_month + 1, today - first_month + 1, first_month }
  for _, month in ipairs(List.shown_months()) do
    out[#out + 1] = month.number > today and TO_COME or days_left(month, today, day) > 0 and DAYS_LEFT or CLAIMED
  end
  VRFW.menu_feed.set(FEED, out)
end

-- The first big card of the list at `cards`: month number, day.
local function first_card(cards)
  local rows, number, day = Memory.read("ptr", cards), nil, nil
  if not rows or rows == 0 then return nil end
  for i = 0, Memory.read("u32", cards + CARDS_COUNT) - 1 do
    local at = rows + i * CARD_SIZE
    local n, d = List.number(Memory.read("u16", at + CARD_YEAR), Memory.read("u16", at + CARD_MONTH)), Memory.read("u16", at + CARD_DAY)
    if number == nil or n < number or (n == number and d < day) then number, day = n, d end
  end
  return number, day
end

VRFW.on("hook:" .. ADD_HOOK .. ":pre", function()
  if still_loaded() then note_save() else load_slot() end
  return nil
end)

VRFW.on("hook:" .. ADD_HOOK .. ":post", function(ev)
  menu, move, current, rows = ev.regs.rsi, nil, nil, nil
  note_save()
  local last = List.number(ev.args[2], ev.args[3]) + ev.args[5]
  local first, day = first_card(ev.regs.r15)
  if first == nil or first > last then
    warn("the calendar has no first big card: it shows the months of the save")
    first, day = List.number(ev.args[2], ev.args[3]), nil
  end
  if last - first >= List.MONTHS then
    warn(string.format("the calendar has %d months and its list holds %d: the oldest are left out", last - first + 1, List.MONTHS))
    first, day = last - List.MONTHS + 1, nil
  end
  show_months(first, last)
  if day ~= nil then           -- the calendar starts after the day of its first card, as the game marks it
    local at = List.shown_months()[1].at
    List.set_claimed(at, bit32.bor(List.claimed(at), 2 ^ (day + 1) - 1))
  end
  first_month = first
  publish()
  return nil
end)

-- The cursor comes to a cell { layer, instance }: its month is the one of the panel, but while the calendar scrolls by itself.
local function on_focus(ev)
  local cell = ev.args[2]
  if move ~= nil or ev.args[1] ~= menu or not cell or cell == 0 then return nil end
  local number = List.date(menu, Memory.read("u32", cell), Memory.read("u32", cell + 4))
  if number ~= nil and number ~= current then
    current = number
    publish()
  end
  return nil
end
VRFW.on("hook:" .. CELL_HOOK .. ":pre", on_focus)
VRFW.on("hook:" .. CARD_HOOK .. ":pre", on_focus)

-- The player scrolls the calendar without coming to a cell: a month that left the view gives way to the one in its middle.
VRFW.on("hook:" .. SCROLL_HOOK .. ":post", function(ev)
  if move ~= nil or first_month == nil or ev.args[1] ~= menu then return nil end
  if rows == nil or #rows == 0 then rows = List.rows(menu) end
  local middle = Memory.read("f32", menu + SCROLL_Y) - Memory.read("f32", menu + HEIGHT) * 0.5
  local half, best, number = Memory.read("f32", menu + VIEW_H) * 0.5, nil, nil
  for _, row in ipairs(rows) do
    local away = math.abs(row.y - middle)
    if row.number == current and away < half then return nil end
    if best == nil or away < best then best, number = away, row.number end
  end
  if number ~= nil and number ~= current then
    current = number
    publish()
  end
  return nil
end)

-- The game counts the days left once and takes one off at each press; its byte stops at COUNT_CAP.
VRFW.on("hook:" .. PRESS_HOOK .. ":pre", function(ev)
  if ev.args[1] ~= menu then return nil end
  local today, day = List.today(menu)
  local left = 0
  for _, month in ipairs(List.shown_months()) do left = left + days_left(month, today, day) end
  Memory.write("u8", menu + LEFT_COUNT, math.min(left, COUNT_CAP))
  return nil
end)

local function on_claimed()
  note_shown()
  publish()
  return nil
end
VRFW.on("hook:" .. PRESS_HOOK .. ":post", on_claimed)
VRFW.on("hook:" .. ALL_HOOK .. ":post", on_claimed)

-- ---- the month panel's commands ----

local function point(name, x, y)
  local at = Memory.buffer("advent_months." .. name, 8)
  Memory.write("f32", at, x)
  Memory.write("f32", at + 4, y)
  return at
end

--- CMND_VRFW_ADVENT_GO (month from 1, warp) -> true: the calendar starts to scroll to the first day it has of that month;
--- `warp` takes the cursor along (LAND). CMND_VRFW_ADVENT_STEP moves it.
function M.go(index, warp)
  local number = menu ~= nil and first_month ~= nil and tonumber(index) and first_month + index - 1
  if not number then return false end
  for _, row in ipairs(List.rows(menu)) do
    local day = row.number == number and row.first
      or row.number == number - 1 and row.first + row.days - 1 > List.days(row.number) and 1
    if day then
      move = { number = number, day = day, y = Memory.read("f32", menu + HEIGHT) * 0.5 + row.y, warp = warp == true }
      current = number
      publish()
      return true
    end
  end
  return false
end

-- Scrolls `by` px from `y`, scroll_step at a time: a call of the game gives each row that leaves the view to one that comes
-- in, and with more at once it runs out of its 10 rows and leaves days out until the calendar opens again.
local function scroll_by(y, by)
  local steps = math.ceil(math.abs(by) / CONFIG.scroll_step)
  for i = 1, steps do VRFW.call("AdventMonths.ScrollTo", menu, point("scroll", 0, y + by * i / steps)) end
end

--- CMND_VRFW_ADVENT_STEP () -> true while the calendar scrolls: this call moved it one frame. At the end false and, for a
--- move that takes the cursor along, the layer and the instance of the cell to put it on.
function M.step()
  if menu == nil or move == nil then return false end
  local y = Memory.read("f32", menu + SCROLL_Y)
  local gap = move.y - y
  if math.abs(gap) > CONFIG.scroll_near then
    local size = math.min(CONFIG.scroll_max, math.max(CONFIG.scroll_min, math.abs(gap) * CONFIG.scroll_share))
    scroll_by(y, math.min(size, math.abs(gap)) * (gap < 0 and -1 or 1))
    local moved = Memory.read("f32", menu + SCROLL_Y) - y
    Memory.write("f32", menu + CURSOR_Y, Memory.read("f32", menu + CURSOR_Y) + moved)   -- the cursor stays where it is on the screen
    if moved ~= 0 then return true end     -- none: the end of the calendar
  end
  if not move.warp then
    move = nil
    return false
  end
  local layer, instance = List.cell_of(menu, move.number, move.day)
  if layer == nil then
    warn(string.format("no cell shows a day of %s from day %d on: the cursor stays", month_key(move.number), move.day))
    move = nil
    return false
  end
  return false, layer, instance
end

--- CMND_VRFW_ADVENT_LAND (x, y) -> true: the cursor goes to the cell STEP named, drawn at (x, y) from the centre of the
--- screen, y up; the mouse goes with it, as when the stick moves the cursor.
function M.land(x, y)
  if menu == nil or move == nil then return false end
  move = nil
  if not tonumber(x) or not tonumber(y) then return false end
  Memory.write("f32", menu + CURSOR_X, x + Memory.read("f32", menu + SCROLL_X))
  Memory.write("f32", menu + CURSOR_Y, y + Memory.read("f32", menu + SCROLL_Y))
  VRFW.call("AdventMonths.CursorTo", menu, menu + CURSOR_X)
  VRFW.call("AdventMonths.WarpPointer", menu, point("pointer", Memory.read("f32", menu + VIEW_W) * 0.5 + x,
    Memory.read("f32", menu + VIEW_H) * 0.5 - y))
  return true
end

--- CMND_VRFW_ADVENT_CLOSED () -> true: the calendar closed.
function M.closed()
  menu, move, current, first_month, rows = nil, nil, nil, nil, nil
  return true
end

-- ---- the native pieces ----

local function install()
  for _, name in ipairs({ ADD_HOOK, CARD_HOOK, SCROLL_HOOK, CELL_HOOK, PRESS_HOOK, ALL_HOOK }) do
    local ok, done, why = pcall(VRFW.hook.apply, name)
    if not (ok and done == true) then return false, string.format("detour %s: %s", name, tostring(ok and why or done)) end
  end
  local own, list = List.own(), {}
  for _, name in ipairs(PIECES) do list[#list + 1] = { "AdventMonths." .. name } end
  for _, name in ipairs(LIST_PIECES) do
    list[#list + 1] = { "AdventMonths.List." .. name, { imm = { { at = ADDRESS_AT, width = "u64", value = own } } } }
  end
  for _, name in ipairs(LIST_ENDS) do list[#list + 1] = { "AdventMonths." .. name } end
  local ok, written = pcall(VRFW.patch.apply_all, list)
  if not (ok and written) then return false, "native pieces not written: " .. tostring(written) end
  return true
end

local ok, why = install()
List.in_use = ok
if ok then
  info(string.format("the advent calendar shows every month: a list of up to %d", List.MONTHS))
else
  warn(tostring(why) .. ": the calendar shows the months the save keeps")
end
