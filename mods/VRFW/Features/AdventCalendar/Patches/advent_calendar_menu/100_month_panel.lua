-- The month panel of the advent calendar (docs/framework/mod-layout-v2.md section 9k), at the right edge: one bar a year,
-- the year of the month under the cursor open with its months under it in a grid of cells framed as the calendar's own,
-- the others folded. A month carries a tick (all claimed) or a gift (days left); a year a tick, a padlock (still to
-- come) or how many of its months are claimed. L2 / R2 take the cursor to the first day of the
-- month before or after, a click on a month scrolls the calendar there, a click on a year opens it. The months and the
-- scroll are the script's (../../Scripts/advent_months.lua): the feed VRFW.advent_months says what to draw,
-- CMND_VRFW_ADVENT_* move the calendar. Nothing runs per frame but the pointer (asked of the game on input news) and a
-- running scroll. The layers and the keys: ../../Menus/advent_calendar.toml.
local crc = VRFW.crc32
local OWNER = "VRFW.advent_months"
local PLATE, TEXT, PLATES = crc("vrfw_advent_months_plate"), crc("vrfw_advent_months_text"), 200
local PREV, NEXT = crc("VRFW.Advent.PrevMonth"), crc("VRFW.Advent.NextMonth")
-- the text lines: the open year's months, the years (48 months touch 5 at most), their counts, the prompt's three
local MONTHS, YEARS = 12, 5
local CLAIMED, DAYS_LEFT, TO_COME = 0, 1, 2          -- the states of a month in the feed
local ROTATE = 3476640154                            -- (layer, x, y, z radians, instance)
-- the picture of each state: the calendar's own tick and gift, the player card's padlock
local MARKS = {
  [CLAIMED] = { key = "tick", crc("#/menu/115_calendar/calendar01/calendar01_10/calendar01_10.g4tx"), crc("box_check01") },
  [DAYS_LEFT] = { key = "gift", crc("#/menu/115_calendar/calendar01/calendar01_40/calendar01_40.g4tx"), crc("box_win_present01") },
  [TO_COME] = { key = "padlock", crc("#/menu/102_team/team00/team00_01/team00_01.g4tx"), crc("icon_lock01") },
}
-- what lies over what, above the pool's own priority
local RING, FRAME, INSIDE, WORDS, BADGE = 0, 1, 2, 3, 4
local WHITE = { 1, 1, 1 }

local log = VRFW.logger.new("VRFW month panel")
local S = {}      -- this opening of the calendar: screen, current, today, first, states, open = the year shown whole, dirty, moving

local LAYOUT = { "panel", "gap", "year_height", "chevron", "year_text_x", "mark_x", "count_room", "columns", "cell", "cell_gap",
  "cell_corner", "edge", "ring", "text_y", "badge", "text_node_x", "text_scale", "text_scale_year", "text_scale_count",
  "tick", "gift", "padlock", "footer", "footer_key_x", "footer_arrow_x", "footer_arrow", "footer_scale" }
local COLOURS = { "frame_colour", "year_colour", "open_colour", "ring_colour", "text_colour", "future_text_colour",
  "count_colour", "arrow_colour" }

local function menu(...)
  return VRFW.host.menu_command(...)
end

-- The layout, read once an opening: a list of numbers as a table, one number as it is.
local function layout()
  local L = {}
  for _, keys in ipairs({ LAYOUT, COLOURS }) do
    for _, key in ipairs(keys) do
      local v = { VRFW.host.config("VRFW", "advent_months." .. key, "number") }
      L[key] = #v == 1 and v[1] or v
    end
  end
  return L
end

-- The drawing pieces are the crest screen's (docs/framework/crest-screen.md): plates, boxes and text lines.
local function open()
  local screen = VRFW.crest_screen.new({ menu = "advent_calendar_menu", owner = OWNER, plate = PLATE, text = TEXT,
    plate_count = PLATES, log = log })
  screen.L = layout()
  screen.kit = VRFW.screen_kit.new({ log = log })
  screen.pointer = VRFW.pointer.new()
  screen.pointer.reset()
  screen:watch_lock()
  S = { screen = screen, dirty = false, moving = false }
  VRFW.menu_event.listen("VRFW.advent_months", OWNER, function(current, today, first, ...)
    if first == nil then
      return
    end
    local states = { ... }
    if S.current ~= current then
      S.open = math.floor((first + current - 1) / 12)      -- the open year follows the cursor
    end
    S.current, S.today, S.first, S.states, S.dirty = current, today, first, states, true
  end)
end

-- A plate at its centre; `turn` = radians.
local function plate(shape, rgb, cx, cy, w, h, over, turn)
  local screen = S.screen
  local i = screen.plates
  screen:plate(shape, rgb, 1, cx - w / 2, cy - h / 2, w, h, screen.base + over)
  if i < PLATES then
    screen.kit.set(PLATE, i, "turn", ROTATE, PLATE, 0, 0, turn or 0, i)
  end
end

