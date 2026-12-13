-- lua_patch.scope: lazy
if VRFW.bank_tabs == nil then
  local BT = {
    CMD_TABS = VRFW.commands.VRFW_CARD_FILTER_TABS,     -- CMND_VRFW_CARD_FILTER_TABS() -> n
    CMD_TAB = VRFW.commands.VRFW_CARD_FILTER_TAB,
    CMD_BAR = VRFW.commands.VRFW_CARD_FILTER_TAB_BAR,      -- CMND_VRFW_CARD_FILTER_TAB_BAR(total) -> attach row ids
    CMD_TAB_SET = VRFW.commands.VRFW_CARD_FILTER_TAB_SET,  -- CMND_VRFW_CARD_FILTER_TAB_SET(i): the current tab (0 = none)
    SERIES_INFO = VRFW.commands.GET_CHARA_SERIES_INFO,  -- CMND_GET_CHARA_SERIES_INFO(1, id) -> ok, name
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,    -- CMND_SET_MENU_TEXT_STRING
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,      -- CMND_SET_LAYER_VISIBLE
    ATTACH_CLEAR = VRFW.commands.ATTACH_CLEAR,
    ATTACH_ROW = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,
    FOCUSED = VRFW.commands.FOCUS_INDEX,
    TAB_ITEM = VRFW.name_ids.cmn06_20_list_tab_item,
    BAR = 3310065218,         -- cmn06_04_list_tab_attach_11_only
    TEXT_MESH = VRFW.name_ids._text_list_tab01,
    MARK = 1447428096,
    tabs = nil,
    tables = {},              -- stem -> the tab table the screen's code reads
    all_tables = {},          -- stem -> every tab table found (the live one last)
    retail = {},              -- stem -> the retail rows of each table of all_tables, same order
    opts = {},                -- stem -> the screen's attach options (BT.attach)
    pagers = {},              -- stem -> VRFW.tab_pager of a paged bar
    steppers = {},            -- stem -> VRFW.tab_pager of the bar, one page or more (L1 / R1 steps)
    FN_PREV = VRFW.crc32("vrfw_bank_tab_prev"),   -- L1 / R1 rows of the tab layer (Menus/bank_tabs.toml)
    FN_NEXT = VRFW.crc32("vrfw_bank_tab_next"),
    SE_MOVE = VRFW.name_ids.sy0005,   -- the L1 / R1 step's move sound (a page turn plays VRFW.tab_pager's own)
    RETAIL_BAR = 11,          -- the tabs the retail bar layout places (LISTVIEW.UpdateAttachTabNum)
    -- The series slots the game's bank filter has: CMND_SET_CHARA_BANK_LIST_FILTER fills a block with one team list
    -- per series slot 1..9, and its card test (nie.exe v7.2.1 0xD6C580, Ghidra export) reads only slots with
    -- (slot - 1) < 9 (block + slot * 0x104 bytes, the card's series bit at +0x42). An option past 9 is never read, so
    -- this is the engine's limit, not a list of series: a mod's series reaches its cards through its own tab instead.
    FILTER_SERIES_SLOTS = 9,
    wrapped = false,
    logs = 0,
  }

  local logger
  --- Internal: Logs through the bank-tabs logger, at most 20 lines.
  function BT.log(...)
    if BT.logs >= 20 then
      return
    end
    --- Internal: count of log lines written by the bank tabs.
    BT.logs = BT.logs + 1
    logger = logger or VRFW.logger.new("VRFW bank_tabs")
    logger(...)
  end

  --- Internal: The declared bank tabs (read once per VM).
  function BT.list()
    if BT.tabs ~= nil then
      return BT.tabs
    end
    --- Internal: list of the bank tabs read from the framework command.
    BT.tabs = {}
    local ok, n = VRFW.host.try_command(BT.CMD_TABS)
    if not ok or type(n) ~= "number" then
      return BT.tabs
    end
    for i = 1, n do
      local r = table.pack(VRFW.host.try_command(BT.CMD_TAB, i))
      if r[1] and type(r[2]) == "string" then
        BT.tabs[#BT.tabs + 1] = {key = r[2], series = r[3], team = r[4], atlas = r[5], icon = r[6], off = r[7]}
      else
        break
      end
    end
    return BT.tabs
  end

  --- Internal: Append the declared tabs to tab table `t` (once each) and make it the table of `stem`. A screen whose
  --- tabs name their series by `seriesId` alone (opts.loose) lists a declared tab from its «all» list (series 0), as
  --- the bank does through `seriesType` 0: the screen's own code then cuts the list.
  function BT.apply(t, stem)
    if type(t) ~= "table" then
      return
    end
    BT.tables[stem] = t
    local loose = BT.opts[stem] ~= nil and BT.opts[stem].loose == true
    for i, d in ipairs(BT.list()) do
      local have = false
      for _, e in ipairs(t) do
        if e.vrfwTab == d.key then
          have = true
        end
      end
      if not have then
        t[#t + 1] = {tabType = 0, seriesId = loose and 0 or d.series, seriesType = 0, tabIconType = BT.MARK + i, evtTeam = d.team,
          vrfwTab = d.key, vrfwIndex = i}
      end
    end
    BT.log(stem, "tabs", #t)
  end

  --- Internal: True when v looks like a retail tab table (`loose`: rows of `seriesId` and `tabIconType` only, the
  --- spirit list's shape; else the bank's rows with `tabType` and `seriesType` too).
  function BT.is_tab_table(v, loose)
    if type(v) ~= "table" or #v < 2 then
      return false
    end
    for i = 1, #v do
      local e = v[i]
      if type(e) ~= "table" or e.seriesId == nil or e.tabIconType == nil
          or (not loose and (e.tabType == nil or e.seriesType == nil)) then
        return false
      end
    end
    return true
  end

  --- Internal: The retail tab tables reachable from locals table L (nil: the script's globals only).
  function BT.find(L, loose)
    local found, seen, live = {}, {}, nil
    local function add(v)
      if not seen[v] and BT.is_tab_table(v, loose) then
        seen[v] = true
        found[#found + 1] = v
      end
      return seen[v] == true
    end
    -- the script's locals table holds the tab table as `t` (the bank's @edit); a screen found at OnInit has none
    local rt = nil
    if L ~= nil then
      local ok, v = pcall(function() return L.t end)
      if ok and v ~= nil then
        rt = v
        add(rt)
      end
    end
    local dbg = VRFW.debug
    if dbg ~= nil and type(dbg.getupvalue) == "function" then
      local function scan(f, pick)
        for i = 1, 255 do
          local okn, n, v = pcall(dbg.getupvalue, f, i)
          if not okn or n == nil then
            return
          end
          if type(v) == "table" and add(v) and pick and v ~= rt then
            live = v
          end
        end
      end
      for k, f in next, _ENV do
        if type(f) == "function" and type(k) == "string" then
          scan(f, false)
        end
      end
      local cur = rawget(_ENV, "GetCurrentSeriesType")
      if type(cur) == "function" then
        scan(cur, true)
      end
    end
    if live == nil then
      for i = #found, 1, -1 do
        if found[i] ~= rt then
          live = found[i]
          break
        end
      end
    end
    local out = {}
    for _, v in ipairs(found) do
      if v ~= live then
        out[#out + 1] = v
      end
    end
    out[#out + 1] = live
    return out
  end

  --- Internal: The current bank tab of `stem`; nil when there is none.
  function BT.current(stem)
    local t = BT.tables[stem]
    if t == nil then
      return nil
    end
    local i = VRFW.host.menu_command(BT.FOCUSED, BT.TAB_ITEM)
    local e = type(i) == "number" and t[i + 1] or nil
    if e ~= nil and e.vrfwTab ~= nil then
      return e
    end
    return nil
  end

  --- Internal: The filter params with listItemType 2 (team) = `team` in every series.
  function BT.team_filter(params, team)
    local out = {}
    if params ~= nil then
      for i = 1, #params do
        local p = params[i]
        if p.listItemType ~= 2 and not (p.listItemType == 9 and p.value == 2) then
          out[#out + 1] = p
        end
      end
    end
    for s = 1, BT.FILTER_SERIES_SLOTS do
      out[#out + 1] = {listItemType = 2, value = team, option = s}
    end
    return out
  end

  --- Internal: Wraps the retail list-view icon and number setters once per VM.
  function BT.wrap()
    if BT.wrapped or LISTVIEW == nil then
      return
    end
    --- Internal: true once LISTVIEW.SetupTabIcon is wrapped for the bank tabs.
    BT.wrapped = true
    local icon = LISTVIEW.SetupTabIcon
    LISTVIEW.SetupTabIcon = function(a1, a2, a3, a4, ...)
      local d = type(a3) == "number" and a3 > BT.MARK and BT.list()[a3 - BT.MARK] or nil
      if d == nil then
        return icon(a1, a2, a3, a4, ...)
      end
      a1 = a1 or BT.TAB_ITEM
      if not d.drawn then
        d.drawn = true
        BT.log("icon", d.key, "instance", a2)
      end
      VRFW.tab_pager.paint_icon(a1, a2, d.atlas, d.icon, d.off, a4 ~= false)
    end
    local num = LISTVIEW.UpdateAttachTabNum
    LISTVIEW.UpdateAttachTabNum = function(n, layer, ...)
      if type(n) == "number" and n > BT.RETAIL_BAR and (layer == nil or layer == BT.BAR) then
        local r = table.pack(VRFW.host.try_command(BT.CMD_BAR, n))
        if r[1] and r.n >= 1 + n and type(r[2]) == "number" then
          layer = layer or BT.BAR
          funcLuaMenuCommand(BT.ATTACH_CLEAR, layer, 0, false)
          for i = 1, n do
            funcLuaMenuCommand(BT.ATTACH_ROW, layer, 0, r[1 + i], true)
          end
          BT.log("bar", n, "declared layout")
          return
        end
        BT.log("bar", n, "no declared layout: retail")
      end
      return num(n, layer, ...)
    end
  end

  --- Internal: Finds the tab tables of `stem` once (locals L, or nil) and keeps a copy of each one's retail rows.
  function BT.collect(stem, L)
    if BT.all_tables[stem] ~= nil then
      return
    end
    local found = BT.find(L, BT.opts[stem].loose == true)
    local rows = {}
    for k, t in ipairs(found) do
      rows[k] = {}
      for i = 1, #t do
        rows[k][i] = t[i]
      end
    end
    BT.all_tables[stem], BT.retail[stem] = found, rows
    BT.log(stem, "tab tables", #found)
  end

  --- Internal: The tab tables of `stem` back to their retail rows, the declared tabs appended when `declared`, and the
  --- screen's pagers built anew (the live table last: it becomes BT.tables[stem]).
  function BT.fill(stem, declared)
    for k, t in ipairs(BT.all_tables[stem] or {}) do
      for i = #t, 1, -1 do
        t[i] = nil
      end
      for i, e in ipairs(BT.retail[stem][k]) do
        t[i] = e
      end
      if declared then
        BT.apply(t, stem)
      else
        BT.tables[stem] = t
      end
    end
    local pager = BT.pager(stem)
    BT.steppers[stem] = pager
    BT.pagers[stem] = pager ~= nil and pager:pages() > 1 and pager or nil
  end

  --- Internal: The tabs the bar of `stem` holds: the retail tab count (opts.page_retail: the bar's own tab instances),
  --- else the bank bar's: the retail layout's tabs, or more while a declared layout places them ([[bank_tab_bar]],
  --- CMND_VRFW_CARD_FILTER_TAB_BAR).
  function BT.page_size(stem)
    local rows = BT.retail[stem]
    if BT.opts[stem].page_retail and rows ~= nil and rows[#rows] ~= nil then
      return #rows[#rows]
    end
    local n = BT.RETAIL_BAR
    while true do
      local r = table.pack(VRFW.host.try_command(BT.CMD_BAR, n + 1))
      if not (r[1] and type(r[2]) == "number") then
        return n
      end
      n = n + 1
    end
  end

  --- Internal: The tab pager of `stem` (one page or more); nil when it has no tabs.
  function BT.pager(stem)
    local t = BT.tables[stem]
    if t == nil or VRFW.tab_pager == nil then
      return nil
    end
    local o = BT.opts[stem]
    local per = BT.page_size(stem)
    if #t == 0 then
      return nil
    end
    local entries = {}
    for i = 1, #t do
      entries[i] = t[i]
    end
    local pager = VRFW.tab_pager.new({
      name = stem, layer = BT.TAB_ITEM, per_page = per, pinned = 0, caps = {edge_inset = 24},
      entries = entries,
      show = function(list)
        for _, tt in ipairs(BT.all_tables[stem] or {t}) do
          for i = #tt, 1, -1 do
            tt[i] = nil
          end
          for i, e in ipairs(list) do
            tt[i] = e
          end
        end
      end,
      icon = function(slot, e)
        LISTVIEW.SetupTabIcon(BT.TAB_ITEM, slot, e.tabIconType, true)
      end,
      bar = function(n)
        LISTVIEW.UpdateAttachTabNum(n, o.bar)
      end,
      changed = o.changed,
    })
    pager:reset()
    BT.log(stem, "pages", pager:pages(), "per page", per)
    return pager
  end

  --- Internal: The game's series type of declared tab entry `e` (the series row the series declaration writes); 0 when
  --- unknown.
  function BT.series_type(e)
    local d = e ~= nil and e.vrfwIndex ~= nil and BT.list()[e.vrfwIndex] or nil
    if d == nil then
      return 0
    end
    local ok, okc, kind = VRFW.host.try_menu_command(BT.SERIES_INFO, 0, d.series)
    return ok and okc and type(kind) == "number" and kind or 0
  end

  --- Internal: Writes the series name of the current declared tab of `stem` on the screen's title text (opts.title).
  function BT.show_name(stem)
    local e = BT.current(stem)
    local title = BT.opts[stem].title
    if e == nil or title == nil then
      return
    end
    local d = BT.list()[e.vrfwIndex]
    local ok, okc, name = VRFW.host.try_menu_command(BT.SERIES_INFO, 1, d ~= nil and d.series or e.seriesId)
    if ok and okc and type(name) == "string" then
      funcLuaMenuCommand(BT.SET_TEXT, title.layer, title.node, name)
    end
  end

  --- Internal: Installs the bank tabs on menu `stem` through VRFW.host. `opts` (default: the bank's screens):
  --- `open_when` = a function asked before each OnInit: the tables are found then (the script needs no host) and hold
  --- the declared tabs only while it answers true, the retail rows otherwise; `loose` = tab rows of `seriesId` and
  --- `tabIconType` only; `page_retail` = a page holds as many tabs as the retail table; `bar` = the tab bar layer of
  --- LISTVIEW.UpdateAttachTabNum (nil: the script's own); `changed` = rebuilds the screen's list after a page turn;
  --- `title` = {layer, node} of the current tab's series name; `tab_step` = the name of the screen's function of one tab instance (its first argument) that reads the tab table
  --- at that instance: the screen calls it over every tab instance of the layer, so on a page shorter than the bar the
  --- instances past the page's tabs are skipped (they are hidden, and the table has no row for them). L2 / R2 turn a
  --- bar with more tabs than it holds through the automatic page keys (VRFW.tab_pages, docs/framework/tab-pages.md).
  function BT.attach(stem, opts)
    if VRFW.host == nil then
      return
    end
    opts = opts or {}
    BT.opts[stem] = {
      open_when = opts.open_when, loose = opts.loose, page_retail = opts.page_retail,
      title = opts.title or (opts.open_when == nil and {layer = BT.BAR, node = BT.TEXT_MESH} or nil),
      bar = opts.open_when == nil and BT.BAR or opts.bar,
      changed = opts.changed or function()
        if type(OnListTabChanged) == "function" then
          OnListTabChanged()
        end
      end,
    }
    if opts.open_when == nil then
      VRFW.host.on(stem, "@edit", {
        id = "menu_engine.bank_tabs",
        fn = function(L)
          BT.wrap()
          if BT.tables[stem] == nil then
            BT.collect(stem, L)
            BT.fill(stem, true)
          end
        end,
      })
    end
    VRFW.host.on(stem, "OnInit", {
      id = "menu_engine.bank_tabs", phase = "before",
      fn = function()
        if opts.open_when ~= nil then
          BT.wrap()
          BT.collect(stem, nil)
          local ok, on = pcall(opts.open_when)
          BT.fill(stem, ok and on == true)
        end
        local pager = BT.steppers[stem]
        if pager ~= nil then
          pager:reset()             -- the screen opens on page 1, its prompts not placed yet
        end
      end,
    })
    -- The prompts open with the tab bar (its layer group) and stay hidden until the caps place them (one page: never).
    VRFW.host.on(stem, "OnSetupLayer", {
      id = "menu_engine.bank_tabs_caps", phase = "after",
      fn = function(_, a1, a2)
        local pager = BT.steppers[stem]
        if pager ~= nil then
          pager:setup_layer(a1, a2)
        end
      end,
    })
    VRFW.host.on(stem, "OnChangeFocus", {
      id = "menu_engine.bank_tabs", phase = "around",
      fn = function(nxt, a1, ...)
        local pager = BT.steppers[stem]
        if a1 == BT.TAB_ITEM and pager ~= nil then
          pager:sync(VRFW.host.menu_command(BT.FOCUSED, BT.TAB_ITEM))
        end
        return nxt(a1, ...)
      end,
    })
    if opts.tab_step ~= nil then
      VRFW.host.on(stem, opts.tab_step, {
        id = "menu_engine.bank_tabs", phase = "around",
        fn = function(nxt, a1, ...)
          local t = BT.tables[stem]
          if t ~= nil and type(a1) == "number" and a1 >= #t then
            return
          end
          return nxt(a1, ...)
        end,
      })
    end
    -- L1 / R1 (the tab layer's rows, Menus/bank_tabs.toml, in place of the retail focus steps) walk the tabs across the
    -- pages: past a page's last tab the next page opens on its first tab, and back (VRFW.tab_pager step)
    VRFW.host.on(stem, "OnFunction", {
      id = "menu_engine.bank_tabs_step", phase = "around",
      fn = function(nxt, a1, ...)
        local pager = BT.steppers[stem]
        if pager == nil or (a1 ~= BT.FN_PREV and a1 ~= BT.FN_NEXT) then
          return nxt(a1, ...)
        end
        local slot = VRFW.host.menu_command(BT.FOCUSED, BT.TAB_ITEM)
        if type(slot) ~= "number" then
          return
        end
        VRFW.host.command(VRFW.commands.SND_PLAY_SE, BT.SE_MOVE)
        pager:step(slot, a1 == BT.FN_NEXT and 1 or -1)
      end,
    })
    VRFW.host.on(stem, "ChangeSeriesTabByCharaStHdl", {
      id = "menu_engine.bank_tabs", phase = "before",
      fn = function(hdl)
        local pager = BT.pagers[stem]
        if pager == nil or pager.page == 1 or hdl == 0 or GetCharaSeriesType == nil or GetCurrentSeriesType == nil then
          return
        end
        if GetCharaSeriesType(hdl) ~= GetCurrentSeriesType() then
          pager:show(1, pager.spec.pinned, false)
        end
      end,
    })
    VRFW.host.on(stem, "OnOpenLayer", {
      id = "menu_engine.bank_tabs", phase = "around",
      fn = function(nxt, a1, a2, ...)
        local t = BT.tables[stem]
        if a1 == BT.TAB_ITEM and t ~= nil and type(a2) == "number" and a2 >= #t then
          funcLuaMenuCommand(BT.VISIBLE, a1, a2, false)     -- an instance past the tab table
          return
        end
        local r = table.pack(nxt(a1, a2, ...))
        local pager = BT.steppers[stem]
        if pager ~= nil then
          pager:open_layer(a1, a2)    -- only a bar with a second page shows the prompts
        end
        return table.unpack(r, 1, r.n)
      end,
    })
    -- frame-calls: steps the tab bar caps only while they wait to be drawn (caps.pending); idle frames call nothing
    VRFW.host.on(stem, "Step", {
      id = "menu_engine.bank_tabs", phase = "after",
      fn = function()
        local pager = BT.steppers[stem]
        if pager ~= nil then
          pager:caps_step()
        end
      end,
    })
    VRFW.host.on(stem, "SetCharaBankListFilter", {
      id = "menu_engine.bank_tabs", phase = "around",
      fn = function(nxt, a1, a2, ...)
        local team_series = 0
        if a1 == 0 and (IsSeriesSelectEnabled == nil or IsSeriesSelectEnabled()) then
          local e = BT.current(stem)
          if e ~= nil and e.evtTeam ~= 0 then
            a2 = BT.team_filter(a2, e.evtTeam)
          elseif e ~= nil then
            team_series = e.vrfwIndex     -- a team series' tab: the «All» list, cut to its cards by the bank hook
          end
        end
        VRFW.host.command(BT.CMD_TAB_SET, team_series)
        return nxt(a1, a2, ...)
      end,
    })
    VRFW.host.on(stem, "OnListTabChanged", {
      id = "menu_engine.bank_tabs", phase = "after",
      fn = function()
        local pager = BT.steppers[stem]
        if pager ~= nil and not pager.turning then
          pager:sync(VRFW.host.menu_command(BT.FOCUSED, BT.TAB_ITEM))   -- the focused slot, for the next wrap
        end
        if IsSeriesSelectEnabled ~= nil and not IsSeriesSelectEnabled() then
          return
        end
        BT.show_name(stem)
      end,
    })
    -- a screen without OnListTabChanged (opts.title): the declared tab's series name after the screen's own focus code
    if opts.title ~= nil then
      VRFW.host.on(stem, "OnChangeFocus", {
        id = "menu_engine.bank_tabs_name", phase = "after",
        fn = function(_, a1)
          if a1 == BT.TAB_ITEM then
            BT.show_name(stem)
          end
        end,
      })
    end
  end

  --- Internal: Namespace of the bank tabs: extra tab icons and labels added to the bank list views.
  VRFW.bank_tabs = BT
end
