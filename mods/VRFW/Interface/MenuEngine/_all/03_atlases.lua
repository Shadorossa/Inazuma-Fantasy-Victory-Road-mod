-- lua_patch.scope: lazy

-- VRFW.atlases: the game's menu atlases and texture folders that several menus draw from, named once. Safe at load.
if VRFW.atlases == nil then
  VRFW.atlases = {
    LIST_TAB_ICONS = "#/menu/200_icon/16_icon_list_tab/icon_list_tab.g4tx",   -- the list tabs' icons (series, modes)
    EMBLEM_FOLDER = "#/menu/200_icon/01_icon_emblem/",                        -- the crests' 512 px textures: <key>.g4tx
    POSITION_ICONS = "#/menu/200_icon/15_icon_common2/<LG>/icon_common2.g4tx",   -- the position badges and command position icons (<LG>: the language folder)
    CARD_BASES = "#/menu/102_team/team00/team00_01/<LG>/team00_01.g4tx",   -- the player cards' bases, greys and frames (<LG>: the language folder)
    VS_ROUTE_EMBLEMS = "#/menu/200_icon/01_icon_emblem/vsroute/icon_vsroute_emblem/vsroute_emblem.g4tx",   -- the VS route crests
    ICON_COMMON = "#/menu/200_icon/15_icon_common/icon_common.g4tx",   -- the common icons (elements, effect icons, the «?» face)
  }
end
