-- VRFW_MATCH_EXIT in soccer_top_menu (Competición), the menu side of match_exit (lua\menu\_all\014_match_exit.lua).
-- After a match this hub opens first, then routes on by itself to the menu the match was started from: its background
-- layer's OnOpenLayer reads the game's return menu (3163201916) and runs MoveToVsCpuMenuCoroutine / OpenList (the
-- free-match list), MoveToVsMydockMenuCoroutine («Competir contra mis equipos») or RunManageCoroutine (online). Under
-- the cover those calls mark the hub as passed through: the menu they open lands (releases the cover). With no return
-- menu the hub itself is the landing: the cover is released once its background layer finished opening (the moment
-- the game's own code fades the hub in). The cover (bright-fade layer 1) is drawn under the hub's layers and the
-- game's layer-0 fade-in at the background's open end shows them: a hub routing on to the free-match list under the
-- cover is suspended right before that fade-in (as OpenList(true) does later), so only the list is ever seen.
-- Wraps global functions only; no engine call at load time.
do
  local X = VRFW_MATCH_EXIT
  if type(X) == "table" and not X.hub_wrapped then
    X.hub_wrapped = true
    X.manual = true
    local BACKGROUND = VRFW.name_ids.mainmenu90_00_background     -- the hub's background layer (its open end: the retail flag2, the hub is open)
    local HUB = VRFW.name_ids.soccer_top_menu
    local SUSPEND_MENU, RESUME_MENU = VRFW.commands.MENU_SUSPEND, VRFW.commands.MENU_RESUME   -- these suspend and resume the menu: its layers stop and start drawing, and its coroutines keep running.
    local TO_LIST = { MoveToVsCpuMenuCoroutine = true, OpenList = true }   -- routes that end in OpenList(true)
    local route_name, hub_suspended, list_opened = nil, false, false

    -- The match load trail of the hub (docs/framework/diagnostics.md «Match load trail»): retail OpenList waits until
    -- soccer_vs_cpu_list_menu is gone, then closes this hub when the match param is set (the class select sets it), and
    -- only then does the rpg scene's MenuState leave the VS root and the reserved match load begin. While OpenList runs,
    -- each menu change (an open, a close request, a menu finalized) logs what it waits on; when it returns, one line.
    local LIST, MATCH_PARAM = 1970579282 --[[soccer_vs_cpu_list_menu]], VRFW.menu_keys.TOP_MENU_MATCH
    local trail = { log = nil, last = nil, running = false }
    local function trail_log(...)
      if trail.log == nil then trail.log = VRFW.logger.new("VRFW.match_load") end
      trail.log(...)
    end
    local function waits_on()
      local ok_e, up = pcall(VRFW.host.real_menu_command, VRFW.commands.IS_EXIST_MENU_OBJECT, LIST)
      local ok_c, closing = pcall(VRFW.host.real_command, VRFW.commands.IS_CLOSING_MENU_OBJECT, LIST)
      local ok_o, object = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_OBJECT_STATE"), LIST)
      return string.format("list exists %s, list closing %s, list object %s, match param %s, hub closing %s",
        ok_e and tostring(up) or "unread", ok_c and tostring(closing) or "unread", ok_o and tostring(object) or "unread",
        tostring(VRFW.param.has(MATCH_PARAM)),
        tostring(select(2, pcall(VRFW.host.real_command, VRFW.commands.IS_CLOSING_MENU_OBJECT, HUB))))
    end
    -- the hub's own menu object and event queue (CMND_VRFW_MENU_OBJECT_STATE / CMND_VRFW_MENU_EVENTS)
    local function hub_state()
      local ok_o, object = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_OBJECT_STATE"), HUB)
      local ok_q, events = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_EVENTS"), HUB)
      return string.format("hub object %s, hub events %s", ok_o and tostring(object) or "unread",
        ok_q and tostring(events) or "unread")
    end
    -- OpenList's own steps: its list check (each change of the answer, with how many checks it took) and its close of
    -- the hub; a step that never logs is where OpenList stopped (its coroutine no longer resumed, or its check)
    local checks, last_answer, next_report = 0, nil, 1
    VRFW.host.hook_command(VRFW.commands.IS_EXIST_MENU_OBJECT, function(nxt, id, menu, ...)
      local r = table.pack(nxt(id, menu, ...))
      if trail.running and VRFW.ids.unsigned(menu) == LIST then
        checks = checks + 1
        if r[1] ~= last_answer then
          last_answer = r[1]
          trail_log("soccer_top_menu OpenList checks the list:", tostring(r[1]), "(check " .. checks .. ")")
        elseif r[1] and checks >= next_report then
          next_report = next_report * 2
          -- the list still there at check 2^n: which of its layer instances hold its close (State 4)
          local ok_o, object = pcall(VRFW.host.real_command, VRFW.crc32("CMND_VRFW_MENU_OBJECT_STATE"), LIST)
          trail_log("soccer_top_menu OpenList checks the list: true (check " .. checks .. "): list object",
            ok_o and tostring(object) or "unread")
        end
      end
      return table.unpack(r, 1, r.n)
    end, "VRFW.match_load.top_menu", { menu = true })
    VRFW.host.hook_command(VRFW.commands.CLOSE_MENU_OBJECT, function(nxt, id, menu, ...)
      local r = table.pack(nxt(id, menu, ...))
      if VRFW.ids.unsigned(menu) == HUB then
        trail_log("soccer_top_menu closes itself: answered", tostring(r[1]), ";", hub_state())
      end
      return table.unpack(r, 1, r.n)
    end, "VRFW.match_load.top_menu")

    local function trail_change()
      if not trail.running then return end
      local now = waits_on()
      if now ~= trail.last then
        trail.last = now
        trail_log("soccer_top_menu OpenList waits:", now)
      end
    end

    for _, name in ipairs({ "MoveToVsCpuMenuCoroutine", "MoveToVsMydockMenuCoroutine", "OpenList", "RunManageCoroutine" }) do
      local f = rawget(_ENV, name)
      if type(f) == "function" then
        rawset(_ENV, name, function(...)
          if X.born and not X.done and not X.route then
            X.route = true
            route_name = name
            if type(X.log) == "function" then X.log("routes on (" .. name .. "): the next menu lands") end
          end
          if name == "OpenList" then
            list_opened = true
            trail.running, trail.last = true, nil
            checks, last_answer, next_report = 0, nil, 1
            local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
            if presence ~= nil and type(presence.on_change) == "function" then
              presence.on_change("VRFW.match_load@soccer_top_menu", trail_change)
            end
          end
          local r = table.pack(f(...))
          if name == "OpenList" then
            trail.running = false
            trail_log("soccer_top_menu OpenList returned:", waits_on(), ";", hub_state())
          end
          -- an invite ended the free-match route without the list: the hub is the menu, draw it again
          if name == "MoveToVsCpuMenuCoroutine" and hub_suspended and not list_opened then
            hub_suspended = false
            pcall(funcLuaMenuCommand, RESUME_MENU, HUB)
          end
          return table.unpack(r, 1, r.n)
        end)
      end
    end

    local open_end = rawget(_ENV, "OnOpenEndLayer")
    if type(open_end) == "function" then
      rawset(_ENV, "OnOpenEndLayer", function(a1, ...)
        if a1 == BACKGROUND and X.route and TO_LIST[route_name] and not hub_suspended and not list_opened then
          hub_suspended = true
          pcall(funcLuaMenuCommand, SUSPEND_MENU, HUB)
          if type(X.log) == "function" then X.log("hub suspended before its fade-in: the list is the first menu seen") end
        end
        local r = table.pack(open_end(a1, ...))
        if a1 == BACKGROUND and not X.route and type(X.land) == "function" then
          pcall(X.land, "hub open")
        end
        return table.unpack(r, 1, r.n)
      end)
    end
  end
end
