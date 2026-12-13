-- The story team dock's opens of the screens over it (Habilidades, Vínculo de Afinidad, ...) in loader.log (debug
-- switch menu_flow, VRFW.menu_flow): its hide of itself before each open and its show after (owner 2026-12-10: in
-- story the dock stayed drawn over the move list). This script has no framework host: only the commands are traced.
VRFW.host.install_at_init(function()
  VRFW.menu_flow.trace("team_dock_menu_soccer_battle", {
    menus = {"team_dock_menu", "main_menu", "personal_plate_menu", "ability_list_menu", "kizuna_menu",
      "equip_aura_skill_menu", "chara_bank_menu", "soccer_formation_menu", "equip_menu"},
    commands = {"MENU_SUSPEND", "MENU_RESUME", "MENU_HIDE_SUSPEND", "MENU_SHOW_RESUME", "OPEN_MENU_OBJECT"},
  })
end)
