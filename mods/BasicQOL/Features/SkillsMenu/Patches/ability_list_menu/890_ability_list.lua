-- The move list's (ability_list_menu) rebuild, shared by BasicQOL's features on it (the technique search and status
-- filters, the locked skills): BasicQOL.ability_list.rebuild().
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.ability_list == nil and VRFW.host ~= nil then
  local C = VRFW.commands
  local A = {
    LIST = VRFW.crc32("team05_03_ability_list"),
    ROW = VRFW.crc32("team08_02_ability_list_item"),
    TAB_BAR = VRFW.crc32("cmn06_20_list_tab_item"),
  }
  BasicQOL.ability_list = A

  --- BasicQOL.ability_list.rebuild(): the list rebuilt as the game's CallBackSort does (the first row focused), then
  --- the shown tab's focus handler runs again (the empty-list mark, the button guide).
  function A.rebuild()
    VRFW.host.menu_command(C.LIST_REFRESH, A.LIST, true)
    VRFW.host.menu_command(C.LIST_FOCUS_ROW, A.LIST, 0)
    VRFW.host.menu_command(C.FOCUS_SET, A.ROW, 0, true)
    local tab = VRFW.host.menu_command(C.FOCUS_INDEX, A.TAB_BAR)
    VRFW.host.menu_command(C.FOCUS_SET, A.TAB_BAR, tab, true)
    if type(OnChangeFocus) == "function" then
      OnChangeFocus(A.TAB_BAR, tab)
    end
  end
end
