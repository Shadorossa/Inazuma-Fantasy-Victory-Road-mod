-- vrfw_card_skin_menu: the card skin screen (its [[VRFW.MenuScreen]] in Features/MenuEngine/Menus/card_skin/menu.toml;
-- docs/framework/card-skins.md «The skin screen»). The looks of the owned card the opening menu names
-- (VRFW.card_skin_menu.open, Features/CharacterBank/Patches/all/094_card_skin_menu.lua), built from the game's own pieces so
-- it follows the interface theme: the game's black backdrop over the menu below, the header («Card look  n / total»),
-- the player's big card in the look under the cursor on top, centred, with the worn line under it, then one game list
-- row per look in a grid of [config.card_skin_menu] columns filled row by row (its rarity banner; the worn look's check
-- mark; a locked look's lock, then its token item's icon and «×n»; the row under the cursor lit as the game lights a focused list
-- row), the button guide (Equip; Back is the game's return arrow). Up / Down move a grid row, Left / Right one look,
-- Accept picks, Back leaves with no pick; the opening menu wears or unlocks the pick. The mouse (VRFW.pointer, one box
-- per look's cell): hovering a look selects it, a click selects and picks it as Accept does (a locked look too: the
-- opening menu asks to unlock it), a click on Equip picks the selected look, the right click is Back. Everything is
-- drawn at open and at each cursor move or texture arrival; the pointer is read only in frames with input news
-- (VRFW.input_news). While it is up the parent menu's header and button guide are hidden (once at open,
-- shown again once at close), so only the screen's own title and guide show. Layout, sounds and names: VRFW's
-- options.toml [config.card_skin_menu]; marks: the screen art roles of screen `card_skin_menu`.
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")

-- The screen art of the marks (Features/MenuEngine/Menus/ScreenArt/card_skin_menu.toml).
local ART = "card_skin_menu"
-- The plain shape and tint of a mark no mod declares (docs/framework/screen-art.md).
local FALLBACK = {check = {"circle", {1, 0.86, 0.35}}, lock = {"square", {0.5, 0.5, 0.5}}}
-- The quads of one row in the part layer: row i owns instances (i - 1) * PARTS + slot, so each keeps its picture. Its
-- token icon is instance i - 1 of the icon layer (an item icon quad: the plain part quads cannot show an item icon).
local PARTS, PART = 3, {banner = 0, check = 1, lock = 2}
-- The name the screen hides the parent's bars under (VRFW.menu_bars).
local COVER_OWNER = "VRFW.card_skin_menu"
local TEXT = {header = "vrfw_card_skin_header", worn = "vrfw_card_skin_worn", equip = "vrfw_card_skin_equip",
  cost = "vrfw_card_skin_cost"}

local S = {
  N = nil,                 -- the layer, node, command and key hashes, made in OnInit
  rows = {},               -- the looks (VRFW.card_skin_menu.rows): { name, banner, look, frame, worn, locked, cost, act }
  card = 0,                -- the owned card's status handle
  worn = 1,                -- the worn row
  sel = 1,                 -- the look under the cursor
  ready = false,
  closing = nil,           -- the pick to leave with, once decided (0 = Back)
  covered = nil,           -- the menus whose header and guide the screen hid while it is up (VRFW.menu_bars.hide)
  lost = false,            -- opened with no card or no layout: it closes at its first step
  zones = {},              -- the pointer boxes of the looks, by look: { x, y, hw, hh } (screen px, centre and half sizes)
  news = nil,              -- the input news version (VRFW.input_news) the pointer was last read at
}
local config = nil              -- [config.card_skin_menu] (CMND_VRFW_CARD_SKIN_MENU)
local Kit, Ptr, Log = nil, nil, nil

local function Menu(cmd, ...)
  return VRFW.host.menu_command(cmd, ...)
end

local function Sound(name)
  VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(tostring(name)))
end

-- Text key `key` with {1}, {2}... filled from the arguments.
local function Text(key, ...)
  return VRFW.text_fold.fill_template(Kit.text(VRFW.crc32(key)), ...)
end

