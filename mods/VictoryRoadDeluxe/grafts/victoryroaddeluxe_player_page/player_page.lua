-- ===== EVT victoryroaddeluxe_player_page plate BEGIN =====
;(function()
@HOST@
VictoryRoadDeluxe.player_page_part_common()   -- Patches/all/101_player_page_part_common.lua
end)()
;(function()
  -- The page_change of every declared page runs around the plate's page changes (VRFW.player_pages, once per menu).
  -- Set here, before the plate's own wraps of the same functions below (G.filled, the page type it maps), so those run
  -- first and the declared pages' hooks after them.
  if (VictoryRoadDeluxe.PLAYER_PAGE_HOST == nil or VictoryRoadDeluxe.PLAYER_PAGE_HOST.pages ~= false) and VRFW.player_pages ~= nil then
    VRFW.player_pages.chain_page_changes()
  end
end)()
VictoryRoadDeluxe.player_page = VictoryRoadDeluxe.player_page or {}
;(function()
  local G = VictoryRoadDeluxe.player_page
  G.PAGE = @crc:team11_01_personal_plate@                     -- team11_01_personal_plate (drawType 1 in this screen)
  G.BAND = @crc:victoryroaddeluxe_page_band@
  G.BAR = @crc:victoryroaddeluxe_page_stat_bar@
  -- The host's own layer names (host_plate.lua and host_equip.lua).
  G.H = VictoryRoadDeluxe.PLAYER_PAGE_HOST or {plate = @crc:soccer11_04_formation_chara_status@, status = @crc:soccer11_05_formation_status_base@, graph = @crc:soccer11_06_formation_status_graph_base@, radar = @crc:soccer11_07_formation_status_graph@, pages = true}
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
        G.dueBy = name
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
  G.NUM = @crc:soccer11_06_p1_formation_status_graph_param_num@
  G.CHART_NUMBERS = @CHART_NUMBERS@      -- the numbers' style and the Luck axis (player_page_layout.toml [chart_numbers])
  if G.H.pages == false then
    -- The chart is the added layer victoryroaddeluxe_page_chart (placed by G.host_chart).
    G.GRAPH = @crc:victoryroaddeluxe_page_chart@
    G.RETAIL_GRAPH = G.H.graph
    G.EXTRA = @crc:victoryroaddeluxe_page_chart_extra@    -- Suerte's label layer (host copy)
    G.NUM = @crc:victoryroaddeluxe_page_chart_numbers@         -- the chart's 8 numbers (the retail param_num 732343773 stays hidden)
    G.RETAIL_NUM = @crc:soccer11_06_p1_formation_status_graph_param_num@
    G.CHART_AT = G.H.chart_at or {1452, 746}  -- the chart's centre on the card (screen; the added layers are unattached)
  end
  G.N_EXPLAIN = @crc:_text_explain01@
  G.M_PAGE = @crc:_personal_plate01@
  G.M_PORTRAIT = @crc:_icon_chr_status_base01@
  G.M_BAND = @crc:_status_chr_plate01@
  G.M_FLAVOR = @crc:_flavor_plate01@
  G.M_PARAM = {@crc:_param_plate01@, @crc:_param_plate02@}
  G.M_POLY = {@crc:_graph01@, @crc:_parameter_base_icon01@}    -- soccer11_07
  G.SLANT = @crc:victoryroaddeluxe_page_slant@
  -- The rarity banner mesh and node of the header layout on the slant copy (the framework's header row), kept out of reach.
  G.SLANT_RARITY, G.SLANT_RARITY_NODE = VRFW.ui_plates.header_row.RARITY.MESH, VRFW.ui_plates.header_row.RARITY.NODE
  G.HIDDEN_SCALE = 0.01
  G.DOTS = @crc:victoryroaddeluxe_page_dots@
  G.DOT_TRACE = {[0] = @crc:victoryroaddeluxe_page_dots0@, @crc:victoryroaddeluxe_page_dots1@,
    @crc:victoryroaddeluxe_page_dots2@, @crc:victoryroaddeluxe_page_dots3@}   -- 7, 8 and the passives page's sub-page dots
  G.DOT_OFF = {@crc:_page01_off@, @crc:_page02_off@, @crc:_page03_off@, @crc:_page04_off@, @crc:_page02_on_rpg@, @crc:_gtxt_parameters01_rpg@}
  G.DOT_ON = {@crc:_page01_on@, @crc:_page01_on_rpg@, @crc:_page02_on@, @crc:_page03_on@, @crc:_page04_on@, @crc:_gtxt_parameters02_rpg@}
  G.DOTS_MAX = 8
  G.DOT_X = {1489, 1517}                 -- slots 7 / 8 (layout: x0 1321, pitch 28)
  G.DOT_PITCH = G.DOT_X[2] - G.DOT_X[1]
  -- The Q and E glyphs' joints (_text_btn_l01 and _text_btn_r01) and their layout x (player_page_layout.toml).
  G.KEY_NODES = {@crc:_text_btn_l01@, @crc:_text_btn_r01@}
  G.KEY_X = {-77, 195}
  G.DOTS_LOCS = {@crc:_pos_page01@, @crc:_pos_page02@, @crc:_pos_page03@, @crc:_pos_page04@, @crc:_pos_page01_rpg@, @crc:_pos_page02_rpg@, @crc:_pos_equip01@, @crc:_pos_equip01_rpg@,
    @crc:_pos_arrow01_l@, @crc:_pos_arrow01_r@}              -- every _pos_page* / _pos_equip* / arrow locator of the copies
  G.M_DOT_OFF1, G.M_DOT_ON1 = @crc:_page01_off@, @crc:_page01_on@
  G.DOTS_HIDE = {@crc:_page02_off@, @crc:_page03_off@, @crc:_page04_off@}
  G.hdl = G.hdl or nil
  G.hostHid = G.hostHid or false         -- the screen hid the plate: no player shown (G.host_subject)
  G.rateInit = {}
  -- Equipamiento (type 0).
  G.EQUIP = @crc:soccer11_08_formation_chara_equip_item@
  -- the content band (page copy body, sprite swapped), the bars' sprite, the arrows
  G.TX_T1101, G.SP_BODY = VRFW.crc32("#/menu/102_team/team11/team11_01/team11_01.g4tx"), @crc:personal_plate01@
  G.SP_BAND = @crc:victoryroaddeluxe_page_band_body@
  G.BAND_ON = {[9] = true, [5] = true, [0] = true, [1] = true, [2] = true, [3] = true, [6] = true}
  G.STAT_FILL = {"fw", "fw_mf", "df_mf", "gk", "gk_df", "gk_df", "fw_mf", "all"}
  G.N_SIDE, G.N_TOP = @crc:_hp_empty01@, @crc:_gtxt_stamina01@
  G.TAG = @crc:victoryroaddeluxe_page_archetype@
  G.SP_SLANTBOX = @crc:victoryroaddeluxe_page_archetype_box@
  G.BUILD_GUIDE = @crc:mainmenu01_19_show_common_drop_chara_build_type_guide@
  -- over the transfer office (its own model and description) none of ours
  G.SHOP_MENU = @crc:shop_menu@               -- shop_menu
  G.SKILL, G.SKILL_BLANK = @crc:soccer11_09_formation_chara_skill@, @crc:soccer11_09_p1_formation_chara_skill_blank@                  -- soccer11_09 (+ _p1 blank) x 6
  G.SLOT_NODES = {@crc:_pos_slot01@, @crc:_pos_slot02@, @crc:_pos_slot03@}
  G.SLOT_RETAIL = {{-18, -79}, {-18, -203}, {-18, -327}}
  G.SK_HIDE_MESH = {@crc:_cmd_base_sp01@, @crc:_icon_sp_sub_dmy01@, @crc:_gtxt_cmd_armed01@, @crc:_sp_list_focus01@}
  G.SK_HIDE_NODE = {@crc:_pos_at01@, @crc:_pos_lock01@}
  G.SK_TEXT = @crc:_text_sp01@
  G.FOCUS_ACTIVE = @crc:CMND_IS_CTRL_FOCUS_ACTIVE@
  G.SP_FRAME = @crc:hp_base01@
  -- The mod's own page atlas (Features/PlayerPage/Images/image.toml).
  G.TX_OWN = VRFW.crc32("#/menu/102_team/team11/victoryroaddeluxe_page/victoryroaddeluxe_page.g4tx")
  G.M_ARROWS = {@crc:_arrow01_l@, @crc:_arrow01_r@}
  G.EQUIP_SCALE = 0.72                   -- 409 px wide (inside the white card)
  -- Every page title mesh of the status base (all hidden).
  G.M_TITLES = {@crc:_gtxt_parameters01@, @crc:_gtxt_parameters02@, @crc:_gtxt_teampassives01@, @crc:_gtxt_sixthsense01@}
  G.M_SLOTS = {@crc:_cmd_slot01@, @crc:_cmd_slot02@, @crc:_cmd_slot03@, @crc:_cmd_slot01_rpg@, @crc:_cmd_slot02_rpg@,
    @crc:_cmd_slot03_rpg@}
  G.GROUP_ROW = {0, 1, 3, 5, 6, 4, 2, 7}
  G.STAT = {0, 2, 5, 6, 4, 3, 1, 8}
  local C = {LOADING = @crc:CMND_IS_LOADING_LAYER@, VIS = @crc:CMND_SET_LAYER_VISIBLE@,
    IS_VIS = @crc:CMND_IS_LAYER_VISIBLE@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, MESH = @crc:CMND_SET_MESH_VISIBLE@, TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
    RATE_INIT = VRFW.commands.GROUP_RESET, RATE = VRFW.commands.GROUP_RATE, TEXT_VIS = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
    SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, NODE_POS = VRFW.commands.NODE_POSITION, NODE_SCALE = VRFW.commands.NODE_SIZE}
  -- The page's loader.log lines (VRFW.logger).
  local Log = VRFW.logger.new("VictoryRoadDeluxe")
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

  -- The pieces drawn on the stats page in this screen (another block's own layers: the Spirit page) by id: fn(shown) runs
  -- when the page shows or hides (V «Ocultar estadísticas», the bank's search), so they hide and show with it.
  G.page_watchers = G.page_watchers or {}
  function G.on_page_shown(id, fn)
    G.page_watchers[id] = fn
  end
  function G.page_shown_news(shown)
    for id, fn in pairs(G.page_watchers) do
      local ok, err = pcall(fn, shown)
      if not ok then
        Log("PlayerPage page watcher " .. tostring(id) .. " failed", tostring(err))
      end
    end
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

  -- The layers the screen opens for this block (the host's `screen_layers`, default group flags) are open whenever their
  -- group is and closed with the screen: a layer opened by hand was outside the screen's close and held the closing
  -- screen for ever (free match list, 2026-12-04). An instance the block has not used is hidden: VRFW.paint hides it at
  -- its setup (the item card's layers hide themselves, Patches/all/101_player_page_part_item_card_layers.lua). Ready shows an instance at its first
  -- use, as the open by hand did; the host's close hides the used ones again (G.host_close_ours).
  G.SCREEN = {}                           -- layer -> true for the host's screen_layers
  G.PAINTED = {}                          -- layer -> true for those VRFW.paint hides (not the item card's)
  G.used = G.used or {}                   -- layer -> { [instance] = true } of every instance Ready used
  local painted = {}
  local self_hidden = {}
  for _, l in ipairs(G.H.self_hidden_layers or {}) do
    self_hidden[l] = true
  end
  for _, l in ipairs(G.H.screen_layers or {}) do
    G.SCREEN[l] = true
    if not self_hidden[l] then
      G.PAINTED[l] = true
      painted[#painted + 1] = l
    end
  end
  VRFW.paint.hidden(painted)
  -- True while instance k of layer l is open and, for a screen layer of the block, used by it (an unused one is hidden).
  local function Opened(l, k)
    if G.SCREEN[l] and not (G.used[l] ~= nil and G.used[l][k or 0]) then
      return false
    end
    return VRFW.host.layers.open(l, k) == true
  end
  -- Every setup of a screen layer's instance puts the layout's defaults back: what the block drew on it is drawn again
  -- (its parts' marks of a done draw go, G.on_screen_setup) by the next layout pass.
  G.on_screen_setup = G.on_screen_setup or {}
  -- The page's first paint after each open: one loader.log line with the frames from the page's setup or open to the
  -- first complete layout pass and what the passes between waited on (owner 2026-12-05: the panel showed the game's
  -- template rows for a moment). G.visit lives from the page's setup or open to that line.
  G.VISIT_WAITS_MAX = 8
  function G.visit_start(by)
    if G.H.pages and G.visit == nil then
      G.visit = {start = G.frameSteps or 0, by = by, waits = {}, seen = {}, passes = 0}
    end
  end
  function G.visit_wait(why)
    local v = G.visit
    if v ~= nil and not v.seen[why] and #v.waits < G.VISIT_WAITS_MAX then
      v.seen[why] = true
      v.waits[#v.waits + 1] = (G.frameSteps or 0) - v.start .. ":" .. why
    end
  end
  -- After a layout pass: the reasons it was not the page's complete paint, or the line once it was.
  function G.visit_pass()
    local v = G.visit
    if v == nil then
      return
    end
    v.passes = v.passes + 1
    if not On() then
      G.visit_wait("pages off")
    elseif G.ptype == nil then
      G.visit_wait("page type")
    elseif G.pageShown ~= true then
      G.visit_wait("page hidden")
    elseif not G.layoutDue then
      G.visit = nil
      Log("PlayerPage first paint", "frames", (G.frameSteps or 0) - v.start, "from", v.by, "passes", v.passes,
        "page", tostring(G.ptype), "refills", v.refills or 0, "waited", #v.waits > 0 and table.concat(v.waits, " ") or "nothing")
    end
  end
  VRFW.paint.every("VictoryRoadDeluxe.player_page.screen_setup", function(layer, inst)
    if layer == G.PAGE and inst == 0 then
      G.visit_start("page setup")
      G.pageFilled = false                -- a new page: its open waits for its first page change (G.fill_wait_opened)
    end
    if G.H.pages and On() then
      G.hide_child_at_setup(layer, inst)  -- the layout's defaults never drawn: a page change shows it filled
    end
    if G.SCREEN[layer] and type(inst) == "number" and inst >= 0 and inst < 16 then
      G.ready[layer * 16 + inst] = false
      G.layoutDue = true
      for _, fn in pairs(G.on_screen_setup) do
        pcall(fn, layer, inst)
      end
    end
  end)
  -- The page's own setup marks: the slant as at its open, a bar may show before its next draw, the form badge hides
  -- again off the form pages.
  G.on_screen_setup.page = function(layer, inst)
    if layer == G.SLANT then
      G.slant_opened(inst)
    end
    if layer == G.BAR then
      G.barsHidden = false
    end
    G.fb_opened(layer)
  end
  -- Returns whether a layer instance the block draws is open and loaded; a screen layer's instance is shown at its first
  -- use. An instance the screen has not opened yet answers false: its setup marks the layout due.
  local function Ready(l, k)
    if G.hostShut then
      return false                         -- the host menu is closing, nothing of ours shown again
    end
    if G.SCREEN[l] then
      G.used[l] = G.used[l] or {}
      if not G.used[l][k] then
        G.used[l][k] = true
        if l == G.BAR then
          G.barsHidden = false             -- a bar shown may show before its first draw
        end
        if G.PAINTED[l] then
          VRFW.paint.show(l, k, true)      -- an item card layer is shown by its own draw
        end
      end
    end
    if VRFW.host.layers.open(l, k) ~= true then
      G.ready[l * 16 + k] = false
      G.visit_wait(string.format("not open %08X/%d", l, k))
      return false
    end
    if Cmd(C.LOADING, l) == true then
      G.layoutWaits = true
      G.visit_wait(string.format("loading %08X", l))
      return false
    end
    return true
  end

  -- The pieces: lazy libraries (Patches/all/101_player_page_part_<piece>.lua), each installed here with the
  -- block's own helpers; a menu loads the bytecode of the pieces its block installs only.
  local E = {C = C, Log = Log, On = On, Exists = Exists, Opened = Opened, Ready = Ready, PlayerPageWrap = PlayerPageWrap, Cmd = Cmd, Pack = Pack}
  VictoryRoadDeluxe.player_page_part_band(E)

  VictoryRoadDeluxe.player_page_part_dots(E)

  VictoryRoadDeluxe.player_page_part_moves(E)

  VictoryRoadDeluxe.player_page_part_mod_pages(E)

  VictoryRoadDeluxe.player_page_part_passives(E)

  VictoryRoadDeluxe.player_page_part_own_passive_card(E)

  VictoryRoadDeluxe.player_page_part_own_passive_levels(E)

  VictoryRoadDeluxe.player_page_part_own_passive_traits(E)

  VictoryRoadDeluxe.player_page_part_zoom_tag(E)

  VictoryRoadDeluxe.player_page_part_host_chart(E)

  VictoryRoadDeluxe.player_page_part_empty_equipment(E)

  VictoryRoadDeluxe.player_page_part_stat_rows(E)

  VictoryRoadDeluxe.player_page_part_decor(E)

  VictoryRoadDeluxe.player_page_part_gauge_copies(E)

  VictoryRoadDeluxe.player_page_part_pointer(E)

  VictoryRoadDeluxe.player_page_part_forms(E)

  VictoryRoadDeluxe.player_page_part_stat_radar(E)
  -- the pieces' functions the block itself calls
  local HidePoly, Decor, BarsVisible = E.HidePoly, E.Decor, E.BarsVisible

  -- True while the page model's camera is zoomed past the page framing (plate_model M.zoomed).
  function G.model_zoomed()
    local pm = VictoryRoadDeluxe.page_model
    return type(pm) == "table" and type(pm.zoomed) == "function" and pm.zoomed() == true
  end
  -- While zoomed the status base (page dots, Q / E keys) is hidden; Q / E still change pages. Shown again once
  -- unzoomed only while the plate shows (a hidden plate gets its layers back from the retail show).
  function G.zoom_view()
    local z = G.model_zoomed()
    if z and Exists(G.STATUS) and Opened(G.STATUS, 0) == true then
      if Cmd(C.IS_VIS, G.STATUS, 0) == true then
        Cmd(C.VIS, G.STATUS, 0, false)
      end
      G.zoomHid = true
    elseif not z and G.zoomHid then
      G.zoomHid = false
      if Exists(G.STATUS) and Opened(G.STATUS, 0) == true and Cmd(C.IS_VIS, G.PLATE, 0) == true then
        Cmd(C.VIS, G.STATUS, 0, true)
      end
    end
  end

  -- Over the transfer office: its own description only; while zoomed its tag stands for it (the piece zoom_tag).
  function G.description(on)
    on = on and not G.in_office() and not G.description_out()
    if on then
      G.description_home()
    end
    Cmd(VRFW.commands.NODE_VISIBLE, G.PLATE, G.N_EXPLAIN, on, 0)
    Cmd(C.TEXT_VIS, G.PLATE, G.N_EXPLAIN, on, 0)
    if Opened(G.BAND, 0) == true then
      Cmd(C.MESH, G.BAND, G.M_FLAVOR, on, 0)
    end
  end

  function G.apply(ptype)
    G.ptype = ptype
    VictoryRoadDeluxe.PAGE_MODEL_PAGE_OK = true                -- the model on every page, behind the content
    VictoryRoadDeluxe.PAGE_MODEL_PAGE_FORMS = (ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE)   -- the stick turn and zoom on PERFIL
    pcall(G.form_key_set, "page")          -- the chosen form stays across pages (Patches/all/101_player_page_part_forms.lua)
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
    G.try("passive_refresh")             -- the passives page's strips on or off (Patches/all/101_player_page_part_passives.lua)
    if stats then
      G.inkRgb = nil                     -- the theme may have changed since
      G.try("chart_ink")                 -- the fill before this page change ran under the last page: no ink then
    end
    if moves then
      G.try("move_rows_refill")
    end
    if stats and G.graphStale ~= nil then  -- the chart fill a player change left while another page showed
      local p = G.graphStale
      G.graphStale = nil
      pcall(UpdateCharaParameterGraphByCharaStHdl, table.unpack(p, 1, p.n))
    end
    -- The page laid out once, after its fills (the decor, description, equipment, bars, dots and moves are layout
    -- pieces): the frame's layout pass then runs only when something after this page change marks it due again. A player
    -- change laid the whole page out twice in one frame before, here and at the frame's pass (owner log 2026-12-06).
    if not G.hostShut then
      G.layout_pass()
    end
  end

  -- The six move rows are filled only where they show (the moves page, type 1): the game fills them at every page and
  -- player change (UpdatePageInfo -> UpdateFormationCharaSkill, and each row's OnOpenLayer), on PERFIL and ATRIBUTOS
  -- too, which hide them: six row fills with the badge and lock passes of every mod per player change while paging the
  -- Player Bank (owner log 2026-12-03). A fill while another page shows is left for the moves page (G.rowsStale), which
  -- fills the rows when it comes up (G.apply).
  function G.move_rows_shown()
    return not G.H.pages or not On() or G.ptype == nil or G.ptype == 1
  end
  function G.move_rows_refill()
    if G.rowsStale and type(UpdateFormationCharaSkill) == "function" then
      G.rowsStale = false
      UpdateFormationCharaSkill()
    end
  end
  if G.H.pages then
    PlayerPageWrap("SetupFormationCharaSkill", function(orig)
      return function(slot, ...)
        if G.move_rows_shown() then
          return orig(slot, ...)
        end
        G.rowsStale = true
        return false                       -- no row counted (UpdateFormationCharaSkill); the moves page fills them
      end
    end)
  end

  -- The page's content waits for its first page change: the game fills the page only at the page layer's open end
  -- (retail OnOpenEndLayer -> UpdatePersonalPlatePage -> ChangePageInfo -> ChangePersonalPlatePageByCharaHdl), so
  -- through the open the status base's children (move rows with their tension bars and plates, the chart, the
  -- equipment, passive and six-sense items) showed the previous player's rows or the layout's template boxes (owner
  -- 2026-12-05: «Materia oscura», «Armadura», white boxes for a frame on entering the dock's player panel). From the
  -- page's open to its first page change they stay hidden with the game's own hide (the one every page change starts
  -- with); the page change shows what its page holds. A child layer the screen opens inside that window is hidden too.
  -- A page change that came between the page's setup and its open (G.pageFilled) leaves the open alone.
  -- The hide runs once per batch of opens, not once per open (owner log 2026-12-09: ~700 commands a frame from
  -- SetVisibleStatusBaseChildLayerAll and the move badges' follow under it, one sweep per opened layer). The engine
  -- delivers the opens from one queue (CMenuController task phase 2: every menu's Step, whose layer machine queues the
  -- setup / open messages, then the queue drain 0x54FD60 -> OnSetupLayer / OnOpenLayer, opens queued by an open
  -- included); phase 4 runs every menu's PostStep, before anything draws. So an open inside the wait only marks the
  -- sweep due (G.unfilledDue), and G.unfilled_flush runs it first thing in PostStep, before any PostStep code; a page
  -- change, the page's open end refill and the page's close run it first too, so the order hide-then-show is kept.
  -- A child's setup puts the layout's defaults back (template boxes, «Armadura» rows, tension bars), shown: hidden at
  -- its open it had still been drawn once (owner 2026-12-05: one frame of the raw panel on every screen with the page,
  -- after the open-time hides). So each child instance is hidden at its setup (G.hide_child_at_setup), before any
  -- frame can draw it, as VRFW.paint.hidden does for the block's own layers; only a page change shows it, filled. A
  -- child that opens after the page's last page change (the team dock hands the plate its player right after the page
  -- layer's open, before the children open) was not shown by it, and its open shows the layout's defaults again: it is
  -- hidden at that open too, and the page's last page change runs again once for all such children (G.change_again,
  -- same function, player and page): at the page's open end while the page is opening, else on the next frame's pass.
  -- The game's UpdatePersonalPlatePage is not that replay: it returns at once unless the page's menu object is open
  -- (CMND_IS_OPEN_MENU_OBJECT) and recomputes player and page through the dock's ChangePageInfo; a57b0ef405 ran it on
  -- the next frame, mid-open, and the raw children stayed on screen (owner 2026-12-05). It still fills, at the open
  -- end, a page that got no page change (G.fill_wait_open_end).
  G.fillWait, G.pageFilled, G.refillDue, G.pageOpening = false, false, false, false
  G.lastChange = nil                      -- {fname, a1, a2} of the page's last page change (G.filled)
  -- The status base's children: the layers SetVisibleStatusBaseChildLayerAll hides and the page change shows.
  G.FILL_CHILDREN = {}
  local children = table.pack(G.EQUIP, G.SKILL, G.SKILL_BLANK, G.GRAPH, G.RADAR,
    @crc:soccer11_20_formation_team_passive@,   -- the team passive item (retail OnOpenLayer -> UpdatePassiveLayer)
    @crc:team00_28_six_sense_detail_info@)      -- the six-sense item (retail OnOpenLayer -> UpdateSixSenseLayer)
  for i = 1, children.n do               -- a host without a radar or chart leaves a hole in the list
    if children[i] ~= nil then
      G.FILL_CHILDREN[children[i]] = true
    end
  end
  function G.hide_unfilled()
    if type(SetVisibleStatusBaseChildLayerAll) == "function" then
      SetVisibleStatusBaseChildLayerAll(false)
    end
  end
  G.unfilledDue = false                   -- an open inside the wait asked for the hide (G.unfilled_flush)
  function G.unfilled_flush()
    if G.unfilledDue then
      G.unfilledDue = false
      G.hide_unfilled()
    end
  end
  -- A page change (fname with player a1 and page a2) showed and filled every open child; it is the one G.change_again
  -- runs again.
  function G.filled(fname, a1, a2)
    pcall(G.unfilled_flush)               -- the opens' hide before the page change shows
    G.fillWait, G.pageFilled, G.refillDue = false, true, false
    G.lastChange = {fname = fname, a1 = a1, a2 = a2}
  end
  -- The setup of a child instance: hidden until a page change shows it (its first frame shows nothing).
  function G.hide_child_at_setup(layer, inst)
    if G.FILL_CHILDREN[layer] then
      Cmd(C.VIS, layer, inst, false)
    end
  end
  -- A layer opened: the page's open starts the wait unless its page was already filled (an instance kept from the
  -- last visit shows the previous player until then); inside the wait any opened child is hidden again. A child
  -- instance opened after the page's fill is hidden and asks for one replay of the page change (G.change_again).
  function G.fill_wait_opened(layer, inst)
    if layer == G.PAGE then
      G.pageOpening, G.openFrame, G.refillNoted, G.refillChildren = true, G.frameSteps or 0, false, 0
      if not G.pageFilled then
        G.fillWait = true
      end
    end
    if G.fillWait then
      G.unfilledDue = true                -- hidden once after this batch of opens (G.unfilled_flush)
    elseif G.pageFilled and G.FILL_CHILDREN[layer] then
      Cmd(C.VIS, layer, inst or 0, false)
      G.refillDue = true
      G.refillChildren = (G.refillChildren or 0) + 1
      if G.visit ~= nil then
        G.visit.refills = (G.visit.refills or 0) + 1
      end
    end
  end
  -- Runs the page's last page change again (same function, player and page): it shows and fills every open child.
  -- One loader.log line per page open: where it ran, how many children waited, frames since the page's open.
  function G.change_again(at)
    G.refillDue = false
    local c = G.lastChange
    local f = c ~= nil and _ENV[c.fname] or nil
    if not G.refillNoted then
      G.refillNoted = true
      Log("PlayerPage refill", "at", at, "children", G.refillChildren or 0, "frames", (G.frameSteps or 0) - (G.openFrame or 0),
        "by", c ~= nil and c.fname or "none", "page", c ~= nil and tostring(c.a2) or "none")
    end
    G.refillChildren = 0
    if type(f) == "function" then
      f(c.a1, c.a2)
    end
  end
  -- The page's open end, after the game's own (which fills a page without a player): a page still waiting for its
  -- first page change is filled with the game's page refresh; children opened after the page's fill get the replay.
  function G.fill_wait_open_end(layer)
    if layer ~= G.PAGE then
      return
    end
    G.pageOpening = false
    pcall(G.unfilled_flush)
    if G.fillWait then
      if type(UpdatePersonalPlatePage) == "function" then
        UpdatePersonalPlatePage()
      end
    elseif G.refillDue then
      G.change_again("page open end")
    end
  end
  -- The frame pass after a child's open on a page already open (one replay for all of them); while the page opens,
  -- its open end does it.
  function G.refill_due_run()
    if G.refillDue and not G.pageOpening then
      G.change_again("frame")
    end
  end

  -- Page types 8 and 9 are type 1 adjusted.
  PlayerPageWrap("ChangePersonalPlatePageByCharaHdl", function(orig)
    return function(a1, a2, ...)
      G.filled("ChangePersonalPlatePageByCharaHdl", a1, a2)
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
      G.filled("ChangePersonalPlatePageByCharaParamId", a1, a2)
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
  -- The game fills the radar, its numbers and labels at every player change (UpdateStatusInfoAndGraph), on PERFIL and
  -- SUPERTECNICAS too, which hide the chart (G.apply): about 800 commands a player change while paging the Player Bank
  -- (owner log 2026-12-03, line 4353). A fill while the chart is off the page is kept (G.graphStale, the last one wins)
  -- and run when ATRIBUTOS comes up (G.apply).
  PlayerPageWrap("UpdateCharaParameterGraphByCharaStHdl", function(orig)
    return function(a1, a2, a3, ...)
      if a1 == G.RADAR and G.H.pages and On() and G.ptype ~= nil and not G.filling and not G.chart_on_page() then
        G.graphStale = Pack(a1, a2, a3, ...)
        return
      end
      if a1 == G.RADAR then
        G.graphStale = nil
      end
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
          G.try("stat_radar_graph", a1, a2, a3, rest)   -- the Miximax chart's gains and numbers (Patches/all/101_player_page_part_stat_radar.lua)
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
        if not G.hostHid then
          G.try("own_passive_card")  -- the own passive card follows the player at once, as the header does
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  -- Runs every frame; the menus' answers are kept until a menu opens or closes somewhere (VRFW.menu.presence).
  G.IDLE_MENUS = {@crc:general_window@, @crc:ability_learning_board_menu@,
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
  G.HOST_LAYERS = {G.BAND, G.SLANT, G.TAG, G.BAR, G.EXTRA, G.GRAPH, G.NUM,
    VRFW.name_ids.victoryroaddeluxe_page_zoom_tag, VRFW.name_ids.victoryroaddeluxe_page_zoom_tag_text}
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
  -- The host's close hides the instances the block used (G.used, set by Ready); the screen's own close closes them with
  -- their group. Only those are asked: every created instance of a layer (VRFW.host.layers.count) was asked before,
  -- 3768 commands in the closing frame for 13 open instances (owner log 2026-12-03 16:25:17, 975_03:4547).
  function G.host_close_ours(why)
    local n, inst = 0, 0
    for _, l in ipairs(G.HOST_LAYERS) do
      local instances = {}
      for k in pairs(G.used[l] or {}) do
        instances[#instances + 1] = k
      end
      table.sort(instances)
      G.used[l] = nil
      local shown = false
      for _, k in ipairs(instances) do
        if G.PAINTED[l] then
          VRFW.paint.show(l, k, false)
        elseif Exists(l) and VRFW.host.layers.open(l, k) == true then
          Cmd(C.VIS, l, k, false)
        end
        shown = true
        inst = inst + 1
      end
      if shown then
        n = n + 1
      end
    end
    G.ready = {}
    G.rateInit = {}
    Log("PlayerPage host hid ours", tostring(why), n, "layers", inst, "instances")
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
      if Exists(l) and Opened(l, 0) == true then
        Cmd(C.VIS, l, 0, false)
      end
    end
    BarsVisible(false)
  end

  -- The per-frame body runs after the screen's PostStep.
  function G.frame_wrap(orig)
    return function(...)
      if G.unfilledDue then
        pcall(G.unfilled_flush)                -- the opens of this frame are all in: one hide before any PostStep code
      end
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
          if why and why ~= string.format("menu %08X", @crc:general_window@) then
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
      local shown = Exists(G.PAGE) and Opened(G.PAGE, 0) and VRFW.host.layers.shown(G.PAGE, 0)
      local office = G.in_office()
      if shown ~= G.pageShown or office ~= G.officeShown then
        if G.H.pages and (shown == true) ~= (G.pageShown == true) and VRFW.menu_event ~= nil then
          -- the banks hide their lineup under the shown page on this news instead of asking every frame
          VRFW.menu_event.emit("VictoryRoadDeluxe.plate_page_shown", shown == true)
        end
        local turned = (shown == true) ~= (G.pageShown == true)
        G.pageShown, G.officeShown, G.layoutDue = shown, office, true
        if turned then
          G.page_shown_news(shown == true)
        end
      end
      if G.H.pages and On() then
        G.try("refill_due_run")              -- children opened after the page's fill: shown and filled before the layout
      end
      if G.layoutDue then
        pcall(G.layout_run_noted)            -- what marked this run due is still in G.dueBy here
        G.layout_pass()
      else
        G.layoutRun = 0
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
        G.try("zoom_tag_step")
      end
      return table.unpack(r, 1, r.n)
    end
  end

  -- The layout pass runs on events, not every frame: one that runs G.LAYOUT_RUN_LOG frames in a row is a loop, logged
  -- once with what marked it due last (a wrapped host function, else a piece still waiting for a layer to load).
  G.LAYOUT_RUN_LOG = 120
  function G.layout_run_noted()
    G.layoutRun = (G.layoutRun or 0) + 1
    if G.layoutRun == G.LAYOUT_RUN_LOG and not G.layoutRunLogged then
      G.layoutRunLogged = true
      Log("PlayerPage layout ran every frame", G.LAYOUT_RUN_LOG, "frames; last due by", tostring(G.dueBy),
        "waits", tostring(G.layoutWaits))
    end
  end

  -- One layout pass: the frame's (G.layoutDue) or a page change's (G.apply). A piece still waiting for a layer marks
  -- the next frame's pass due.
  function G.layout_pass()
    G.layoutDue, G.layoutWaits, G.dueBy = false, false, nil
    local okL, errL = pcall(G.frame_layout)
    if not okL and not G.layoutErr then
      G.layoutErr = true
      Log("PlayerPage layout error", tostring(errL))
    end
    G.layoutDue = G.layoutDue or G.layoutWaits
    G.visit_pass()
  end

  -- The layout pieces: they write what the screen's set-up, page and player changes undo, so they run when one of those
  -- may have happened (G.layoutDue), not every frame.
  function G.frame_layout()
    if G.H.pages then
      G.try("empty")
      if G.hostHid then
        return                         -- the screen hid the plate: no piece is drawn for its last player (G.subject_off)
      end
    end
    -- the six-sense decoration _sixth_base01 off on every page and on the hosts' status base
    if On() and Exists(G.STATUS) and Opened(G.STATUS, 0) == true then
      Cmd(C.MESH, G.STATUS, @crc:_sixth_base01@, false, 0)
    end
    G.try("band")
    G.try("slant")
    G.try("tag")
    G.try("type_tag")
    G.try("hide_unplaced_gauge_copies")
    if On() and Exists(G.BUILD_GUIDE) and Opened(G.BUILD_GUIDE, 0) == true then
      Cmd(C.VIS, G.BUILD_GUIDE, 0, false)
    end
    if G.H.pages then
      G.try("mod_pages")              -- pages other mods declare, placed with the layout (Patches/all/101_player_page_part_mod_pages.lua)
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
      G.try("passive_sub_page_dots")   -- the passives page's sub-page dots (its rows are painted on events: Patches/all/101_player_page_part_passives.lua)
      G.try("own_passive_card")   -- the own passive card on the sixth sense page (Patches/all/101_player_page_part_own_passive_card.lua)
      G.try("stat_radar_step")
      G.try("form_badge")
    else
      G.try("host_numbers")
    end
    pcall(HidePoly)
    if G.ptype ~= nil then
      pcall(G.description, G.ptype == VictoryRoadDeluxe.PLAYER_PAGE_DESCRIPTION_TYPE)
    end
  end
  G.FRAME_HOOK = "PostStep"
  if not G.H.pages and type(G.H.frame_hook) == "string" and type(rawget(_ENV, "PostStep")) ~= "function" then
    G.FRAME_HOOK = G.H.frame_hook
  end
  PlayerPageWrap(G.FRAME_HOOK, G.frame_wrap)
  -- The screen that shows the plate tells it when it hides it for no player and when it shows a player again
  -- (plate_subject.lua in the team dock, its formation and the formation screen): one event per cursor change.
  if G.H.pages then
    VRFW.host.install_at_init(function()
      VRFW.menu_event.on(VictoryRoadDeluxe.PLATE_SUBJECT_EVENT, VRFW.crc32(VictoryRoadDeluxe.PLATE_KEY_MENU),
        "VictoryRoadDeluxe.player_page.subject", G.host_subject)
    end)
  end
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
      if G.H.pages and On() then
        pcall(G.fill_wait_opened, a1, a2)     -- hidden until the page's first page change (G.filled)
      end
      if a1 == G.PAGE and G.H.pages then      -- the page is up: the form key and badge live (Patches/all/101_player_page_part_forms.lua)
        G.visit_start("page open")
        G.pageUp = true
        pcall(G.form_key_set, "page opened")
        pcall(G.form_follow, "page opened")
      end
      if G.H.pages and (a1 == G.SKILL or a1 == G.SKILL_BLANK) and On() and G.ptype == 1 then
        pcall(G.moves_opened, a1, a2)
      end
      if a1 == G.BAR then
        G.barsHidden = false
      end
      pcall(G.forget_gauge_copy, a1, a2)
      pcall(G.fb_opened, a1)
      if G.item_card_layer ~= nil and a1 == G.item_card_layer then
        G.itemCardPending = true             -- laid out by the next frame (the layer is open by then)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  if G.H.pages then
    PlayerPageWrap("OnOpenEndLayer", function(orig)
      return function(a1, ...)
        local r = Pack(orig(a1, ...))         -- the original first: it fills a page without a player
        if On() then
          pcall(G.fill_wait_open_end, a1)     -- a page whose children opened after its fill is filled again
        end
        return table.unpack(r, 1, r.n)
      end
    end)
  end

  local IC = not G.H.pages and type(G.H.item_card) == "table" and G.H.item_card or nil
  -- The item card pieces exist only on a host without pages that declares an item card (the equipment port).
  G.HAS_ITEM_CARD = IC ~= nil
  if IC ~= nil then
  E.G, E.IC = G, IC
  VictoryRoadDeluxe.player_page_part_item_card(E)

  VictoryRoadDeluxe.player_page_part_item_card_layers(E)

  VictoryRoadDeluxe.player_page_part_item_card_effect(E)

  VictoryRoadDeluxe.player_page_part_item_card_stat_rows(E)

  VictoryRoadDeluxe.player_page_part_item_card_show(E)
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
      if a1 == G.PAGE and G.unfilledDue then
        pcall(G.unfilled_flush)               -- the hide its opens asked for, while the page is still open
      end
      local r = Pack(orig(a1, ...))
      G.closingAsk = true                   -- a layer closed: the host may be closing (G.host_closing_now)
      if a1 == G.PAGE then
        G.pageUp = false                    -- covered or closed: no form key, no badge until it opens again
        G.visit = nil                       -- a first paint not reached is measured again from the next open
        G.fillWait, G.refillDue, G.pageOpening = false, false, false   -- the next open waits for its own page change
        pcall(G.form_key_set, "page closed")
        pcall(G.fb_hide)
        pcall(G.stat_radar_close)
        G.ready = {}
        G.rateInit = {}
        G.vals = nil
        BarsVisible(false)
        G.movesOn = true                    -- next page: the slot nodes back to retail
        pcall(G.type_tag_hide)
        pcall(G.zoom_tag_reset)
        for _, l in ipairs({G.BAND, G.SLANT, G.TAG}) do
          if Opened(l, 0) == true then
            Cmd(C.VIS, l, 0, false)
          end
        end
      end

      return table.unpack(r, 1, r.n)
    end
  end, true)   -- equip_menu_select has no OnCloseLayer: without it the host's close was never seen (blank screen)

  if G.H.pages then
    function G.dock_offset(l, i)
      local OFS, DEF = @crc:offset01@, @crc:Default@
      local id = Cmd(VRFW.commands.ANIME_INDEX, l, OFS, i)
      if Cmd(@crc:CMND_IS_END_ANIME@, l, id, DEF, 0, i) ~= true then   -- CMND_IS_END_ANIME of the state-0 clip
        Cmd(VRFW.commands.PLAY_ANIME_ON_TRACK, l, i, OFS, 0, DEF)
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