-- A box with round corners in 6 plates, a pill (`r` = half its height) in 3: a whole year of cells fits in the pool.
local function slab(x, y, w, h, r, rgb, over)
  local cx, cy = x + w / 2, y + h / 2
  plate("square", rgb, cx, cy, w - 2 * r, h, over)
  if 2 * r >= h then
    plate("circle", rgb, x + r, cy, h, h, over)
    plate("circle", rgb, x + w - r, cy, h, h, over)
    return
  end
  plate("square", rgb, cx, cy, w, h - 2 * r, over)
  local half = r / 2
  plate("round_tl", rgb, x + half, y + half, r, r, over)
  plate("round_tr", rgb, x + w - half, y + half, r, r, over)
  plate("round_bl", rgb, x + half, y + h - half, r, r, over)
  plate("round_br", rgb, x + w - half, y + h - half, r, r, over)
end

-- The picture of state `state`, centred.
local function mark(state, rgb, cx, cy)
  local which, screen = MARKS[state], S.screen
  local size, i = screen.L[which.key], screen.plates
  plate("square", rgb, cx, cy, size[1], size[2], BADGE)
  if i < PLATES then
    screen.kit.textured_quad(PLATE, i, which[1], which[2], cx, cy, size[1], size[2], rgb)
  end
end

-- Text line `line`, smaller when it is wider than `room`.
local function words(line, text, x, y, scale, align, rgb, room)
  local screen = S.screen
  if text ~= "" and room ~= nil then
    local width = VRFW.text_fold.measure(TEXT, line, crc(VRFW.screen_kit.TEXT_LINE.TEXT_ON), text)
    if width ~= nil and width * scale > room then
      scale = room / width
    end
  end
  screen:write(line, text, x, y, scale, align, rgb)
end

local function month_name(number)
  return VRFW.host.text(string.format("vrfw_advent_month_%02d", number % 12 + 1))
end

