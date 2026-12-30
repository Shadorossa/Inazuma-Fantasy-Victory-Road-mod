-- lua_patch.scope: menus (registers its paint at load)
-- Every layer whose layout carries the archetypes' icons (Menus/icon_row.toml, Menus/team_bonus_row.toml) starts with an
-- empty picture in each of them, before the script's own setup draws (VRFW.archetype.blank): the pitch plate in
-- any menu, and every layer of the team docks and of «Bonificaciones de equipo», as mods add copies of their box, frame
-- and rows there (VictoryRoadDeluxe's ball square is a copy of the dock's box: without this the game closed when the
-- dock drew it, 2026-12-25). A slot a layer does not have is left alone by the game. VRFW.archetype is a lazy library: read only in the paint.
if VRFW.host ~= nil and VRFW.paint ~= nil then
  local PLATE = VRFW.name_ids.soccer11_19_formation_team_build_button
  -- the menus where every layer may be a copy of one that carries the icons
  local COPIED_IN = { soccer_team_dock_menu = true, team_dock_menu = true, soccer_parameter_menu = true }
  local SCRIPT = VRFW.host.script()
  local EVERY_LAYER = COPIED_IN[SCRIPT] == true
  local MARKS = SCRIPT == "soccer_parameter_menu" and VRFW.name_ids.icon_archetype_marks or nil
  VRFW.paint.before_setup("VRFW.archetype_blank", function(layer, instance)
    if EVERY_LAYER or layer == PLATE then VRFW.archetype.blank(layer, instance, MARKS) end
  end)
end
