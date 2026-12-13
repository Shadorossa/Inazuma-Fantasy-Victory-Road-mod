-- vrfw_list_panel_menu: the list panel screen (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/list_panel/menu.toml;
-- docs/framework/list-panel.md). A small centred panel of the rows the opening menu set (VRFW.list_panel.show,
-- Features/MenuEngine/Scripts/list_panel.lua), the marked row ticked; Up / Down move, Accept picks, Back leaves with no pick. Rows in groups: a header row is a group's title (no plate, never
-- focused nor picked), a ticked row carries a tick of its own and a note is a text at a row's right (a count). An option
-- row (the quick settings panel, VRFW.quick_settings) shows a settings row's value at its right and changes it in place
-- with Accept / Left / Right through VRFW.option_rows (the Mods screen's reader), the focused one's help under the rows.
-- Layout, sounds and names: VRFW's options.toml [config.list_panel] (and the layout table the panel names); pictures:
-- the screen art roles of the screen the header names.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The plain shape and tint of each picture role no mod declares (docs/framework/screen-art.md).
local FALLBACK = {
  dim = {"square", {0, 0, 0}},
  edge = {"square", {0.35, 0.38, 0.42}},
  panel = {"square", {0.12, 0.13, 0.16}},
  row = {"square", {0.16, 0.13, 0.08}},
  row_focus = {"square", {0.78, 0.58, 0.22}},
  tick = {"circle", {1, 0.86, 0.35}},
  marker = {"arrow_r", {0.24, 0.9, 0.47}},
}
local FALLBACK_ANY = {"square", {1, 1, 1}}

local S = {
  names = nil,             -- the layer, node, command and key hashes, made in OnInit
  head = nil,              -- the panel's header { focus, marked, count, layout }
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
  "tick_dx", "tick_w", "tick_h", "marker_w", "marker_h", "marker_gap", "edge", "dim", "priority_dim", "priority_panel", "priority_row", "priority_part", "priority_text",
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

-- The panel's box: its centre, its size and the rows' left edge and first row's middle.
-- With option rows the help block (help_gap, then the help's lines help_line_h apart, plus the «applies» line when a
-- row waits for a restart) sits under the rows; the box grows by as many lines as the longest help takes.
local function Box()
  local L, n = S.head.layout, #S.rows
  local rows_h = n * L.row_h + (n - 1) * L.row_gap
  local help_h = S.help and (L.help_gap + (S.help_rows + (S.restart and 1 or 0)) * L.help_line_h) or 0
  local w, h = L.row_w + 2 * L.pad, rows_h + help_h + 2 * L.pad
  local top = L.centre_y - (rows_h + help_h) / 2
  return {w = w, h = h, left = L.centre_x - w / 2 + L.pad, first = top + L.row_h / 2,
    help = top + rows_h + L.help_gap + L.help_line_h / 2}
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
      Base.line(run.text, rx, y + (k - 1) * L.help_line_h, L.help_scale)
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

local function DrawNow()
  local L = S.head.layout
  if S.help then
    HelpRows()            -- measured before this drawing's lines take the text pool
  end
  Base.begin()
  S.zones = {}
  local box = Box()
  Base.plate("dim", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Base.plate("edge", L.centre_x, L.centre_y, box.w + 2 * L.edge, box.h + 2 * L.edge, L.priority_panel)
  Base.plate("panel", L.centre_x, L.centre_y, box.w, box.h, L.priority_panel)
  for i, row in ipairs(S.rows) do
    local y = box.first + (i - 1) * (L.row_h + L.row_gap)
    local note, live = row.note, true
    if S.opts[i] ~= nil then
      note, live = OptionValue(i)
    end
    if row.header == true then
      Base.line(tostring(row.label or ""), box.left + L.header_dx, y)
    else
      Base.plate(i == S.sel and "row_focus" or "row", box.left + L.row_w / 2, y, L.row_w, L.row_h, L.priority_row,
        live and 1 or L.locked_alpha)
    end
    if row.header ~= true and (i == S.head.marked or row.ticked == true) then
      Base.plate("tick", box.left + L.tick_dx, y, L.tick_w, L.tick_h, L.priority_part)
    end
    if i == S.sel then
      Base.plate("marker", box.left - L.marker_gap - L.marker_w / 2, y, L.marker_w, L.marker_h, L.priority_part)
    end
    if row.header ~= true then
      Base.line(tostring(row.label or ""), box.left + L.text_dx, y)
    end
    local note_x = box.left + L.row_w - L.note_dx - L.note_w
    if row.header ~= true and type(note) == "string" and note ~= "" then
      Base.line(note, note_x, y)
    end
    local r = S.opts[i]
    if S.mark ~= nil and r ~= nil and VRFW.option_rows.pending(r, (VRFW.option_rows.value(r))) then
      Base.plate("restart", note_x - L.restart_gap - L.restart_side / 2, y, L.restart_side, L.restart_side, L.priority_part)
    end
    if row.header ~= true then
      S.zones[i] = {x = box.left + L.row_w / 2, y = y, hw = L.row_w / 2, hh = L.row_h / 2}
    end
  end
  if S.help then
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
    S.task = coroutine.create(Commit)
  else
    Commit()
  end
end

local function Decide()
  if S.opts[S.sel] ~= nil then
    Change(S.sel, 1)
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

-- One frame of the pointer: hovering a row focuses it, a click picks it.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if not S.ready or S.task ~= nil then
    return
  end
  if type(ev.hover) == "number" then
    Select(ev.hover)
  end
  if type(ev.click) == "number" and Pickable(ev.click) then
    Kit.key_reported("ENTER")
    Select(ev.click)
    Decide()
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
  S.ready, S.closing, S.zones, S.task = false, nil, {}, nil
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
  if not S.ready or S.task ~= nil then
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
  if N == nil or not S.ready or S.task ~= nil then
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
  if S.ready and S.task == nil then
    Back()
  end
  return 1
end

-- One frame of a change waiting for its confirm question (the window's own coroutine steps).
local function TaskStep()
  local ok, why = coroutine.resume(S.task)
  if not ok then
    Log("option change failed:", tostring(why))
  end
  if not ok or coroutine.status(S.task) == "dead" then
    S.task = nil
    Ptr.reset()              -- a button still held from the window is no click
  end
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
  if S.task ~= nil then
    TaskStep()
    return
  end
  PollPointer()
end
