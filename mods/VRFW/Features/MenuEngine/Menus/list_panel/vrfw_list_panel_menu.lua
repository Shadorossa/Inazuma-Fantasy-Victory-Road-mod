-- vrfw_list_panel_menu: the list panel screen (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/list_panel/menu.toml;
-- docs/framework/list-panel.md). A small centred panel of the rows the opening menu set (VRFW.list_panel.show,
-- Features/MenuEngine/Scripts/list_panel.lua), the marked row ticked; Up / Down move, Accept picks, Back leaves with no pick. Rows in groups: a header row is a group's title (no plate, never
-- focused nor picked), a ticked row carries a tick of its own and a note is a text at a row's right (a count). An option
-- row (the quick settings panel, VRFW.quick_settings) shows a settings row's value at its right and changes it in place
-- with Accept / Left / Right through VRFW.option_rows (the Mods screen's reader), the focused one's help under the rows.
-- The rows have the slanted ends of the game's own lists, a strip that tells on from off and a frame on the focused one.
-- Layout, sounds and names: VRFW's options.toml [config.list_panel] (and the layout table the panel names); colours:
-- [config.ui_palette]; the tick's picture: the screen art of the screen the header names.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The panel's colours: roles of [config.ui_palette] (docs/framework/ui-palette.md), so it follows the mode in force.
local ROLE = {
  window = "list_window", line = "list_title", title = "list_title", title_ink = "list_title_ink", section = "list_section",
  row = "list_row", row_focus = "list_row_focus", ink = "list_ink", ink_off = "list_ink_off", help = "list_help",
  on = "list_on", off = "list_off", focus = "list_focus", cursor = "mods_cursor",
}
-- The plain shape and tint of a picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {tick = {"circle", {1, 0.86, 0.35}}}
local FALLBACK_ANY = {"square", {1, 1, 1}}
-- The shade over the menu below.
local SHADE = {0, 0, 0}

local S = {
  names = nil,             -- the layer, node, command and key hashes, made in OnInit
  head = nil,              -- the panel's header { focus, marked, count, layout, title }
  rows = {},               -- the rows { label, header, ticked, note, option }
  opts = {},               -- row -> its settings row (VRFW.option_rows.list) for an option row
  help = false,            -- the panel has option rows: the focused one's help shows under the rows
  restart = false,         -- one of them waits for a restart to apply: the help block takes its «applies» line
  lang = 1,                -- the game's text language at the opening (the restart line's texts)
  mark = nil,              -- the restart mark's screen art (VRFW.option_rows.restart_mark), nil when none
  widths = {},             -- piece -> its width at text scale 1 (HelpPieceWidth), kept for the opening
  help_lines = {},         -- option row -> its help's measured lines (HelpOf), kept for the opening
  help_rows = nil,         -- the lines the help block keeps room for: the longest help's, at most help_lines
  task = nil,              -- a change waiting for its confirm question (a coroutine resumed by Step)
  sel = 1,                 -- the focused row
  zones = {},              -- row -> { x, y, hw, hh }: the pointer boxes of the last drawing
  ready = false,
  closing = nil,           -- the pick to leave with, once decided (0 = Back)
  lost = false,            -- opened with no panel set: it closes at its first step
}
local Kit, Ptr, Log, Base = nil, nil, nil, nil

-- Every hash the screen sends: the list screen's layers (VRFW.list_screen) and this screen's own names.
local function Names()
  local crc, L = VRFW.crc32, S.head.layout
  local N = Base.names()
  N.menu, N.result = crc(L.menu), crc(L.result)
  N.up, N.down, N.enter = crc("VRFW.list_panel_up"), crc("VRFW.list_panel_down"), crc("CMD_ENTER")
  N.left, N.right = crc("VRFW.list_panel_left"), crc("VRFW.list_panel_right")
  N.sound_move, N.sound_pick, N.sound_back = crc(L.sound_move), crc(L.sound_pick), crc(L.sound_back)
  N.sound_refused = crc(L.sound_refused)
  return N
