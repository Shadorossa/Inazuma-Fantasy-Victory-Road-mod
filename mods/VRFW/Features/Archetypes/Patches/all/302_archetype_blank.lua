-- lua_patch.scope: menus (registers its paint at load)
-- Every layer whose layout carries the archetypes' icons (Menus/icon_row.toml, Menus/team_bonus_row.toml) starts with an
-- empty picture in each of them, before the script's own setup draws (VRFW.archetype.blank): the team dock's box and
-- the pitch plate in any menu, and on «Bonificaciones de equipo» every layer, as mods add copies of its frame and rows
-- there. A slot a layer does not have is left alone by the game. VRFW.archetype is a lazy library: read only in the paint.
if VRFW.host ~= nil and VRFW.paint ~= nil then
  local CARRIERS = {
    [VRFW.name_ids.team00_14_build_type_icon] = true,
    [VRFW.name_ids.soccer11_19_formation_team_build_button] = true,
  }
  local BONUSES = VRFW.host.script() == "soccer_parameter_menu"
  local MARKS = BONUSES and VRFW.name_ids.icon_archetype_marks or nil
  VRFW.paint.before_setup("VRFW.archetype_blank", function(layer, instance)
    if BONUSES or CARRIERS[layer] then VRFW.archetype.blank(layer, instance, MARKS) end
  end)
end
