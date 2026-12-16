-- VRFW route_walk BEGIN: a route node with [VRFW.RouteNode.Walk] (docs/framework/route-board.md §14). Accept on the
-- open node enters the field mode VRFW.route_walk and jumps to the node's walk map (its stadium) instead of opening
-- the node; the field's own HUD script (rpg_info_window 152_route_walk.lua) opens the node from its point by
-- arming VRFW.route_walk.P_OPEN and going back to the board; the board's OnInit leaves the field mode, puts the game
-- clock back and opens the node again (VRFW.route_chains.reopen_arm: as after a chain match).
-- A walk with `Board = "overhead"`: the field script picks a tile over the map and comes back with it
-- (VRFW.route_walk.P_PICK): the board opens the node again with that tile picked at once (the chain board's auto-pick)
-- and plays it as every chain match; after such a chain match the board walks in again and asks for the view from
-- above at the arrival (P_VIEW) instead of opening the chain board on the board.
VRFW.route_walk = VRFW.route_walk or {}
do -- no main-chunk local of the merged board script (its 200-local limit)
  local RW = VRFW.route_walk
  RW.FIELD_MODE = "VRFW.route_walk"
  RW.CMD = {
    WALK = @crc:CMND_VRFW_TEAM_ROUTE_NODE_WALK@,   -- (node index) -> map | 0, "x,y,z,facing" | "", "x,z,radius", "hour", …, enter
    MAP_ENTRY = @crc:CMND_VRFW_MAP_WALK_ENTRY@,    -- (map) -> x, y, z, facing: the map's usual place (VRFW.Map.Walk)
    ENTER = @crc:CMND_VRFW_FIELD_ENTER@,           -- (key, walker, map) -> ok, code
    LEAVE = @crc:CMND_VRFW_FIELD_LEAVE@,           -- () -> true
    MAP_JUMP = 664962748,                          -- CMND_RESERVE_MAP_JUMP (map, x, y, z, facing, …, force)
    SET_TEMP_BIT = 3964465990,                     -- CMND_SET_TEMP_BIT_FLAG (bit, on)
    GET_HOUR = 2699469160,                         -- (0) -> the game clock's hour
    SET_TIME = 3150555844,                         -- (hour, minute): the game clock
    UPDATE_DAY_TIME = 3543065019,                  -- CMND_UPDATE_DAY_TIME ()
    CLOSE_GUIDE = VRFW.commands.LAYER_VISIBLE_ALL,                      -- menu (layer, on)
  }
  RW.BACK_TO_BOARD_BIT = 1255964678   -- the retail «back to the board» temp bit: off, the board is not re-reserved by the map jump
  RW.GUIDE = 1138543975               -- mainmenu01_06_base_button_guide
  -- game params (they outlive the board's VM): the hour before the walk (+1), the walking node's slot, the node to open
  RW.P_HOUR = VRFW.crc32("vrfw_route_walk_hour")
  RW.P_SLOT = VRFW.crc32("vrfw_route_walk_slot")
  RW.P_OPEN = VRFW.crc32("vrfw_route_walk_open")
  RW.P_PICK = VRFW.crc32("vrfw_route_walk_pick")     -- the tile picked over the map (overhead walks)
  RW.P_VIEW = VRFW.crc32("vrfw_route_walk_view")     -- the view from above opens at the arrival
  RW.P_AUTO = 274178398                              -- crc32 vrfw_chain_autopick: the chain board plays this tile at once
  RW.HANDOVER = nil                                  -- the node's slot while a reopen asked by the walk runs (no walk)
  -- read by the field HUD's frames (rpg_info_window 152_route_walk.lua): the node's index and piece
  RW.P_NODE = VRFW.crc32("vrfw_route_walk_node")
  RW.P_PIECE = VRFW.crc32("vrfw_route_walk_piece")
  -- the menu scenes' «field HUD hidden» param (VRFW.field_hud): the story HUD stays hidden while walking
  RW.P_HUD_OFF = VRFW.crc32("vrfw_menu_scene_hud_off")

  function RW.log(...)
    VRFW.logger.new("route_walk")(...)
  end

  -- The walk of route node `node` (a VRFW.route_nodes node), or nil. A walk declared `Enter = false` is only its chain
  -- board's static picture, so it is nil here and the node opens at once (no map load, no field mode).
  function RW.of_node(node)
    local map, entry, point, hour, _, _, _, _, overhead, _, _, _, _, enter = VRFW.host.command(RW.CMD.WALK, node.i)
    if type(map) ~= "number" or map == 0 or enter == false then
      return nil
    end
    local e, p = VRFW.route_nodes.csv(entry), VRFW.route_nodes.csv(point)
    if #e == 0 then -- the node names no arrival: the map's own
      e = {VRFW.host.command(RW.CMD.MAP_ENTRY, map)}
    end
    if #e < 4 or #p < 3 then
      return nil
    end
    return {map = map, x = e[1], y = e[2], z = e[3], rot = e[4], px = p[1], pz = p[2], radius = p[3], hour = tonumber(hour) or -1,
            overhead = overhead == true}
  end

  -- Accept on board piece index `piece`: walks into its node's map; true when the walk started (the board closes).
  function RW.enter(piece)
    local ok, slot = funcLuaCommand(VRFW.commands.PIECE_INFO, piece, 6)
    if not ok or VRFW.route_nodes == nil then
      return false
    end
    local reopen = VRFW.route_chains ~= nil and VRFW.route_chains.REOPEN ~= nil
    if not reopen then
      RW.HANDOVER = nil             -- a hand-over whose reopen was dropped: nothing of it is left for a plain Accept
      VRFW.param.clear(RW.P_AUTO)
    end
    if reopen and RW.HANDOVER == slot then
      RW.HANDOVER = nil
      return false -- the walk asked the board to open the node (its point, or a tile picked over the map): no walk
    end
    local node = VRFW.route_nodes.load().bySlot[slot]
    local w = node ~= nil and RW.of_node(node) or nil
    if w == nil or (reopen and not w.overhead) then
      return false -- a reopen after a chain match opens the chain board on the board, except for an overhead walk
    end
    local entered, code = VRFW.host.command(RW.CMD.ENTER, RW.FIELD_MODE, 0, w.map)
    if entered ~= true then
      RW.log("node slot", slot, ": field mode", RW.FIELD_MODE, "NOT entered (code", tostring(code), "): the node opens instead")
      return false
    end
    VRFW.param.set(RW.P_SLOT, slot)
    VRFW.param.set(RW.P_NODE, node.i)
    VRFW.param.set(RW.P_PIECE, node.piece)
    VRFW.param.set(RW.P_HUD_OFF, 1)
    VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
    VRFW.param.clear(RW.P_OPEN)
    VRFW.param.clear(RW.P_PICK)
    VRFW.param.clear(RW.P_VIEW)
    if reopen then
      VRFW.param.set(RW.P_VIEW, 1) -- back from a chain match: the view from above opens at the arrival
    end
    if w.hour >= 0 then
      local cur = funcLuaCommand(RW.CMD.GET_HOUR, 0)
      if type(cur) == "number" then
        VRFW.param.set(RW.P_HOUR, cur + 1)
      end
      local h = math.floor(w.hour)
      funcLuaCommand(RW.CMD.SET_TIME, h, math.floor((w.hour - h) * 60 + 0.5))
    end
    funcLuaCommand(RW.CMD.SET_TEMP_BIT, RW.BACK_TO_BOARD_BIT, false)
    funcLuaCommand(RW.CMD.MAP_JUMP, w.map, w.x, w.y, w.z, w.rot, false, false, false, false, false, true)
    VRFW.route_board.L.flag5 = true    -- the board closes for this map jump
    VRFW.route_board.L.flag16 = false  -- no match hand-over
    funcLuaMenuCommand(RW.CMD.CLOSE_GUIDE, RW.GUIDE, false)
    RW.log(string.format("node slot %d (piece %d): walk into map 0x%08X at (%.2f, %.2f, %.2f) facing %.0f, hour %s",
      slot, piece, w.map, w.x, w.y, w.z, w.rot, w.hour >= 0 and tostring(w.hour) or "kept"))
    CloseMenuWithFade(false)
    return true
  end

  -- The board opens (OnInit): the walk is over (the field mode left, the game clock back); its node opens again when the
  -- walk asked for it at the node's point.
  function RW.board_init()
    if not VRFW.param.has(RW.P_SLOT) then
      return
    end
    local slot = VRFW.param.get(RW.P_SLOT)
    VRFW.param.clear(RW.P_SLOT)
    VRFW.param.clear(RW.P_NODE)
    VRFW.param.clear(RW.P_PIECE)
    VRFW.param.clear(RW.P_HUD_OFF)
    VRFW.menu_event.emit("VRFW.menu_scene.hud")   -- the field HUD menus ask the hide param again (087_field_hud.lua)
    VRFW.host.command(RW.CMD.LEAVE)
    if VRFW.param.has(RW.P_HOUR) then
      local saved = VRFW.param.get(RW.P_HOUR) or 0
      VRFW.param.clear(RW.P_HOUR)
      if saved > 0 then
        funcLuaCommand(RW.CMD.SET_TIME, saved - 1, 0)
        funcLuaCommand(RW.CMD.UPDATE_DAY_TIME)
      end
    end
    VRFW.param.clear(RW.P_VIEW)
    local open = VRFW.param.has(RW.P_OPEN)
    VRFW.param.clear(RW.P_OPEN)
    local pick = VRFW.param.has(RW.P_PICK) and math.floor(tonumber(VRFW.param.get(RW.P_PICK)) or 0) or 0
    VRFW.param.clear(RW.P_PICK)
    RW.log("back on the board from the walk of node slot", slot,
      pick > 0 and (": tile " .. pick .. " picked over the map is played") or (open and ": the node opens" or ""))
    if (open or pick > 0) and VRFW.route_chains ~= nil and VRFW.route_chains.reopen_arm ~= nil then
      if pick > 0 then
        VRFW.param.set(RW.P_AUTO, pick)
      end
      RW.HANDOVER = slot
      VRFW.route_chains.reopen_arm(slot)
    end
  end

  VRFW.host.on("vs_route_town_menu", "OnInit", {id = "VRFW.route_walk", phase = "before", fn = function()
    RW.board_init()
  end})
end
-- VRFW route_walk END
