--@section vs_route_town_menu.OnInit.RouteNodes
  VRFW.route_nodes.open_start_neighbours() -- VRFW route_nodes
  VRFW.route_nodes.sync(false) -- VRFW route_nodes

--@section vs_route_town_menu.OnSetupLayer.RouteNodes
  elseif a1 == VRFW.route_nodes.ROAD_LAYER then -- VRFW route_nodes
    VRFW.route_nodes.road_setup(a2)

--@section vs_route_town_menu.SetupTownMap.RouteNodes
  VRFW.route_nodes.roads() -- VRFW route_nodes

--@section vs_route_town_menu.OnEnter.RouteNodes
          local chronicle_lock_status = VRFW.route_nodes.refused(ret3, funcLuaCommand(3394595467 --[[CMND_GET_CHRONICLE_LOCK_STATUS]], ret3, 1)) -- VRFW route_nodes

--@section vs_route_town_menu.OnEnter.RouteNodesBefore
            s = VRFW.route_nodes.locked_text(ret3, s) -- VRFW route_nodes

--@section vs_route_town_menu.UpdatePieceAtcBalloon.RouteNodes
  local guide_text_id = VRFW.route_nodes.guide_text(a3, GetGuideTextId(a3)) -- VRFW route_nodes

--@section vs_route_town_menu.CheckCharaMoveTownMapPiece.RouteNodes
  t9 = VRFW.route_nodes.off_road(VRFW.route_nodes.path(funcLuaMenuVSRouteTownCommand(111188339, n14, n11))) -- VRFW route_nodes

--@section vs_route_town_menu.UpdateMapScroll.RouteNodes
  VRFW.route_nodes.scroll_start(n15) -- VRFW route_nodes

--@section vs_route_town_menu.UpdateMapScroll.RouteNodesBefore
  VRFW.route_nodes.scroll_end() -- VRFW route_nodes

--@section vs_route_town_menu.UpdateScrollPos.RouteNodes
  a1, a2 = VRFW.route_nodes.scroll_rail(a1, a2) -- VRFW route_nodes

--@section vs_route_town_menu.ScrollToPieceByDpad.RouteNodes
  if VRFW.route_nodes.hidden(a1) then -- VRFW route_nodes
    return
  end

--@section vs_route_town_menu.UpdatePieceFocus.RouteNodes
  if VRFW.route_nodes.hidden(a2) then -- VRFW route_nodes
    a1 = -1
    a2 = -1
  end

--@section vs_route_town_menu.UpdateTownMapPiece.RouteNodes
  VRFW.route_nodes.piece_scale(a1, a2, a3) -- VRFW route_nodes

--@section vs_route_town_menu.UpdatePlacementPiece.RouteNodes
  if VRFW.route_nodes.hidden(a2) then -- VRFW route_nodes
    a2 = -1
    a4 = nil
    a5 = nil
    a6 = false
  end

--@section vs_route_town_menu.WaitPieceOpenEffect.RouteNodes
  VRFW.route_nodes.reveal_pieces(a1) -- VRFW route_nodes

--@section vs_route_town_menu.UpdateClearEffect.RouteNodes
  if VRFW.route_nodes.sync(true) then -- VRFW route_nodes
    VRFW.route_nodes.roads()
  end
