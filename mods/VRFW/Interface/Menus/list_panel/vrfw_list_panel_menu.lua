-- vrfw_list_panel_menu: the list panel screen (its [[VRFW.MenuScreen]] in Interface/Menus/list_panel/menu.toml;
-- docs/framework/list-panel.md). A small centred panel of the rows the opening menu set (VRFW.list_panel.show,
-- Interface/MenuEngine/Scripts/list_panel.lua), the marked row ticked; Up / Down move, Accept picks, Back leaves with no pick. Rows in groups: a header row is a group's title (no plate, never
-- focused nor picked), a ticked row carries a tick of its own and a note is a text at a row's right (a count). Layout,
-- sounds and names: VRFW's options.toml [config.list_panel]; pictures: the screen art roles of the screen the header
-- names.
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
  rows = {},               -- the rows { label, header, ticked, note }
  sel = 1,                 -- the focused row
  zones = {},              -- row -> { x, y, hw, hh }: the pointer boxes of the last drawing
  used = {plate = 0, text = 0, plate_was = 0, text_was = 0},
  ready = false,
  closing = nil,           -- the pick to leave with, once decided (0 = Back)
  lost = false,            -- opened with no panel set: it closes at its first step
}
local Kit, Ptr, Log = nil, nil, nil

-- Every hash the screen sends, from its names.
local function Names()
  local crc = VRFW.crc32
  local L = S.head.layout
  local mesh = {}
  local line = VRFW.screen_kit.TEXT_LINE   -- the save list item's text nodes and row meshes
  for i, name in ipairs(line.ROW_MESHES) do
    mesh[i] = crc(name)
  end
  return {
    menu = crc(L.menu), result = crc(L.result),
    anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"),
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), button = crc("mainmenu01_07_button_guide"),
    back_arrow = crc("mainmenu01_10_return_arrow_button_guide"), background = crc("mainmenu90_00_background"),
    plate = crc("vrfw_list_panel_plate"), text = crc("vrfw_list_panel_text"),
    text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = mesh,
    up = crc("VRFW.list_panel_up"), down = crc("VRFW.list_panel_down"), enter = crc("CMD_ENTER"),
    sound_move = crc(L.sound_move), sound_pick = crc(L.sound_pick), sound_back = crc(L.sound_back),
  }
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
  "tick_dx", "tick_w", "tick_h", "marker_w", "marker_h", "marker_gap", "edge", "dim", "priority_dim", "priority_panel", "priority_row", "priority_part", "priority_text", "plate_pool", "text_pool",
  "screen_w", "screen_h", "text_node_x", "header_dx", "note_dx", "note_w"}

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
      or {label = "", header = false, ticked = false, note = ""}
  end
  S.sel = head.focus
  return true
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

-- Draws the next plate of the pool: picture role `role` centred on (x, y), w x h, at draw priority `priority`.
local function Plate(role, x, y, w, h, priority, alpha)
  local N = S.names
  local idx = S.used.plate
  if idx >= S.head.layout.plate_pool then
    return
  end
  S.used.plate = idx + 1
  Kit.art_quad(N.plate, idx, role, x, y, w, h)
  Kit.set(N.plate, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.plate, idx, priority, true)
  Kit.set(N.plate, idx, "a", VRFW.screen_kit.C.ALPHA, N.plate, idx, 0, alpha or 1)
end

-- Draws the next text line of the pool, its left edge at x and its middle at y.
local function Line(text, x, y)
  local N, L = S.names, S.head.layout
  local idx = S.used.text
  if idx >= L.text_pool then
    return
  end
  S.used.text = idx + 1
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, L.text_scale, L.text_scale)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, N.text_on, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, true, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, false, idx)
  Kit.set(N.text, idx, "prio", VRFW.screen_kit.C.SET_PRIO, N.text, idx, L.priority_text, true)
  Kit.place(N.text, idx, x - L.text_node_x * L.text_scale, y)
end

-- Hides the pool instances the last drawing used and this one did not.
local function HideRest()
  local N, U = S.names, S.used
  for i = U.plate, U.plate_was - 1 do
    Kit.hide_off_screen(N.plate, i)
  end
  for i = U.text, U.text_was - 1 do
    Kit.hide_off_screen(N.text, i)
  end
  U.plate_was, U.text_was = U.plate, U.text
end

-- The panel's box: its centre, its size and the rows' left edge and first row's middle.
local function Box()
  local L, n = S.head.layout, #S.rows
  local rows_h = n * L.row_h + (n - 1) * L.row_gap
  local w, h = L.row_w + 2 * L.pad, rows_h + 2 * L.pad
  return {w = w, h = h, left = L.centre_x - w / 2 + L.pad, first = L.centre_y - rows_h / 2 + L.row_h / 2}
