-- One row of cards (more coaches = more rows)
INCLUDE("LUA_PROG_BASE")
INCLUDE("LUA_SAVEDATA_MANAGEMENT_MENU_INC")   -- header helpers (soccer top inc) + general window inc

--@lib victoryroaddeluxe_inarogue_art.lua#Art
local TXT = {
  TITLE = {@crc:VictoryRoadDeluxe.InaRogue.coach.title@},
  GUIDE = "%s",
  GUIDE_TAG = "%s   ·   %s",
  LOCKED = {@crc:VictoryRoadDeluxe.InaRogue.coach.locked@},
  LOCKED_MSG = {@crc:VictoryRoadDeluxe.InaRogue.coach.locked_msg@},
  ERROR = {@crc:VictoryRoadDeluxe.InaRogue.coach.error@},
}

local MENU = @crc:inarogue_coach_menu@
local KEY_RESULT = @crc:evt_rogue_coach@      -- crc32("evt_rogue_coach"): 1 picked, 0 back

local RL = {
  LIST = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_COACH_LIST@,
  PICK = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_COACH_PICK@,
}

local L_ROW = @crc:save01_02_list_item@        -- save01_02_list_item (1 instance: the input anchor, off screen)
local L_HEADER = @crc:mainmenu90_01_header@      -- mainmenu90_01_header
local L_GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@ -- mainmenu90_05_content_guide_line01
local L_CURSOR = @crc:cmn05_01_cursor@     -- cmn05_01_cursor (hidden: the card ring is the cursor)
local L_BTN_GUIDE = @crc:mainmenu01_06_base_button_guide@  -- mainmenu01_06_base_button_guide
local L_BTN = @crc:mainmenu01_07_button_guide@           -- mainmenu01_07_button_guide
local L_RET = @crc:mainmenu01_10_return_arrow_button_guide@        -- mainmenu01_10_return_arrow_button_guide
local L_BG = @crc:inarogue_map_bg@           -- inarogue_map_bg     x1           (draw priority 451) backdrop
local L_CARD = @crc:inarogue_map_plat@       -- inarogue_map_plat   x MAX_CARDS  (455) card plates
local L_FACE = @crc:inarogue_map_emb@        -- inarogue_map_emb    x MAX_CARDS  (457) faces
local L_TAG = @crc:inarogue_map_tag@        -- inarogue_map_tag    x 2 per card (458) name plate, lock
local L_UI = @crc:inarogue_map_hint@         -- inarogue_map_hint   x 2          (459) 0 cursor ring
local N_PER_CARD = 2

local C = {
  TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  LOAD_TEX = @crc:CMND_LOAD_MENU_RES_TEXTURE@,
  ATTACH_TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
  OPEN_LAYER = @crc:CMND_OPEN_LAYER@,
  GUIDE_SET = 2209673388, GUIDE_CMD = 452337289, GUIDE_OPT = 1432240275,
  SE = @crc:CMND_SND_PLAY_SE@, CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
  FADE = 609722083, FADE_DONE = 2259183189,
  TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
}
local CUR = @crc:cursor@
local FN = {UP = 2864407055, DOWN = 1347867430, LEFT = 919512181, RIGHT = 3615535246}
local K_ENTER = @crc:CMD_ENTER@
local SE_OK, SE_DECIDE, SE_BACK = @crc:sy0000@, @crc:sy0010@, @crc:sy0006@
local SE_NG = SE_BACK
local ROW_MESHES = {3025401186, 486732393, @crc:_list_icon_dmy_s01_on@, @crc:_list_icon_dmy_s01_off@, 1516082254, 3292070381, @crc:_list_icon_dmy_s01_ok@}
local MODE_ICON_NODE = @crc:mode_base01@

local TEX_UI = "#/menu/220_img/rogue/rogue_coach.g4tx"
-- rogue_coaches_build.py GEOM (screen px, y down)
local G = {CARD_W = 256, CARD_H = 352, DX = 284, DY = 392, COLS = 6, MAX_CARDS = 12, AREA_Y = 250,
           AREA_H = 800, FACE = 240, FACE_Y = -16, NAME_W = 236, NAME_H = 44, NAME_Y = 128, LOCK_W = 64,
           LOCK_H = 78, RING_W = 284, RING_H = 380}
