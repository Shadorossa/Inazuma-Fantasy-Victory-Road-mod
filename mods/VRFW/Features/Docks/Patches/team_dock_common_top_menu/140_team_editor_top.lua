if VRFW.host ~= nil then
  VRFW.host.on("team_dock_common_top_menu", "SetVisibleHeaderTeamDoc", {
    id = "menu_engine.team_editor_top_dock_line", phase = "around",
    fn = function(nxt, shown, ...)
      if shown and type(VRFW.team_editor) == "table" and VRFW.team_editor.foreign() ~= nil then
        return nxt(false, ...)
      end
      return nxt(shown, ...)
    end,
  })
  -- the editor hides its host's background once this menu's own stands (081_team_editor.lua, HostCover)
  VRFW.host.on("team_dock_common_top_menu", "OnOpenEndLayer", {
    id = "menu_engine.team_editor_top_shown", phase = "after", create = true,
    fn = function(_, layer)
      if layer == VRFW.name_ids.mainmenu90_00_background and type(VRFW.team_editor) == "table" then
        VRFW.param.set(VRFW.team_editor.TOP_SHOWN_KEY, 1)
      end
    end,
  })
end
