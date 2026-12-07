-- VictoryRoadDeluxe's mode screens (the Tower of Karma, Super Victory Road): the pieces their screens share, taken with
-- --@lib victoryroaddeluxe_mode_screen.lua#<Section>. A section uses the including screen's own locals (Kit, L, layout,
-- state, CMD, T, WHITE, KEY_MOVES, L_KEY_GUIDES), so it is placed where the screen declared them.
--@section ScreenRows --- The list item's parts the screens hide on their anchors and text lines, and the header's parts.
-- The list item's plates, icons and texts: hidden on the anchor and the text lines (a text line shows its `on` text).
local ROW_MESHES = {@crc:_list_base_s01_on@, @crc:_list_base_s01_off@, @crc:_list_base_s01_ol@, @crc:_list_base_s01_ok@,
  @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, @crc:_list_icon_dmy_s01_ok@}
local TEXT_ON, TEXT_OFF = @crc:_text_list01_on@, @crc:_text_list01_off@
local CURSOR_LOCATOR = @crc:cursor@
-- The header as the game's own screens set it up (the modes scene's): one title on the bar, the framework's mode plate.
local HEADER = {
  atlas = "#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx",
  title = @crc:_header_gtxt_title02_01@, main_icon = @crc:icon_header_main_dmy01@, sub_icon = @crc:icon_header_sub_dmy01@,
  mode_base = @crc:mode_base01@, main_icon_node = @crc:_icon_header_main_dmy01@, sub_icon_node = @crc:_icon_header_sub_dmy01@,
  mode_base_node = @crc:_mode_base_dmy01@, mode_plate = @crc:mode_base07@,
  kind = 3586861540,                            -- the header kind the game's save screen gives UpdateHeader
}
local SE = {move = @crc:sy0000@, decide = @crc:sy0010@, back = @crc:sy0006@, buzzer = @crc:sy0003@}
--@section TextOf --- The text of a text key.
-- the text of key `key` (a text key string), or ""
local function TextOf(key)
  if type(key) ~= "string" or key == "" then
    return ""
  end
  return Kit.text(VRFW.ids.crc32(key)) or ""
end
--@section Quads --- Quads of an atlas sprite or an `<atlas>:<sprite>` art reference.
-- the atlas and the sprite of an `<atlas>:<sprite>` reference (split at the last colon)
local function SpriteReference(reference)
  return tostring(reference or ""):match("^(.+):([^:]+)$")
end

-- a quad of the next instance of `layer`: sprite `sprite` of atlas `atlas`, centred on (x, y), tinted `colour`
local function Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
  local idx = Kit.quad(layer, atlas, sprite, x - w / 2, y - h / 2, w, h, {alpha = alpha or 1})
  if idx ~= nil then
    Kit.colour(layer, idx, colour or WHITE)
  end
  return idx
end

-- a quad of art reference `reference` (`<atlas>:<sprite>`)
local function Art(layer, reference, x, y, w, h, colour, alpha)
  local atlas, sprite = SpriteReference(reference)
  if atlas == nil then
    return nil
  end
  return Quad(layer, atlas, sprite, x, y, w, h, colour, alpha)
end
--@section Lines --- Text lines on the screen's text layer.
-- the drawn width of `text` on text line `idx` at size 1: the game's measure of the list text, else its character
-- units times text_unit_px
local function TextWidth(idx, text)
  return VRFW.text_fold.measure(L.text, idx, TEXT_ON, text) or VRFW.text_fold.width(text, layout.text_unit_px)
end

-- The next text line showing `text` from (x, y) (its left edge, or its centre when `centred`), at size `scale`, shrunk
-- to stay inside `room` pixels when it is given. Answers its left edge and its width on screen.
local function Line(text, x, y, scale, room, centred)
  if text == nil or text == "" then
    return x, 0
  end
  local idx = Kit.slot(L.text)
  if idx == nil then
    return x, 0
  end
  scale = scale or 1
  local width = TextWidth(idx, text)
  if room ~= nil and width * scale > room and width > 0 then
    scale = math.max(0, room) / width
  end
  if centred then
    x = x - width * scale / 2
  end
  Kit.show(L.text, idx)
  Kit.scale(L.text, idx, scale, scale)
  funcLuaMenuCommand(CMD.text, L.text, TEXT_ON, text, idx)
  funcLuaMenuCommand(CMD.text_visible, L.text, TEXT_ON, true, idx)
  Kit.place(L.text, idx, x - layout.text_offset * scale, y)
  return x, width * scale
end
--@section Header --- The header set up as the game's own screens do (its title on the bar, the framework's mode plate).
local function SetupHeader()
  SetupSoccerTopCommonHeaderLayerInfo(L.header, VRFW.ids.crc32(HEADER.atlas), HEADER.title, HEADER.main_icon,
    HEADER.sub_icon, HEADER.mode_base, HEADER.title, HEADER.main_icon_node, HEADER.sub_icon_node, HEADER.mode_base_node)
  SwapSoccerTopCommonHeaderMenuModeIconTexture(HEADER.mode_plate)
  UpdateHeader(HEADER.kind)
  funcLuaMenuCommand(CMD.text, L.header, L.header_text, Kit.text(T.title), 0)
end
--@section Busy --- Whether the screen takes no input: not ready yet, or closing.
local function Busy()
  return not state.ready or state.closing
end
--@section Keys --- The anchor's keys (KEY_MOVES) and the footer's guides (L_KEY_GUIDES).
-- A key of the anchor: the id comes first or second.
function OnFunction(a1, a2)
  if Busy() then
    return 1
  end
  local move = KEY_MOVES[a1] or KEY_MOVES[a2]
  if move ~= nil then
    move()
  end
  return 1
end

-- The footer's guides answer through their own commands.
function OnEnter(a1)
  if L_KEY_GUIDES[a1] then
    return 1
  end
end
