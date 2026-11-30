-- A won board row of a ranked difficulty records its rank (VRFW.route_rank, docs/framework/route-board.md section 3b)
-- when the board takes the match result back, before the retail clear and every mod's own clear rule.
if VRFW.host ~= nil then
  VRFW.host.on("vs_route_town_menu", "VRFW.route_board.clear", {id = "VRFW.route_rank", phase = "before", fn = function(c)
    if type(c) == "table" and c.ok and VRFW.route_rank ~= nil then
      VRFW.route_rank.record(c.slot, c.diff, c.kind == VRFW.route_rank.GATE_EVENT and "gate" or "route")
    end
  end})
end