end

local function DrawNow()
  local L = S.head.layout
  Kit.begin()
  S.used.plate, S.used.text, S.zones = 0, 0, {}
  local box = Box()
  Plate("dim", L.screen_w / 2, L.screen_h / 2, L.screen_w, L.screen_h, L.priority_dim, L.dim)
  Plate("edge", L.centre_x, L.centre_y, box.w + 2 * L.edge, box.h + 2 * L.edge, L.priority_panel)
  Plate("panel", L.centre_x, L.centre_y, box.w, box.h, L.priority_panel)
  for i, row in ipairs(S.rows) do
    local y = box.first + (i - 1) * (L.row_h + L.row_gap)
    if row.header == true then
      Line(tostring(row.label or ""), box.left + L.header_dx, y)
    else
      Plate(i == S.sel and "row_focus" or "row", box.left + L.row_w / 2, y, L.row_w, L.row_h, L.priority_row)
    end
    if row.header ~= true and (i == S.head.marked or row.ticked == true) then
      Plate("tick", box.left + L.tick_dx, y, L.tick_w, L.tick_h, L.priority_part)
    end
    if i == S.sel then
      Plate("marker", box.left - L.marker_gap - L.marker_w / 2, y, L.marker_w, L.marker_h, L.priority_part)
    end
    if row.header ~= true then
      Line(tostring(row.label or ""), box.left + L.text_dx, y)
    end
    if row.header ~= true and type(row.note) == "string" and row.note ~= "" then
      Line(row.note, box.left + L.row_w - L.note_dx - L.note_w, y)
    end
    if row.header ~= true then
      S.zones[i] = {x = box.left + L.row_w / 2, y = y, hw = L.row_w / 2, hh = L.row_h / 2}
    end
  end
  HideRest()
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.cursor, 0, false)
  Menu(VRFW.commands.SET_LAYER_VISIBLE, S.names.guide_line, 0, false)
end

-- Draws the panel; a draw that fails is logged and closes the screen on the next frame (Step), so a fault never
-- leaves the panel on screen without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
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

local function Decide()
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
  Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, pick)
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, pick", pick)
end

-- A screen opened with no panel set closes itself at once (its name from the same [config.list_panel] row).
local function CloseLost()
  S.lost = false
  local name = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "list_panel.menu")
  if type(name) == "string" then
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(name))
  end
end

-- One frame of the pointer: hovering a row focuses it, a click picks it.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if not S.ready then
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

local function OpenPools()
  local N, L = S.names, S.head.layout
  for i = 0, L.plate_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.plate, i)
  end
  for i = 0, L.text_pool - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
  end
end

-- A text line of the pool, or the input anchor: no text, no row look, no cursor trace.
local function BlankListItem(layer, idx)
  local N = S.names
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
  for _, mesh in ipairs(N.row_meshes) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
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
  S.names = Names()
  if Kit ~= nil then
    Kit.reset()           -- an earlier opening's item icon paints go with its kit
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(S.head.name), fallback = FALLBACK,
    fallback_any = FALLBACK_ANY, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  for _, path in ipairs(VRFW.screen_art.atlases(S.head.name)) do
    Kit.texture(path)
  end
  S.used = {plate = 0, text = 0, plate_was = S.head.layout.plate_pool, text_was = S.head.layout.text_pool}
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
    OpenPools()
  elseif layer == N.anchor or layer == N.text then
    BlankListItem(layer, idx)
    Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
    if layer == N.text then
      Kit.hide_off_screen(layer, idx)
    end
  elseif layer == N.plate then
    Kit.hide_off_screen(layer, idx)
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
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.background, 0, false)
    Menu(VRFW.commands.SET_LAYER_VISIBLE, N.header, 0, false)
    UpdateButtonGuide()
    Draw()
    Ptr.reset()
    Menu(VRFW.commands.SET_ENABLE_FREE_CURSOR_FOR_VIRTUAL_MOUSE, true, false, true)
    S.ready = true
  elseif layer == N.header or layer == N.background or layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- Accept on the focused row (a pointer click is handled by PollPointer).
local function Accept()
  if not S.ready then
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
  if N ~= nil and (layer == N.button or layer == N.back_arrow) then
    return 1
  end
  Accept()
end

function OnFunction(a1, a2)
  local N = S.names
  if N == nil or not S.ready then
    return 1
  end
  local id = (a1 == N.up or a1 == N.down) and a1 or a2
  if id == N.up then
    Ptr.key_step()
    Select(PickableFrom(S.sel - 1, -1) or S.sel)
  elseif id == N.down then
    Ptr.key_step()
    Select(PickableFrom(S.sel + 1, 1) or S.sel)
  end
  return 1
end

function OnBack()
  if S.ready then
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
  PollPointer()
end
