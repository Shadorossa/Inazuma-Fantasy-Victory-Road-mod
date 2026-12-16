-- BasicQOL goal celebration preview, the celebration list's side (docs/mods/basicqol.md B9): the list a player's
-- celebration is picked from is a sub window, which takes the preview key and hands it to the celebration menu
-- (soccer_performance_change_menu/410_celebration_preview). While the preview plays the window keeps open and its row.
BasicQOL = BasicQOL or {}
if BasicQOL.celebration_preview_key == nil and type(GetWindowLayerName) == "function" then
  local C = VRFW.commands
  local PLAY = VRFW.crc32("BasicQOL.TechPreview.Play")
  local CELEBRATIONS = VRFW.name_ids.soccer_performance_change_menu
  local WINDOW_LIST = VRFW.name_ids.win05_11_sub_list_locator_15
  local OWNER = "BasicQOL.celebration_preview_key"
  local K = {locked = false}
  BasicQOL.celebration_preview_key = K

  -- Cross-called at the preview's start and end: no decide or back in between, and the row it was played from at the end.
  rawset(_ENV, "BasicQOL.celebration_preview_key.lock", function(on, row)
    K.locked = on == true
    if not K.locked and VRFW.host.menu_command(C.FOCUSED_ROW, WINDOW_LIST) ~= row then
      VRFW.host.command(C.LIST_FOCUS, row, WINDOW_LIST)
    end
    return true
  end)

  for _, point in ipairs({"OnEnter", "OnBack"}) do
    VRFW.host.wrap_once(point, OWNER, function(prev, ...)
      if K.locked then return 1 end
      return prev(...)
    end)
  end

  VRFW.host.wrap_once("OnFunction", OWNER, function(prev, name, ...)
    if K.locked then return 1 end
    if name == PLAY then
      if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, CELEBRATIONS) == true then
        VRFW.host.command(C.CROSS_CALL, CELEBRATIONS, "BasicQOL.celebration_preview.press")
      end
      return 1
    end
    return prev(name, ...)
  end)
end
