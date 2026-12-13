--@section vs_route_town_menu.OpenCommandSelect.RouteChainsReplace
  local vrfw_route_chain_menu = VRFW.route_chains.menu_for(a1) -- VRFW route_chains
  if (VRFW.route_board ~= nil and VRFW.route_board.piece_open ~= nil) and VRFW.route_board.piece_open(a1) then -- VRFW route_board: the piece ran its own flow (a gacha node)
    vrfw_route_chain_menu = nil
  else
    funcLuaCommand(433545986 --[[CMND_OPEN_MENU_OBJECT]], vrfw_route_chain_menu)
    VRFW.route_chains.parent_ui(vrfw_route_chain_menu, false)
  end

--@section vs_route_town_menu.OpenCommandSelect.RouteChains2
    return vrfw_route_chain_menu ~= nil and funcLuaMenuCommand(2231168902 --[[CMND_IS_EXIST_MENU_OBJECT?]], vrfw_route_chain_menu) -- VRFW route_chains

--@section vs_route_town_menu.OpenCommandSelect.RouteChainsBefore
  if (VRFW.route_board ~= nil and VRFW.route_board.menu_closed ~= nil) then
    VRFW.route_board.menu_closed(a1) -- VRFW route_board: a mod's command row that wrote no retail result (the gacha's draw)
  end
  local vrfw_rch_g, vrfw_rch_d = VRFW.route_chains.picked(a1) -- VRFW route_chains
  if vrfw_rch_g ~= nil then
    funcLuaMenuCommand(2171393651, 1138543975 --[[mainmenu01_06_base_button_guide]], false)
    funcLuaMenuCommand(2323943931 --[[CMND_CLOSE_LAYER_ARRAY?]], 1423637364 --[[rpg00_05_menu_button_guide]])
    funcLuaMenuCommand(2323943931 --[[CMND_CLOSE_LAYER_ARRAY?]], 9396745 --[[mainmenu01_07_button_guide]])
    funcLuaMenuCommand(1273612389 --[[CMND_CLOSE_LAYER]], 3905678584)
    funcLuaMenuCommand(1273612389 --[[CMND_CLOSE_LAYER]], 139522149)
    n7 = vrfw_rch_d
    n8 = 0
    n25 = vrfw_rch_g
    funcLuaCommand(2565779025, 2437536560, n25)
    funcLuaCommand(2565779025, 2950461036, n7)
    funcLuaCommand(2565779025, 808875126, 0)
    funcLuaCommand(2565779025, 514031480, 0)
    funcLuaCommand(667984508 --[[CMND_SET_TEMP_BYTE_FLAG]], 3576447329, n8)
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
