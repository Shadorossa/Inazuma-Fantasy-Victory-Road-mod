-- menu_scene (VRFW, docs/framework/menu-scene.md «Walkable scenes», walk_menu_tabs): the story's Start menu (retail
-- main_menu: its header tab row, L2 / R2 between the tabs, each tab's child menu under the header) as a walkable
-- scene's Start menu with the scene's tabs. The scene's field mode routes Start here (menus.main_menu); while the menu
-- is open over a walk whose scene declares walk_menu_tabs, the menu's own tab functions answer the scene's list:
-- GetSortOfTabs the tab types (a retail tab its own type, a scene tab FIRST_SCENE_TYPE + its place),
-- GetMenuObjectNameFromTabType each tab's child menu, SetupHeaderTabIcon and GetTabTextIdCRC a scene tab's icon and
-- title. The retail transition opens and closes the child menus. A scene tab opens a field menu (opens = menu), the
-- walk's travel map (travel), a list panel of rows (rows: «leave» asks and hands the walk over to the main menu, «menu»
-- opens a menu as the tab's child) or an OK window (notice). The focus tab is reached the retail way, as a click on
-- it (ReserveNextChildMenu); until then no other tab's child menu opens. Off the walk every function answers retail.
-- The patch can run after the menu's OnInit: each open is decided at the first hook that asks (decide).
if type(VRFW.host) == "table" and type(VRFW.host.on) == "function" then
  local STEM, ID = "main_menu", "VRFW.menu_scene.tabs."
  local Cmd = VRFW.commands
  local P = {
    STATE = Cmd.VRFW_MENU_SCENE_STATE,   -- () -> state, key, …
    SCENE = Cmd.VRFW_MENU_SCENE,         -- (key) -> table | ""
    TEXT_GET = Cmd.TEXT_GET,
    IS_MENU = Cmd.IS_EXIST_MENU,         -- (menu) -> true while it exists (the retail UpdateAndWaitChildMenu asks it)
    OPEN_MENU = Cmd.OPEN_MENU_OBJECT,
    IS_OPEN_LAYER = Cmd.IS_OPEN_LAYER,   -- (layer, instance) -> true once open
    LAYER_COUNT = Cmd.GET_CREATE_LAYER_NUM,
    LAYER_VISIBLE = Cmd.SET_LAYER_VISIBLE, OPEN_LAYER = Cmd.OPEN_LAYER,
    SPRITE = Cmd.SET_SPRITE, MESH_VISIBLE = Cmd.SET_MESH_VISIBLE,
    -- the header tab row (one instance per tab) and what the retail SetupHeaderTabIcon sends to an instance: the
    -- sprite target, the two icon meshes (named after the team dock icon they hold in the layout) and the mark it hides
    HEADER = VRFW.crc32("mainmenu90_02_2_header_tab_icon"),
    ICON_TARGET = 2979215319,
    ICON_ON_MESH = VRFW.crc32("icon_menu01_on"), ICON_OFF_MESH = VRFW.crc32("icon_menu01_off"),
    ICON_MARK = 1117970618,
    ICON_ON = "_on", ICON_OFF = "_off",   -- the sprite names of an icon of the atlas: <icon>_on / <icon>_off
    -- the menu call the retail UpdateAndWaitChildMenu makes before it opens a tab's child menu
    CHILD_READY = 3371594179,
    -- the first tab type of a scene tab: above every retail tab type (10 … 90), below no other
    FIRST_SCENE_TYPE = 1000,
    LEAVE_ASK = VRFW.crc32("vrfw_walk_leave_ask"),   -- VRFW Interface/MenuEngine/Texts/walk_pause.toml
    CLOSE_TRIES = 30,    -- frames the menu's own Back is asked again when it refuses (a child still busy)
  }
  local log = VRFW.logger.new("menu_scene, main_menu")
  -- This open of the menu (reset at FinalizeMenu): tabs = nil (not decided yet), false (retail) or the scene's tabs
  local run = {}

  local function reset()
    run = { tabs = nil }
  end
  reset()

  -- The scene's tabs when this menu is open over a walk that declares them, false otherwise; decided once per open.
  local function decide()
    if run.tabs ~= nil then return run.tabs end
    run.tabs = false
    local state, key = VRFW.host.command(P.STATE)
    if state ~= "walking" then return false end
    local sc = VRFW.host.command(P.SCENE, key)
    if type(sc) ~= "table" or type(sc.walk_menu_tabs) ~= "table" or #sc.walk_menu_tabs == 0 then return false end
    local tabs, by_type, types = {}, {}, {}
    for i, spec in ipairs(sc.walk_menu_tabs) do
      local t = spec.tab > 0 and spec.tab or (P.FIRST_SCENE_TYPE + i)
      tabs[i] = { index = i, type = t, spec = spec, travel = tonumber(sc.walk_travel_menu_id) or 0 }
      by_type[t], types[i] = tabs[i], t
      if spec.focus == 1 then run.focus = i end
    end
    run.tabs, run.by_type, run.types, run.key = tabs, by_type, types, key
    run.pending = run.focus ~= nil
    local shown = tonumber((VRFW.host.menu_command(P.LAYER_COUNT, P.HEADER))) or #tabs
    log("over the walkable scene", key, ":", #tabs, "tab(s), focus", tostring(run.focus))
    if #tabs > shown then log("WARNING:", #tabs, "tabs, the header row has", shown, "instances: the last ones do not show") end
    return tabs
  end

  -- The text of a text key in the game's language ("" when it has none).
  local function text(key)
    local s = VRFW.host.command(P.TEXT_GET, VRFW.crc32(tostring(key)))
    return type(s) == "string" and s or ""
  end

  -- The place of the current tab in the list (the retail GetFocusIdxByTabType of the menu's tab).
  local function current()
    return type(GetFocusIdxByTabType) == "function" and GetFocusIdxByTabType() or 0
  end

  -- Asks for the whole menu to close the retail way (its Back), on the next frames until it closes.
  local function close_start(why)
    if run.close_why == nil then
      run.close_why, run.close_tries = why, 0
      log("closing the Start menu:", why)
    end
  end

  -- Opens `row.menu_id` as the child menu of tab `entry`, as the retail UpdateAndWaitChildMenu opens a tab's child.
  local function open_child(entry, row)
    run.child = { index = entry.index, id = row.menu_id, seen = false }
    funcLuaMenuCommand(P.CHILD_READY, true)
    funcLuaCommand(P.OPEN_MENU, row.menu_id)
    if type(RegistPropValueFromScene) == "function" then RegistPropValueFromScene(row.menu_id) end
    log("tab", entry.spec.key, ": opened", row.menu, "as its child menu")
  end

  -- The rows tab: its list panel until a row is picked; Back on the list closes the Start menu, as Back in a child does.
  local function rows_flow(entry)
    local spec = entry.spec
    while true do
      local shown = {}
      for i, row in ipairs(spec.rows) do shown[i] = { label = text(row.label) } end
      local pick = VRFW.list_panel.show({ rows = shown, focus = 1, marked = 0 })
      if run.switched or run.close_why or run.closing then return end
      if pick == nil then
        close_start("Back on the list of tab " .. spec.key)
        return
      end
      local row = spec.rows[pick]
      if row.action == "menu" then
        open_child(entry, row)
        return
      end
      if VRFW.question.ask(text(P.LEAVE_ASK)) then
        local sc = VRFW.menu_scene_hand_over(log)
        if sc ~= nil then close_start("leave: yes, hand-over of " .. sc.key .. " asked") end
        return
      end
      log("leave: no, the list again")
    end
  end

  -- The flow a tab without a child menu runs when it becomes the current tab, or nil.
  local function flow_of(entry)
    local spec = entry.spec
    if spec.opens == "rows" and run.child == nil then
      return function() rows_flow(entry) end
    elseif spec.opens == "notice" then
      return function() VRFW.question.notice(text(spec.notice)) end
    end
    return nil
  end

  -- One frame of the current tab: its flow, and its child menu watched (one that closed by itself).
  local function tab_frame(entry)
    if run.flow then
      local ok, err = coroutine.resume(run.flow)
      if not ok then log("tab", entry.spec.key, "failed:", tostring(err)) end
      if not ok or coroutine.status(run.flow) == "dead" then run.flow = nil end
      return
    end
    if not run.flow_done then
      run.flow_done = true
      local fn = flow_of(entry)
      if fn then
        run.switched = false
        run.flow = coroutine.create(fn)
        return
      end
    end
    local child = run.child
    if child and child.index == entry.index then
      if VRFW.host.command(P.IS_MENU, child.id) == true then
        child.seen = true
      elseif child.seen then
        run.child, run.flow_done = nil, false   -- the child closed by itself: the tab's list again
      end
    elseif entry.spec.opens == "travel" and entry.travel ~= 0 then
      -- the travel map closes itself after a pick (its warp) or its own Back: the whole Start menu closes with it
      if VRFW.host.command(P.IS_MENU, entry.travel) == true then
        run.travel_seen = true
      elseif run.travel_seen then
        run.travel_seen = false
        close_start("the travel map closed")
      end
    end
  end

  -- The focus tab, reached the retail way once the header row is up; true while it is still on the way.
  local function focus_frame(now)
    if not run.pending then return false end
    if now == run.focus then
      run.pending = false
      log("focus tab", run.tabs[now].spec.key, "reached")
      return false
    end
    if now == 0 then
      run.pending = false
      log("WARNING: the menu's first tab is not in walk_menu_tabs: no focus tab")
      return false
    end
    if not run.focus_asked and VRFW.host.menu_command(P.IS_OPEN_LAYER, P.HEADER, 0) == true
        and type(ReserveNextChildMenu) == "function" then
      run.focus_asked = true
      ReserveNextChildMenu(run.focus - 1)
    end
    return true
  end

  VRFW.host.on(STEM, "GetSortOfTabs", { id = ID .. "list", phase = "around", fn = function(nxt, ...)
    if decide() then return run.types end
    return nxt(...)
  end })

  VRFW.host.on(STEM, "GetMenuObjectNameFromTabType", { id = ID .. "child", phase = "around", fn = function(nxt, t, ...)
    local entry = decide() and run.by_type[t] or nil
    if entry == nil then return nxt(t, ...) end
    -- no other tab's child opens on the way to the focus tab; a child that closed by itself is not asked again
    if run.pending and entry.index ~= run.focus then return 0 end
    if run.close_why and entry.index == current() then return 0 end
    local spec = entry.spec
    if spec.tab > 0 then return nxt(t, ...) end
    if spec.opens == "menu" then return spec.menu_id end
    if spec.opens == "travel" then return entry.travel end
    if run.child and run.child.index == entry.index then return run.child.id end
    return 0
  end })

  VRFW.host.on(STEM, "SetupHeaderTabIcon", { id = ID .. "icon", phase = "around", fn = function(nxt, index, ...)
    local entry = decide() and run.tabs[(tonumber(index) or -1) + 1] or nil
    if entry == nil or entry.spec.tab > 0 then return nxt(index, ...) end
    local icon = entry.spec.icon
    funcLuaMenuCommand(P.LAYER_VISIBLE, P.HEADER, index, true)
    funcLuaMenuCommand(P.OPEN_LAYER, P.HEADER, index)
    funcLuaMenuCommand(P.SPRITE, P.HEADER, P.ICON_TARGET, VRFW.crc32(icon .. P.ICON_ON), P.ICON_ON_MESH, 0, index)
    funcLuaMenuCommand(P.SPRITE, P.HEADER, P.ICON_TARGET, VRFW.crc32(icon .. P.ICON_OFF), P.ICON_OFF_MESH, 0, index)
    funcLuaMenuCommand(P.MESH_VISIBLE, P.HEADER, P.ICON_MARK, false, index)
  end })

  VRFW.host.on(STEM, "GetTabTextIdCRC", { id = ID .. "title", phase = "around", fn = function(nxt, t, ...)
    local entry = decide() and run.by_type[t] or nil
    if entry == nil or entry.spec.tab > 0 then return nxt(t, ...) end
    return VRFW.crc32(entry.spec.title)
  end })

  -- A tab change (L2 / R2, a click; a step of 0 changes nothing): the list panel of the tab left closes and nothing of
  -- that tab is watched until the next tab is the current one (the retail transition closes its child first).
  VRFW.host.on(STEM, "ReserveTransitChildMenu", { id = ID .. "switch", phase = "around", fn = function(nxt, step, ...)
    if decide() and (tonumber(step) or 0) ~= 0 then
      run.switching, run.travel_seen = true, false
      if run.flow then
        run.switched = true
        VRFW.list_panel.close()
      end
    end
    return nxt(step, ...)
  end })

  VRFW.host.on(STEM, "OnBack", { id = ID .. "back", phase = "around", fn = function(nxt, ...)
    local r = table.pack(nxt(...))
    if decide() and r[1] ~= 1 then run.closing = true end
    return table.unpack(r, 1, r.n)
  end })

  VRFW.host.on(STEM, "SceneStep", { id = ID .. "step", phase = "after", fn = function()
    if not decide() or run.closing then return end
    if run.close_why then
      run.close_tries = run.close_tries + 1
      OnBack()
      if not run.closing and run.close_tries >= P.CLOSE_TRIES then
        log("FAILED: the Start menu refused to close", P.CLOSE_TRIES, "times:", run.close_why)
        run.close_why = nil
      end
      return
    end
    local now = current()
    if focus_frame(now) then return end
    if now ~= run.index then
      run.index, run.flow_done, run.child, run.travel_seen, run.switching = now, false, nil, false, false
    end
    local entry = run.tabs[now]
    if entry and (not run.switching or run.flow) then tab_frame(entry) end
  end })

  VRFW.host.on(STEM, "FinalizeMenu", { id = ID .. "closed", phase = "after", fn = function()
    if run.flow then VRFW.list_panel.close() end
    reset()
  end })
end
