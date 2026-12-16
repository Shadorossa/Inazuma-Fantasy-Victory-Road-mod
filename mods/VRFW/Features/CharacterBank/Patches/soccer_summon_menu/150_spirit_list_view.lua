-- The summon menu's side of VRFW.spirit_list_view (docs/framework/spirit-list-view.md): opened from the team dock's
-- «Espíritu» row while a mod's view exists, the spirit list holds the view's cards (CMND_VRFW_SPIRIT_LIST_VIEW_ON
-- before the retail OnInit builds it) and the screen only shows them: no summon, mix, upgrade, selection, filter, list
-- toggle, dock switch or bean trade, and the button guide and the filter guide do not show them. Each series tab lists
-- the view's cards of its series (spec.cards(series), the tab's series type; 0 = the «all» tab). Opened any other way
-- (VRFW.summon_presentation, the game's own paths) it is the retail screen. Each answer below is asked by an event of
-- the menu (its opening, a press, a focus, a guide or layer the retail code sets): nothing per frame. The series tabs
-- are the bank's, paged like the bank (VRFW.bank_tabs, 110_bank_tabs.lua): L2 / R2 turn the page of tabs (not the
-- game's build type help there), L1 / R1 walk the tabs across the pages.
if VRFW.host ~= nil and VRFW.spirit_list_view ~= nil then
  local STEM = "soccer_summon_menu"
  local C = {
    ON = VRFW.commands.VRFW_SPIRIT_LIST_VIEW_ON,    -- (card, ...) -> true, handle of row 0
    OFF = VRFW.commands.VRFW_SPIRIT_LIST_VIEW_OFF,
    LIST = 114255962,                -- team15_01_summon_list
    TEXT_GET = 4074371074,           -- CMND_TEXT_GET (text id) -> text
    TITLE = 3228923951,              -- the screen's title text (OnInit, and again after another menu)
    HANDLE_CARD = 2831689043,        -- (spirit handle, 0) -> its card; (handle, 1) -> its container kind
    SOUND = 1917805374,              -- CMND_SND_PLAY_SE
    REFUSED = 2086672038,            -- sy0003
    TABS = 4044286600,               -- cmn06_20_list_tab_item: the series tabs
    FOCUS_ACTIVE = 102308320,        -- CMND_IS_CTRL_FOCUS_ACTIVE (layer)
    FOCUS_INDEX = 2603265800,        -- (layer) -> the focused instance: the tab index (0 = «all»)
    FILTER_GUIDE = 4148324635,       -- mainmenu90_35_filter_button_guide
    LAYER_VISIBLE = 711242136,       -- CMND_SET_LAYER_VISIBLE (layer, instance, on)
    BUILD_GUIDE = VRFW.name_ids.mainmenu01_19_show_common_drop_chara_build_type_guide,  -- the card's build type, «L2 help»
    BUILD_GUIDE_KEY = 950238781,     -- its node of the L2 key and label (retail OnSetupLayer)
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
  }
  -- The button guide's inputs of the refused actions in the list's normal state (retail UpdateButtonGuide, state 0):
  -- Accept opens the card (upgrade), FUNC3 / FUNC4 select and toggle the list, FUNC5 the bean trade. The dock switch
  -- guide shows only in the selection, which is refused.
  local GUIDE_KEYS = { VRFW.name_ids.CMD_ENTER, VRFW.name_ids.CMD_FUNC3, VRFW.name_ids.CMD_FUNC4, VRFW.name_ids.CMD_FUNC5 }
  -- OnFunction ids the view refuses: the upgrade screen, selection, the list toggle, the bean trade, the filter (sort and
  -- status pages stay; L2 / R2 turn the tab pages while the bar has more than one, the game's L2 / R2 actions then run
  -- from their free key: VRFW.tab_pages)
  local SELECT, TOGGLE_LIST, BEANS_TRADE = 4048164086, 1708665184, 2694762824
  local REFUSED_FUNCTIONS = {
    [SELECT] = true, [TOGGLE_LIST] = true,
    [BEANS_TRADE] = true, [VRFW.name_ids.filter] = true, [VRFW.menu_keys.NEXT_DOCK] = true,
  }

  local log = VRFW.logger.new("VRFW.spirit_list_view")
  local view, cards, first, series = nil, nil, nil, nil
  local raw_command = nil

  local function refuse()
    funcLuaCommand(C.SOUND, C.REFUSED)
  end

  local function stop(why)
    if view ~= nil then
      VRFW.host.command(C.OFF)
      log("view", view.id, "closed:", why)
    end
    view, cards, first, series = nil, nil, nil, nil
    if raw_command ~= nil then
      funcLuaCommand = raw_command
      raw_command = nil
    end
  end

  -- While a view is open: a row handle answers its card, the title answers the view's title.
  local function view_command(id, a, b, ...)
    if id == C.HANDLE_CARD then
      local i = (tonumber(a) or 0) - first
      if i >= 0 and i < #cards then
        return (b == 1) and 0 or cards[i + 1]
      end
    elseif id == C.TEXT_GET and a == C.TITLE and type(view.title) == "number" then
      return raw_command(C.TEXT_GET, view.title)
    end
    return raw_command(id, a, b, ...)
  end

  -- Hands the list the cards of view `v` in series `s` (0 = all) for its next build; answers true, or false.
  local function feed(v, s)
    local ok, list = pcall(v.cards, s)
    if not ok or type(list) ~= "table" then
      log("view", v.id, "cards not read:", tostring(list))
      return false
    end
    local on, base = VRFW.host.command(C.ON, table.unpack(list))
    if on ~= true or type(base) ~= "number" then
      log("view", v.id, "not opened:", tostring(base))
      return false
    end
    cards, first, series = list, base, s
    return true
  end

  local function start()
    local v = VRFW.spirit_list_view.opening()
    if v == nil or type(v.cards) ~= "function" or not feed(v, 0) then
      return
    end
    view = v
    raw_command = funcLuaCommand
    funcLuaCommand = VRFW.host.record_wrapper(view_command, raw_command)
    log("view", v.id, "open:", #cards, "card(s)")
  end

  -- A view that opens with no card at all says so in one OK window (spec.empty_text, a text id), once per opening, at
  -- the menu's first idle step (VRFW.pending_notice): the empty list alone looked broken (owner 2026-12-10).
  if VRFW.pending_notice ~= nil and VRFW.question ~= nil then
    local empty_told = false
    VRFW.pending_notice.on_open("VRFW.spirit_list_view.empty", {
      pending = function()
        if empty_told or view == nil or series ~= 0 or #cards > 0 or type(view.empty_text) ~= "string" then
          return 0
        end
        local text = VRFW.host.text(view.empty_text)
        return text ~= "" and 1 or 0, text
      end,
      take = function()
        empty_told = true
        return true
      end,
      open = function(_, text)
        return function() VRFW.question.notice(text) end
      end,
      log = log,
    })
  end

  -- the refused actions' button guide entries, gone while a view is open (the retail guide comes back without it)
  VRFW.footer_prompts.hide({ name = "VRFW.spirit_list_view.refused", keys = GUIDE_KEYS, layer = VRFW.footer_prompts.GUIDE,
    when = function() return view ~= nil end })

  VRFW.host.wrap("OnInit", function(retail)
    return function(...)
      stop("a new opening")
      start()
      return retail(...)
    end
  end)

  -- a series tab focused: the list the retail code rebuilds next holds that series' cards
  VRFW.host.wrap("OnChangeFocus", function(retail)
    return function(layer, ...)
      if view ~= nil and layer == C.TABS and VRFW.host.menu_command(C.FOCUS_ACTIVE, layer) then
        local tab = VRFW.bank_tabs ~= nil and VRFW.bank_tabs.current(STEM) or nil
        local s = tab ~= nil and VRFW.bank_tabs.series_type(tab)
          or tonumber(GetSeriesType(VRFW.host.menu_command(C.FOCUS_INDEX, layer))) or 0
        if s ~= series and feed(view, s) then
          log("view", view.id, "series", s, ":", #cards, "card(s)")
        end
      end
      return retail(layer, ...)
    end
  end)

  -- the filter guide: the filter is refused, so its guide stays hidden whenever the retail code opens or shows it
  local function hide_filter_guide()
    if view ~= nil then
      VRFW.host.menu_command(C.LAYER_VISIBLE, C.FILTER_GUIDE, 0, false)
    end
  end
  VRFW.host.wrap("OnOpenLayer", function(retail)
    return function(layer, ...)
      local r = table.pack(retail(layer, ...))
      if layer == C.FILTER_GUIDE then
        hide_filter_guide()
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- the build type guide keeps the card's build type; its L2 help key goes (L2 turns the page of tabs in a view)
  VRFW.host.wrap("OnSetupLayer", function(retail)
    return function(layer, inst, ...)
      local r = table.pack(retail(layer, inst, ...))
      if view ~= nil and layer == C.BUILD_GUIDE then
        VRFW.host.menu_command(C.SET_TEXT, layer, C.BUILD_GUIDE_KEY, "", inst or 0)
      end
      return table.unpack(r, 1, r.n)
    end
  end)
  VRFW.host.wrap("SetVisibleSummonDefaultLayer", function(retail)
    return function(...)
      local r = table.pack(retail(...))
      hide_filter_guide()
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("FinalizeMenu", function(retail)
    return function(...)
      stop("the menu closed")
      return retail(...)
    end
  end)

  -- a press on a card: nothing to summon, mix or upgrade
  VRFW.host.wrap("OnDecideFocus", function(retail)
    return function(layer, ...)
      if view ~= nil and layer == C.LIST then
        refuse()
        return
      end
      return retail(layer, ...)
    end
  end)

  VRFW.host.wrap("OnFunction", function(retail)
    return function(id, ...)
      if view ~= nil and REFUSED_FUNCTIONS[id] then
        refuse()
        return
      end
      return retail(id, ...)
    end
  end)
end