end

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(id)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, id)
end

-- Reads the panel the opening menu set; false when there is none.
-- The layout numbers the screen draws with ([config.list_panel] of VRFW's options.toml): a panel whose layout lacks
-- one is not shown (a draw with it would stop half way and leave the screen without input).
local LAYOUT_NUMBERS = {"centre_x", "centre_y", "pad", "row_w", "row_h", "row_gap", "text_dx", "text_scale",
  "tick_dx", "tick_w", "tick_h", "marker_w", "marker_h", "marker_gap", "edge", "dim", "side_x", "side_dim", "slant", "strip_w",
  "focus_edge", "value_w", "arrow_w", "arrow_h", "header_h", "header_line", "header_line_alpha", "title_h", "title_pad", "title_cut",
  "help_pad", "priority_dim", "priority_panel", "priority_plate", "priority_strip", "priority_row", "priority_part", "priority_text",
  "screen_w", "screen_h", "text_node_x", "header_dx", "note_dx", "note_w", "help_gap", "help_line_h", "help_lines",
  "help_scale", "locked_alpha", "restart_side", "restart_gap", "text_box_w", "text_box_margin", "char_w"}

-- The names of LAYOUT_NUMBERS that `layout` lacks (or holds as something other than a number), comma separated; nil
-- when it has them all.
local function MissingLayout(layout)
  local missing = {}
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(layout[key]) ~= "number" then
      missing[#missing + 1] = key
    end
  end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

local function Load()
  local head = VRFW.host.command(VRFW.commands.VRFW_LIST_PANEL, 0)
  if type(head) ~= "table" or type(head.layout) ~= "table" or (tonumber(head.count) or 0) <= 0 then
    return false
  end
  local missing = MissingLayout(head.layout)
  if missing ~= nil then
    Log("open: [config.list_panel] lacks the number(s)", missing, ": closing")
    return false
  end
  S.head, S.rows = head, {}
  for i = 1, head.count do
    local row = VRFW.host.command(VRFW.commands.VRFW_LIST_PANEL, i)
    S.rows[i] = type(row) == "table" and row
      or {label = "", header = false, ticked = false, note = "", option = ""}
  end
  S.sel = head.focus
  return true
end

-- The settings rows of the option rows, read once at the opening (VRFW.option_rows: the Mods screen's rows in the
-- game's language); an option row whose key no listed row has stays a plain row (logged).
local function LoadOptions()
  S.opts, S.help, S.restart = {}, false, false
  S.widths, S.help_lines, S.help_rows = {}, {}, nil
  local wanted = {}
  for i, row in ipairs(S.rows) do
    if type(row.option) == "string" and row.option ~= "" and row.header ~= true then wanted[row.option] = i end
  end
  if next(wanted) == nil then
    return
  end
  S.lang = VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE) or 1
  for _, r in ipairs(VRFW.option_rows.list(S.lang)) do
    local i = wanted[r.key]
    if i ~= nil then
      S.opts[i], wanted[r.key] = r, nil
      S.restart = S.restart or r.restart == true
    end
  end
  for key in pairs(wanted) do
    Log("open: option row", key, "is no listed settings row: shown without a value")
  end
  S.help = next(S.opts) ~= nil
end

-- True when row `i` exists and takes the focus (a group's header row never does).
local function Pickable(i)
  return S.rows[i] ~= nil and S.rows[i].header ~= true
end

-- The first row from `i` on, `step` rows at a time (1 down, -1 up), that takes the focus; nil when none does.
local function PickableFrom(i, step)
  while S.rows[i] ~= nil do
    if Pickable(i) then
      return i
    end
    i = i + step
  end
  return nil
end

-- The height of row `i`: a group's title is lower than a row.
local function RowHeight(i)
  local L = S.head.layout
  return S.rows[i].header == true and L.header_h or L.row_h
end

-- The panel's box: its left top corner and size, the rows' left edge, the middle of each row and of the help's first line.
-- With option rows the help block (help_gap, then the help's lines help_line_h apart, plus the «applies» line when a
-- row waits for a restart) sits under the rows; the box grows by as many lines as the longest help takes.
local function Box()
  local L = S.head.layout
  local rows_h, middles = 0, {}
  for i = 1, #S.rows do
    local h = RowHeight(i)
    rows_h = rows_h + (i > 1 and L.row_gap or 0)
    middles[i] = rows_h + h / 2
    rows_h = rows_h + h
  end
  local lines_h = S.help and (S.help_rows + (S.restart and 1 or 0)) * L.help_line_h or 0
  local help_h = S.help and (L.help_gap + lines_h + 2 * L.help_pad) or 0
  local w, h = L.row_w + 2 * L.pad, rows_h + help_h + 2 * L.pad
  local x, y = L.centre_x - w / 2, L.centre_y - h / 2
  for i, middle in ipairs(middles) do
    middles[i] = y + L.pad + middle
  end
  local help_top = y + L.pad + rows_h + L.help_gap
  return {x = x, y = y, w = w, h = h, left = x + L.pad, rows = middles, help_top = help_top,
    help_h = lines_h + 2 * L.help_pad, help = help_top + L.help_pad + L.help_line_h / 2}
end

-- Option row `i`'s value text and whether it can change now (a row whose enabled_if is not met, or whose parent is
-- off, shows its value and stays as it is).
local function OptionValue(i)
  local r = S.opts[i]
  local v, live = VRFW.option_rows.value(r)
  if v == nil then
    return "", false
  end
  return (VRFW.option_rows.text(r, v)), live
end

-- The width at text scale 1 of one piece of help text (a word or a character), as the game measures it on the text
-- pool's last instance (the help draws last, so no line of this drawing is on it yet), kept for the opening; its units
-- times char_w when the game does not measure it. Only pieces are measured: the game answers a text wider than the
-- node's box with the width of the lines it breaks it into.
local function HelpPieceWidth(text)
  local w = S.widths[text]
  if w == nil then
    local N = S.names
    local idx = math.max(0, VRFW.host.layers.count(N.text) - 1)
    Kit.scale(N.text, idx, 1, 1)
    w = VRFW.text_fold.measure(N.text, idx, N.text_on, text) or VRFW.text_fold.units(text) * S.head.layout.char_w
    S.widths[text] = w
  end
  return w
end

-- The help's text scale (help_scale times text_scale) and the width it may take at text scale 1: the rows' width less
-- the header margin on both sides.
local function HelpRoom()
  local L = S.head.layout
  local size = L.text_scale * L.help_scale
  return size, (L.row_w - 2 * L.header_dx) / size
end

-- Option row `i`'s help in measured lines across the box (VRFW.text_fold.measured_lines): each line runs of at most
-- one text node's box (text_box_w less text_box_margin: the node breaks a wider run again), drawn side by side.
local function HelpOf(i)
  local lines = S.help_lines[i]
  if lines == nil then
    local L = S.head.layout
    local _, room = HelpRoom()
    local space = math.max(1, HelpPieceWidth("x x") - HelpPieceWidth("xx"))
    lines = VRFW.text_fold.measured_lines(VRFW.option_rows.help(S.opts[i]), room,
      {width = HelpPieceWidth, space = space, box = L.text_box_w - L.text_box_margin})
    S.help_lines[i] = lines
  end
  return lines
end

-- The lines the help block keeps room for, worked out at the first drawing: the longest help's, at most help_lines
-- (a longer help shows its first help_lines lines).
local function HelpRows()
  if S.help_rows == nil then
    local most = 0
    for i in pairs(S.opts) do
      most = math.max(most, #HelpOf(i))
    end
    S.help_rows = math.min(most, S.head.layout.help_lines)
  end
  return S.help_rows
end

-- Draws the focused option row's help: its lines from y, help_line_h apart, from x, each line's runs side by side.
local function DrawHelp(x, y)
  if S.opts[S.sel] == nil then
    return
  end
  local L = S.head.layout
  local size = HelpRoom()
  local space = math.max(1, HelpPieceWidth("x x") - HelpPieceWidth("xx"))
  for k, line in ipairs(HelpOf(S.sel)) do
    if k > S.help_rows then
      return
    end
    local rx = x
    for _, run in ipairs(line.runs) do
      if run.space then
        rx = rx + space * size
      end
      Base.line(run.text, rx, y + (k - 1) * L.help_line_h, L.help_scale, ROLE.ink)
      rx = rx + run.w * size
    end
  end
end

-- The focused option row's restart line, the Mods screen's («Se aplica: al reiniciar», yellow while its change waits
-- for the restart); nil for a row that applies at once.
local function RestartLine()
  local r = S.opts[S.sel]
  if r == nil or r.restart ~= true then
    return nil
  end
  local texts = VRFW.option_rows.RESTART_TEXT
  local pending = VRFW.option_rows.pending(r, (VRFW.option_rows.value(r)))
  return "[CWG]" .. VRFW.option_rows.screen_text(texts.head, S.lang) .. ":[C]  " .. (pending and "[CY]" or "[CB]")
    .. VRFW.option_rows.screen_text(texts.value, S.lang) .. "[C]"
end

-- The width of `text` at the panel's text size, as the game measures it (counted from its characters until it can).
-- Measured on the text pool's last line: call it before a drawing's lines.
local function TextWidth(text)
  local L = S.head.layout
  return Base.width(text) or VRFW.text_fold.units(text) * L.char_w * L.text_scale
end

-- A box w x h with slanted ends (`slant` px of lean, the shape of the game's list rows), its left edge at x and its
-- middle at y: a plain square between the plain atlas's cut end and the same end turned half round.
local function Slanted(role, x, y, w, h, priority, alpha)
  local lean = S.head.layout.slant
  Base.shape("wedge", role, x + lean / 2, y, -lean, -h, priority, alpha)
  if w > 2 * lean then
    Base.shape("square", role, x + w / 2, y, w - 2 * lean, h, priority, alpha)
  end
  Base.shape("wedge", role, x + w - lean / 2, y, lean, h, priority, alpha)
end

-- The colour of the strip at a row's left: on / off for an option row (off = the first of its values), none for the
-- others and for one that cannot change now.
local function StripRole(i)
  local r = S.opts[i]
  if r == nil then
    return nil
  end
  local v, live = VRFW.option_rows.value(r)
  if v == nil or not live then
    return nil
  end
  local _, position = VRFW.option_rows.text(r, v)
  return (position or v) == 0 and ROLE.off or ROLE.on
end

-- The middle of the value column of the option rows, `left` being the rows' left edge.
local function ValueMiddle(left)
  local L = S.head.layout
  return left + L.row_w - L.note_dx - L.value_w / 2
end

-- The title plate on the panel's top edge (a panel with a title), `width` = its text's.
local function DrawTitle(box, width)
  local L = S.head.layout
  local w, y = width + 2 * L.title_pad, box.y - L.title_h / 2
  Base.shape("square", ROLE.title, box.x + w / 2, y, w, L.title_h, L.priority_plate)
  Base.shape("wedge", ROLE.title, box.x + w + L.title_cut / 2, y, L.title_cut, L.title_h, L.priority_plate)
  Base.line(S.head.title, box.x + L.title_pad, y, 1, ROLE.title_ink)
end

-- Option row `i`'s value (`value` = its text, width and whether it can change), between its two arrows.
local function DrawValue(i, y, value, left)
  local L = S.head.layout
  local middle = ValueMiddle(left)
  local ink = StripRole(i) == ROLE.on and ROLE.ink or ROLE.ink_off
  Base.line(value.text, middle - value.width / 2, y, 1, ink)
  if value.live then
    local arrow = i == S.sel and ROLE.cursor or ROLE.ink_off
    Base.shape("arrow_l", arrow, middle - L.value_w / 2, y, L.arrow_w, L.arrow_h, L.priority_part)
    Base.shape("arrow_r", arrow, middle + L.value_w / 2, y, L.arrow_w, L.arrow_h, L.priority_part)
  end
  local r = S.opts[i]
  if S.mark ~= nil and VRFW.option_rows.pending(r, (VRFW.option_rows.value(r))) then
    Base.plate("restart", middle - (L.value_w + L.arrow_w + L.restart_side) / 2 - L.restart_gap, y, L.restart_side,
      L.restart_side, L.priority_part)
  end
end

-- Row `i`, no group's title: its plate, strip, tick, focus frame, text and note or value; keeps its pointer box.
local function DrawRow(i, y, value, left)
  local L, row = S.head.layout, S.rows[i]
  local focused = i == S.sel
  if focused then
    local e = L.focus_edge
    Slanted(ROLE.focus, left - e, y, L.row_w + 2 * e, L.row_h + 2 * e, L.priority_plate)
    Base.shape("arrow_r", ROLE.cursor, left - L.marker_gap - L.marker_w / 2, y, L.marker_w, L.marker_h, L.priority_part)
  end
  local strip = StripRole(i)
  if strip ~= nil then
    Slanted(strip, left, y, 2 * L.slant, L.row_h, L.priority_strip)
  end
  local cut = strip ~= nil and L.strip_w or 0
  Slanted(focused and ROLE.row_focus or ROLE.row, left + cut, y, L.row_w - cut, L.row_h, L.priority_row,
    (value == nil or value.live) and 1 or L.locked_alpha)
  if i == S.head.marked or row.ticked == true then
    Base.plate("tick", left + L.tick_dx, y, L.tick_w, L.tick_h, L.priority_part)
  end
  Base.line(tostring(row.label or ""), left + L.text_dx, y, 1, ROLE.ink)
  if value ~= nil then
    DrawValue(i, y, value, left)
  elseif type(row.note) == "string" and row.note ~= "" then
    Base.line(row.note, left + L.row_w - L.note_dx - L.note_w, y, 1, ROLE.ink)
  end
  S.zones[i] = {x = left + L.row_w / 2, y = y, hw = L.row_w / 2, hh = L.row_h / 2}
end

-- A group's title and the thin line from it to the rows' right edge.
local function DrawHeader(i, y, width, left)
  local L = S.head.layout
  Base.line(tostring(S.rows[i].label or ""), left + L.header_dx, y, 1, ROLE.section)
  local x, right = left + L.header_dx + width + L.header_dx, left + L.row_w
  if x < right then
    Base.shape("square", ROLE.section, (x + right) / 2, y, right - x, L.header_line, L.priority_plate, L.header_line_alpha)
  end
end

local function DrawNow()
  local L = S.head.layout
  -- every width is measured before this drawing's lines take the text pool
  if S.help then
    HelpRows()
  end
  local title = type(S.head.title) == "string" and S.head.title or ""
  local title_w = title ~= "" and TextWidth(title) or 0
  local header_w, values = {}, {}
  for i, row in ipairs(S.rows) do
    if row.header == true then
      header_w[i] = TextWidth(tostring(row.label or ""))
    elseif S.opts[i] ~= nil then
      local text, live = OptionValue(i)
      values[i] = {text = text, live = live, width = text ~= "" and TextWidth(text) or 0}
    end
  end
  Base.begin()
  S.zones = {}
  local box = Box()
  local cover_w, cover_h = VRFW.screen_space.cover()
  Base.shape("square", SHADE, L.screen_w / 2, L.screen_h / 2, cover_w, cover_h, L.priority_dim, L.dim)
  if L.side_dim > 0 then
    local right = (L.screen_w + cover_w) / 2
    Base.shape("square", SHADE, (L.side_x + right) / 2, L.screen_h / 2, right - L.side_x, cover_h, L.priority_dim, L.side_dim)
  end
  Base.shape("square", ROLE.window, box.x + box.w / 2, box.y + box.h / 2, box.w, box.h, L.priority_panel)
  Base.shape("square", ROLE.line, box.x + box.w / 2, box.y + L.edge / 2, box.w, L.edge, L.priority_plate)
  if title ~= "" then
    DrawTitle(box, title_w)
  end
  for i, row in ipairs(S.rows) do
    if row.header == true then
      DrawHeader(i, box.rows[i], header_w[i], box.left)
    else
      DrawRow(i, box.rows[i], values[i], box.left)
    end
  end
  if S.help then
    Base.shape("square", ROLE.help, box.left + L.row_w / 2, box.help_top + box.help_h / 2, L.row_w, box.help_h,
      L.priority_plate)
    DrawHelp(box.left + L.header_dx, box.help)
  end
  local restart = S.help and RestartLine() or nil
  if restart ~= nil then
    Base.line(restart, box.left + L.header_dx, box.help + S.help_rows * L.help_line_h, L.help_scale)
  end
  Base.finish()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.guide_line, 0, false)
end

-- Draws the panel; a draw that fails is logged and closes the screen on the next frame (Step), so a fault never
-- leaves the panel on screen without input.
local function Draw()
  Base.safe_draw(DrawNow, Log, function() S.ready, S.lost = false, true end)
end

-- The footer: the game's button guide with only Accept; Back is the game's return arrow guide.
local function UpdateButtonGuide()
  local N, L = S.names, S.head.layout
  Menu(VRFW.commands.GUIDE_TEXTS, N.menu, N.button_guide, {VRFW.menu_keys.TEXT_ACCEPT}, {VRFW.menu_keys.GLYPH_ENTER},
    {L.guide_offset}, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, N.menu, N.button_guide, {N.enter})
end

local function Select(i)
  if not Pickable(i) or i == S.sel then
    return
  end
  S.sel = i
  Sound(S.names.sound_move)
  Draw()
end

local function Leave(pick)
  S.ready = false
  S.closing = pick
end

-- Steps option row `i`'s value in direction `dir` (±1) and stores it as the Mods screen does (VRFW.option_rows.commit:
-- a row with a confirm question asks it first); the panel stays up and shows the new value.
local function Change(i, dir)
  local r = S.opts[i]
  local v, live = VRFW.option_rows.value(r)
  local n = (v ~= nil and live) and VRFW.option_rows.step(r, v, dir) or nil
  if n == nil or n == v then
    Sound(S.names.sound_refused)
    return
  end
  local function Commit()
    local ok = VRFW.option_rows.commit(r, n, VRFW.question.ask)
    Sound(ok and S.names.sound_move or S.names.sound_refused)
    Log("option", r.key, ok and "set to" or "not set to", n)
    Draw()
  end
  if VRFW.option_rows.confirm(r) ~= nil then
    Base.start_task(Commit)
  else
    Commit()
  end
end

-- Accept on the focused row: an option row steps its value (`dir` -1 = back, a click on its left arrow).
local function Decide(dir)
  if S.opts[S.sel] ~= nil then
    Change(S.sel, dir or 1)
    return
  end
  Sound(S.names.sound_pick)
  Log("pick", S.sel)
  Leave(S.sel)
end

local function Back()
  Sound(S.names.sound_back)
  Log("back")
  Leave(0)
end

local function CloseNow()
  local N, pick = S.names, S.closing
  S.closing = nil
  Base.release()
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, pick)
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, pick", pick)
end

-- A screen opened with no panel set closes itself at once (its name from the same [config.list_panel] row).
local function CloseLost()
  S.lost = false
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(VRFW.host.config("VRFW", "list_panel.menu", "string")))
end

