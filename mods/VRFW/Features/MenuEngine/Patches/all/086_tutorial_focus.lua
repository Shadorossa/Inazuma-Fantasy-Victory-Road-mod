-- lua_patch.scope: lazy
-- menu_engine: the tutorial focus a hub's retail decide clears before it opens another menu (VRFW base feature).
if VRFW.tutorial_focus == nil then
  local T = {
    KEY = 207055258,          -- the temporary value that brings the focus back on a hub's tutorial button
    BYTE = 2502072435,        -- the temporary byte flag the retail decide clears with it
  }
  --- Namespace: the retail tutorial focus of the hub menus.
  VRFW.tutorial_focus = T

  --- VRFW.tutorial_focus.clear(): clears the tutorial focus as a hub's retail decide does before it opens a menu. Call: in a handler.
  function T.clear()
    VRFW.host.command(VRFW.commands.TEMP_VALUE_SET, T.KEY, 0)
    VRFW.host.command(VRFW.commands.SET_TEMP_BYTE_FLAG, T.BYTE, 0)
  end
end
