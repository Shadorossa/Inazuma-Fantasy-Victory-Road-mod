do
  -- The travel map of a walkable scene (docs/framework/menu-scene.md, walk_travel_*). While the scene walks:
  -- * the town change (L / R) is on and goes from town to town of walk_travel_towns, in order, instead of the retail
  --   pair (the South Cirrus town and the lodging town);
  -- * a town marker whose map is not one of walk_travel_places is hidden (marker and quest pop-up; the area's outline
  --   on the town picture stays) and its focus is refused, so it cannot be opened;
  -- * on an area map, a warp spot not in walk_travel_warps keeps its marker but takes no focus: it cannot be picked;
  -- * with walk_travel_view = "area" the menu opens straight on the area map (the flat map) of the walker's map, the
  --   engine's own way: the menu parameter the field's area map request writes is set before the menu sets up its town
  --   layer, so the engine loads and draws the area picture and calls the retail OpenAreaMap itself (calling the Lua
  --   zoom alone opened the area layers with no picture loaded: a blank white map with only the walker's arrow);
  --   Back on the area map closes the whole menu (OnFunction CLOSE) and L / R there close the area map for the
  --   retail town change, with the same parameter set again, so the new town opens on its area map too;
  -- * the layers of walk_travel_hide_layers stay hidden (the story's tab row, objective panel and day badge), and
  --   without walk_travel_quests the story's quest list and quest window never open and no area has a quest.
  -- Off the walk the retail functions answer as they are. The game's warp (ExecMapJumpByWarpId) does the travel.
  local STATE, SCENE = VRFW.commands.VRFW_MENU_SCENE_STATE, VRFW.commands.VRFW_MENU_SCENE
  local MARKER_INFO, MARKER_MAP = VRFW.commands.MAP_MARKER_INFO, 1   -- (marker, 1) -> has, the marker's map id
  local MARKER = VRFW.crc32("map01_04_map_marker")
  local POPUP = VRFW.crc32("map01_08_map_quest_popup")
  -- A town change needs at least two towns: one to leave and one to go to.
  local MIN_TOWNS = 2
  -- The retail map menu's view states (UpdateViewState) and its OnFunction ids: the menu's close, the town change left
  -- and right.
  local VIEW_TOWN, VIEW_AREA = 0, 1
  local CLOSE = 1498082772
  local TOWN_CHANGE = { [300255685] = true, [3958027430] = true }
  -- The menu parameter that opens the map menu on the area map of the walker's map: the engine's setup of the town
  -- layer reads it, deletes it and opens the area map itself (Ghidra v7.1.2: the setup FUN_1410d6970, the field's
  -- area map request FUN_14111b7a0 that writes it). Only its presence counts.
  local AREA_OPEN = 0x598348D8
  local flat = { view = VIEW_TOWN, backing = false, logged = false }
  local log = VRFW.logger.new("menu_scene")

  -- the walking scene's travel data (walk_travel_towns, walk_travel_places, walk_travel_warps), or nil
  local function travel()
    local state, key = VRFW.host.command(STATE)
    if state ~= "walking" then return nil end
    local sc = VRFW.host.command(SCENE, key)
    if type(sc) ~= "table" or #(sc.walk_travel_requests or {}) == 0 then return nil end
    return sc
  end

  local function listed(list, id)
    if type(list) ~= "table" or #list == 0 then return true end
    for _, v in ipairs(list) do
      if v == id then return true end
    end
    return false
  end

  -- a town marker the scene does not show
  local function hidden_marker(sc, marker)
    if type(sc.walk_travel_places) ~= "table" or #sc.walk_travel_places == 0 then return false end
    local has, map = VRFW.host.menu_command(MARKER_INFO, marker, MARKER_MAP)
    return not (has and listed(sc.walk_travel_places, VRFW.ids.unsigned(tonumber(map) or 0)))
  end

  -- whether the walking scene asks for the area map view
  local function flat_view(sc)
    return sc ~= nil and sc.walk_travel_view == "area"
  end

  -- whether the walking scene keeps the story's quests off its travel map
  local function no_quests(sc)
    return sc ~= nil and sc.walk_travel_quests ~= 1
  end

  -- The engine opens the menu's next town layer on the area map.
  local function ask_area_open()
    VRFW.param.replace(AREA_OPEN, 1, "plain")
  end

  -- Hides every instance of the scene's walk_travel_hide_layers; the retail functions that show them run first.
  local function hide_story(sc)
    if sc == nil or type(sc.walk_travel_hide_layers) ~= "table" then return end
    for _, layer in ipairs(sc.walk_travel_hide_layers) do
      VRFW.host.menu_command(VRFW.commands.LAYER_VISIBLE_ALL, layer, false)
    end
  end

  VRFW.host.wrap("IsEnableChangeTownMap", function(enabled_before)
    return function(...)
      local sc = travel()
      if sc and type(sc.walk_travel_towns) == "table" and #sc.walk_travel_towns >= MIN_TOWNS then return true end
      return enabled_before(...)
    end
  end, { id = "VRFW.travel_map.IsEnableChangeTownMap" })

  VRFW.host.wrap("GetChangeTownMapId", function(next_before)
    return function(town, dir, ...)
      local sc = travel()
      local list = sc and sc.walk_travel_towns
      if type(list) ~= "table" or #list < MIN_TOWNS then return next_before(town, dir, ...) end
      for i, t in ipairs(list) do
        if t.town == town then
          local n = list[i % #list + 1]
          log(string.format("travel map: town 0x%08X -> 0x%08X (%s)", town, n.town, tostring(n.map)))
          return n.town, n.map_id
        end
      end
      return list[1].town, list[1].map_id
    end
  end, { id = "VRFW.travel_map.GetChangeTownMapId" })

  VRFW.host.wrap("UpdateTownMapMarker", function(marker_before)
    return function(marker, ...)
      local r = table.pack(marker_before(marker, ...))
      local sc = travel()
      if sc and hidden_marker(sc, marker) then
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, MARKER, marker, false)
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, POPUP, marker, false)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.travel_map.UpdateTownMapMarker" })

  VRFW.host.wrap("UpdateTownMapFocus", function(focus_before)
    return function(marker, ...)
      local sc = travel()
      if sc and hidden_marker(sc, marker) then
        DisableTownMapFocus()
        return
      end
      return focus_before(marker, ...)
    end
  end, { id = "VRFW.travel_map.UpdateTownMapFocus" })

  -- The menu's script can stay loaded between two opens: each open starts on the town view again. An area-view scene
  -- asks the engine to open on the area map here, before the engine sets up the town layer.
  VRFW.host.wrap("OnInit", function(init_before)
    return function(...)
      flat.view, flat.backing, flat.logged = VIEW_TOWN, false, false
      local r = table.pack(init_before(...))
      if flat_view(travel()) then ask_area_open() end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.travel_map.OnInit" })

  VRFW.host.wrap("UpdateViewState", function(view_before)
    return function(view, ...)
      flat.view = view
      if view == VIEW_AREA and not flat.logged and flat_view(travel()) then
        flat.logged = true
        log("travel map: opened on the area map by the engine (walk_travel_view = area)")
      end
      return view_before(view, ...)
    end
  end, { id = "VRFW.travel_map.UpdateViewState" })

  -- The retail functions that show the story's layers (the tab row, the objective panel, the day badge): the scene's
  -- walk_travel_hide_layers are hidden again right after each, so they never draw.
  for _, name in ipairs({ "OnSetupLayer", "OnOpenEndLayer", "SetupHeaderTabIcon", "UpdateTabOffsetAnim", "UpdateTabText",
      "UpdatePurposeText", "UpdateSubPurposeText", "UpdateQuestPurposeInfo", "UpdateSubQuestPurposeInfo" }) do
    VRFW.host.wrap(name, function(show_before)
      return function(...)
        local r = table.pack(show_before(...))
        hide_story(travel())
        return table.unpack(r, 1, r.n)
      end
    end, { id = "VRFW.travel_map.hide." .. name })
  end

  -- Without walk_travel_quests: the story's quest list (the quest tab) and quest window stay closed, no area has a quest.
  for _, name in ipairs({ "OpenQuestMenu", "OpenQuestWindow" }) do
    VRFW.host.wrap(name, function(open_before)
      return function(...)
        if no_quests(travel()) then return end
        return open_before(...)
      end
    end, { id = "VRFW.travel_map.quests." .. name })
  end
  for _, name in ipairs({ "GetIsHaveQuestMapArea", "GetIsHaveQuestArea" }) do
    VRFW.host.wrap(name, function(has_before)
      return function(...)
        if no_quests(travel()) then return false end
        return has_before(...)
      end
    end, { id = "VRFW.travel_map.quests." .. name })
  end

  -- Back on the area map closes the whole menu (retail: back to the town view). A Back the area map takes for itself
  -- (a picked warp spot's prompt) stays retail: only its CloseAreaMap is turned into the menu's close.
  VRFW.host.wrap("OnBack", function(back_before)
    return function(...)
      if flat.view ~= VIEW_AREA or not flat_view(travel()) then return back_before(...) end
      flat.backing = true
      local r = table.pack(pcall(back_before, ...))
      flat.backing = false
      if not r[1] then error(r[2], 0) end
      return table.unpack(r, 2, r.n)
    end
  end, { id = "VRFW.travel_map.OnBack" })

  VRFW.host.wrap("CloseAreaMap", function(close_before)
    return function(...)
      if flat.backing and type(OnFunction) == "function" then
        log("travel map: Back on the area map closes the map")
        return OnFunction(CLOSE)
      end
      return close_before(...)
    end
  end, { id = "VRFW.travel_map.CloseAreaMap" })

  -- L / R on the area map: the town view comes back for the retail town change (it runs on the town view only), with
  -- the engine asked to open the new town's town layer on its area map.
  VRFW.host.wrap("OnFunction", function(function_before)
    return function(id, ...)
      if not TOWN_CHANGE[id] or flat.view ~= VIEW_AREA or not flat_view(travel()) or type(IsEnableChangeTownMap) ~= "function"
          or IsEnableChangeTownMap() ~= true then
        return function_before(id, ...)
      end
      local r = table.pack(pcall(function(...)
        CloseAreaMap()
        ask_area_open()
        return function_before(id, ...)
      end, ...))
      if not r[1] then error(r[2], 0) end
      return table.unpack(r, 2, r.n)
    end
  end, { id = "VRFW.travel_map.OnFunction" })

  VRFW.host.wrap("UpdateAreaMapFocus", function(area_focus_before)
    return function(focused, index, name, warp, enabled, open_map, ...)
      local sc = travel()
      if focused and sc and not listed(sc.walk_travel_warps, VRFW.ids.unsigned(tonumber(warp) or 0)) then
        return area_focus_before(false, index, name, 0, false, 0, ...)
      end
      return area_focus_before(focused, index, name, warp, enabled, open_map, ...)
    end
  end, { id = "VRFW.travel_map.UpdateAreaMapFocus" })
end