-- The step a click on the focused option row asks: back on the left half of its value column, else forward.
local function ClickStep()
  local L = S.head.layout
  local middle = ValueMiddle(L.centre_x - L.row_w / 2)
  local x = Ptr.x
  return x ~= nil and x < middle and x >= middle - (L.value_w + L.arrow_w) / 2 and -1 or 1
end

-- One frame of the pointer: hovering a row focuses it, a click picks it.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if not S.ready or Base.busy() then
    return
  end
  if type(ev.hover) == "number" then
    Select(ev.hover)
  end
  if type(ev.click) == "number" and Pickable(ev.click) then
    Kit.key_reported("ENTER")
    Select(ev.click)
    Decide(ClickStep())
  elseif type(ev.wheel) == "number" then
    local step = ev.wheel < 0 and -1 or 1
    Select(PickableFrom(S.sel + step, step) or S.sel)
  end
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer).
-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is open.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

function OnInit()
  Log = VRFW.logger.new("list_panel")
  S.ready, S.closing, S.zones = false, nil, {}
  if not Load() then
    Log("open: no panel set: closing")
    S.names, S.lost = nil, true
    return
  end
  S.sel = PickableFrom(S.sel, 1) or PickableFrom(S.sel, -1) or S.sel
  LoadOptions()
  Base = VRFW.list_screen.new({plate = "vrfw_list_panel_plate", text = "vrfw_list_panel_text"})
  S.names = Names()
  if Kit ~= nil then
    Kit.reset()           -- an earlier opening's item icon paints go with its kit
  end
  -- the screen's art, plus the settings rows' restart mark when a row may show it (a copy: the declared art is shared)
  local art = {}
  for role, a in pairs(VRFW.screen_art.get(S.head.name)) do
    art[role] = a
  end
  S.mark = S.restart and VRFW.option_rows.restart_mark() or nil
  art.restart = S.mark
  Kit = VRFW.screen_kit.new({log = Log, art = art, fallback = FALLBACK, fallback_any = FALLBACK_ANY,
    redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, path in ipairs(VRFW.screen_art.atlases(S.head.name)) do
    Kit.texture(path)
  end
  if S.mark ~= nil then
    Kit.texture(S.mark.atlas)
  end
  Base.start(Kit, S.head.layout)
  VRFW.param.clear(S.names.result)
  Log("open", #S.rows, "row(s), focus", S.sel, "marked", S.head.marked)
end

function OnSetupLayer(layer, idx)
  local N = S.names
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.header then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    local why = Base.open_pools()
    if why ~= nil then
      Log("open:", why, ": closing")
      S.lost = true
    end
  elseif Base.setup_layer(layer, idx) then
    return
  elseif layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  elseif layer == N.button_guide then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(layer, idx)
  local N = S.names
  if N == nil then
    return
  end
  Kit.forget()
  if Base.is_anchor_open(layer, idx) then
    Base.open_anchor()
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    UpdateButtonGuide()
    Draw()
    Base.ready(Ptr)
    S.ready = true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept on the focused row (a pointer click is handled by PollPointer).
local function Accept()
  if not S.ready or Base.busy() then
    return
  end
  Kit.key_reported("ENTER")
  if not Ptr.owns() then
    Decide()
  end
end

function OnDecideFocus()
  Accept()
end

function OnEnter(layer)
  local N = S.names
  if N ~= nil and Base.is_footer(layer) then
    return 1
  end
  Accept()
end

function OnFunction(a1, a2)
  local N = S.names
  if N == nil or not S.ready or Base.busy() then
    return 1
  end
  local id = (a1 == N.up or a1 == N.down or a1 == N.left or a1 == N.right) and a1 or a2
  if id == N.up then
    Ptr.key_step()
    Select(PickableFrom(S.sel - 1, -1) or S.sel)
  elseif id == N.down then
    Ptr.key_step()
    Select(PickableFrom(S.sel + 1, 1) or S.sel)
  elseif (id == N.left or id == N.right) and S.opts[S.sel] ~= nil then
    Change(S.sel, id == N.left and -1 or 1)
  end
  return 1
end

function OnBack()
  if S.ready and not Base.busy() then
    Back()
  end
  return 1
end

function Step()
  if S.lost then
    CloseLost()
    return
  end
  if S.closing ~= nil then
    CloseNow()
    return
  end
  if not S.ready then
    return
  end
  if Base.busy() then
    Base.step_task(Log, Ptr)
    return
  end
  PollPointer()
end
