-- lua_patch.scope: lazy

-- BasicQOL plate page helper (BasicQOL.page): text on a page drawn over a retail menu, the album's footer, and the
-- unseen frame its pages open in; used by the album, the club stats page and the top bar's labels.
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
      box_width = VRFW.host.config("BasicQOL", "plate_page.box_width", "number")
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

  -- The game's width of a text in a style at scale 1 (VRFW.text_fold.measure, pad glyphs as drawn), style .. "\n" .. text -> px
  -- (false when the game gave no answer); measured once per VM, on the first draw of that text.
  local measured = {}

  -- The width at scale 1 of `s` in `style` on instance `i` of `layer` (its style and text already set): the game's
  -- measure; without an answer (logged once per text) the estimate from the style's glyph size (fs_<px>_...).
  local function width_of(layer, i, style, s)
    local key = style .. "\n" .. s
    local w = measured[key]
    if w == nil then
      w = VRFW.text_fold.measure(layer, i, Page.TXT.NODE, s)
      if w == nil then
        Page.logger("BasicQOL plate_page").once(key, "no text width from the game for", s, "in", style, "(estimated)")
        w = false
      end
      measured[key] = w
    end
    return w or Page.text_width(s, tonumber(string.match(style, "^fs_(%d+)_")) or 0)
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
    SETTINGS = crc32("VRFW.Text.QuickSettings"),        -- the quick settings panel's footer words (VRFW)
    SETTINGS_KEY = crc32("BasicQOL.Album.SettingsKey"),  -- <CMD_FUNC6>: R3 / N
    ENTER = crc32("CMD_ENTER"),
    START = crc32("CMD_FUNC1"),
    SELECT = crc32("CMD_FUNC2"),
    X = crc32("CMD_FUNC4"),
    R3 = crc32("CMD_FUNC6"),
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
    add(G.SETTINGS, G.SETTINGS_KEY, G.R3, "settings")
    return entries
  end

  local WHEEL_UP, WHEEL_DOWN = crc32("CMD_VRFW_WHEEL_UP"), crc32("CMD_VRFW_WHEEL_DOWN")

  --- BasicQOL.page.wheel(): -1 while the mouse wheel turns up, 1 down, else 0.
  function Page.wheel()
    if VRFW.input_news.down(WHEEL_UP) then return -1 end
    if VRFW.input_news.down(WHEEL_DOWN) then return 1 end
    return 0
  end

  --- BasicQOL.page.INFORMATION_ROW: the row kinds the pages of the frame have in «Information» (above the game's own four), top to bottom.
  Page.INFORMATION_ROW = { victory_gallery = 4, scene_archive = 5, help = 6, achievements = 7 }

  -- The frame: play_guide_top_menu, the game's «Player Guide», which no menu shows. Its header, footer and background are the
  -- pages', and the game's own pages (achievements, gallery, help, scene archives) look for it as the menu they opened from.
  -- A VRFW page visit hub (docs/framework/page-visit.md).
  local Frame = VRFW.page_visit.hub({
    name = "BasicQOL.page.frame",
    menu = "play_guide_top_menu",
    picture = crc32("playguide01_00_p1_background"),
    open_anime = crc32("Open"),
    guide_layer = crc32("mainmenu01_06_base_button_guide"),
    header_icon = crc32("mode_base05"),
    -- the most a page takes to say it is up before it is closed as failed
    page_up_seconds = function() return VRFW.host.config("BasicQOL", "plate_page.page_up_seconds", "number") end,
    -- the way the game opens its scene archive at once after a replayed scene
    direct = { flag = VRFW.page_visit.SCENE_REPLAY, run = "UpdateSceneArchiveCoroutine", fade = 0.5 },
    -- the game itself opens this menu after a replayed scene (the name is in the exe): the archive, then «Information»
    home = { title = crc32("information"), replay = "scene_archive" },
  })
  Page.frame = Frame

  --- BasicQOL.page.reports_leave(stem): the page script `stem`'s FinalizeMenu tells the frame it is leaving
  --- (VRFW.page_visit.reports_leave). Call from the page's OnInit.
  function Page.reports_leave(stem)
    VRFW.page_visit.reports_leave(Frame.MENU, stem)
  end

  --- BasicQOL.page.reports_up(stem): the page script `stem` tells the frame it is up (VRFW.page_visit.reports_up). Call
  --- as the last line of the page's OnInit.
  function Page.reports_up(stem)
    VRFW.page_visit.reports_up(Frame.MENU, stem)
  end
end
