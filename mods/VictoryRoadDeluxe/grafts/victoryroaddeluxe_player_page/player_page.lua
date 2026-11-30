-- ===== EVT victoryroaddeluxe_player_page plate BEGIN =====
;(function()
@HOST@
@COMMON@
end)()
;(function()
  for _, fname in ipairs((VictoryRoadDeluxe.PLAYER_PAGE_HOST == nil or VictoryRoadDeluxe.PLAYER_PAGE_HOST.pages ~= false)
      and {"ChangePersonalPlatePageByCharaHdl", "ChangePersonalPlatePageByCharaParamId"} or {}) do
    -- This wrap chains the page_change of every declared page, so a page does not wrap the page change itself.
    if VRFW.player_pages ~= nil then
      VRFW.player_pages.set_page_change_owner("VictoryRoadDeluxe")
    end
    VRFW.host.wrap(fname, function(cur)
      return function(a1, a2, ...)
        local call = cur
        local P = VRFW.player_pages
        if type(P) == "table" and type(P.resolve) == "function" then
          for _, d in ipairs(P.resolve()) do
            if type(d.page_change) == "function" then
              local under, change = call, d.page_change
              call = function(b1, b2, ...)
                return change(fname, under, b1, b2, ...)
              end
            end
          end
        end
        return call(a1, a2, ...)
      end
    end)
  end
end)()
VictoryRoadDeluxe.player_page = VictoryRoadDeluxe.player_page or {}
;(function()
  local G = VictoryRoadDeluxe.player_page
  G.PAGE = 878737202                     -- team11_01_personal_plate (drawType 1 in this screen)
  G.BAND = @crc:victoryroaddeluxe_page_band@
  G.BAR = @crc:victoryroaddeluxe_page_stat_bar@
  -- The host's own layer names (host_plate.lua and host_equip.lua).
  G.H = VictoryRoadDeluxe.PLAYER_PAGE_HOST or {plate = 1844915256, status = 730911947, graph = 1572892955, radar = 3868632847, pages = true}
  -- A screen with only the item card (inventory, shops) wraps only the points the card needs.
  local item_only_points = G.H.item_only and {SetupItemPositionIcon = true, ClearItemPositionIcon = true, OnSetupLayer = true,
    OnOpenLayer = true, OnBack = true, FuncOnBack = true, PostStep = true, [G.H.frame_hook or "Step"] = true} or nil
  -- The functions the screen runs every frame; any other wrapped function of the host marks the layout due.
  local PER_FRAME = {PostStep = true, Step = true, PreStep = true}
  -- `create`: a layer event the screen's script lacks is defined (doing nothing) before the wrap, so the engine calls it
  -- (it looks the callback up by name at every call); VRFW.paint makes the same events only when the host settles,
  -- after this block's load, so a plain wrap found nothing there
  local function PlayerPageWrap(name, make, create)
    if item_only_points ~= nil and not item_only_points[name] then
      return false
    end
    if create and type(rawget(_ENV, name)) ~= "function" then
      rawset(_ENV, name, function() end)
    end
    if PER_FRAME[name] or name == G.H.frame_hook then
      return VRFW.host.wrap(name, make, {level = 2})
    end
    return VRFW.host.wrap(name, function(orig)
      local wrapped = make(orig)
      return function(...)
        G.layoutDue = true                 -- the screen set up, opened, closed, focused or changed something
        return wrapped(...)
      end
    end, {level = 2})
  end
  -- The layout pieces of the per-frame body run when G.layoutDue is set (G.frame_layout): by a wrapped host function, a
  -- form change, a click, a relayed plate key, a change of the page's shown state, or a piece still waiting for a layer.
  G.layoutDue = true
  function G.layout_due()
    G.layoutDue = true
  end
  G.PLATE = G.H.plate
  G.STATUS = G.H.status                  -- the status base
  G.GRAPH = G.H.graph                    -- the radar base (the 8-axis copy: object redirected on every host)
  G.RADAR = G.H.radar                    -- the radar polygon layer
  G.EXTRA = @crc:cr_soccer11_06_9x_formation_status_graph_extra@   -- the Luck axis label layer
  G.NUM = 732343773                      -- soccer11_06_p1_formation_status_graph_param_num
  G.CHART_NUMBERS = @CHART_NUMBERS@      -- the numbers' style and the Luck axis (player_page_layout.toml [chart_numbers])
  if G.H.pages == false then
    -- The chart is the added layer victoryroaddeluxe_page_chart (placed by G.host_chart).
    G.GRAPH = @crc:victoryroaddeluxe_page_chart@
    G.RETAIL_GRAPH = G.H.graph
    G.EXTRA = @crc:victoryroaddeluxe_page_chart_extra@    -- Suerte's label layer (host copy)
    G.NUM = @crc:victoryroaddeluxe_page_chart_numbers@         -- the chart's 8 numbers (the retail param_num 732343773 stays hidden)
    G.RETAIL_NUM = 732343773
    G.CHART_AT = G.H.chart_at or {1452, 746}  -- the chart's centre on the card (screen; the added layers are unattached)
  end
  G.N_EXPLAIN = 499981750
  G.M_PAGE = 2757749471
  G.M_PORTRAIT = 3562698908
  G.M_BAND = 2233169001
  G.M_FLAVOR = 698230623
  G.M_PARAM = {62066836, 2595897646}
  G.M_POLY = {3874402962, 2948969189}    -- soccer11_07: _graph01, _parameter_base_icon01
  G.SLANT = @crc:victoryroaddeluxe_page_slant@
  -- The rarity banner mesh and node of the header layout on the slant copy.
  G.SLANT_RARITY = 1052197874
  -- The rarity banner is kept out of reach.
  G.SLANT_RARITY_NODE = 1457835367
  G.HIDDEN_SCALE = 0.01
  G.DOTS = @crc:victoryroaddeluxe_page_dots@
  G.DOT_TRACE = {[0] = @crc:victoryroaddeluxe_page_dots0@, @crc:victoryroaddeluxe_page_dots1@,
    @crc:victoryroaddeluxe_page_dots2@, @crc:victoryroaddeluxe_page_dots3@}   -- 7, 8 and the passives page's sub-page dots
  G.DOT_OFF = {3784855471, 2788701567, 2606243023, 695779551, 1007698216, 2986517796}
  G.DOT_ON = {2540064569, 2996782795, 2245255383, 1030719410, 2696462091, 4121092084}
  G.DOTS_MAX = 8
  G.DOT_X = {1489, 1517}                 -- slots 7 / 8 (layout: x0 1321, pitch 28)
  G.DOT_PITCH = G.DOT_X[2] - G.DOT_X[1]
  -- The Q and E glyphs' joints (_text_btn_l01 and _text_btn_r01) and their layout x (player_page_layout.toml).
  G.KEY_NODES = {355816102, 59628764}
  G.KEY_X = {-77, 195}
  G.DOTS_LOCS = {3407216458, 1377611504, 622567014, 3145665477, 1753514051, 790952595, 442049775, 1056264686,
    2946906320, 1437140403}              -- every _pos_page* / _pos_equip* / arrow locator of the copies
  G.M_DOT_OFF1, G.M_DOT_ON1 = 3784855471, 2540064569
  G.DOTS_HIDE = {2788701567, 2606243023, 695779551}
  G.hdl = G.hdl or nil
  G.rateInit = {}
  -- Equipamiento (type 0).
  G.EQUIP = 2994084190                   -- soccer11_08_formation_chara_equip_item
  -- the content band (page copy body, sprite swapped), the bars' sprite, the arrows
  G.TX_T1101, G.SP_BODY = 3044635609, 228499307
  G.SP_BAND = @crc:victoryroaddeluxe_page_band_body@
  G.BAND_ON = {[9] = true, [5] = true, [0] = true, [1] = true, [2] = true, [3] = true, [6] = true}
  G.STAT_FILL = {"fw", "fw_mf", "df_mf", "gk", "gk_df", "gk_df", "fw_mf", "all"}
  G.N_SIDE, G.N_TOP = 2609329121, 1257514352
  G.TAG = @crc:victoryroaddeluxe_page_archetype@
  G.SP_SLANTBOX = @crc:victoryroaddeluxe_page_archetype_box@
  G.BUILD_GUIDE = 634073741              -- mainmenu01_19_show_common_drop_chara_build_type_guide
  -- over the transfer office (its own model and description) none of ours
  G.SHOP_MENU = 3170360552               -- shop_menu
  G.SKILL, G.SKILL_BLANK = 1580043721, 3216046680                  -- soccer11_09 (+ _p1 blank) x 6
  G.SLOT_NODES = {1833019645, 4098423111, 2203044305}
  G.SLOT_RETAIL = {{-18, -79}, {-18, -203}, {-18, -327}}
  G.SK_HIDE_MESH = {4282364172, 559600405, 1206374040, 148027488}
  G.SK_HIDE_NODE = {4081284803, 2244819350}
  G.SK_TEXT = 3359986143
  G.FOCUS_ACTIVE, G.FOCUS_IDX = @crc:CMND_IS_CTRL_FOCUS_ACTIVE@, 2603265800
  G.SP_FRAME = 538967808
  -- The mod's own page atlas (Interface/Images/PlayerPage/image.toml).
  G.TX_OWN = VRFW.crc32("#/menu/102_team/team11/victoryroaddeluxe_page/victoryroaddeluxe_page.g4tx")
  G.M_ARROWS = {1811606789, 2448805990}
  G.EQUIP_SCALE = 0.72                   -- 409 px wide (inside the white card)
  -- Every page title mesh of the status base (all hidden).
  G.M_TITLES = {254458604, 2518936406, 301770119, 1621221814}
  G.M_SLOTS = {@crc:_cmd_slot01@, @crc:_cmd_slot02@, @crc:_cmd_slot03@, @crc:_cmd_slot01_rpg@, @crc:_cmd_slot02_rpg@,
    @crc:_cmd_slot03_rpg@}
  G.GROUP_ROW = {0, 1, 3, 5, 6, 4, 2, 7}
  G.STAT = {0, 2, 5, 6, 4, 3, 1, 8}
  local C = {OPEN = @crc:CMND_OPEN_LAYER@, IS_OPEN = @crc:CMND_IS_OPEN_LAYER@, LOADING = @crc:CMND_IS_LOADING_LAYER@, VIS = @crc:CMND_SET_LAYER_VISIBLE@,
    IS_VIS = @crc:CMND_IS_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, MESH = @crc:CMND_SET_MESH_VISIBLE@, TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
    RATE_INIT = 541357333, RATE = 1595998683, TEXT_VIS = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
    SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, NODE_POS = 2575768773, NODE_SCALE = 2885415772}
  -- The page's loader.log lines (VRFW.logger, made at the first line).
  local function Log(...)
    G.logger = G.logger or VRFW.logger.new("VictoryRoadDeluxe")
    G.logger(...)
  end
  G.ptype = G.ptype or nil
  G.vals = G.vals or nil
  G.ready = G.ready or {}
  G.busy = false

  --@lib vrfw_menu_kit.lua#Pack,Cmd

  local function On()
    return VictoryRoadDeluxe.PLATE_PAGES == true
  end

  local function Exists(l)
    return VRFW.host.layer_exists(l)
  end

  -- Calls a per-frame or event piece by name.
  G.tryLogged, G.tryOff = G.tryLogged or {}, G.tryOff or {}
  function G.try(name, ...)
    if G.tryOff[name] then
      return nil
    end
    local f = G[name]
    if type(f) ~= "function" then
      if not G.tryLogged[name] then
        G.tryLogged[name] = true
        Log("PlayerPage call " .. name .. ": no such function")
      end
      return nil
    end
    local ok, a, b = pcall(f, ...)
    if not ok then
      if not G.tryLogged[name] then
        G.tryLogged[name] = true
        Log("PlayerPage call " .. name .. " failed: " .. tostring(a))
      end
      if string.sub(name, 1, #"item_card") == "item_card" then
        G.tryOff[name] = true                   -- a failing item card piece stays off; the screen goes on as retail
      end
      return nil
    end
    return a, b
  end

  -- Returns whether a layer that this block opens is ready.
  local function Ready(l, k)
    if G.hostShut then
      return false                         -- the host menu is closing, nothing of ours (re)opened
    end
    if Cmd(C.IS_OPEN, l, k) ~= true then
      G.ready[l * 16 + k] = false
      Cmd(C.OPEN, l, k)
      G.layoutWaits = true                 -- asked again next frame, until the layer is open and loaded
      return false
    end
    if Cmd(C.LOADING, l) == true then
      G.layoutWaits = true
      return false
    end
    return true
  end

@PP_BAND@

@PP_DOTS@

@PP_MOVES@

@PP_MOD_PAGES@

@PP_PASSIVES@

@PP_OWN_PASSIVE_CARD@

@PP_OWN_PASSIVE_LEVELS@

@PP_HOST_CHART@

@PP_EMPTY_EQUIPMENT@

@PP_STAT_ROWS@

@PP_DECOR@

@PP_GAUGE_COPIES@

@PP_POINTER@

@PP_FORMS@

@PP_STAT_RADAR@

  -- True while the page model's camera is zoomed past the page framing (plate_model M.zoomed).
  function G.model_zoomed()
    local pm = VictoryRoadDeluxe.page_model
    return type(pm) == "table" and type(pm.zoomed) == "function" and pm.zoomed() == true
  end
  -- While zoomed the status base (page dots, Q / E keys) is hidden; Q / E still change pages. Shown again once
  -- unzoomed only while the plate shows (a hidden plate gets its layers back from the retail show).
  function G.zoom_view()
    local z = G.model_zoomed()
    if z and Exists(G.STATUS) and Cmd(C.IS_OPEN, G.STATUS, 0) == true then
      if Cmd(C.IS_VIS, G.STATUS, 0) == true then
        Cmd(C.VIS, G.STATUS, 0, false)
      end
      G.zoomHid = true
    elseif not z and G.zoomHid then
      G.zoomHid = false
      if Exists(G.STATUS) and Cmd(C.IS_OPEN, G.STATUS, 0) == true and Cmd(C.IS_VIS, G.PLATE, 0) == true then
        Cmd(C.VIS, G.STATUS, 0, true)
      end
    end
  end

  local function Description(on)
    on = on and not G.in_office() and not G.model_zoomed()   -- over the transfer office: its own description only; none while zoomed
    Cmd(VRFW.commands.NODE_VISIBLE, G.PLATE, G.N_EXPLAIN, on, 0)
    Cmd(C.TEXT_VIS, G.PLATE, G.N_EXPLAIN, on, 0)
    if Cmd(C.IS_OPEN, G.BAND, 0) == true then
      Cmd(C.MESH, G.BAND, G.M_FLAVOR, on, 0)
    end
  end

  function G.apply(ptype)
    G.ptype = ptype
    VictoryRoadDeluxe.PAGE_MODEL_PAGE_OK = true                -- the model on every page, behind the content
    VictoryRoadDeluxe.PAGE_MODEL_PAGE_FORMS = (ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE)   -- the stick turn and zoom on PERFIL
    pcall(G.form_key_set, "page")          -- the chosen form stays across pages (parts/forms.lua)
    pcall(G.form_follow, "page")
    local desc, stats, moves = ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE, ptype == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE, ptype == 1
    if desc or stats then
      pcall(SetVisibleSkillItemLayer, false)
    end
    if not stats then                      -- the chart only on ATRIBUTOS (the equipment pages showed the radar)
      pcall(SetVisibleGraphLayer, false)
      BarsVisible(false)
    end
    for _, m in ipairs(G.M_PARAM) do
      Cmd(C.MESH, G.PAGE, m, false, 0)
    end
    HidePoly()
    Decor(ptype)
    Description(desc)
    G.equip()
    G.bars()
    G.dots()
    pcall(G.moves)
    G.try("passive_refresh")             -- the passives page's strips on or off (parts/passives.lua)
  end

  -- Page types 8 and 9 are type 1 adjusted.
  PlayerPageWrap("ChangePersonalPlatePageByCharaHdl", function(orig)
    return function(a1, a2, ...)
      if not On() or not G.H.pages then
        return orig(a1, a2, ...)
      end
      local base = (a2 == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE or a2 == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE) and 1 or a2
      local r = Pack(orig(a1, base, ...))
      local ok, err = pcall(G.apply, a2)
      if not ok then
        Log("plate_pages apply error", tostring(err))
      end
      return table.unpack(r, 1, r.n)
    end
  end)
  PlayerPageWrap("ChangePersonalPlatePageByCharaParamId", function(orig)
    return function(a1, a2, ...)
      if not On() or not G.H.pages then
        return orig(a1, a2, ...)
      end
      local base = (a2 == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE or a2 == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE) and 1 or a2
      local r = Pack(orig(a1, base, ...))
      pcall(G.apply, a2)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- the radar's values -> the bars (whichever page shows the radar)
  PlayerPageWrap("UpdateCharaParameterGraphByCharaStHdl", function(orig)
    return function(a1, a2, a3, ...)
      local r = Pack(orig(a1, a2, a3, ...))
      if On() and a1 == G.RADAR and not G.hostShut then
        -- Draws the chart for hosts.
        if not G.H.pages and (G.H.chart ~= false or G.override ~= nil) and Exists(G.GRAPH) and Exists(G.NUM)
            and not G.filling then
          G.filling = true
          pcall(orig, a1, G.NUM, a3, G.GRAPH)
          G.filling = false
          G.overrideDrawn = false
          G.rowMarkKey = {}
        end
        pcall(G.chart_ink)                    -- the game's fill tinted the labels and numbers its dark blue
        local rest = Pack(...)
        local okv, v = pcall(G.values, a3, rest[5])
        if okv then
          G.vals = G.override or v
          pcall(G.read_tops, a3)
          G.try("stat_radar_graph", a1, a2, a3, rest)   -- the Miximax chart's gains and numbers (parts/stat_radar.lua)
        end
        pcall(HidePoly)
        pcall(G.bars)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- Runs on every refresh of the header plate.
  PlayerPageWrap("UpdateCharaStatusPlateInfoByCharaStHdl", function(orig)
    return function(a1, a2, a3, ...)
      local r = Pack(orig(a1, a2, a3, ...))
      if not G.busy and a1 == G.PLATE and (a2 == nil or a2 == 0) then
        G.hdl = a3
        pcall(G.player_refresh, a3)
        pcall(G.slant_fill)
        pcall(G.type_tag_fill, a3)   -- the type tag's word follows the shown player
        G.try("own_passive_card_refresh")
        G.try("own_passive_card")    -- the own passive card follows the player at once, as the header does
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- Runs every frame; the menus' answers are kept until a menu opens or closes somewhere (VRFW.menu.presence).
  G.IDLE_MENUS = {449578137 --[[general_window]], 1810526795 --[[ability_learning_board_menu]],
    @crc:ability_list_menu@, @crc:chara_bank_menu_for_search@}
  function G.host_idle()
    for _, m in ipairs(G.IDLE_MENUS) do
      if VRFW.menu.presence.ask(@crc:CMND_IS_EXIST_MENU@, m) then
        return string.format("menu %08X", m)
      end
    end
    return nil
  end
  -- Handles the host menu closing.
  G.HOST_LAYERS = {G.BAND, G.SLANT, G.TAG, G.BAR, G.EXTRA, G.GRAPH, G.NUM}
  for _, l in ipairs(G.OPC_LAYERS) do
    G.HOST_LAYERS[#G.HOST_LAYERS + 1] = l
  end
  local CMD_IS_CLOSING_MENU, CMD_IS_CLOSED_MENU = @crc:CMND_IS_CLOSING_MENU_OBJECT@, @crc:CMND_IS_CLOSE_MENU_OBJECT@   -- CMND_IS_CLOSING / CLOSE_MENU_OBJECT
  function G.host_closing()
    local m = G.H.menu
    if type(m) == "function" then
      m = m()
    end
    if m == nil then
      return false
    end
    local c1 = VRFW.host.command(CMD_IS_CLOSING_MENU, m)
    local c2 = VRFW.host.command(CMD_IS_CLOSED_MENU, m)
    return (c1 == true) or (c2 == true)
  end
  -- The host's closing state is asked when it can have changed, not every frame: at the first frame, after a layer of
  -- this menu closed (a menu the engine closes by itself closes its layers, which calls OnCloseLayer), after a menu
  -- opened or closed anywhere (VRFW.menu.presence: a parent closing the host asks CMND_CLOSE_MENU_OBJECT), and every
  -- frame while the block is shut (the host goes away, or a swallowed back keeps it: the reopen is seen then).
  G.closingAsk = true
  function G.closing_due()
    G.closingAsk = true
  end
  function G.host_closing_now()
    if not G.closingHeard then            -- subscribed at the first frame (no engine call at load)
      G.closingHeard = true
      if VRFW.menu.presence == nil or not VRFW.menu.presence.on_change("VictoryRoadDeluxe.player_page.closing", G.closing_due) then
        Log("PlayerPage no menu news in this script: the host's close is seen only after its layers close")
      end
    end
    if not G.closingAsk and not G.hostShut then
      return false
    end
    G.closingAsk = false
    return G.host_closing()
  end
  -- CMND_CLOSE_LAYER(layer, instance) closes one instance (default 0). Only the instances a layer has are asked
  -- (VRFW.host.layers.count, read before the first close): probing 64 per layer sent ~20 k commands in one frame
  -- (owner census 2026-11-30, 975_03:4247), each close dropping the kept layer answers.
  function G.host_close_ours(why)
    local n, inst = 0, 0
    for _, l in ipairs(G.HOST_LAYERS) do
      if Exists(l) then
        local open = false
        for k = 0, VRFW.host.layers.count(l) - 1 do
          if Cmd(C.IS_OPEN, l, k) == true then
            Cmd(C.VIS, l, k, false)
            Cmd(@crc:CMND_CLOSE_LAYER@ --[[CMND_CLOSE_LAYER]], l, k)
            open = true
            inst = inst + 1
          end
        end
        if open then
          n = n + 1
        end
      end
    end
    G.ready = {}
    G.rateInit = {}
    Log("PlayerPage host closed ours", tostring(why), n, "layers", inst, "instances")
  end
  -- Shuts the block down when the host menu closes.
  function G.host_shut(why)
    if G.hostShut then
      return
    end
    G.hostShut = true
    Log("PlayerPage host shut", tostring(why))
    pcall(G.host_close_ours, why)
  end
  function G.host_hide()
    for _, l in ipairs({G.BAND, G.SLANT, G.TAG}) do
      if Exists(l) and Cmd(C.IS_OPEN, l, 0) == true then
        Cmd(C.VIS, l, 0, false)
      end
    end
    BarsVisible(false)
  end

  -- The per-frame body runs after the screen's PostStep.
  function G.frame_wrap(orig)
    return function(...)
      local r = Pack(orig(...))
      G.frameSteps = (G.frameSteps or 0) + 1
      -- Applies to every host, the paged player page too.
      local okC, closing = pcall(G.host_closing_now)
      if okC and closing then
        G.try("host_shut", "closing")            -- never Ready() / reopen anything while the host menu closes
        return table.unpack(r, 1, r.n)
      elseif G.hostShut then
        G.hostShut = false                      -- the close did not happen (a back swallowed): drawn again
        G.layoutDue = true
        Log("PlayerPage host reopened")
      end
      if not G.H.pages then
        local okI, why = pcall(G.host_idle)
        why = okI and why or nil
        if why ~= G.hostIdle then
          G.hostIdle, G.layoutDue = why, true
          Log(why and ("PlayerPage host idle " .. why) or "PlayerPage host active")
          -- A dialog (general_window) only pauses this block (the added layers stay under its dimmer).
          if why and why ~= string.format("menu %08X", 449578137 --[[general_window]]) then
            G.try("host_hide")
          end
        end
        if why then
          return table.unpack(r, 1, r.n)
        end
      end
      if G.H.item_only then
        -- A screen with only the item card (inventory, shop).
        if G.itemCardPending then
          G.try("item_card_pending")
        end
        G.try("item_card_input")
        return table.unpack(r, 1, r.n)
      end
      if not G.H.pages and G.ptype == nil then
        G.ptype = G.H.fixed                -- a host without pages: the chart page's look
      end
      -- the page's own show / hide and the transfer office over it come with no callback of this screen: read once a frame
      local shown = Exists(G.PAGE) and VRFW.host.layers.open(G.PAGE, 0) and VRFW.host.layers.shown(G.PAGE, 0)
      local office = G.in_office()
      if shown ~= G.pageShown or office ~= G.officeShown then
        if G.H.pages and (shown == true) ~= (G.pageShown == true) and VRFW.menu_event ~= nil then
          -- the banks hide their lineup under the shown page on this news instead of asking every frame
          VRFW.menu_event.emit("VictoryRoadDeluxe.plate_page_shown", shown == true)
        end
        G.pageShown, G.officeShown, G.layoutDue = shown, office, true
      end
      if G.layoutDue then
        G.layoutDue, G.layoutWaits = false, false
        local okL, errL = pcall(G.frame_layout)
        if not okL and not G.layoutErr then
          G.layoutErr = true
          Log("PlayerPage layout error", tostring(errL))
        end
        G.layoutDue = G.layoutDue or G.layoutWaits
      end
      if On() then
        if G.H.pages then
          G.try("moves_nav")
          local okP, errP = pcall(G.pointer)
          if not okP and not G.ptrErr then
            G.ptrErr = true
            Log("PlayerPage pointer error", tostring(errP))
          end
        else
          if G.itemCardPending then
            G.try("item_card_pending")      -- the item card's layout when its layer opened after the last fill
          end
          if G.HAS_ITEM_CARD then
            G.try("item_card_input")        -- L2 / R2 on a paged item card
          end
        end
        G.try("zoom_view")
      end
      return table.unpack(r, 1, r.n)
    end
  end

  -- The layout pieces: they write what the screen's set-up, page and player changes undo, so they run when one of those
  -- may have happened (G.layoutDue), not every frame.
  function G.frame_layout()
    if G.H.pages then
      G.try("empty")
    end
    -- the six-sense decoration _sixth_base01 off on every page and on the hosts' status base
    if On() and Exists(G.STATUS) and Cmd(C.IS_OPEN, G.STATUS, 0) == true then
      Cmd(C.MESH, G.STATUS, @crc:_sixth_base01@, false, 0)
    end
    G.try("band")
    G.try("slant")
    G.try("tag")
    G.try("type_tag")
    G.try("hide_unplaced_gauge_copies")
    if On() and Exists(G.BUILD_GUIDE) and Cmd(C.IS_OPEN, G.BUILD_GUIDE, 0) == true then
      Cmd(C.VIS, G.BUILD_GUIDE, 0, false)
    end
    if G.H.pages then
      G.try("mod_pages")              -- pages other mods declare, placed with the layout (parts/mod_pages.lua)
    end
    if not On() then
      return
    end
    if G.ptype ~= nil and G.H.pages then
      pcall(Decor, G.ptype)
    end
    G.try("bars")
    if G.H.pages then
      G.try("luck_axis")
      G.try("dots")
      G.try("equip")
      G.try("moves")
      G.try("passive_sub_page_dots")   -- the passives page's sub-page dots (its rows are painted on events: parts/passives.lua)
      G.try("own_passive_card")   -- the own passive card on the sixth sense page (parts/own_passive_card.lua)
      G.try("stat_radar_step")
      G.try("form_badge")
    else
      G.try("host_numbers")
    end
    if not G.keep_radar() then
      pcall(HidePoly)
    end
    if G.ptype ~= nil then
      pcall(Description, G.ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE)
    end
  end
  G.FRAME_HOOK = "PostStep"
  if not G.H.pages and type(G.H.frame_hook) == "string" and type(rawget(_ENV, "PostStep")) ~= "function" then
    G.FRAME_HOOK = G.H.frame_hook
  end
  PlayerPageWrap(G.FRAME_HOOK, G.frame_wrap)
  if not G.H.pages then
    for _, fname in ipairs({"OnBack", "FuncOnBack"}) do
      PlayerPageWrap(fname, function(orig)
        return function(...)
          local r = Pack(orig(...))             -- the original first
          Log("PlayerPage host " .. fname, tostring((...)))
          local okC, closing = pcall(G.host_closing)
          if G.H.menu == nil or (okC and closing) then
            pcall(G.host_shut, fname)
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end
  end

  PlayerPageWrap("OnOpenLayer", function(orig)
    return function(a1, a2, ...)
      if a1 == G.SLANT then
        pcall(G.slant_opened, a2)
      end
      local r = Pack(orig(a1, a2, ...))       -- the original first
      if a1 == G.PAGE and G.H.pages then      -- the page is up: the form key and badge live (parts/forms.lua)
        G.pageUp = true
        pcall(G.form_key_set, "page opened")
        pcall(G.form_follow, "page opened")
      end
      if G.H.pages and (a1 == G.SKILL or a1 == G.SKILL_BLANK) and On() and G.ptype == 1 then
        pcall(G.moves)
      end
      pcall(G.forget_gauge_copy, a1, a2)
      pcall(G.fb_opened, a1)
      if G.item_card_layer ~= nil and a1 == G.item_card_layer then
        G.itemCardPending = true             -- laid out by the next frame (the layer is open by then)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  local IC = not G.H.pages and type(G.H.item_card) == "table" and G.H.item_card or nil
  -- The item card pieces exist only on a host without pages that declares an item card (the equipment port).
  G.HAS_ITEM_CARD = IC ~= nil
  if IC ~= nil then
@PP_ITEM_CARD@

@PP_ITEM_CARD_LAYERS@

@PP_ITEM_CARD_EFFECT@

@PP_ITEM_CARD_STAT_ROWS@

@PP_ITEM_CARD_SHOW@
  end

  if G.H.pages then
    PlayerPageWrap("OnChangeFocus", function(orig)
      return function(a1, a2, ...)
        local ok, handled = pcall(G.nav_on_change, a1, a2)
        if ok and handled then
          return
        end
        return orig(a1, a2, ...)
      end
    end)
    for _, name in ipairs({"SetSkillCollisionEnable", "UpdateSkillItemHitCollision"}) do
      PlayerPageWrap(name, function(orig)
        return function(a1, ...)
          local r = Pack(orig(a1, ...))         -- the original first
          if name ~= "SetSkillCollisionEnable" or a1 == true then
            pcall(G.nav_zones)
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end
  end

  PlayerPageWrap("OnCloseLayer", function(orig)
    return function(a1, ...)
      local r = Pack(orig(a1, ...))
      G.closingAsk = true                   -- a layer closed: the host may be closing (G.host_closing_now)
      if a1 == G.PAGE then
        G.pageUp = false                    -- covered or closed: no form key, no badge until it opens again
        pcall(G.form_key_set, "page closed")
        pcall(G.fb_hide)
        pcall(G.stat_radar_close)
        G.ready = {}
        G.rateInit = {}
        G.vals = nil
        BarsVisible(false)
        G.movesOn = true                    -- next page: the slot nodes back to retail
        pcall(G.type_tag_hide)
        for _, l in ipairs({G.BAND, G.SLANT, G.TAG}) do
          if Cmd(C.IS_OPEN, l, 0) == true then
            Cmd(C.VIS, l, 0, false)
          end
        end
      end

      return table.unpack(r, 1, r.n)
    end
  end, true)   -- equip_menu_select has no OnCloseLayer: without it the host's close was never seen (blank screen)

  if G.H.pages then
    function G.dock_offset(l, i)
      local OFS, DEF = 902337421, 753088835       -- offset01, Default
      local id = Cmd(1352645570, l, OFS, i)
      if Cmd(@crc:CMND_IS_END_ANIME@, l, id, DEF, 0, i) ~= true then   -- CMND_IS_END_ANIME of the state-0 clip
        Cmd(1380315136, l, i, OFS, 0, DEF)
        Cmd(@crc:CMND_STOP_ANIME@, l, id, DEF, i)                      -- CMND_STOP_ANIME
      end
      Cmd(@crc:CMND_PLAY_ANIME_TYPE@, l, i, OFS, 2, DEF)                   -- CMND_PLAY_ANIME_TYPE offset01 state 2
      Log("PlayerPage match offset", tostring(i))
    end
    PlayerPageWrap("SetPersonalPlateType", function(orig)
      return function(a1, ...)
        G.plateType = a1
        return orig(a1, ...)
      end
    end)
    -- Sets the Luck label layer's attach rows on status base instance `inst` the way the retail setup sets the radar base's.
    function G.luck_rows(inst)
      local R = G.H.luck_rows
      if type(R) ~= "table" or not Exists(G.STATUS) then
        return
      end
      local rpg = G.plateType == G.H.rpg_plate_type
      for _, row in ipairs(R.soccer) do
        Cmd(C.TRACE, G.STATUS, inst, row, not rpg)
      end
      for _, row in ipairs(R.rpg) do
        Cmd(C.TRACE, G.STATUS, inst, row, rpg)
      end
    end
    PlayerPageWrap("OnSetupStatusBaseLayer", function(orig)
      return function(a1, a2, ...)
        local r = Pack(orig(a1, a2, ...))      -- the original first
        if a1 == G.STATUS then
          pcall(G.luck_rows, a2 or 0)
        end
        return table.unpack(r, 1, r.n)
      end
    end)
    PlayerPageWrap("OnSetupPersonalPlateLayer", function(orig)
      return function(a1, a2, ...)
        local r = Pack(orig(a1, a2, ...))      -- the original first
        if a1 == G.PAGE and G.plateType == 1 and VictoryRoadDeluxe.PLAYER_PAGE_MATCH_OFFSET ~= false then
          pcall(G.dock_offset, a1, a2 or 0)
        end
        return table.unpack(r, 1, r.n)
      end
    end)
  end
end)()
-- ===== EVT victoryroaddeluxe_player_page plate END =====
