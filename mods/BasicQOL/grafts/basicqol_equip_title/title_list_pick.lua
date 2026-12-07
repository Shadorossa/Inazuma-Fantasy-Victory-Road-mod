-- ===== BasicQOL equip_title list BEGIN ===== (grafts/basicqol_equip_title) The game's title list (ability_list_menu,
-- script ability_list_menu_on_bluebg) opened by «Equipamiento»'s title row: Accept or a click on a title sends it to
-- the screen (menu event BasicQOL.equip_title_picked, heard by basicqol_equip_title.lua while the list is up), which
-- writes it on the card; the game's OnEnter then closes the list. The game's decide writes a title only while
-- ability_learning_board_menu is open; VRFW's stub SkillTabs.DecideWithoutBoard lets the decide reach this OnEnter
-- without the board. With the board open nobody hears the event and the game writes as before.
do
  BasicQOL = BasicQOL or {}
  local L = {}
  BasicQOL.equip_title_list = L
  L.OWNER = "BasicQOL.equip_title_list"
  L.EVENT = "BasicQOL.equip_title_picked"
  L.LIST = @crc:team08_01_ability_list@     -- the list layer whose Accept the retail OnEnter closes the list on
  L.FIELD_CATEGORY = 2                      -- ITEM_PARAM field: the item category
  L.TITLE_CATEGORY = 120                    -- the item category of a title (ITEM_TITLE_INFO)
  L.focused = 0                             -- the item the list shows the detail of (the engine's SendSkillIdToLua)

  -- the engine names the focused row's item on every focus change
  VRFW.host.wrap_once("SendSkillIdToLua", L.OWNER, function(prev, item, ...)
    L.focused = type(item) == "number" and VRFW.ids.unsigned(item) or 0
    return prev(item, ...)
  end)

  -- Accept on a title: the screen that opened the list hears it, then the retail OnEnter closes the list
  VRFW.host.wrap_once("OnEnter", L.OWNER, function(prev, layer, ...)
    if layer == L.LIST and L.focused ~= 0
        and funcLuaCommand(VRFW.commands.ITEM_PARAM, L.focused, L.FIELD_CATEGORY) == L.TITLE_CATEGORY then
      VRFW.menu_event.emit(L.EVENT, L.focused)
    end
    return prev(layer, ...)
  end)
end
-- ===== BasicQOL equip_title list END =====
