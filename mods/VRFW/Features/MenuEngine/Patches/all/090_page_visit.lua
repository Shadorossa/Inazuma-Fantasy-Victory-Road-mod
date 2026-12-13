-- lua_patch.scope: lazy
-- menu_engine: a page visit from a hub list, VRFW.page_visit (docs/framework/page-visit.md). A hub (a retail menu with a
-- list, the way the «Caseta del club» opens its «Scene archive») opens a page over itself, hides its own layers, keeps
-- its header and footer for the page, and comes back on the row it left from when the page says it is leaving. The
-- page says it is up and that it is leaving through cross-calls into the hub's VM; a page that never says it is up is
-- closed as failed. A top bar shortcut can open the visit on its own (VRFW.top_bar.step), and an entry of that step
-- pressed inside the hub is served in place (VRFW.top_bar_here). Flags, menu events and the framework clock only: no
-- game call a frame except the hub's list focus while a started top bar step waits, at most its real-time limit.
if VRFW.page_visit == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Visit = {}
  --- Advanced: Page visits from a hub list (docs/framework/page-visit.md).
  VRFW.page_visit = Visit

  --- Advanced: The cross-call names a page calls in its hub's VM (VRFW.page_visit.reports_up / reports_leave).
  Visit.UP = "VRFW.page_visit.page_up"
  Visit.LEFT = "VRFW.page_visit.page_left"

  -- The pages that told this VM's hub they are up (OnInit done) and that they are leaving (FinalizeMenu), page crc ->
  -- true, set through the cross-calls; read by a hub's wait_closed.
  local up, left = {}, {}
  -- The pages of this VM whose FinalizeMenu already reports leaving (page crc -> true): one wrapper per page.
  local finalize_reports = {}
  -- Hubs made in this VM, for the wrap ids.
  local hub_count, visit_count, step_count = 0, 0, 0

  --- Internal: the cross-call a page makes into its hub at the end of its OnInit.
  function Visit.page_up(page)
    up[VRFW.ids.unsigned(page)] = true
  end

  --- Internal: the cross-call a page's FinalizeMenu makes into its hub.
  function Visit.page_left(page)
    left[VRFW.ids.unsigned(page)] = true
  end

  rawset(_ENV, Visit.UP, Visit.page_up)
  rawset(_ENV, Visit.LEFT, Visit.page_left)

  --- VRFW.page_visit.reports_leave(hub, stem): the page script `stem`'s FinalizeMenu tells the hub menu `hub` (stem or
  --- crc) it is leaving, so the hub's visit (wait_closed) ends on that word. Call from the page's OnInit; the page's
  --- FinalizeMenu global is wrapped once per VM (VRFW.host.on does not dispatch on a stem without a [[host]] record).
  function Visit.reports_leave(hub, stem)
    local page = crc32(stem)
    if finalize_reports[page] then return end
    finalize_reports[page] = true
    local target = type(hub) == "string" and crc32(hub) or hub
    local previous = rawget(_ENV, "FinalizeMenu")
    local function finalize(...)
      VRFW.host.command(C.CROSS_CALL, target, Visit.LEFT, page)
      if type(previous) == "function" then return previous(...) end
    end
    rawset(_ENV, "FinalizeMenu", VRFW.host.record_wrapper(finalize, previous))
  end

  --- VRFW.page_visit.reports_up(hub, stem): the page script `stem` tells the hub menu `hub` (stem or crc) it is up. Call
  --- as the last line of the page's OnInit: a page whose OnInit failed never says it, and the hub closes it.
  function Visit.reports_up(hub, stem)
    local target = type(hub) == "string" and crc32(hub) or hub
    VRFW.host.command(C.CROSS_CALL, target, Visit.UP, crc32(stem))
  end

  -- Closes `page` when it is still open (a page that failed, or a visit that broke off).
  local function CloseIfOpen(page)
    if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then return false end
    VRFW.host.command(C.CLOSE_MENU_OBJECT, page)
    return true
  end

  -- The keys of the top bar entries whose whole path is `step`, read from the declared entries.
  local function EntriesOfStep(step)
    local keys = {}
    local count = VRFW.host.command(C.VRFW_MENU_ENTRY_COUNT, "top_bar")
    for i = 1, type(count) == "number" and count or 0 do
      local key, _, _, _, _, _, _, _, steps = VRFW.host.command(C.VRFW_MENU_ENTRY, "top_bar", i)
      if type(key) == "string" and steps == step then keys[#keys + 1] = key end
    end
    return keys
  end

  -- Registers `serve` as the in-place answer (VRFW.top_bar_here, docs/framework/top-bar.md §10) of every entry of `step`.
  local function ServeHere(step, serve)
    local here = rawget(VRFW, "top_bar_here")
    if type(here) ~= "table" then
      here = {}
      rawset(VRFW, "top_bar_here", here)
    end
    for _, key in ipairs(EntriesOfStep(step)) do
      here[key] = serve
    end
  end

  local Hub = {}
  Hub.__index = Hub

  --- VRFW.page_visit.hub(spec): a hub that pages visit from. spec: menu (the hub's script stem), list (its list layer
  --- crc: the row a visit leaves from and comes back to), picture and open_anime (optional: a layer whose anime closes
  --- while away and opens back), guide_layer (the footer's guide layer crc), own_guide (the hub's own footer entries),
  --- header = { kind, title, icon } (the hub's own header: kind, text row id or string, icon crc), seconds(key) (the real
  --- seconds of a wait: page_up_seconds, step_wait_seconds, step_here_seconds; an error names a missing one), name (log
  --- prefix and wrap ids). Answers the hub; no game call. Make it in the hub's VM: its visits run there.
  function Visit.hub(spec)
    hub_count = hub_count + 1
    local hub = setmetatable({
      name = spec.name or ("VRFW.page_visit.hub" .. hub_count),
      stem = spec.menu,
      MENU = crc32(spec.menu),
      LIST = spec.list,
      PICTURE = spec.picture,
      OPEN_ANIME = spec.open_anime,
      GUIDE = spec.guide_layer,
      GUIDE_OWN = spec.own_guide,
      HEADER_TYPE = spec.header.kind,
      HEADER_TITLE = spec.header.title,
      HEADER_ICON = spec.header.icon,
      seconds = spec.seconds,
      -- The visit away from the hub (page and hub row) between leave and go_back.
      away = nil,
      log = nil,
    }, Hub)
    return hub
  end

  -- One log line of the hub (VRFW.logger, made at the first line: no call while the file loads).
  function Hub:line(...)
    self.log = self.log or VRFW.logger.new(self.name)
    self.log(...)
  end

  --- hub:header(kind, text): the hub's header with a header kind and a text (row id or string).
  function Hub:header(kind, text)
    if type(SwapSoccerTopCommonHeaderByHeaderType) ~= "function" then return end
    if type(text) == "number" then
      text = VRFW.host.text(text)
    end
    if type(text) == "string" then SwapSoccerTopCommonHeaderByHeaderType(kind, text, self.HEADER_ICON) end
  end

  --- hub:guide(entries): the hub's footer.
  function Hub:guide(entries)
    VRFW.footer_prompts.set(self.stem, self.MENU, entries, self.GUIDE)
  end

  --- hub:leave(page, header_kind, title, guide): opens `page` over the hub; answers the focused row.
  function Hub:leave(page, header_kind, title, guide)
    local key = VRFW.ids.unsigned(page)
    up[key], left[key] = nil, nil
    local row = VRFW.host.menu_command(C.FOCUS_INDEX, self.LIST) or 0
    self.away = { page = page, row = row }
    VRFW.menu_input.set(self.MENU, false)
    if self.PICTURE ~= nil then
      VRFW.host.menu_command(C.PLAY_ANIME_TYPE, self.PICTURE, 0, self.OPEN_ANIME, 2)
    end
    VRFW.host.menu_command(C.SUSPEND_LAYER_GROUP, self.MENU)
    self:header(header_kind, title)
    self:guide(guide)
    VRFW.host.command(C.OPEN_MENU_OBJECT, page)
    return row
  end

  --- hub:go_back(row): the hub back with its cursor, help line, header and footer on `row`.
  function Hub:go_back(row)
    self.away = nil
    VRFW.host.menu_command(C.RESUME_LAYER_GROUP, self.MENU)
    if self.PICTURE ~= nil then
      VRFW.host.menu_command(C.PLAY_ANIME_TYPE, self.PICTURE, 0, self.OPEN_ANIME, 0)
    end
    self:guide(self.GUIDE_OWN)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, self.LIST, true)
    VRFW.host.menu_command(C.FOCUS_MOVE, self.LIST, row)
    if type(OnChangeFocus) == "function" then OnChangeFocus(self.LIST, row) end
    self:header(self.HEADER_TYPE, self.HEADER_TITLE)
    VRFW.menu_input.set(self.MENU, true)
  end

  --- hub:wait_closed(page): waits, inside the visit coroutine, until `page` (opened by hub:leave, its script calling
  --- VRFW.page_visit.reports_leave and reports_up) says at its FinalizeMenu that it is leaving; answers "left". A page
  --- that never opened answers "never opened" at once; a page that did not say it is up within seconds("page_up_seconds")
  --- (its script failed) is closed and answers "failed". Flags and the framework clock only: no game call a frame.
  function Hub:wait_closed(page)
    local key = VRFW.ids.unsigned(page)
    coroutine.yield()
    if not up[key] and not left[key] and VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then
      return "never opened"
    end
    local limit = self.seconds("page_up_seconds")
    local wait = VRFW.key_repeat.wait_seconds(limit)
    wait:start()
    while not up[key] and not left[key] and not wait:over() do
      coroutine.yield()
    end
    if not up[key] and not left[key] then
      self:line("page", VRFW.ids.hex_text(page), "did not say it is up within", limit, "s: closed as failed")
      CloseIfOpen(page)
      return "failed"
    end
    while not left[key] do
      coroutine.yield()
    end
    up[key], left[key] = nil, nil
    return "left"
  end

  -- A visit that broke off with an error while away: its page closed and the hub given back on its row.
  local function BrokenOff(hub, log)
    if hub.away == nil then return end
    local page, row = hub.away.page, hub.away.row
    log("visit broke off: page " .. (CloseIfOpen(page) and "closed" or "already gone") .. ", back to the hub")
    hub:go_back(row)
  end

  --- hub:visits(state, visit, log, reset, on_error): runs `visit` as a coroutine (state.co) stepped by the hub's Step;
  --- answers the function that starts a visit. reset() runs at the hub's OnInit; on_error(err) (optional) after a visit
  --- error, before the hub is given back.
  function Hub:visits(state, visit, log, reset, on_error)
    visit_count = visit_count + 1
    local id = self.name .. ".visits" .. visit_count
    local hub = self
    VRFW.host.wrap("OnInit", function(init)
      return function(...)
        reset()
        hub.away = nil
        return init(...)
      end
    end, { id = id .. ".OnInit" })
    VRFW.host.wrap("Step", function(step)
      return function(...)
        if state.co ~= nil then
          local ok, err = coroutine.resume(state.co)
          if not ok then
            log("visit error", tostring(err))
            if on_error ~= nil then on_error(err) end
            BrokenOff(hub, log)
          end
          if not ok or coroutine.status(state.co) == "dead" then state.co = nil end
        end
        return step(...)
      end
    end, { id = id .. ".Step" })
    return function()
      if state.co ~= nil then return end
      state.co = coroutine.create(visit)
      local ok, err = coroutine.resume(state.co)
      if not ok then
        log("open failed", tostring(err))
        state.co = nil
        BrokenOff(hub, log)
      end
    end
  end

  -- True while the hub's list takes a press: it has the focus and no fade runs.
  local function TakesInput(hub)
    return VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, hub.LIST) == true
      and VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true and VRFW.host.command(C.BRIGHT_IS_FADE) ~= true
  end

  --- hub:opens_on_step(step, open, log): the hub runs `open` on its own when the top bar shortcut in flight has `step`
  --- next (an entry's `action.path`, docs/framework/top-bar.md), once its layers ended opening (OnOpenEndLayer) and its
  --- list takes input, waiting at most seconds("step_wait_seconds"); an entry of that step pressed inside the hub is
  --- served in place, waiting at most seconds("step_here_seconds").
  function Hub:opens_on_step(step, open, log)
    step_count = step_count + 1
    local id = self.name .. ".step" .. step_count
    local hub = self
    -- asked: a step waits; wait: its real-time limit, started once the hub's layers ended opening (nil before)
    local asked, wait, limit = false, nil, nil
    local function ServedHere()
      asked, limit = true, hub.seconds("step_here_seconds")
      wait = VRFW.key_repeat.wait_seconds(limit)
      wait:start()
      log("top bar step served in place", step)
      return true
    end
    VRFW.host.wrap("OnInit", function(init)
      return function(...)
        local r = table.pack(init(...))
        asked, wait = VRFW.top_bar.step(step) == true, nil
        if asked then log("top bar step", step) end
        ServeHere(step, ServedHere)
        return table.unpack(r, 1, r.n)
      end
    end, { id = id .. ".OnInit" })
    VRFW.host.wrap("OnOpenEndLayer", function(original)
      return function(...)
        local r = table.pack(original(...))
        if asked and wait == nil then
          limit = hub.seconds("step_wait_seconds")
          wait = VRFW.key_repeat.wait_seconds(limit)
          wait:start()
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = id .. ".OnOpenEndLayer" })
    -- frame-calls: asks the list focus only while a started step waits, at most its real-time limit
    VRFW.host.wrap("Step", function(original)
      return function(...)
        local r = table.pack(original(...))
        if asked and wait ~= nil then
          if TakesInput(hub) then
            asked, wait = false, nil
            open()
          elseif wait:over() then
            asked, wait = false, nil
            log("top bar step given up: the list took no input within", limit, "s", step)
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = id .. ".Step" })
  end
end
