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
  --   retail town change; the parameter is set again only toward the walker's own town (the one the menu opened on),
  --   which opens on its area map again; any other town opens on its town view, where A opens its area map;
  -- * the layers of walk_travel_hide_layers stay hidden (the story's tab row, objective panel and day badge), and
  --   without walk_travel_quests the story's quest list and quest window never open and no area has a quest.
  -- * a town whose field menu is another one (walk_travel_town_menus: the game's twin map_menu_raimon draws the Raimon
  --   picture, map_menu does not) is not changed to in place: the town change closes this menu and reserves that one,
  --   handing it the town (the same menu parameters ChangeTownMap writes; the engine's setup of the town layer reads
  --   them) and the walker's own town (the area map is asked only there).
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
  -- The menu parameter that opens the map menu on the area map of the walker's own map: the engine's setup of the town
  -- layer reads it, deletes it and opens the area map of the walker's map (Ghidra v7.2.1: the setup FUN_1410e2f20 sets
  -- the shown map to the walker's, menu +0x1E8C = +0x1E60). Only its presence counts. Only the walker's own town holds
  -- that map: asked for another town, the engine keeps the walker's map as the shown one with an area that does not
  -- list it, and its next L / R (the floor change FUN_1410dec50) reads a null floor entry (crash 2026-12-03 13:49,
  -- nie+0x10DECD5 read of 0x18).
  local AREA_OPEN = 0x598348D8
  -- The menu parameters retail ChangeTownMap writes before it reopens the town layer: the town to show and its map
  -- (the engine's setup of the town layer, v7.2.1 FUN_1410e2f20, reads and deletes the town one); and VRFW's own one
  -- that hands the walker's town (flat.home) to the menu a town change opens.
  local TOWN_SHOWN, TOWN_MAP = 0x6B19BCC4, 0x8C9ED420
  local HOME = "vrfw_travel_map_home"
  -- view: the menu's view; home: the town the menu opened on (the walker's own town, the first town change's start)
  -- handoff: the town entry a town change leaves this menu for (its own field menu), until ChangeTownMap runs
  local flat = { view = VIEW_TOWN, backing = false, logged = false, home = nil, handoff = nil }
  local log = VRFW.logger.new("menu_scene")

  -- The walking scene's travel data, asked again only after the menu scene's state feed told a change (and at each
  -- open): sc = the scene's declaration while it walks with travel requests, else nil.
  local scene = { sc = nil, stale = true, listening = false }
  local function travel()
    if not scene.listening then
      scene.listening = true
      local news = VRFW.menu_scene ~= nil and VRFW.menu_scene.on_state
      if not (news and news("VRFW.travel_map.state", function() scene.stale = true end)) then
        log("travel map: the menu scene's state news does not reach this menu: its state is read once per open")
      end
    end
    if not scene.stale then return scene.sc end
    scene.stale, scene.sc = false, nil
    local state, key = VRFW.host.command(STATE)
    if state ~= "walking" then return nil end
    local sc = VRFW.host.command(SCENE, key)
    if type(sc) ~= "table" or #(sc.walk_travel_requests or {}) == 0 then return nil end
    scene.sc = sc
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
      flat.home = flat.home or town
      local n, here = list[1], nil
      for i, t in ipairs(list) do
        if t.town == town then
          n, here = list[i % #list + 1], t
          break
        end
      end
      local menu = tonumber(n.menu_id) or 0
      if here and menu ~= 0 and menu ~= (tonumber(here.menu_id) or 0) then
        flat.handoff = n
        log(string.format("travel map: town 0x%08X -> 0x%08X (%s) is drawn by field menu 0x%08X: this menu hands over",
          town, n.town, tostring(n.map), menu))
        return n.town, n.map_id
      end
      -- an area-view scene opens the walker's own town on its area map; any other town opens on its town view (A on
      -- its marker opens that area map the engine's way)
      local area = flat_view(sc) and n.town == flat.home
      if area then ask_area_open() end
      log(string.format("travel map: town 0x%08X -> 0x%08X (%s), on its %s", town, n.town, tostring(n.map),
        area and "area map (the walker's town)" or "town view"))
      return n.town, n.map_id
    end
  end, { id = "VRFW.travel_map.GetChangeTownMapId" })

  -- The hand-over of a town another field menu draws: the town and its map for the next menu's town layer, the walker's
  -- town, then this menu closes and the other one is reserved (it opens once this one is gone, as a field menu).
  VRFW.host.wrap("ChangeTownMap", function(change_before)
    return function(town, map, ...)
      local n = flat.handoff
      if n == nil or type(OnFunction) ~= "function" then return change_before(town, map, ...) end
      flat.handoff = nil
      VRFW.param.replace(TOWN_SHOWN, n.town)
      VRFW.param.replace(TOWN_MAP, n.map_id)
      VRFW.param.replace(HOME, flat.home)
      OnFunction(CLOSE)
      local ok, why = VRFW.host.command(VRFW.commands.VRFW_FIELD_MENU_OPEN, n.menu_id)
      log(string.format("travel map: field menu 0x%08X %s for town 0x%08X", VRFW.ids.unsigned(n.menu_id),
        ok == true and "reserved" or ("not reserved: " .. tostring(why)), n.town))
    end
  end, { id = "VRFW.travel_map.ChangeTownMap" })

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
      flat.view, flat.backing, flat.logged, flat.handoff = VIEW_TOWN, false, false, nil
      local home = VRFW.param.take(HOME)
      flat.home = home and VRFW.ids.unsigned(tonumber(home) or 0) or nil
      local handed = VRFW.param.has(TOWN_SHOWN) and VRFW.ids.unsigned(tonumber(VRFW.param.get(TOWN_SHOWN)) or 0) or nil
      scene.stale, scene.listening = true, false
      local r = table.pack(init_before(...))
      -- a menu handed another town opens on that town's view; the walker's own town on its area map
      if flat_view(travel()) and (handed == nil or handed == flat.home) then ask_area_open() end
      if handed ~= nil then log(string.format("travel map: opened on town 0x%08X, handed over", handed)) end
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

  -- L / R on the area map: the town view comes back for the retail town change (it runs on the town view only); the
  -- town change asks the engine for the area map only on the walker's own town (GetChangeTownMapId above).
  VRFW.host.wrap("OnFunction", function(function_before)
    return function(id, ...)
      if not TOWN_CHANGE[id] or flat.view ~= VIEW_AREA or not flat_view(travel()) or type(IsEnableChangeTownMap) ~= "function"
          or IsEnableChangeTownMap() ~= true then
        return function_before(id, ...)
      end
      local r = table.pack(pcall(function(...)
        CloseAreaMap()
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
