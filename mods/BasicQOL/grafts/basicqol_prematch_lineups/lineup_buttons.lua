-- BasicQOL pre-match lineups: the left big button of the two lineup screens. «Edit» (own team) opens the team editor,
-- «Data» (rival) opens it read-only on the rival (rival_view.lua); the screen is shown again when it closes.
BasicQOL = BasicQOL or {}
BasicQOL.prematch = BasicQOL.prematch or {}
local P = BasicQOL.prematch
P.MOD = "BasicQOL"
P.LEFT = @crc:basicqol_prematch_left_button@
P.NEXT = @crc:cmn03_01_next_button@
P.NICKNAME = @crc:team00_16_nickname@
P.FORMATION_MENU = @crc:soccer_formation_menu@
P.TEXT_NODE = @crc:_text_cmd_back01@
P.TEXT_EDIT = "BasicQOL.prematch_edit"
P.TEXT_EDIT_CRC = @crc:BasicQOL.prematch_edit@
P.TEXT_DATA = "BasicQOL.prematch_data"
P.TEXT_DATA_CRC = @crc:BasicQOL.prematch_data@
-- The function-3 button glyph text, and the CMD_FUNCTION row of the Next button (Interface/Menus/prematch_lineups.toml).
P.ICON_FUNC3 = 3794706590
P.FUNCTION_ROW = 4187903235
P.CMD_FUNC3 = @crc:CMD_FUNC3@
P.MENU_CTRL = @crc:MENU_CTRL@
P.CHECK_INPUT = @crc:CMND_CHECK_INPUT_CMD@
-- The parameter that tells the team editor how it was opened: 1 edit own team, 2 rival data (rival_view.lua).
P.SUB_KEY = @crc:BasicQOL.prematch_sub_mode@
P.EDIT_OWN, P.RIVAL_DATA = 1, 2
P.OFFSET_ANIME = @crc:offset@
P.OFFSET_ANIME_TYPE = 1819879843
-- Unnamed game command: frame seconds of the menu timers.
P.FRAME_SECONDS = 1549797111
P.CLICK_SOUND = @crc:sy0000@
P.guide = false
P.requested = false
-- CMD_FUNC3 held last Step (edge detection; true = wait for a release first).
P.was_held = true
P.shown = {}

function P.log(...)
  P.logger = P.logger or VRFW.logger.new("BasicQOL prematch:")
  P.logger(...)
end

function P.on()
  return not VRFW.online_play()
end

function P.text(key, crc)
  local id = VRFW.host.command(@crc:CMND_VRFW_TEXT_ID@, key)
  if not (type(id) == "number" and id ~= 0) then
    id = crc
  end
  return funcLuaCommand(@crc:CMND_TEXT_GET@, id)
end

function P.press(src)
  if P.on() and P.guide and not P.requested then
    P.requested = true
    P.log("lineup button", src)
  end
end

function P.left_setup(layer, index)
  if layer ~= P.LEFT then
    return false
  end
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, layer, index, P.OFFSET_ANIME, 0, P.OFFSET_ANIME_TYPE)
  return true
end

function P.guide_open(own)
  P.guide = true
  local label = own and P.text(P.TEXT_EDIT, P.TEXT_EDIT_CRC) or P.text(P.TEXT_DATA, P.TEXT_DATA_CRC)
  local glyph = funcLuaCommand(@crc:CMND_TEXT_GET@, P.ICON_FUNC3)
  if type(glyph) ~= "string" then
    glyph = "<CMD_FUNC3>"
  end
  funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, P.LEFT)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, P.LEFT, P.TEXT_NODE, glyph .. " " .. (type(label) == "string" and label or ""))
  -- Next keeps the pad focus.
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, P.NEXT, true)
end

function P.guide_close()
  if P.guide then
    P.guide = false
    funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, P.LEFT)
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, P.LEFT, false)
  end
  P.requested = false
end

-- Each Step of a lineup screen: true once the button was pressed (by its key or by Enter / click).
function P.tick(own)
  if not P.on() then
    return false
  end
  if not P.guide then
    P.guide_open(own)
  end
  local held = funcLuaCommand(P.CHECK_INPUT, P.MENU_CTRL, P.CMD_FUNC3) == true
  if held and not P.was_held then
    P.press("key")
  end
  P.was_held = held
  if P.requested then
    P.requested = false
    return true
  end
  return false
end

-- True when this screen is shown again after the editor (its skill telop is not played twice).
function P.reshow(own)
  local again = P.shown[own] == true
  P.shown[own] = true
  return again
end

-- Opens the team editor from a lineup screen and waits (inside the screen's coroutine) until it closed.
function P.editor(own)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, P.CLICK_SOUND)
  P.guide_close()
  SyncCloseFormationLayers(own)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, P.NICKNAME, 0)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, P.NEXT)
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, P.NEXT, false)
  coroutine.yield()
  WaitSyncCloseFormationLayers(own)
  VRFW.param.set(P.SUB_KEY, own and P.EDIT_OWN or P.RIVAL_DATA, "plain")
  funcLuaMenuCommand(@crc:CMND_OPEN_FORMATION_MENU@)
  local wait = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, P.MOD, "prematch_lineups.editor_open_seconds")
  wait = type(wait) == "number" and wait or 0
  local waited = 0
  while not funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, P.FORMATION_MENU) do
    waited = waited + (funcLuaCommand(P.FRAME_SECONDS) or 0)
    if waited > wait then
      P.log("team editor did not open: the lineup is shown again")
      break
    end
    coroutine.yield()
  end
  while funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, P.FORMATION_MENU) do
    coroutine.yield()
  end
  VRFW.param.clear(P.SUB_KEY)
  P.was_held = true
  P.log("team editor closed: lineup shown again", own and "own" or "rival")
end
