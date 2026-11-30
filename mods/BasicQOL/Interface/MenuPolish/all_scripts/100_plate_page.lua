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
    FUNC1 = 203473330,        -- <CMD_FUNC1>
    FUNC2 = VRFW.menu_keys.GLYPH_FUNC2,  -- <CMD_FUNC2>
    FUNC3 = 3794706590,       -- <CMD_FUNC3>
    FUNC4 = 3607854790,       -- <CMD_FUNC4>
  }
  -- Mods add album actions here (docs/mods/basicqol.md): tables with On() and the fields the album asks for.
  BasicQOL.album_actions = BasicQOL.album_actions or {}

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

  --- BasicQOL.page.tx(cache, id_prefix, name): the text row `id_prefix .. name`, or the name when the row is missing.
  function Page.tx(cache, id_prefix, name)
    local t = cache[name]
    if t == nil then
      local s = VRFW.host.command(C.TEXT_GET, crc32(id_prefix .. name))
      t = (type(s) == "string" and s ~= "") and s or name
      cache[name] = t
    end
    return t
  end

  --- BasicQOL.page.text(kit, layer, style, s, x, y, sc): draws `s` on a free instance of `layer`; answers the instance.
  function Page.text(kit, layer, style, s, x, y, sc)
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
    kit.set(layer, i, "sc", C.SET_LAYER_LOCAL_SCALE, layer, sc, sc, 1, i)
    kit.set(layer, i, "pos", C.SET_LAYER_LOCAL_POS, layer, x + width * sc, -y - T.MID_Y * sc, 0, i)
    return i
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

  --- BasicQOL.page.album_action(field, kind): the first album action that is on and has `field` of type `kind`.
  function Page.album_action(field, kind)
    for _, a in ipairs(BasicQOL.album_actions) do
      if type(a) == "table" and type(a.On) == "function" and type(a[field]) == kind then
        local ok, on = pcall(a.On)
        if ok and on == true then return a end
      end
    end
    return nil
  end

  --- BasicQOL.page.album_present(players, page, signed): the summon welcome of the cards an album action signed
  --- ({card, rarity} list) inside the album page's hooks `page` (before_presentation / after_presentation); `signed` =
  --- the cards signed from the marks, when there were marks. Call: in an album action's Run / RunMany.
  function Page.album_present(players, page, signed)
    VRFW.summon_presentation.play({
      players = players,
      before = page.before_presentation,
      after = signed ~= nil and function() page.after_presentation(signed) end or page.after_presentation,
      restore_camera = true,
      fade_back = true,
    })
  end

  --- BasicQOL.page.album_guide(multi): the album's footer [{text, icon, command, act}], in the order its pointer zones read it.
  function Page.album_guide(multi)
    local G, K = Page.ALBUM_GUIDE, Page.GLYPH
    local many = Page.album_action("RunMany", "function")
    local single = Page.album_action("guide", "number")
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
  local MENU_CTRL = crc32("MENU_CTRL")

  --- BasicQOL.page.wheel(): -1 while the mouse wheel turns up, 1 down, else 0.
  function Page.wheel()
    if VRFW.host.command(C.CHECK_INPUT_CMD, MENU_CTRL, WHEEL_UP) == true then return -1 end
    if VRFW.host.command(C.CHECK_INPUT_CMD, MENU_CTRL, WHEEL_DOWN) == true then return 1 end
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
    HEADER_TITLE = 882201751,   -- «Caseta del club» (Interface/MainMenu/main_menu_texts.toml renames it)
    GUIDE_OWN = { { text = 1847312674 --[[Accept]], icon = 2750714971 --[[<CMD_ENTER>]], command = crc32("CMD_ENTER") } },
    -- Frames the Caseta settles before a top bar step opens its page, and the most it waits for its list to take input.
    STEP_SETTLE = 20,
    STEP_WAIT = 600,
    -- The most a step pressed inside the Caseta waits: the bar gives the input back within its 30 frame heartbeat.
    STEP_HERE_WAIT = 90,
    -- The host whose entries declare the steps.
    TOP_BAR = "top_bar",
  }
  Page.caseta = Caseta

  --- BasicQOL.page.caseta.header(kind, text): the Caseta's header with a header kind and a text (row id or string).
  function Caseta.header(kind, text)
    if type(SwapSoccerTopCommonHeaderByHeaderType) ~= "function" then return end
    if type(text) == "number" then
      text = VRFW.host.command(C.TEXT_GET, text)
    end
    if type(text) == "string" then SwapSoccerTopCommonHeaderByHeaderType(kind, text, Caseta.HEADER_ICON) end
  end

  --- BasicQOL.page.caseta.guide(entries): the Caseta's footer.
  function Caseta.guide(entries)
    VRFW.footer_prompts.set(Caseta.STEM, Caseta.MENU, entries, Caseta.GUIDE)
  end

  --- BasicQOL.page.caseta.leave(page, header_kind, title, guide): opens `page` over the Caseta; answers the focused row.
  function Caseta.leave(page, header_kind, title, guide)
    local row = VRFW.host.menu_command(C.FOCUS_INDEX, Caseta.LIST) or 0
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
    VRFW.host.menu_command(C.RESUME_LAYER_GROUP, Caseta.MENU)
    VRFW.host.menu_command(C.PLAY_ANIME_TYPE, Caseta.PICTURE, 0, Caseta.OPEN_ANIME, 0)
    Caseta.guide(Caseta.GUIDE_OWN)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, Caseta.LIST, true)
    VRFW.host.menu_command(C.FOCUS_MOVE, Caseta.LIST, row)
    if type(OnChangeFocus) == "function" then OnChangeFocus(Caseta.LIST, row) end
    Caseta.header(Caseta.HEADER_TYPE, Caseta.HEADER_TITLE)
    VRFW.menu_input.set(Caseta.MENU, true)
  end

  --- BasicQOL.page.caseta.wait_closed(page): waits, inside the visit coroutine, while `page` exists.
  function Caseta.wait_closed(page)
    coroutine.yield()
    while VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, page) == true do coroutine.yield() end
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