-- The years of the feed, oldest first: { year, from, to = its months in the feed, claimed = how many of them are,
-- state = the one all of them are in (nil: mixed) }.
local function years_of()
  local years = {}
  for index, state in ipairs(S.states) do
    local number = math.floor((S.first + index - 1) / 12)
    local year = years[#years]
    if year == nil or year.year ~= number then
      year = { year = number, from = index, claimed = 0, state = state }
      years[#years + 1] = year
    end
    year.to = index
    year.claimed = year.claimed + (state == CLAIMED and 1 or 0)
    if year.state ~= state then
      year.state = nil
    end
  end
  return years
end

-- The bar of year `i`, `top` = its upper edge: its chevron in a round of its own, down and lit while it is open.
local function draw_year(L, i, year, top)
  local left, w, h = L.panel[1], L.panel[3], L.year_height
  local middle, open = top + h / 2, year.year == S.open
  local colour = year.from > S.today and L.future_text_colour or L.text_colour
  slab(left, top, w, h, h / 2, L.year_colour, FRAME)
  plate("circle", open and L.open_colour or L.frame_colour, left + h / 2, middle, h, h, INSIDE)
  plate("arrow_r", WHITE, left + h / 2, middle, L.chevron[1], L.chevron[2], WORDS, open and -math.pi / 2 or 0)
  words(MONTHS + i - 1, tostring(year.year), left + L.year_text_x, middle, L.text_scale_year, 0, colour)
  local count = ""
  if year.state == CLAIMED or year.state == TO_COME then
    mark(year.state, year.state == CLAIMED and WHITE or colour, left + w - L.mark_x, middle)
  else
    count = string.format("%d/%d", year.claimed, year.to - year.from + 1)
  end
  words(MONTHS + YEARS + i - 1, count, left + w - L.mark_x, middle, L.text_scale_count, 0.5, L.count_colour, L.count_room)
  S.screen.pointer.rect(left, top, w, h, -year.year)
end

-- The cell of month `index` (line `line`), its left top corner at (x, y): lit in a ring under the cursor.
local function draw_month(L, line, index, x, y)
  local w, h = table.unpack(L.cell)
  local state, current, e = S.states[index], index == S.current, L.edge
  if current then
    slab(x - L.ring, y - L.ring, w + 2 * L.ring, h + 2 * L.ring, L.cell_corner + L.ring, L.ring_colour, RING)
  end
  slab(x, y, w, h, L.cell_corner, L.frame_colour, FRAME)
  local inside = current and L.open_colour or L.year_colour
  slab(x + e[1], y + e[1], w - 2 * e[1], h - e[1] - e[2], L.cell_corner - e[1], inside, INSIDE)
  local colour = index > S.today and not current and L.future_text_colour or L.text_colour
  words(line, month_name(S.first + index - 1), x + w / 2, y + L.text_y, L.text_scale, 0.5, colour, w - 2 * e[1])
  if state ~= TO_COME then
    mark(state, WHITE, x + L.badge[1], y + L.badge[2])
  end
  S.screen.pointer.rect(x, y, w, h, index)
end

-- The years one under the other, the open one with the cells of its months.
local function draw_years(L)
  local left, y = L.panel[1], L.panel[2]
  local years, line = years_of(), 0
  for i, year in ipairs(years) do
    draw_year(L, i, year, y)
    y = y + L.year_height + L.gap
    if year.year == S.open then
      for index = year.from, year.to do
        local column, row = line % L.columns, math.floor(line / L.columns)
        draw_month(L, line, index, left + column * (L.cell[1] + L.cell_gap), y + row * (L.cell[2] + L.cell_gap))
        line = line + 1
      end
      y = y + math.ceil(line / L.columns) * (L.cell[2] + L.cell_gap) - L.cell_gap + L.gap
    end
  end
  for spare = line, MONTHS - 1 do
    S.screen:write(spare, "", 0, 0, 1, 0, WHITE)
  end
  for spare = #years, YEARS - 1 do
    S.screen:write(MONTHS + spare, "", 0, 0, 1, 0, WHITE)
    S.screen:write(MONTHS + YEARS + spare, "", 0, 0, 1, 0, WHITE)
  end
end

-- «L2 < Month > R2» at the foot, each key as the game draws it on the device in use.
local function draw_footer(L)
  local line = MONTHS + 2 * YEARS
  local x, y, w, h = table.unpack(L.footer)
  local cx, cy = x + w / 2, y + h / 2
  slab(x, y, w, h, h / 2, L.year_colour, FRAME)
  words(line, "<CMD_FUNCL2>", cx - L.footer_key_x, cy, L.footer_scale, 0.5, L.text_colour)
  words(line + 1, VRFW.host.text("vrfw_advent_month"), cx, cy, L.footer_scale, 0.5, L.text_colour, 2 * L.footer_arrow_x - L.footer_arrow[1])
  words(line + 2, "<CMD_FUNCR2>", cx + L.footer_key_x, cy, L.footer_scale, 0.5, L.text_colour)
  plate("arrow_l", L.arrow_colour, cx - L.footer_arrow_x, cy, L.footer_arrow[1], L.footer_arrow[2], WORDS)
  plate("arrow_r", L.arrow_colour, cx + L.footer_arrow_x, cy, L.footer_arrow[1], L.footer_arrow[2], WORDS)
end

local function draw()
  local screen, L = S.screen, S.screen.L
  screen.base = screen.kit.base_prio(PLATE) or 0
  L.priority_text = screen.base + WORDS
  screen:begin()
  screen.pointer.begin()
  draw_years(L)
  draw_footer(L)
  screen:finish()
end

-- To the first day of month `index` of the panel; `warp` takes the cursor along.
local function go(index, warp)
  if index < 1 or index > #S.states then
    return
  end
  if VRFW.host.command(VRFW.commands.VRFW_ADVENT_GO, index, warp) == true then
    S.moving = true
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, crc(VRFW.host.config("VRFW", "advent_months.sound_move", "string")))
  end
end

local function step()
  if S.states == nil then
    return
  end
  if S.moving then
    local running, layer, instance = VRFW.host.command(VRFW.commands.VRFW_ADVENT_STEP)
    if running ~= true then
      S.moving = false
      if layer ~= nil then
        VRFW.host.command(VRFW.commands.VRFW_ADVENT_LAND, menu(VRFW.commands.LAYER_GLOBAL_POSITION, layer, instance))
      end
    end
  end
  if S.dirty then
    S.dirty = false
    draw()
  end
  local ev = S.screen.pointer.poll()
  if S.screen.locked then
    return
  elseif type(ev.click) ~= "number" then
    return
  elseif ev.click > 0 then
    go(ev.click, false)
  elseif -ev.click ~= S.open then
    S.open, S.dirty = -ev.click, true
  end
end

VRFW.host.wrap_parts("OnSetupLayer", OWNER, { after = function(layer, instance)
  if layer == PLATE or layer == TEXT then
    if S.screen == nil then
      open()
    end
    S.screen:setup_layer(layer, instance)
    S.dirty = S.states ~= nil
  end
end })

-- An open puts an instance back where its layout has it.
VRFW.host.wrap_parts("OnOpenLayer", OWNER, { after = function(layer, instance)
  if S.screen ~= nil and (layer == PLATE or layer == TEXT) then
    S.screen:setup_layer(layer, instance)
    S.dirty = S.states ~= nil
  end
end })

VRFW.host.wrap_parts("Step", OWNER, { after = function()
  if S.screen ~= nil and not S.failed then
    local ok, why = pcall(step)
    if not ok then
      S.failed = true
      log("step error", tostring(why), "the panel stays as it is until the calendar opens again")
    end
  end
end })

VRFW.host.wrap_parts("OnFunction", OWNER, { around = function(game, what, ...)
  if what ~= PREV and what ~= NEXT then
    return game(what, ...)
  end
  if S.states ~= nil and not S.screen.locked then
    go(S.current + (what == PREV and -1 or 1), true)
  end
end })

-- The game writes its key guide again when the device changes: the prompt's keys too.
VRFW.host.wrap_parts("UpdateButtonGuide", OWNER, { after = function()
  S.dirty = S.states ~= nil
end })

VRFW.host.wrap_once("FinalizeMenu", OWNER, function(game, ...)
  VRFW.host.command(VRFW.commands.VRFW_ADVENT_CLOSED)
  S = {}
  return game(...)
end, { create = true })
