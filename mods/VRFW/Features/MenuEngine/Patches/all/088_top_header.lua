-- lua_patch.scope: lazy

-- VRFW.top_header: the game's top header (the bar of mainmenu90_01 with the screen's title, its main and sub icon and
-- its mode plate) set up on a screen's header layer as the retail top menus do. Every screen of the mods that shows the
-- header calls it from its OnSetupLayer, so the nine sprite and node names live here once.
if VRFW.top_header == nil then
  local H = {}
  --- Advanced: The game's top header on a screen's header layer (VRFW.top_header.setup).
  VRFW.top_header = H
  local crc = VRFW.crc32
  local ATLAS = crc("#/menu/100_mainmenu/mainmenu90/mainmenu90_01/<LG>/mainmenu90_01.g4tx")
  local TITLE = crc("_header_gtxt_title02_01")
  local MAIN_ICON, SUB_ICON, MODE_BASE = crc("icon_header_main_dmy01"), crc("icon_header_sub_dmy01"), crc("mode_base01")
  local MAIN_NODE, SUB_NODE, MODE_NODE = crc("_icon_header_main_dmy01"), crc("_icon_header_sub_dmy01"), crc("_mode_base_dmy01")
  local log = VRFW.logger.new("top_header")

  --- The title the game's save screen gives UpdateHeader; the framework's screens show it under their own title text.
  H.SAVE_SCREEN_TITLE = 3586861540

  --- VRFW.top_header.setup(layer, plate, title): sets up the header on layer `layer` (the retail
  --- SetupSoccerTopCommonHeaderLayerInfo), puts mode plate `plate` on it (a sprite name of the header's atlas, e.g.
  --- "mode_base07"; nil keeps the game's) and shows title `title` (the id UpdateHeader takes; nil leaves the title to
  --- the caller). Answers false, logged once, when the menu has not the game's header script.
  function H.setup(layer, plate, title)
    if type(SetupSoccerTopCommonHeaderLayerInfo) ~= "function" or type(SwapSoccerTopCommonHeaderMenuModeIconTexture) ~= "function"
        or type(UpdateHeader) ~= "function" then
      log.once("no_header_script", "the menu has not the game's header script: header not set up")
      return false
    end
    SetupSoccerTopCommonHeaderLayerInfo(layer, ATLAS, TITLE, MAIN_ICON, SUB_ICON, MODE_BASE, TITLE, MAIN_NODE, SUB_NODE,
      MODE_NODE)
    if plate ~= nil then
      SwapSoccerTopCommonHeaderMenuModeIconTexture(crc(plate))
    end
    if title ~= nil then
      UpdateHeader(title)
    end
    return true
  end
end
