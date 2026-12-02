-- The lineup screen's wait for the screens it opens (equip_menu ...) in loader.log (debug switch menu_flow,
-- VRFW.menu_flow): its own MENU_RESUME after the open is the end of the retail wait.
VRFW.host.install_at_init(function()
  VRFW.menu_flow.trace("team_dock_formation_menu", {
    menus = {"team_dock_formation_menu", "personal_plate_menu", "equip_menu"},
    commands = {"MENU_SUSPEND", "MENU_RESUME", "MENU_HIDE_SUSPEND", "MENU_SHOW_RESUME", "OPEN_MENU_OBJECT"},
  })
end)
