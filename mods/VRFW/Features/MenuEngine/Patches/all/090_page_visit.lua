-- lua_patch.scope: lazy
-- menu_engine: a page visit, VRFW.page_visit (docs/framework/page-visit.md). A hub (a retail menu that opens pages over
-- itself, the way the «Player Guide» opens its «Scene Archives») is the unseen frame of a page: it opens the page straight
-- away behind a black screen, hides its own layers, keeps its header and footer for the page, and leaves with it. The page
-- says it is up and that it is leaving through cross-calls into the hub's VM; a page that never says it is up is closed as
-- failed. A page is asked for by the title or another menu (VRFW.page_visit.ask / open_over) or by a top bar shortcut
-- (VRFW.top_bar.step), and Back goes where it was asked from. Flags, menu events and the framework clock only: no game
-- call a frame.
if VRFW.page_visit == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Visit = {}
  --- Advanced: Page visits from a hub list (docs/framework/page-visit.md).
  VRFW.page_visit = Visit

  --- Advanced: The cross-call names a page calls in its hub's VM (VRFW.page_visit.reports_up / reports_leave).
  Visit.UP = "VRFW.page_visit.page_up"
  Visit.LEFT = "VRFW.page_visit.page_left"
  --- Advanced: The temp bit flag the game keeps on while a scene of the «Scene archive» plays: the menus close for it, and
  --- the hub that opens with it on goes straight back to the archive.
  Visit.SCENE_REPLAY = 654886227

  -- The pages that told this VM's hub they are up (OnInit done) and that they are leaving (FinalizeMenu), page crc ->
  -- true, set through the cross-calls; read by a hub's wait_closed.
  local up, left = {}, {}
  -- The pages of this VM whose FinalizeMenu already reports leaving (page crc -> true): one wrapper per page.
  local finalize_reports = {}
  -- The parameters (VRFW.param.set_u32) of a request: the page a hub opens (the crc of its step) and the menu it opens over.
  local DIRECT, OVER = "vrfw_page_visit_direct", "vrfw_page_visit_over"
  -- Hubs made in this VM, for the wrap ids.
  local hub_count, visit_count = 0, 0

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

  --- VRFW.page_visit.ask(step[, over]): the hub that opens next opens the page of `step` (hub:direct), over the open menu
  --- `over` (crc) when there is one; nil takes the request back. Call only from a callback, right before the hub opens.
  function Visit.ask(step, over)
    for name, value in pairs({ [DIRECT] = step ~= nil and crc32(step) or false, [OVER] = over or false }) do
      if value then
        VRFW.param.set_u32(name, value)
      else
        VRFW.param.clear_u32(name)
      end
    end
  end

  -- Inside a coroutine: the screen fades to black, waited for.
  local function FadeOut(seconds)
    VRFW.host.command(C.FADE, 1, seconds)
    coroutine.yield()
    while VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true do
      coroutine.yield()
    end
  end

  --- VRFW.page_visit.open_over(menu, hub, step[, seconds]): inside a coroutine of the menu `menu` (crc), opens the page
  --- `step` of the hub menu `hub` (stem or crc) over it: a fade to black (`seconds`, 0.5), `menu` hidden and stopped, the
  --- hub opened with that page straight away, and `menu` back once both are closed. `menu` fades itself in when it opens
  --- on a black screen. Answers true, or false when a scene took the screen (a replayed scene): `menu` closes too.
  function Visit.open_over(menu, hub, step, seconds)
    local target = type(hub) == "string" and crc32(hub) or hub
    VRFW.menu_input.set(menu, false)
    FadeOut(seconds or 0.5)
    VRFW.host.menu_command(C.MENU_HIDE_SUSPEND, menu)
    Visit.ask(step, menu)
    VRFW.host.command(C.OPEN_MENU_OBJECT, target)
    VRFW.menu.wait_closed(target, nil, 1)
    Visit.ask(nil)
    if VRFW.host.command(C.GET_TEMP_BIT_FLAG, Visit.SCENE_REPLAY) == true then
      VRFW.host.command(C.CLOSE_MENU_OBJECT, menu)
      return false
    end
    VRFW.host.menu_command(C.MENU_SHOW_RESUME, menu)
    VRFW.menu_input.set(menu, true)
    return true
  end

  -- Closes `page` when it is still open (a page that failed, or a visit that broke off).
  local function CloseIfOpen(page)
    if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then return false end
    VRFW.host.command(C.CLOSE_MENU_OBJECT, page)
    return true
  end

  local Hub = {}
  Hub.__index = Hub

  --- VRFW.page_visit.hub(spec): a hub that pages open over. spec: menu (the hub's script stem), picture and open_anime
  --- (optional: a layer whose anime closes for the page), guide_layer (the footer's guide layer crc), header_icon (the icon
  --- crc of the header), page_up_seconds() (the real seconds a page has to say it is up), direct = { flag, run, fade } (the
  --- temp bit flag with which the hub's own script opens a page at once at its OnInit, the global function it runs for it,
  --- the seconds of the fades), home = { title, replay } (the title item, crc, of the menu Back goes to when nothing asked for
  --- a page, and the step of the page that opens then after a replayed scene), name (log prefix and wrap ids). Answers the hub; no game
  --- call. Make it in the hub's VM: its visits run there.
  function Visit.hub(spec)
    hub_count = hub_count + 1
    local hub = setmetatable({
      name = spec.name or ("VRFW.page_visit.hub" .. hub_count),
      stem = spec.menu,
      MENU = crc32(spec.menu),
      PICTURE = spec.picture,
      OPEN_ANIME = spec.open_anime,
      GUIDE = spec.guide_layer,
      HEADER_ICON = spec.header_icon,
      page_up_seconds = spec.page_up_seconds,
      DIRECT = spec.direct,
      HOME = spec.home,
      -- The pages (step -> open), the one this hub opened for, the menu Back goes to (crc, nil = the title, which presses the
      -- item `title_item`) and the way out.
      direct_pages = nil,
      direct_page = nil,
      back = nil,
      title_item = nil,
      way_out = nil,
      -- The page that is up, between leave and go_back.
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

  --- hub:leave(page, header_kind, title[, guide]): opens `page` over the hub (without `guide` the footer stays).
  function Hub:leave(page, header_kind, title, guide)
    local key = VRFW.ids.unsigned(page)
    up[key], left[key] = nil, nil
    self.away = page
    VRFW.menu_input.set(self.MENU, false)
    if self.PICTURE ~= nil then
      VRFW.host.menu_command(C.PLAY_ANIME_TYPE, self.PICTURE, 0, self.OPEN_ANIME, 2)
    end
    VRFW.host.menu_command(C.SUSPEND_LAYER_GROUP, self.MENU)
    self:header(header_kind, title)
    if guide ~= nil then self:guide(guide) end
    VRFW.host.command(C.OPEN_MENU_OBJECT, page)
  end

  -- The way out of a hub, on a black screen: closed for the menu it was opened over; the scene's root goes straight into the
  -- menu the page was asked from (VRFW.reset.straight, the game kept in memory), else to the title (the game's BackToTitle).
  local function WayOut(hub)
    local root = VRFW.host.menu_command(C.IS_SCENE_ROOT) == true
    if root and hub.back == nil then
      -- the title reads the save again: what a replayed scene changed in the game (its map) is never kept
      if hub.title_item ~= nil then VRFW.top_bar.press_on_title(hub.title_item) end
      BackToTitle()
      return
    end
    FadeOut(hub.DIRECT.fade)
    if not root then
      VRFW.host.command(C.CLOSE_MENU_OBJECT, hub.MENU)
      return
    end
    local spec = VRFW.top_bar.root_state(hub.back)
    spec.bgm_stop, spec.need_carry = true, true
    spec.log = function(text) hub:line("back:", text) end
    if VRFW.reset.straight(spec) == "refused" then BackToTitle() end
  end

  --- hub:fade_in(): the screen back from black, for a page that does not do it itself.
  function Hub:fade_in()
    if VRFW.host.command(C.BRIGHT_IS_CLOSED) == true then
      VRFW.host.command(C.FADE, 0, self.DIRECT.fade)
    end
  end

  --- hub:go_back(): the hub leaves with its page: back to where the page was asked from.
  function Hub:go_back()
    self.away = nil
    VRFW.menu_input.set(self.MENU, false)
    self.way_out = coroutine.create(function() WayOut(self) end)
  end

  --- hub:wait_closed(page): waits, inside the visit coroutine, until `page` (opened by hub:leave, its script calling
  --- VRFW.page_visit.reports_leave and reports_up) says at its FinalizeMenu that it is leaving; answers "left". A page
  --- that never opened answers "never opened" at once; a page that did not say it is up within page_up_seconds()
  --- (its script failed) is closed and answers "failed". Flags and the framework clock only: no game call a frame.
  function Hub:wait_closed(page)
    local key = VRFW.ids.unsigned(page)
    coroutine.yield()
    if not up[key] and not left[key] and VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then
      return "never opened"
    end
    local limit = self.page_up_seconds()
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
    self:fade_in()
    while not left[key] do
      coroutine.yield()
    end
    up[key], left[key] = nil, nil
    return "left"
  end

  -- A visit that broke off with an error: its page closed and the hub left.
  local function BrokenOff(hub, log)
    if hub.way_out ~= nil then return end
    log("visit broke off: page " .. (hub.away ~= nil and CloseIfOpen(hub.away) and "closed" or "already gone"))
    hub:go_back()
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

  -- The page the hub opens for, and hub.back: asked for by a menu, by the top bar shortcut in flight, or neither.
  local function PageAsked(hub)
    local asked, over = VRFW.param.get_u32(DIRECT), VRFW.param.get_u32(OVER)
    Visit.ask(nil)
    hub.back, hub.title_item = over, nil
    VRFW.top_bar.unsaved_exit = false
    for step, open in pairs(hub.direct_pages) do
      if asked == VRFW.ids.unsigned(crc32(step)) then return open end
    end
    for step, open in pairs(hub.direct_pages) do
      if VRFW.top_bar.step(step) then
        hub.back = VRFW.param.get_u32(VRFW.top_bar.FROM)
        return open
      end
    end
    hub.title_item = hub.HOME.title
    if VRFW.host.command(C.GET_TEMP_BIT_FLAG, hub.DIRECT.flag) == true then
      VRFW.top_bar.unsaved_exit = true
      return hub.direct_pages[hub.HOME.replay]
    end
    hub:line("opened with no page asked for")
    return function() hub:go_back() end
  end

  -- The hooks of hub:direct, once per hub: the hub takes its script's own way of opening a page at once (its flag answers
  -- true at OnInit, so it fades nothing in and takes no input), and its page opens where that script would run its own.
  local function HookDirect(hub)
    local id = hub.name .. ".direct"
    VRFW.host.wrap("OnInit", function(init)
      return function(...)
        hub.way_out = nil
        hub.direct_page = PageAsked(hub)
        return VRFW.host.with_commands({ [C.GET_TEMP_BIT_FLAG] = function(nxt, command, flag, ...)
          if flag == hub.DIRECT.flag then return true end
          return nxt(command, flag, ...)
        end }, init, ...)
      end
    end, { id = id .. ".OnInit" })
    VRFW.host.wrap(hub.DIRECT.run, function()
      return function()
        hub.direct_page()
      end
    end, { id = id .. ".run" })
    -- frame-calls: steps the way out only while it runs
    VRFW.host.wrap("Step", function(step)
      return function(...)
        if hub.way_out ~= nil then
          local ok, err = coroutine.resume(hub.way_out)
          if not ok then hub:line("the way out failed", tostring(err)) end
          if not ok or coroutine.status(hub.way_out) == "dead" then hub.way_out = nil end
        end
        return step(...)
      end
    end, { id = id .. ".Step" })
    -- a shortcut pressed over the page comes back to where the page would
    VRFW.top_bar.origin = function() return hub.back end
  end

  --- hub:direct(step, open): the page `open` starts (hub:visits) opens straight away when the hub is opened for `step` (a
  --- title button's or a top bar shortcut's `path`, VRFW.page_visit.open_over); the hub is never seen, and Back leaves it.
  function Hub:direct(step, open)
    if self.direct_pages == nil then
      self.direct_pages = {}
      HookDirect(self)
    end
    self.direct_pages[step] = open
  end
end
