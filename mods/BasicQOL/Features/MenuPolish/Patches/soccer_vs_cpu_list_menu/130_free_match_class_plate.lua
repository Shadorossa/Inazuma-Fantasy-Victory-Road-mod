-- BasicQOL free match: the opponent's formation card shows no class icon once a team is chosen.
BasicQOL = BasicQOL or {}
if BasicQOL.free_match_plate == nil then
  local P = {
    CARD = VRFW.crc32("mainmenu90_34_cpu_team_formation"),
    CLASS_ICON = VRFW.crc32("_cpu_icon_class_dmy01"),
  }
  BasicQOL.free_match_plate = P
  VRFW.host.on("soccer_vs_cpu_list_menu", "UpdateFormation", {
    id = "BasicQOL.free_match_plate", phase = "after",
    fn = function(_, a1)
      if a1 ~= nil and a1 ~= 0 then
        VRFW.host.menu_command(VRFW.commands.SET_MESH_VISIBLE, P.CARD, P.CLASS_ICON, false, 0)
      end
    end,
  })
end