-- The layout numbers the screen draws with: a layout that lacks one is not shown.
local LAYOUT_NUMBERS = {"columns", "grid_centre_x", "grid_y", "cell_w", "col_gap", "row_gap", "row_scale",
  "plate_left", "plate_w", "plate_h", "check_dx",
  "check_w", "check_h", "banner_dx", "banner_w", "banner_h", "locked_alpha", "lock_dx", "lock_w", "lock_h", "cost_icon",
  "cost_dx", "cost_gap", "cost_text_w", "card_x", "card_y", "card_scale", "worn_x", "worn_y", "text_scale", "text_node_x",
  "priority_row", "priority_part", "priority_text", "priority_card", "priority_backdrop", "priority_chrome",
  "backdrop_alpha", "max_rows", "guide_offset"}

-- The names of LAYOUT_NUMBERS that `layout` lacks, and of its names that are not text, comma separated; nil when it has
-- them all.
local function MissingLayout(layout)
  local missing = {}
  for _, key in ipairs(LAYOUT_NUMBERS) do
    if type(layout[key]) ~= "number" then
      missing[#missing + 1] = key
    end
  end
  if type(layout.backdrop_anime) ~= "string" then
    missing[#missing + 1] = "backdrop_anime"
  end
  if type(layout.cover_layers) ~= "table" then
    missing[#missing + 1] = "cover_layers"
  end
  return #missing > 0 and table.concat(missing, ", ") or nil
end

-- Every hash the screen sends, from its names.
local function Names()
  local crc = VRFW.crc32
  local line = VRFW.screen_kit.TEXT_LINE
  local meshes = {}
  for i, name in ipairs(line.ROW_MESHES) do
    meshes[i] = crc(name)
  end
  local cover = {}
  for i, name in ipairs(config.cover_layers) do
    cover[i] = crc(tostring(name))
  end
  return {
    menu = crc(config.menu), result = crc(config.result), card_param = crc(config.card_param),
    anchor = crc("save01_02_list_item"), header = crc("mainmenu90_01_header"), backdrop = crc("cmn02_01_blackbg"),
    backdrop_anime = crc(config.backdrop_anime), default_set = crc("Default"), cover = cover,
    guide_line = crc("mainmenu90_05_content_guide_line01"), cursor = crc("cmn05_01_cursor"),
    button_guide = crc("mainmenu01_06_base_button_guide"), button = crc("mainmenu01_07_button_guide"),
    back_arrow = crc("mainmenu01_10_return_arrow_button_guide"),
    row = crc("vrfw_card_skin_row"), part = crc("vrfw_card_skin_part"), icon = crc("vrfw_card_skin_icon"),
    card = crc("vrfw_card_skin_card"),
    text = crc("vrfw_card_skin_text"), text_on = crc(line.TEXT_ON), text_off = crc(line.TEXT_OFF), row_meshes = meshes,
    plate_on = crc("_list_base_s01_on"), plate_off = crc("_list_base_s01_off"),
    sub_title = crc("_text_sub_title02"),
    up = crc("VRFW.card_skin_menu_up"), down = crc("VRFW.card_skin_menu_down"), left = crc("VRFW.card_skin_menu_left"),
    right = crc("VRFW.card_skin_menu_right"), enter = crc("CMD_ENTER"),
  }
end

-- The most looks the screen shows: its grid's columns x rows (the size of its pools).
local function MaxLooks()
  return config.columns * config.max_rows
end

-- Reads the layout, the card and its rows; false when one is missing (the screen then closes).
local function Load()
  config = VRFW.host.command(VRFW.commands.VRFW_CARD_SKIN_MENU)
  if type(config) ~= "table" or type(config.menu) ~= "string" then
    Log("open: [config.card_skin_menu] is not served: closing")
    return false
  end
  local missing = MissingLayout(config)
  if missing ~= nil then
    Log("open: [config.card_skin_menu] lacks the number(s)", missing, ": closing")
    return false
  end
  S.N = Names()
  S.card = math.floor(tonumber(VRFW.param.get(S.N.card_param)) or 0)
  local rows, worn = nil, nil
  if S.card ~= 0 then
    rows, worn = VRFW.card_skin_menu.rows(S.card)
  end
  if rows == nil then
    Log("open: no looks for card", S.card, ": closing")
    return false
  end
  if #rows > MaxLooks() then
    Log("open:", #rows, "looks, the screen shows", MaxLooks(), ": the rest are left out")
    for i = #rows, MaxLooks() + 1, -1 do
      rows[i] = nil
    end
  end
  S.rows, S.worn = rows, math.min(worn, #rows)
  S.sel = S.worn
  return true
end

-- The left edge and the middle of look i's cell, screen px: columns filled row by row, the grid centred on grid_centre_x.
local function RowAt(i)
  local col, row = (i - 1) % config.columns, math.floor((i - 1) / config.columns)
  local left = config.grid_centre_x - (config.columns * config.cell_w + (config.columns - 1) * config.col_gap) / 2
  return left + col * (config.cell_w + config.col_gap), config.grid_y + row * (config.plate_h * config.row_scale + config.row_gap)
end

-- The pointer box of every look: its cell's list row plate as Row draws it (cell_w wide, plate_h x row_scale tall,
-- centred on the cell's middle line).
local function Zones()
  local zones = {}
  for i = 1, #S.rows do
    local left, y = RowAt(i)
    zones[i] = {x = left + config.cell_w / 2, y = y, hw = config.cell_w / 2, hh = config.plate_h * config.row_scale / 2}
  end
  return zones
end

-- The across scale of a cell's list row plate: cell_w wide.
local function PlateScaleX()
  return config.cell_w / config.plate_w
end

-- Part `slot` of row i: its instance of the part layer.
local function PartOf(i, slot)
  return (i - 1) * PARTS + slot
end

-- Sets the draw priority of (layer, idx).
local function Priority(layer, idx, priority)
  Kit.set(layer, idx, "prio", VRFW.screen_kit.C.SET_PRIO, layer, idx, priority, true)
end

-- Text line `idx` of the text layer: `text` with its left edge at x and its middle at y, in the lit row's ink when
-- `lit`, else in the plain ink (the interface theme colours both).
local function Line(idx, text, x, y, lit)
  local N = S.N
  Kit.show(N.text, idx)
  Kit.scale(N.text, idx, config.text_scale, config.text_scale)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, N.text, lit and N.text_on or N.text_off, text, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_on, lit, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, N.text, N.text_off, not lit, idx)
  Priority(N.text, idx, config.priority_text)
  Kit.place(N.text, idx, x - config.text_node_x * config.text_scale, y)
end

-- The size a banner of `width` x `height` px is drawn at: its own aspect ratio, as large as the banner box allows.
local function BannerSize(width, height)
  if (tonumber(width) or 0) <= 0 or (tonumber(height) or 0) <= 0 then
    return config.banner_w, config.banner_h
  end
  local scale = math.min(config.banner_w / width, config.banner_h / height)
  return width * scale, height * scale
end

-- Draws row i's rarity banner (the game's picture, as it is: VRFW.card_style.retail) from x at its middle y; hidden
-- while its atlas loads (the kit draws again once it is in). A banner the game refuses (its atlas has no such sprite)
-- is logged and the quad hidden: it would show the quad object's own picture.
local function Banner(i, x, y)
  local N, banner, idx = S.N, S.rows[i].banner, PartOf(i, PART.banner)
  local tex_crc = banner ~= nil and Kit.texture(banner.atlas) or nil
  if not tex_crc then
    Kit.hide_off_screen(N.part, idx)
    return
  end
  local w, h = BannerSize(banner.width, banner.height)
  if VRFW.card_style.retail(Kit.textured_quad, N.part, idx, tex_crc, VRFW.crc32(banner.sprite), x + w / 2, y, w, h) == false then
    Log("row", i, ": the game refused the banner", banner.sprite, "of", banner.atlas)
    Kit.hide_off_screen(N.part, idx)
    return
  end
  Priority(N.part, idx, config.priority_part)
  Kit.set(N.part, idx, "a", VRFW.screen_kit.C.ALPHA, N.part, idx, 0, S.rows[i].locked and config.locked_alpha or 1)
end

-- Draws mark `role` (screen art) on part `slot` of row i centred on (x, y), w x h; hidden when `on` is false.
local function Mark(i, slot, role, on, x, y, w, h)
  local N, idx = S.N, PartOf(i, slot)
  if not on then
    Kit.hide_off_screen(N.part, idx)
    return
  end
  Kit.art_quad(N.part, idx, role, x, y, w, h)
  Priority(N.part, idx, config.priority_part)
end

-- Draws a locked row's token cost, middle at y, ending cost_dx left of x (the cell's right edge): «×n» in the last
-- cost_text_w px and the token item's own icon cost_gap left of it (its own item icon quad, so the icon is asked
-- once: Kit.item_icon), so the row reads lock, icon, «×n». A row with no cost draws neither.
local function Cost(i, x, y)
  local N, row, idx = S.N, S.rows[i], i - 1
  if row.cost == nil then
    Kit.hide_off_screen(N.icon, idx)
    Kit.hide_off_screen(N.text, idx)
    return
  end
  local text_x = x - config.cost_dx - config.cost_text_w
  Kit.item_icon(N.icon, idx, row.cost.item, text_x - config.cost_gap - config.cost_icon / 2, y, config.cost_icon, config.cost_icon)
  Priority(N.icon, idx, config.priority_part)
  Line(idx, Text(TEXT.cost, row.cost.count), text_x, y, i == S.sel)
end

-- Draws row i: the game's list row (its lit plate while under the cursor), its banner and its marks.
local function Row(i)
  local N, row, idx = S.N, S.rows[i], i - 1
  local left, y = RowAt(i)
  local lit = i == S.sel
  Kit.show(N.row, idx)
  Kit.scale(N.row, idx, PlateScaleX(), config.row_scale)
  Priority(N.row, idx, config.priority_row)
  Kit.place(N.row, idx, left + config.plate_left * PlateScaleX(), y)
  Menu(VRFW.commands.SET_MESH_VISIBLE, N.row, N.plate_on, lit, idx)
  Menu(VRFW.commands.SET_MESH_VISIBLE, N.row, N.plate_off, not lit, idx)
  Mark(i, PART.check, "check", row.worn == true, left + config.check_dx, y, config.check_w, config.check_h)
  Banner(i, left + config.banner_dx, y)
  local right = left + config.cell_w
  Mark(i, PART.lock, "lock", row.locked == true, right - config.lock_dx, y, config.lock_w, config.lock_h)
  Cost(i, right, y)
end

-- Draws the big card in the look of the row under the cursor (VRFW.card_style.in_look: the card commands draw that
-- look's frame and its rarity frame effect, as on every other card of the player); nothing is sent before its layer
-- opened (OnOpenLayer draws it then).
local function Card()
  local N = S.N
  if Menu(VRFW.commands.IS_OPEN_LAYER, N.card, 0) ~= true then
    return
  end
  local row = S.rows[S.sel]
  Kit.show(N.card, 0)
  -- at card_scale (no size): the size of the player page's own big card
  local drawn = (tonumber(row.frame) or 0) ~= 0 and VRFW.card_style.in_look(row.look, VRFW.player_card.draw_owned,
    N.card, 0, S.card, config.card_x, config.card_y, nil, {level = 0, name = true, priority = config.priority_card, scale = config.card_scale})
  Kit.forget(N.card, 0, "pos")    -- the card module placed it: the kit's off-screen place is no longer current
  if not drawn then
    Kit.hide_off_screen(N.card, 0)
  end
end

-- The header's title with the cursor's place: «Card look  n / total».
local function Header()
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, S.N.header, S.N.sub_title,
    Text(TEXT.header, S.sel, #S.rows))
end

local function DrawNow()
  Kit.begin()
  for i = 1, #S.rows do
    Row(i)
  end
  Line(MaxLooks(), Text(TEXT.worn, S.rows[S.worn].name), config.worn_x, config.worn_y, false)
  Card()
  Header()
end

-- Draws the screen; a draw that fails is logged and closes the screen on the next frame, so a fault never leaves it
-- up without input.
local function Draw()
  local ok, why = pcall(DrawNow)
  if not ok then
    Log("draw failed: closing:", tostring(why))
    S.ready, S.lost = false, true
  end
end

-- Draws again once the textures a drawing waited for are in (the screen kit's redraw), while the screen is up.
local function DrawWhenOpen()
  if S.ready and not S.lost and S.closing == nil then
    Draw()
  end
end

-- The footer: the game's button guide with Equip; Back is the game's return arrow guide.
local function ButtonGuide()
  local N = S.N
  Menu(VRFW.commands.GUIDE_TEXTS, N.menu, N.button_guide, {VRFW.crc32(TEXT.equip)}, {VRFW.menu_keys.GLYPH_ENTER},
    {config.guide_offset}, {}, {})
  Menu(VRFW.commands.GUIDE_KEYS, N.menu, N.button_guide, {N.enter})
end

-- The game's header: its look, no main or sub icon, the screen's title in the sub title line (retail UpdateHeader).
local function SetupHeader()
  VRFW.top_header.setup(S.N.header, config.header_mode_icon, VRFW.crc32("vrfw_card_skin_title"))
  Header()
end

local function Select(i)
  if S.rows[i] == nil or i == S.sel then
    return
  end
  S.sel = i
  Sound(config.sound_move)
  Draw()
end

local function Leave(pick, sound, what)
  Sound(sound)
  Log(what, pick)
  S.ready, S.closing = false, pick
end

-- Hides the parent menu's header and button guide (cover_layers) that show, once, when the screen comes up: the
-- screen's own title and guide take their place (VRFW.menu_bars). The parent is the game's top menu of the screens
-- (retail MENU_DEF.GetParentMenuID, the menu the game's own overlay screens raise or hide those layers in).
local function Cover()
  if S.covered ~= nil then
    return
  end
  if type(MENU_DEF) ~= "table" or type(MENU_DEF.GetParentMenuID) ~= "function" then
    Log("cover: no MENU_DEF.GetParentMenuID in this menu VM: the parent's header and guide stay")
    return
  end
  local count
  S.covered, count = VRFW.menu_bars.hide(COVER_OWNER, {MENU_DEF.GetParentMenuID()}, S.N.cover)
  Log("cover: hid", count, "layer(s) of the parent menu")
end

-- Shows again what Cover hid, once, when the screen closes.
local function Uncover()
  if S.covered ~= nil then
    VRFW.menu_bars.show(COVER_OWNER, S.covered)
    S.covered = nil
  end
end

-- The game's black backdrop: over every layer of the menus below, at the layout's opacity, shown as the game's
-- overlay screens show it (its anime, no fade).
local function SetupBackdrop(layer, idx)
  Priority(layer, idx, config.priority_backdrop)
  Menu(VRFW.commands.PLAY_ANIME_TYPE, layer, idx, S.N.backdrop_anime, 0, S.N.default_set)
  Kit.set(layer, idx, "a", VRFW.screen_kit.C.ALPHA, layer, idx, 0, config.backdrop_alpha)
end

local function CloseNow()
  local N, pick = S.N, S.closing
  S.closing = nil
  VRFW.param.clear(N.result)
  VRFW.param.set(N.result, pick)
  Uncover()
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, N.menu)
  Log("closed, pick", pick)
end

-- A screen opened with nothing to show closes itself at once (its name from the same [config.card_skin_menu] row).
local function CloseLost()
  S.lost = false
  Uncover()
  VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, VRFW.crc32(VRFW.host.config("VRFW", "card_skin_menu.menu", "string")))
end

-- A row of the row or text layer: no text, no row look; only the row layer keeps its plates (Row turns them on). The
-- game's own hover focus is off on these list items (retail touch areas): the screen's pointer boxes decide what the
-- mouse is over, so the game neither moves its focus nor plays its own move sound (docs/framework/pointer.md).
local function BlankListItem(layer, idx)
  local N = S.N
  Menu(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_on, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_STRING, layer, N.text_off, "", idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_on, false, idx)
  Menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, layer, N.text_off, false, idx)
  for _, mesh in ipairs(N.row_meshes) do
    Menu(VRFW.commands.SET_MESH_VISIBLE, layer, mesh, false, idx)
  end
  Menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, layer, idx, VRFW.screen_kit.CURSOR_LOCATOR, false)
  Kit.hide_off_screen(layer, idx)
end

-- The pool layers' instances are opened once the header layer opens (the screen's first layer of its group).
local function OpenPools()
  local N = S.N
  for i = 0, MaxLooks() - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.row, i)
  end
  for i = 0, MaxLooks() * PARTS - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.part, i)
  end
  for i = 0, MaxLooks() - 1 do
    Menu(VRFW.commands.OPEN_LAYER, N.icon, i)
  end
  for i = 0, MaxLooks() do
    Menu(VRFW.commands.OPEN_LAYER, N.text, i)
  end
  Menu(VRFW.commands.OPEN_LAYER, N.card, 0)