local DARK = {0.18, 0.18, 0.24}
local LIGHT = {1, 1, 1}

local list = {}
local pos = {}
local zones = {}                -- card -> its pointer zone
local focus = 1
local ready = false
local open_guard = 20           -- frames (reset to 20 in OnInit)
local vrfw_co = nil
local Kit, Ptr, Call, Log       -- set in OnInit

--@lib vrfw_menu_kit.lua#Int

-- Returns a text row in the game's language with {1}.. replaced.
local function Text(key, ...)
  return VRFW.text_fold.fill_template(Kit.text(key[1]), ...)
end

--@lib vrfw_menu_kit.lua#Pointer


local function UI(layer, idx, sprite, x, y, w, h)
  Kit.textured_quad(layer, idx, CRC32(TEX_UI), CRC32(sprite), x, y, w, h)
end

local function Layout()
  pos, zones = {}, {}
  local n = math.min(#list, G.MAX_CARDS)
  local rows = math.max(1, math.ceil(n / G.COLS))
  local y0 = G.AREA_Y + (G.AREA_H - ((rows - 1) * G.DY + G.CARD_H)) / 2 + G.CARD_H / 2
  for i = 1, n do
    local r = math.floor((i - 1) / G.COLS)
    local in_row = math.min(G.COLS, n - r * G.COLS)
    local k = (i - 1) % G.COLS
    pos[i] = {960 + (k - (in_row - 1) / 2) * G.DX, y0 + r * G.DY}
    zones[i] = {x = pos[i][1], y = pos[i][2], hw = G.CARD_W / 2, hh = G.CARD_H / 2}
  end
end

local function ReadList()
  list = {}
  local n, _, pick = Call(RL.LIST, -1)
  for i = 0, Int(n) - 1 do
    local ok, id, name, tagline, face, open, hint = Call(RL.LIST, i)
    if ok == true then
      list[#list + 1] = {i = i, id = id, name = name or "?", tagline = tagline or "", face = face or "",
                         open = open == true, hint = hint or ""}
    end
  end
  focus = math.max(1, math.min(#list, Int(pick) + 1))
  Layout()
end

local function DrawCard(i)
  local a, p = list[i], pos[i]
  local s = i - 1
  local x, y = p[1], p[2]
  UI(L_CARD, s, a.open and "co_card_lit" or "co_card_dark", x, y, G.CARD_W, G.CARD_H)
  UI(L_FACE, s, "co_face_" .. a.face, x, y + G.FACE_Y, G.FACE, G.FACE)   -- the bust (face over kit)
  Kit.colour(L_FACE, s, a.open and LIGHT or DARK)
  UI(L_TAG, s * N_PER_CARD, "co_name_" .. a.id, x, y + G.NAME_Y, G.NAME_W, G.NAME_H)
  if a.open then
    Kit.hide_off_screen(L_TAG, s * N_PER_CARD + 1)
  else
    UI(L_TAG, s * N_PER_CARD + 1, "co_lock", x, y + G.FACE_Y, G.LOCK_W, G.LOCK_H)
  end
end

local function DrawCursor()
  local p = pos[focus]
  if p == nil then
    Kit.hide_off_screen(L_UI, 0)
    return
  end
  UI(L_UI, 0, "co_ring", p[1], p[2], G.RING_W, G.RING_H)
end

local function UpdateGuideLine()
  local a = list[focus]
  local s = ""
  if a ~= nil then
    if not a.open then
      s = Text(TXT.LOCKED, a.name, a.hint)
    elseif a.tagline ~= "" then
      s = string.format(TXT.GUIDE_TAG, a.name, a.tagline)
    else
      s = string.format(TXT.GUIDE, a.name)
    end
  end
  funcLuaMenuCommand(C.LAYER_VISIBLE, L_GUIDE_LINE, 0, true)
  funcLuaMenuCommand(C.TEXT, L_GUIDE_LINE, @crc:_text_guide01@, s, 0)
end

local function UpdateTitle()
  funcLuaMenuCommand(C.TEXT, L_HEADER, @crc:_text_sub_title02@, Text(TXT.TITLE), 0)
  funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L_HEADER, 359090089 --[[#/menu/220_img/rogue/rogue_mode.g4tx]], 3611235591 --[[rogue_mode_plate: INAROGUE's phoenix plate]], MODE_ICON_NODE, 0, 0)
end

local function UpdateButtonGuide()
  funcLuaMenuCommand(C.GUIDE_SET, MENU, L_BTN_GUIDE, {VRFW.menu_keys.TEXT_ACCEPT}, {VRFW.menu_keys.GLYPH_ENTER}, {0}, {}, {})
  funcLuaMenuCommand(C.GUIDE_CMD, MENU, L_BTN_GUIDE, {K_ENTER})
  funcLuaMenuCommand(C.GUIDE_OPT, MENU, L_BTN_GUIDE, false)
end

local function DrawAll()
  Kit.textured_quad(L_BG, 0, CRC32(ART.map), CRC32("rogue_map_bg"), 960, 540, 1920, 1080)
  for s = 0, G.MAX_CARDS - 1 do
    if list[s + 1] ~= nil and pos[s + 1] ~= nil then
      DrawCard(s + 1)
    else
      Kit.hide_off_screen(L_CARD, s)
      Kit.hide_off_screen(L_FACE, s)
      Kit.hide_off_screen(L_TAG, s * N_PER_CARD)
      Kit.hide_off_screen(L_TAG, s * N_PER_CARD + 1)
    end
  end
  DrawCursor()
  UpdateGuideLine()
end

-- The menu stays off while the general window is up.
local function Message(text)
  VRFW.menu_input.set(MENU, false)
  VRFW.question.notice(text)
  VRFW.menu_input.set(MENU, true)
end

--@lib vrfw_menu_kit.lua#Close

local function Decide()
  local a = list[focus]
  if a == nil then
    return
  end
  if not a.open then
    funcLuaCommand(C.SE, SE_NG)
    Message(Text(TXT.LOCKED_MSG, a.name, a.hint))
    return
  end
  local code = Int(Call(RL.PICK, a.i))
  Log("pick", a.id, "code", code)
  if code ~= 0 then
    funcLuaCommand(C.SE, SE_NG)
    Message(Text(TXT.ERROR, code))
    return
  end
  funcLuaCommand(C.SE, SE_DECIDE)
  Close(1)
end

local function SetFocus(i, sound)
  if i == nil or i < 1 or i > #list or i == focus or pos[i] == nil then
    return
  end
  focus = i
  if sound then
    funcLuaCommand(C.SE, SE_OK)
  end
  DrawCursor()
  UpdateGuideLine()
end

-- left / right inside the row (no wrap), up / down = the card of the row above / below at the nearest x
local function MoveFocus(dx, dy)
  if #pos == 0 then
    return
  end
  local x, y = pos[focus][1], pos[focus][2]
  local best, bd = nil, nil
  for j = 1, #pos do
    local jx, jy = pos[j][1], pos[j][2]
    local ok
    if dx ~= 0 then
      ok = math.abs(jy - y) < 1 and (jx - x) * dx > 0
    else
      ok = (jy - y) * dy > 1
    end
    if ok then
      local d = math.abs(jx - x) + math.abs(jy - y)
      if bd == nil or d < bd then
        best, bd = j, d
      end
    end
  end
  SetFocus(best, true)
end

--@lib vrfw_menu_kit.lua#StartCo

local function PollPointer()
  local ev = Kit.poll_pointer(zones)
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return
  end
  if type(ev.hover) == "number" and ev.hover ~= focus then
    SetFocus(ev.hover, true)
  end
  if type(ev.click) == "number" then
    SetFocus(ev.click, false)
    StartCo(Decide)
  end
end

function OnInit()
  Log = VRFW.logger.new("rogue_coach")
  Call = VRFW.host.command
  Kit = VRFW.screen_kit.new({log = Log})
  Ptr = Kit.pointer()
  VRFW.param.clear(KEY_RESULT)
  funcLuaMenuCommand(C.LOAD_TEX, TEX_UI)
  funcLuaMenuCommand(C.LOAD_TEX, ART.map)
  ready = false
  open_guard = 20
  ReadList()
  Log("open", #list, "coaches, focus", focus)
end

local function OpenOwnLayers()
  funcLuaMenuCommand(C.OPEN_LAYER, L_BG, 0)
  for i = 0, 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_UI, i)
  end
  for s = 0, G.MAX_CARDS - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_CARD, s)
    funcLuaMenuCommand(C.OPEN_LAYER, L_FACE, s)
  end
  for i = 0, G.MAX_CARDS * N_PER_CARD - 1 do
    funcLuaMenuCommand(C.OPEN_LAYER, L_TAG, i)
  end
end

function OnSetupLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_HEADER then
    SetupSoccerTopCommonHeaderLayerInfo(a1, 4153539961 --[[#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx]], @crc:_header_gtxt_title02_01@, @crc:icon_header_main_dmy01@, @crc:icon_header_sub_dmy01@, @crc:mode_base01@, @crc:_header_gtxt_title02_01@, @crc:_icon_header_main_dmy01@, @crc:_icon_header_sub_dmy01@, @crc:_mode_base_dmy01@)
    SwapSoccerTopCommonHeaderMenuModeIconTexture(@crc:mode_base02@)
    UpdateHeader(3586861540)
    UpdateTitle()
    OpenOwnLayers()
  elseif a1 == L_ROW then
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_list01_on@, "", a2)
    funcLuaMenuCommand(C.TEXT, a1, @crc:_text_list01_off@, "", a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, @crc:_text_list01_on@, false, a2)
    funcLuaMenuCommand(C.TEXT_VISIBLE, a1, @crc:_text_list01_off@, false, a2)
    for _, m in ipairs(ROW_MESHES) do
      funcLuaMenuCommand(C.MESH_VISIBLE, a1, m, false, a2)
    end
    funcLuaMenuCommand(C.ATTACH_TRACE, a1, a2, CUR, false)
  elseif a1 == L_CARD or a1 == L_FACE or a1 == L_TAG or a1 == L_UI then
    Kit.hide_off_screen(a1, a2)                -- DrawAll draws what is used when the anchor opens
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  elseif a1 == L_BTN_GUIDE then
    UpdateButtonGuide()
  end
end

function OnOpenLayer(a1, a2)
  Kit.forget()                  -- a layer that (re)opens has none of the commands sent so far
  if a1 == L_ROW and a2 == 0 then
    Kit.open_list_anchor(a1, L_CURSOR)
    DrawAll()
    UpdateButtonGuide()
    Ptr.reset()
    ready = true
    if funcLuaCommand(C.FADE_DONE) then
      funcLuaCommand(C.FADE, 0, 0.3)
    end
  elseif a1 == L_GUIDE_LINE then
    UpdateGuideLine()
  end
end

local function DecideFocus(a1, a2)
  if vrfw_co ~= nil or not ready or open_guard > 0 or Ptr.owns() then
    return                      -- a pointer click is the pointer's (PollPointer)
  end
  StartCo(Decide)
end
OnDecideFocus = DecideFocus

function OnFunction(a1, a2)
  if vrfw_co ~= nil then
    return 1
  end
  local id = a1
  if a1 ~= FN.UP and a1 ~= FN.DOWN and a1 ~= FN.LEFT and a1 ~= FN.RIGHT then
    id = a2
  end
  if id == FN.UP then
    MoveFocus(0, -1)
  elseif id == FN.DOWN then
    MoveFocus(0, 1)
  elseif id == FN.LEFT then
    MoveFocus(-1, 0)
  elseif id == FN.RIGHT then
    MoveFocus(1, 0)
  else
    return
  end
  return 1
end

function OnEnter(a1, a2)
  if a1 == L_BTN or a1 == L_RET then
    return 1
  end
  DecideFocus(a1, a2)
end

function OnBack(a1)
  if vrfw_co ~= nil or not ready or open_guard > 0 then
    return 1
  end
  funcLuaCommand(C.SE, SE_BACK)
  Close(0)
  return 1
end

-- frame-calls: own screen: polls the pointer each Step (no engine input event yet); everything else runs on events.
function Step()
  if vrfw_co ~= nil then
    if coroutine.status(vrfw_co) == "dead" then
      vrfw_co = nil
    else
      local ok, err = coroutine.resume(vrfw_co)
      if not ok then
        PRINT("inarogue_coach_menu: " .. tostring(err))
        Log("error", tostring(err))
        vrfw_co = nil
        VRFW.menu_input.set(MENU, true)
      elseif coroutine.status(vrfw_co) == "dead" then
        vrfw_co = nil
      end
    end
  end
  if ready and open_guard > 0 then
    open_guard = open_guard - 1
  end
  if ready then
    PollPointer()
  end
end
