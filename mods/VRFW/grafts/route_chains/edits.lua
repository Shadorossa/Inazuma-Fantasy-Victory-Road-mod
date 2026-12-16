--@section vs_route_town_menu.OpenCommandSelect.RouteChainsReplace
  local vrfw_route_chain_menu = VRFW.route_chains.menu_for(a1) -- VRFW route_chains
  if (VRFW.route_board ~= nil and VRFW.route_board.piece_open ~= nil) and VRFW.route_board.piece_open(a1) then -- VRFW route_board: the piece ran its own flow (a gacha node)
    vrfw_route_chain_menu = nil
  else
    funcLuaCommand(VRFW.commands.OPEN_MENU_OBJECT, vrfw_route_chain_menu)
    VRFW.route_chains.parent_ui(vrfw_route_chain_menu, false)
  end

--@section vs_route_town_menu.OpenCommandSelect.RouteChains2
    return vrfw_route_chain_menu ~= nil and funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, vrfw_route_chain_menu) -- VRFW route_chains

--@section vs_route_town_menu.OpenCommandSelect.RouteChainsBefore
  if (VRFW.route_board ~= nil and VRFW.route_board.menu_closed ~= nil) then
    VRFW.route_board.menu_closed(a1) -- VRFW route_board: a mod's command row that wrote no retail result (the gacha's draw)
  end
  local vrfw_rch_g, vrfw_rch_d = VRFW.route_chains.picked(a1) -- VRFW route_chains
  if vrfw_rch_g ~= nil then
    funcLuaMenuCommand(VRFW.commands.LAYER_VISIBLE_ALL, VRFW.name_ids.mainmenu01_06_base_button_guide, false)
    funcLuaMenuCommand(VRFW.commands.CLOSE_LAYER_ARRAY, VRFW.name_ids.rpg00_05_menu_button_guide)
    funcLuaMenuCommand(VRFW.commands.CLOSE_LAYER_ARRAY, 9396745 --[[mainmenu01_07_button_guide]])
    funcLuaMenuCommand(VRFW.commands.CLOSE_LAYER, VRFW.name_ids.vsroute00_03_area_name_plate)
    funcLuaMenuCommand(VRFW.commands.CLOSE_LAYER, VRFW.name_ids.vsroute02_03_gametitle)
    n7 = vrfw_rch_d
    n8 = 0
    n25 = vrfw_rch_g
    funcLuaCommand(VRFW.commands.TEMP_VALUE_SET, 2437536560, n25)
    funcLuaCommand(VRFW.commands.TEMP_VALUE_SET, 2950461036, n7)
    funcLuaCommand(VRFW.commands.TEMP_VALUE_SET, 808875126, 0)
    funcLuaCommand(VRFW.commands.TEMP_VALUE_SET, 514031480, 0)
    funcLuaCommand(VRFW.commands.SET_TEMP_BYTE_FLAG, 3576447329, n8)
    flag16 = true
    if n21 ~= 2 then
      n21 = 3
    end
    DeleteNewRouteEffect()
    flag2 = false
    funcLuaMenuCommand(1558704558, n9, false)
    flag6 = false
    return
  end

--@section vs_route_town_menu.UpdatePieceAtcBalloon.RouteChains
  if not VRFW.route_chains.balloon_face(a3) then -- VRFW route_chains
    town_map_resource_team_and_c2 = 0
  end

--@section vs_route_town_menu.Step.RouteChains
  VRFW.route_chains.new_icon_step() -- VRFW route_chains
  VRFW.route_chains.reopen_step() -- VRFW route_chains: the chain board again after a chain match

--@section vs_route_town_menu.FinalizeMenu.RouteNodes
  VRFW.route_chains.new_icon(true) -- VRFW route_chains

--@section vs_route_town_menu.OnInit.RouteNodes
  VRFW.route_chains.repair_nodes() -- VRFW route_chains

--@section vs_route_town_menu.PreStep.RouteChains
    VRFW.route_chains.after_match() -- VRFW route_chains