end

function OnInit()
  Log = VRFW.logger.new("card_skin_menu")
  S.ready, S.closing, config = false, nil, nil
  S.covered, S.news = nil, nil
  if Kit ~= nil then
    Kit.reset()           -- an earlier opening's item icon paints go with its kit
  end
  Kit = VRFW.screen_kit.new({log = Log, art = VRFW.screen_art.get(ART), fallback = FALLBACK, redraw = DrawWhenOpen})
  Ptr = Kit.pointer()
  if not Load() then
    S.N, S.lost, S.zones = nil, true, {}
    return
  end
  S.zones = Zones()
  for _, path in ipairs(VRFW.screen_art.atlases(ART)) do
    Kit.texture(path)
  end
  VRFW.player_card.forget(S.N.card)
  VRFW.param.clear(S.N.result)
  Log("open", #S.rows, "look(s), worn", S.worn, "card", S.card)
end

function OnSetupLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.backdrop then
    SetupBackdrop(layer, idx)
  elseif layer == N.header then
    Priority(layer, idx, config.priority_chrome)
    SetupHeader()
    OpenPools()
  elseif layer == N.anchor or layer == N.row or layer == N.text then
    BlankListItem(layer, idx)
  elseif layer == N.part or layer == N.icon then
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.card then
    VRFW.player_card.forget(layer, idx)
    Kit.hide_off_screen(layer, idx)
  elseif layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  elseif layer == N.button_guide then
    Priority(layer, idx, config.priority_chrome)
    ButtonGuide()
  elseif layer == N.button or layer == N.back_arrow then
    Priority(layer, idx, config.priority_chrome)
  end
end

function OnOpenLayer(layer, idx)
  local N = S.N
  if N == nil then
    return
  end
  Kit.forget()
  if layer == N.anchor or layer == N.row or layer == N.text then
    Menu(VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE, layer, idx or 0, false)
  end
  if layer == N.anchor and idx == 0 then
    Kit.open_list_anchor(layer, N.cursor, VRFW.screen_kit.CURSOR_LOCATOR)
    Cover()
    ButtonGuide()
    Draw()
    Ptr.reset()                   -- the press that opened the screen is no click on a look
    S.ready = true
  elseif layer == N.card and S.ready then
    Card()
  elseif layer == N.guide_line then
    Menu(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
  end
end

-- The look Down goes to from look i: the one under it, or the last look when the row under it ends before it.
local function Below(i)
  local below = i + config.columns
  if below > #S.rows and math.floor((i - 1) / config.columns) < math.floor((#S.rows - 1) / config.columns) then
    return #S.rows
  end
  return below
end

-- Accept on the look under the cursor.
local function Accept()
  if S.ready then
    Leave(S.sel, config.sound_pick, "pick")
  end
end

-- Accept from the keys, the pad or the game's click: a click the pointer makes over a look is the pointer's (PollPointer
-- picks it once); a click off every look (the Equip guide entry) picks the selected look, as the key does.
local function KeyAccept()
  if not (Ptr.owns() and Ptr.at() ~= nil) then
    Accept()
  end
end

-- One frame of the pointer over the looks: hovering a look selects it (the move sound once, when the selection
-- changes), a click selects it and picks it as Accept does. The grid never scrolls, so the wheel does nothing.
local function PollPointer()
  local ev = Kit.poll_pointer(S.zones)
  if type(ev.hover) == "number" then
    Select(ev.hover)
  end
  if type(ev.click) == "number" then
    Log("pointer pick", ev.click)
    Select(ev.click)
    Accept()
  end
end

function OnDecideFocus()
  KeyAccept()
end

function OnEnter(layer)
  local N = S.N
  if N ~= nil and (layer == N.button or layer == N.back_arrow) then
    return 1
  end
  KeyAccept()
end

function OnFunction(a1, a2)
  local N = S.N
  if N == nil or not S.ready then
    return 1
  end
  local id = (a1 == N.up or a1 == N.down or a1 == N.left or a1 == N.right) and a1 or a2
  Ptr.key_step()
  if id == N.up then
    Select(S.sel - config.columns)
  elseif id == N.down then
    Select(Below(S.sel))
  elseif id == N.left then
    Select(S.sel - 1)
  elseif id == N.right then
    Select(S.sel + 1)
  end
  return 1
end

function OnBack()
  if S.ready then
    Leave(0, config.sound_back, "back")
  end
  return 1
end

-- The close the input decided, and the pointer while the screen is up (read only in frames with input news): the
-- drawing follows events (open, a move, a texture in).
function Step()
  if S.lost then
    CloseLost()
  elseif S.closing ~= nil then
    CloseNow()
  elseif S.ready then
    local news = VRFW.input_news.version()
    if news ~= S.news then
      S.news = news
      PollPointer()
    end
  end
end
