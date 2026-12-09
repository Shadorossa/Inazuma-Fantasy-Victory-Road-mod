-- lua_patch.scope: lazy

-- BasicQOL plate page helper (BasicQOL.page): text on a page drawn over a retail menu, the album's footer, and the
-- «Caseta del club» side of a page visit; used by the album, the club stats page and the top bar's labels.
BasicQOL = BasicQOL or {}
if BasicQOL.page == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local Page = {}
  BasicQOL.page = Page

  -- The text box of the cmn03_01 back button the page texts reuse: its text node, its plates and its middle height.
  Page.TXT = {
    NODE = crc32("_text_cmd_back01"),
    MESHES = { crc32("_cmd_back_base01"), crc32("_cmd_back_base01_add") },
    MID_Y = 144,
  }
  -- The anchor row the page keeps focused while it draws (save01_02 list row) and its cursor locator.
  Page.ANCHOR = {
    LAYER = crc32("save01_02_list_item"),
    TEXTS = { crc32("_text_list01_on"), crc32("_text_list01_off") },
    CURSOR = crc32("cursor"),
  }
  -- A layer position off the screen (x, y): the anchor row and unused labels wait there.
  Page.OFF_SCREEN = { -4000, 4000 }
  -- Glyph text rows of the footer keys.
  Page.GLYPH = {
    ENTER = VRFW.menu_keys.GLYPH_ENTER,  -- <CMD_ENTER>
    FUNC1 = VRFW.menu_keys.GLYPH_FUNC1,  -- <CMD_FUNC1>
    FUNC2 = VRFW.menu_keys.GLYPH_FUNC2,  -- <CMD_FUNC2>
    FUNC3 = VRFW.menu_keys.GLYPH_FUNC3,  -- <CMD_FUNC3>
    FUNC4 = VRFW.menu_keys.GLYPH_FUNC4,  -- <CMD_FUNC4> (docs/framework/footer-prompts.md glyph ids)
  }

  local box_width = nil

  --- BasicQOL.page.box_width(): the width of the page text box, options.toml [config.plate_page] box_width.
  function Page.box_width()
    if box_width == nil then
      box_width = VRFW.host.command(C.VRFW_CONFIG_GET, "BasicQOL", "plate_page.box_width")
    end
    return box_width
  end

  --- BasicQOL.page.logger(prefix): a log function whose lines start with `prefix`.
  function Page.logger(prefix)
    return VRFW.logger.new(prefix)
  end

  --- BasicQOL.page.tx(cache, id_prefix, name): the text row `id_prefix .. name` (VRFW.host.text), kept in `cache` by name.
  function Page.tx(cache, id_prefix, name)
    local t = cache[name]
    if t == nil then
      t = VRFW.host.text(id_prefix .. name)
      cache[name] = t
    end
    return t
  end

  --- BasicQOL.page.date(v, template): date `v` (yyyymmdd) written in `template` ({1} day, {2} month, {3} year in two digits); nil for no date.
  function Page.date(v, template)
    if type(v) ~= "number" or v <= 0 then return nil end
    local y, m, d = math.floor(v / 10000), math.floor(v / 100) % 100, v % 100
    return VRFW.text_fold.fill_template(template, string.format("%02d", d), string.format("%02d", m), string.format("%02d", y % 100))
  end

  --- BasicQOL.page.GLYPH_SHARE: the widest glyph share of a page text, per unit of its style's glyph size.
  Page.GLYPH_SHARE = 0.5

  --- BasicQOL.page.text_width(s, px[, sc[, glyph]]): the estimated width of `s` in a style of glyph size `px`, at scale `sc` (1), with glyph share `glyph` (BasicQOL.page.GLYPH_SHARE).
  function Page.text_width(s, px, sc, glyph)
    return VRFW.text_fold.units(s) * px * (sc or 1) * (glyph or Page.GLYPH_SHARE)
  end

  --- BasicQOL.page.fit(s, px, size): `s` cut to `px` wide at glyph size `size`.
  function Page.fit(s, px, size)
    return VRFW.text_fold.fit(s, px, size, Page.GLYPH_SHARE)
  end

  -- The game's width of a text in a style at scale 1 (CMND_GET_MENU_TEXT_RECT_SIZE), style .. "\n" .. text -> px
  -- (false when the game gave no answer); measured once per VM, on the first draw of that text.
  local measured = {}

  -- The width at scale 1 of `s` in `style` on instance `i` of `layer` (its style and text already set): the game's
  -- measure; without an answer (logged once per text) the estimate from the style's glyph size (fs_<px>_...).
  local function width_of(layer, i, style, s)
    local key = style .. "\n" .. s
    local w = measured[key]
    if w == nil then
      w = VRFW.host.menu_command(C.GET_MENU_TEXT_RECT_SIZE, layer, i, Page.TXT.NODE, s)
      if type(w) ~= "number" or w <= 0 then
        Page.logger("BasicQOL plate_page").once(key, "no text width from the game for", s, "in", style, "(estimated)")
        w = false
      end
      measured[key] = w
    end
    local px = tonumber(string.match(style, "^fs_(%d+)_")) or 0
    -- a lone key glyph tag («<CMD_FUNCL1>») is drawn about one glyph size wide while the game measures it far narrower
    -- (owner shot 2026-12-08: the words placed after it ran over it), so it takes at least the style's glyph size
    if string.match(s, "^<[^<>]+>$") then return math.max(w or 0, px) end
    return w or Page.text_width(s, px)
  end

  --- BasicQOL.page.text(kit, layer, style, s, x, y[, sc[, align]]): draws `s` on a free instance of `layer` with its
  --- left edge at x (align 0, default), its centre (0.5) or its right edge (1), the width measured by the game; answers
  --- the instance and the text's width on screen.
  function Page.text(kit, layer, style, s, x, y, sc, align)
    if s == nil or s == "" then return nil end
    local width = Page.box_width()
    if type(width) ~= "number" then return nil end
    local i = kit.slot(layer)
    if i == nil then return nil end
    local T = Page.TXT
    sc = sc or 1
    kit.show(layer, i)
    for _, m in ipairs(T.MESHES) do kit.set(layer, i, "m" .. m, C.SET_MESH_VISIBLE, layer, m, false, i) end
    kit.set(layer, i, "st", C.TEXT_STYLE, layer, i, T.NODE, crc32(style))
    kit.set(layer, i, "txt", C.SET_MENU_TEXT_STRING, layer, T.NODE, s, i)
    local w = width_of(layer, i, style, s) * sc
    local left = x - w * (align or 0)
    kit.set(layer, i, "sc", C.SET_LAYER_LOCAL_SCALE, layer, sc, sc, 1, i)
    kit.set(layer, i, "pos", C.SET_LAYER_LOCAL_POS, layer, left + width * sc, -y - T.MID_Y * sc, 0, i)
    return i, w
  end

  --- BasicQOL.page.setup_layer(kit, layers, a1, a2): OnSetupLayer of a page; answers true for the page's own layers.
  function Page.setup_layer(kit, layers, a1, a2)
    local A = Page.ANCHOR
    if a1 == A.LAYER then
      for _, node in ipairs(A.TEXTS) do VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, a1, node, "", a2) end
      VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, a1, a2, A.CURSOR, false)
      return false
    end
    for _, layer in pairs(layers) do
      if a1 == layer then
        VRFW.host.menu_command(C.SET_LAYER_VISIBLE, a1, a2, false)
        if kit ~= nil then kit.forget(a1, a2) end
        return true
      end
    end
    return false
  end

  --- BasicQOL.page.open_layer(kit, layers, a1, a2): OnOpenLayer of a page; answers true once the anchor row opened.
  function Page.open_layer(kit, layers, a1, a2)
    local A = Page.ANCHOR
    if a1 ~= A.LAYER or a2 ~= 0 then return false end
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, A.LAYER, true)
    VRFW.host.menu_command(C.FOCUS_COUNT, A.LAYER, 1)
    VRFW.host.menu_command(C.FOCUS_MOVE, A.LAYER, 0)
    VRFW.host.menu_command(C.SET_LAYER_ATTACH_LOCATOR_TRACE, A.LAYER, 0, A.CURSOR, false)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, A.LAYER, Page.OFF_SCREEN[1], Page.OFF_SCREEN[2], 0, 0)
    for _, layer in pairs(layers) do
      local n = VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, layer)
      kit.caps[layer] = type(n) == "number" and n or 0
    end
    return true
  end

  -- The album footer's texts and keys.
  Page.ALBUM_GUIDE = {
    SEARCH = crc32("basicqol_technique_search"),
    MULTI = crc32("BasicQOL.Album.MultiSelect"),
    MARK = crc32("BasicQOL.Album.Mark"),
    EXIT = crc32("BasicQOL.Album.MultiExit"),
    ENTER = crc32("CMD_ENTER"),
    START = crc32("CMD_FUNC1"),
    SELECT = crc32("CMD_FUNC2"),
    X = crc32("CMD_FUNC4"),
  }

  -- The menu parameters the album gives the player plate (personal_plate_menu): its player, level and rarity as the
  -- retail open reads them (RegisterPropValue keys of the game's script, no names known), the album flag, the card,
  -- the team that dresses it and the saved copy whose move set it shows.
  Page.ALBUM_PLATE = {
    P_PARAM = 3928123478, P_LEVEL = 3894267099, P_RARITY = 571278276,
    FLAG = crc32("BasicQOL.album_plate"),
    CARD = crc32("VRFW.plate_card"),
    CARD_TEAM = crc32("VRFW.plate_card_team"),
    SET_OWNER = crc32("VRFW.plate_set_owner"),
  }

  --- BasicQOL.page.album_plate_release(): clears every parameter the album gives the plate, so no other screen's plate
  --- shows the album's player (the album's back, a plate that did not open, a presentation, the visit's end).
  function Page.album_plate_release()
    for _, k in pairs(Page.ALBUM_PLATE) do
      if VRFW.param.has(k) then VRFW.param.clear(k) end
    end
  end

  --- BasicQOL.page.album_guide(multi): the album's footer [{text, icon, command, act}], in the order its pointer zones read it.
  function Page.album_guide(multi)
    local G, K = Page.ALBUM_GUIDE, Page.GLYPH
    local many = VRFW.album.action("RunMany", "function")
    local single = VRFW.album.action("guide", "number")
    local entries = {}
    local function add(text, icon, command, act)
      entries[#entries + 1] = { text = text, icon = icon, command = command, act = act }
    end
    if multi and many ~= nil then
      add(G.MARK, K.ENTER, G.ENTER, "accept")
      add(many.multi_guide, K.FUNC1, G.START, "recruit_marked")
    elseif single ~= nil then
      add(single.guide, K.ENTER, G.ENTER, "accept")
    end
    add(G.SEARCH, K.FUNC2, G.SELECT, "search")
    if many ~= nil then add(multi and G.EXIT or G.MULTI, K.FUNC4, G.X, "multi") end
    return entries
  end

  local WHEEL_UP, WHEEL_DOWN = crc32("CMD_VRFW_WHEEL_UP"), crc32("CMD_VRFW_WHEEL_DOWN")
  local MENU_CTRL = { crc32("MENU_CTRL") }

  --- BasicQOL.page.wheel(): -1 while the mouse wheel turns up, 1 down, else 0.
  function Page.wheel()
    if BasicQOL.menu_key.held(WHEEL_UP, MENU_CTRL) then return -1 end
    if BasicQOL.menu_key.held(WHEEL_DOWN, MENU_CTRL) then return 1 end
    return 0
  end

  -- The «Caseta del club» (play_guide_top_menu) side of a page visit, the way it opens its «Scene archive».
  local Caseta = {
    MENU = crc32("play_guide_top_menu"),
    STEM = "play_guide_top_menu",
    LIST = crc32("mainmenu90_12_list_item_small"),
    PICTURE = crc32("playguide01_00_p1_background"),
    GUIDE = crc32("mainmenu01_06_base_button_guide"),
    OPEN_ANIME = crc32("Open"),
    HEADER_TYPE = 14,
    HEADER_ICON = crc32("mode_base05"),
    HEADER_TITLE = 882201751,   -- «Caseta del club» (Features/Clubhouse/main_menu_texts.toml renames it)
    GUIDE_OWN = { { text = VRFW.menu_keys.TEXT_ACCEPT, icon = VRFW.menu_keys.GLYPH_ENTER, command = crc32("CMD_ENTER") } },
    -- Frames the Caseta settles before a top bar step opens its page, and the most it waits for its list to take input.
    STEP_SETTLE = 20,
    STEP_WAIT = 600,
    -- The most a step pressed inside the Caseta waits: the bar gives the input back within its 30 frame heartbeat.
    STEP_HERE_WAIT = 90,
    -- The most frames a page opened over the Caseta may take to say it is up before the Caseta closes it as failed.
    PAGE_UP_WAIT = 180,
    -- The host whose entries declare the steps.
    TOP_BAR = "top_bar",
  }
  Page.caseta = Caseta

  --- BasicQOL.page.caseta.header(kind, text): the Caseta's header with a header kind and a text (row id or string).
  function Caseta.header(kind, text)
    if type(SwapSoccerTopCommonHeaderByHeaderType) ~= "function" then return end
    if type(text) == "number" then
      text = VRFW.host.text(text)
    end
    if type(text) == "string" then SwapSoccerTopCommonHeaderByHeaderType(kind, text, Caseta.HEADER_ICON) end
  end

  --- BasicQOL.page.caseta.guide(entries): the Caseta's footer.
  function Caseta.guide(entries)
    VRFW.footer_prompts.set(Caseta.STEM, Caseta.MENU, entries, Caseta.GUIDE)
  end

  -- The pages that told the Caseta they are up (OnInit done) and that they are leaving (FinalizeMenu), page crc ->
  -- true, set through cross-calls into the Caseta's VM (Page.reports_up, Page.reports_leave); read by Caseta.wait_closed.
  local up, left = {}, {}
  -- The visit away from the Caseta (page and Caseta row) between Caseta.leave and Caseta.go_back.
  local away = nil
  -- The pages of this VM whose FinalizeMenu already reports leaving (page crc -> true): one wrapper per page.
  local finalize_reports = {}
  Caseta.UP = "BasicQOL.page.caseta.page_up"
  Caseta.LEFT = "BasicQOL.page.caseta.page_left"

  --- BasicQOL.page.caseta.page_up(page): the cross-call a page makes into the Caseta at the end of its OnInit.
  function Caseta.page_up(page)
    up[VRFW.ids.unsigned(page)] = true
  end
  rawset(_ENV, Caseta.UP, Caseta.page_up)

  --- BasicQOL.page.caseta.page_left(page): the cross-call a page's FinalizeMenu makes into the Caseta.
  function Caseta.page_left(page)
    left[VRFW.ids.unsigned(page)] = true
  end
  rawset(_ENV, Caseta.LEFT, Caseta.page_left)

  --- BasicQOL.page.reports_leave(stem): the page script `stem`'s FinalizeMenu tells the Caseta it is leaving, so the
  --- Caseta's visit (Caseta.wait_closed) ends on that word. Call from the page's OnInit; the page's FinalizeMenu global
  --- is wrapped once per VM (VRFW.host.on does not dispatch on a stem without a [[host]] record).
  function Page.reports_leave(stem)
    local page = crc32(stem)
    if finalize_reports[page] then return end
    finalize_reports[page] = true
    local previous = rawget(_ENV, "FinalizeMenu")
    local function finalize(...)
      VRFW.host.command(C.CROSS_CALL, Caseta.MENU, Caseta.LEFT, page)
      if type(previous) == "function" then return previous(...) end
    end
    rawset(_ENV, "FinalizeMenu", VRFW.host.record_wrapper(finalize, previous))
  end

  --- BasicQOL.page.reports_up(stem): the page script `stem` tells the Caseta it is up. Call as the last line of the
  --- page's OnInit: a page whose OnInit failed never says it, and the Caseta closes it (Caseta.wait_closed).
  function Page.reports_up(stem)
    VRFW.host.command(C.CROSS_CALL, Caseta.MENU, Caseta.UP, crc32(stem))
  end

  --- BasicQOL.page.caseta.leave(page, header_kind, title, guide): opens `page` over the Caseta; answers the focused row.
  function Caseta.leave(page, header_kind, title, guide)
    local key = VRFW.ids.unsigned(page)
    up[key], left[key] = nil, nil
    local row = VRFW.host.menu_command(C.FOCUS_INDEX, Caseta.LIST) or 0
    away = { page = page, row = row }
    VRFW.menu_input.set(Caseta.MENU, false)
    VRFW.host.menu_command(C.PLAY_ANIME_TYPE, Caseta.PICTURE, 0, Caseta.OPEN_ANIME, 2)
    VRFW.host.menu_command(C.SUSPEND_LAYER_GROUP, Caseta.MENU)
    Caseta.header(header_kind, title)
    Caseta.guide(guide)
    VRFW.host.command(C.OPEN_MENU_OBJECT, page)
    return row
  end

  --- BasicQOL.page.caseta.go_back(row): the Caseta back with its cursor, help line, header and footer on `row`.
  function Caseta.go_back(row)
    away = nil
    VRFW.host.menu_command(C.RESUME_LAYER_GROUP, Caseta.MENU)
    VRFW.host.menu_command(C.PLAY_ANIME_TYPE, Caseta.PICTURE, 0, Caseta.OPEN_ANIME, 0)
    Caseta.guide(Caseta.GUIDE_OWN)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, Caseta.LIST, true)
    VRFW.host.menu_command(C.FOCUS_MOVE, Caseta.LIST, row)
    if type(OnChangeFocus) == "function" then OnChangeFocus(Caseta.LIST, row) end
    Caseta.header(Caseta.HEADER_TYPE, Caseta.HEADER_TITLE)
    VRFW.menu_input.set(Caseta.MENU, true)
  end

  -- Closes `page` when it is still open (a page that failed, or a visit that broke off).
  local function CloseIfOpen(page)
    if VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then return false end
    VRFW.host.command(C.CLOSE_MENU_OBJECT, page)
    return true
  end

  --- BasicQOL.page.caseta.wait_closed(page): waits, inside the visit coroutine, until `page` (opened by Caseta.leave, its
  --- script calling Page.reports_leave and Page.reports_up) says at its FinalizeMenu that it is leaving; answers "left". A page that never
  --- opened answers "never opened" at once; a page that did not say it is up within Caseta.PAGE_UP_WAIT frames (its
  --- script failed) is closed and answers "failed". Flags only: no game call a frame.
  function Caseta.wait_closed(page)
    local key = VRFW.ids.unsigned(page)
    coroutine.yield()
    if not up[key] and not left[key] and VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) ~= true then
      return "never opened"
    end
    local frames = 1
    while not up[key] and not left[key] and frames < Caseta.PAGE_UP_WAIT do
      frames = frames + 1
      coroutine.yield()
    end
    if not up[key] and not left[key] then
      CloseIfOpen(page)
      return "failed"
    end
    while not left[key] do
      coroutine.yield()
    end
    up[key], left[key] = nil, nil
    return "left"
  end

  -- A visit that broke off with an error while away: its page closed and the Caseta given back on its row.
  local function BrokenOff(log)
    if away == nil then return end
    local page, row = away.page, away.row
    log("visit broke off: page " .. (CloseIfOpen(page) and "closed" or "already gone") .. ", back to the Caseta")
    Caseta.go_back(row)
  end

  local visit_count = 0

  --- BasicQOL.page.caseta.visits(state, visit, log, reset, on_error): runs `visit` as a coroutine stepped by the Caseta's
  --- Step; answers the function that starts a visit.
  function Caseta.visits(state, visit, log, reset, on_error)
    visit_count = visit_count + 1
    local id = "BasicQOL.page.visits" .. visit_count
    VRFW.host.wrap("OnInit", function(init)
      return function(...)
        reset()
        away = nil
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
            BrokenOff(log)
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
        BrokenOff(log)
      end
    end
  end

  -- True while the Caseta's list takes a press: it has the focus and no fade runs.
  local function TakesInput()
    return VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, Caseta.LIST) == true
      and VRFW.host.command(C.BRIGHT_IS_CLOSED) ~= true and VRFW.host.command(C.BRIGHT_IS_FADE) ~= true
  end

  -- The keys of the top bar entries whose whole path is `step`, read from the declared entries.
  local function EntriesOfStep(step)
    local keys = {}
    local count = VRFW.host.command(C.VRFW_MENU_ENTRY_COUNT, Caseta.TOP_BAR)
    for i = 1, type(count) == "number" and count or 0 do
      local key, _, _, _, _, _, _, _, steps = VRFW.host.command(C.VRFW_MENU_ENTRY, Caseta.TOP_BAR, i)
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

  local step_count = 0

  --- BasicQOL.page.caseta.opens_on_step(step, open, log): the Caseta runs `open` on its own when the top bar shortcut in
  --- flight has `step` next (an entry's `action.path`, docs/framework/top-bar.md), once its list takes input; an entry
  --- of that step pressed inside the Caseta is served in place.
  function Caseta.opens_on_step(step, open, log)
    step_count = step_count + 1
    local id = "BasicQOL.page.step" .. step_count
    local asked, frames, wait = false, 0, Caseta.STEP_WAIT
    local function ServedHere()
      asked, frames, wait = true, 0, Caseta.STEP_HERE_WAIT
      log("top bar step served in place", step)
      return true
    end
    VRFW.host.wrap("OnInit", function(init)
      return function(...)
        local r = table.pack(init(...))
        asked, frames, wait = VRFW.top_bar.step(step) == true, 0, Caseta.STEP_WAIT
        if asked then log("top bar step", step) end
        ServeHere(step, ServedHere)
        return table.unpack(r, 1, r.n)
      end
    end, { id = id .. ".OnInit" })
    -- frame-calls: asks the list focus only while a top bar step waits (asked), at most `wait` frames per opening
    VRFW.host.wrap("Step", function(original)
      return function(...)
        local r = table.pack(original(...))
        if asked then
          frames = frames + 1
          if frames > wait then
            asked = false
            log("top bar step given up: the list never took input", step)
          elseif frames >= Caseta.STEP_SETTLE and TakesInput() then
            asked = false
            open()
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end, { id = id .. ".Step" })
  end
end
