--@section vs_route_town_menu.OnInit.RouteNodes
  VRFW.route_maps.sync() -- VRFW route_maps

--@section vs_route_town_menu.OnSetupLayer.RouteNodes
  elseif a1 == VRFW.name_ids.vsroute00_01_01_route_map and VRFW.route_maps.active() ~= nil then -- VRFW route_maps
    VRFW.route_maps.setup_tiles(a1, a2)

--@section vs_route_town_menu.SetupTownMap.RouteNodes
  if a1 == VRFW.name_ids.vsroute00_01_01_route_map then -- VRFW route_maps
    VRFW.route_maps.setup_tiles(a1, a2)
  end

--@section vs_route_town_menu.OpenCommandSelect.RouteMaps
  local vrfw_rm_to, vrfw_rm_from_type, vrfw_rm_to_type = VRFW.route_maps.portal(a1) -- VRFW route_maps
  if vrfw_rm_to ~= nil then
    DisableMapControl()
    local vrfw_rm_from = n14
    n14 = vrfw_rm_to
    funcLuaCommand(VRFW.commands.PARAM_DELETE, 2864399934)
    funcLuaCommand(VRFW.commands.PARAM_SET, 2864399934, 0, vrfw_rm_to_type, 1)
    funcLuaCommand(VRFW.commands.PARAM_DELETE, 3043789489)
    funcLuaCommand(VRFW.commands.PARAM_SET, 3043789489, 0, vrfw_rm_from_type, 1)
    StartWarpPiece(vrfw_rm_from, false)
    WaitFrame(GetWarpFadeOutDelayTime())
    StartMapChange(false)
    n11 = vrfw_rm_to
    return
  end
