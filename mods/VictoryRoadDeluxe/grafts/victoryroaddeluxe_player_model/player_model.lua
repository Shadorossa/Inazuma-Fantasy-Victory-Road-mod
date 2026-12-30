-- ===== EVT victoryroaddeluxe_player_model BEGIN =====
-- The player's 3D model on the player page (personal_plate_menu), right of the description.
-- * Layer victoryroaddeluxe_page_model (player_page_layout.toml): the retail minimal model layer, opened here; the page is drawn
--   before the 3D pass (m_drawType 1), so the model shows over it.
-- * The model layers (victoryroaddeluxe_page_model and, in a match, victoryroaddeluxe_page_model_capture) stay outside
--   the screen's open (flags [0, 0, 0, 0, 1, 0]) and are opened by hand: only one of the two may be open (the capture
--   one is chosen while the layer is closed, M.choose_layer), the layer opens only once the plate has shown for a few
--   frames (no model loaded for a player scrolled past) and its close frees the model. Such a layer is also outside the
--   screen's close, so this script closes it on the screen's close path itself: the page's close (OnCloseLayer of
--   team11_01_personal_plate) and FinalizeMenu both run M.release, which closes an open model layer
--   (docs/framework/paint.md §5).
-- * The player: the handle of every plate refresh -> chara id funcLuaCommand(1131797651, hdl, 4) -> model chara
--   347353059(id), as the team dock's UpdateViewChara3DModel does.
-- * One build per player change (the retail SetupCharaModel: chara, register type 4, kit, stand motion 立ち1L,
--   CMND_CHARA_MODEL_CHANGE, pose), hidden until complete (1583438030) + VictoryRoadDeluxe.PAGE_MODEL_SETTLE Steps; never asked while
--   another model loads (2475005551). Hidden while the plate is hidden; released when the page closes.
-- * Framing: the retail "View appearance" view's (camera 935586083) through the shared ModelView section
--   (tools/VRFW/grafts/library/vrfw_model_view.lua).
-- Kill switch VictoryRoadDeluxe.PAGE_MODEL_MODEL = false.
-- Engine calls only inside callbacks; wrappers forward their arguments.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.PAGE_MODEL_MODEL == nil then
  VictoryRoadDeluxe.PAGE_MODEL_MODEL = true
end
-- The view rules: hide_in_menus = no model and no form list while one of these menus exists; view_in_menus = none.
if VictoryRoadDeluxe.PAGE_MODEL_VIEW_RULES == nil then
  -- the spirit screens (soccer_summon_menu, soccer_spirit_menu) show their own model and suspend personal_plate_menu:
  -- no model of ours while one exists (loader.log "PageModel rules hide <menu crc>")
  VictoryRoadDeluxe.PAGE_MODEL_VIEW_RULES = {hide_in_menus = {@crc:soccer_summon_menu@, @crc:soccer_spirit_menu@, @crc:chara_pack_probability_list_menu@}, view_in_menus = {}}
end
-- The forms the form cycle leaves out ({[form] = true}); none unless a mod sets them before the page opens.
if VictoryRoadDeluxe.PAGE_MODEL_FORM_SKIP == nil then
  VictoryRoadDeluxe.PAGE_MODEL_FORM_SKIP = {}
end
-- Fit: once a model is built its height is read (funcLuaCommand(740963128, model handle), metres; else the body type
-- CMND_GET_CHARA_INFO(chara, 3) through VictoryRoadDeluxe.PAGE_MODEL_BODY_H times the medium body height) and the shown height is
-- reference x (h / reference) ^ exponent, kept between shortest and tallest (feet fixed). The fit values come from the mod's
-- options.toml [config.player_page] through CMND_VICTORYROADDELUXE_PAGE_MODEL_CONFIG. The fit is written on the built model
-- object (funcLuaCommand(2982269573, model handle, sx, sy, sz) = its base scale (CMND_GET_SCALE_OBJECT 2211946652) x the fit),
-- once complete and again when shown; heights are cached per player (M.hcache).
-- The height factor of each body type against a medium body.
if VictoryRoadDeluxe.PAGE_MODEL_BODY_H == nil then
  VictoryRoadDeluxe.PAGE_MODEL_BODY_H = {[0] = 1, [1] = 1, [2] = 0.75, [10] = 0.75, [3] = 0.75, [11] = 0.75, [4] = 1.33, [14] = 1.33,
    [5] = 1.33, [8] = 1.33, [17] = 1.33, [6] = 1.11, [9] = 1.11, [12] = 1.11, [13] = 1.11, [7] = 1.35, [15] = 1.35,
    [16] = 1.35, [18] = 1}
end
if VictoryRoadDeluxe.PAGE_MODEL_SETTLE == nil then
  VictoryRoadDeluxe.PAGE_MODEL_SETTLE = 2
end
-- placed and sized with CMND_SET_CHARA_MODEL_POS 1088067423 / _SCALE 1514082873 (layer, idx, x, y, z) after every
-- build, framed as the retail appearance view (start 1.3 / 0.45 / 1.5, rot -7.5, scale 1); the model is released
-- whenever the plate is hidden and built again when it shows. VictoryRoadDeluxe.PAGE_MODEL_PAGE_OK (plate_pages) limits it to a page.
VictoryRoadDeluxe.page_model = VictoryRoadDeluxe.page_model or {}
;(function()
  local M = VictoryRoadDeluxe.page_model
  M.LAYER = @crc:victoryroaddeluxe_page_model@
  -- in a match (plate type 1, VictoryRoadDeluxe.player_page.plateType) the model is built on the capture layer victoryroaddeluxe_page_model_capture (the retail
  -- VS captain capture object, quad _chr_3d01_01), with a per-model render texture and the keeper gauge's build order
  -- (regist type 3, chara, kit, motion, capture camera, change, swap). VictoryRoadDeluxe.PAGE_MODEL_CAPTURE = false: never; true: in a match;
  -- "always": every screen. loader.log "PageModel capture swap <why> <ret> model <handle> complete <bool> prebuilt <bool>".
  M.NORMAL = M.LAYER
  M.CAMERA = @crc:team_dock_formation_menu@   -- the camera framing of the normal layer (its object's m_menuCameraNameCrc)
  M.CAP = @crc:victoryroaddeluxe_page_model_capture@
  M.CAP_KEY = @crc:victoryroaddeluxe_page_model_capture@     -- the model's unique key (CMND_CHARA_MODEL_CHANGE arg 6, the swap's key)
  M.CAP_MESH = @crc:_chr_3d01_01@        -- the quad that shows the render texture
  M.CAP_HIDE = {@crc:_chr_telop01_01@, @crc:_chr_telop01_02@}   -- the VS telop art of the same layout
  M.CAP_BOX = VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_BOX or {1203, 270, 515}   -- quad top-left (screen px) and side: 245 px / m, feet y ~773
  M.TEAM_BOX = VictoryRoadDeluxe.PAGE_MODEL_TEAM_BOX or {1400, 270, 515} -- isolated preview area on the player page over a menu room
  M.CAP_REGIST = VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_REGISTER or 3 -- CMND_SET_SCN_CHARA_REGIST_TYPE of the retail capture talk window (4 here for the menu-camera model).
  M.VS_CAMERA = 3085867494               -- the VS capture camera (its name is not known)
  M.CAP_CAM = VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_CAMERA or M.VS_CAMERA   -- capture camera of the model: the VS camera (512 x 512, FOV 20)
  -- The capture settings come from the mod's options.toml [config.player_page] (match_model, match_camera) through
  -- CMND_VICTORYROADDELUXE_PAGE_CAPTURE_CONFIG; VictoryRoadDeluxe.PAGE_MODEL_CAPTURE / VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_CAMERA override them.
  M.CFG_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_CAPTURE_CONFIG@
  M.FIT_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_MODEL_CONFIG@
  -- match_live_pause = true clears the pause freeze flag while the capture page shows (CMND_VICTORYROADDELUXE_PAGE_CAPTURE_LIVE).
  -- Log lines are one text (M.line): the game's log command keeps only 8 arguments.
  M.LIVE_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_CAPTURE_LIVE@
  -- with the framework's capture probe on, the quad stays hidden until the model is drawn into its render texture
  -- (CMND_VICTORYROADDELUXE_PAGE_CAPTURE_DRAWN, every M.DRAWN_EVERY Steps)
  M.DRAWN_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_CAPTURE_DRAWN@
  M.DRAWN_EVERY = 10
  -- the framework binds the quad to the model's capture cell (CMND_VICTORYROADDELUXE_PAGE_CAPTURE_BIND) and answers when
  -- the quad's active list holds it (CMND_VICTORYROADDELUXE_PAGE_CAPTURE_BOUND); the quad stays hidden until then
  M.BIND_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_CAPTURE_BIND@
  M.BOUND_CMD = @crc:CMND_VICTORYROADDELUXE_PAGE_CAPTURE_BOUND@
  M.capReady = false
  M.PLATE = @crc:soccer11_04_formation_chara_status@                   -- soccer11_04_formation_chara_status (the plate of this screen)
  M.PAGE = @crc:team11_01_personal_plate@                     -- team11_01_personal_plate
  M.MENU = @crc:personal_plate_menu@                    -- personal_plate_menu
  M.WAIT_MAX = 120                       -- Steps a phase may wait before it goes on anyway
  local TEAM_DRAWER = @crc:better_menu_team_over_scene@         -- crc32("better_menu_team_over_scene")
  local CMD_OPEN = @crc:CMND_OPEN_LAYER@             -- (layer)
  local CMD_LOADING = @crc:CMND_IS_LOADING_LAYER@         -- (layer)
  local CMD_IS_VISIBLE = @crc:CMND_IS_LAYER_VISIBLE@      -- (layer, inst)
  local CMD_IS_OPEN_OBJ = @crc:CMND_IS_OPEN_MENU_OBJECT@     -- (menu, layer)
  local REGIST = @crc:CMND_SET_SCN_CHARA_REGIST_TYPE@               -- (layer, idx, 4, slot)
  local CHANGE = @crc:CMND_CHARA_MODEL_CHANGE@              -- (layer, idx, 0, 9, slot, slot)
  local POSE = 2450020144                -- (layer, idx, pose, body type, slot)
  local CHARA_INFO = @crc:CMND_GET_CHARA_INFO@          -- (chara, 3, 0) -> ok, body type
  -- the model is the chosen form's (CMND_VRFW_FORM_MODEL(hdl, form) for this request, CMND_VRFW_FORM_CLEAR once loaded),
  -- posed as the dock's view: 立ち1L + CMND_UPDATE_CHARA_MODEL_POSE(3459069566), again once loaded
  local FORM_MODEL, FORM_CLEAR = @crc:CMND_VRFW_FORM_MODEL@, @crc:CMND_VRFW_FORM_CLEAR@
  local PAIR_READY = @crc:CMND_VRFW_FORM_PAIR_READY@
  local POSE_UPD, POSE_UPD_ARG = @crc:CMND_UPDATE_CHARA_MODEL_POSE@, 3459069566
  -- game commands whose names are not known: (layer, idx, mesh, model key): the mesh shows the model's render texture;
  -- (chara, look flags, uniform) -> has, the staff costume; (layer, idx, slot, camera): the camera a model is captured with
  M.SHOW_CAPTURE, M.STAFF_COSTUME, M.SET_CAPTURE_CAMERA = 3747175963, 2641567432, 3986622543
  local GPOS, LOG = @crc:CMND_GET_MESH_GLOBAL_POSITION@, @crc:CMND_VRFW_LOG_DEBUG@
  local MODEL_H = VRFW.commands.MODEL_HEIGHT              -- funcLuaCommand (model handle) -> model height (retail visual check)
  local SCALE_GET = @crc:CMND_GET_SCALE_OBJECT@           -- (model handle) -> sx, sy, sz, valid
  local SCALE_SET = @crc:CMND_SET_SCALE_OBJECT@           -- (model handle, sx, sy, sz): the scale of the model object
  M.want = M.want or nil                 -- handle the plate shows
  M.built = M.built or nil               -- handle whose model is built / being built
  M.chara = M.chara or 0
  M.phase = M.phase or nil               -- nil, "wait" (another model loads), "load", "ready"
  M.n = 0
  M.shown = false

  --@lib vrfw_menu_kit.lua#Pack,Cmd

  --@lib vrfw_model_view.lua#ModelView
  M.MV = MV

  local function Lc(...)
    return VRFW.host.command(...)
  end

  -- one loader.log line: a label and the rest joined into one text (the log command keeps 8 arguments)
  function M.line(label, ...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[#parts + 1] = tostring((select(i, ...)))
    end
    VRFW.host.command(LOG, label, table.concat(parts, " "))
  end

  function M.capture()
    return M.LAYER == M.CAP
  end

  -- Answers kept while their key stays the same: the step asks the game again only when a layer of this menu
  -- (VRFW.host.layers.version) or another menu (VRFW.menu.presence.version) can have changed (owner rule 2026-11-29:
  -- no per-frame calls). A nil key (answers not kept yet) asks every time.
  M.keptKey, M.keptVal = {}, {}
  local function Kept(slot, key, fn)
    if key ~= nil and M.keptKey[slot] == key then
      return M.keptVal[slot]
    end
    local v = fn()
    M.keptKey[slot], M.keptVal[slot] = key, v
    return v
  end
  local function LayersKey()
    return VRFW.host.layers.version()
  end
  local function MenusKey()
    return VRFW.menu.presence.version()
  end

  -- BetterMenu's roster over the clubhouse (param better_menu_team_over_scene): the capture layer, bound by M.BIND_CMD
  function M.drawer_now()
    return VRFW.param.has(TEAM_DRAWER)
  end
  function M.in_team_drawer()
    -- the roster sets its param when it opens over the scene: kept until a menu opens or closes
    return Kept("drawer", MenusKey(), M.drawer_now)
  end

  function M.in_match()
    return type(VictoryRoadDeluxe.player_page) == "table" and VictoryRoadDeluxe.player_page.plateType == 1
  end
  -- a match page without the capture: no model. The team roster keeps its capture whatever match_model says;
  -- VictoryRoadDeluxe.PAGE_MODEL_CAPTURE = false turns both off.
  -- The capture settings, read once: mode 0 off / 1 in a match / 2 every screen, camera crc, bust camera, live pause, quad gate.
  function M.settings()
    if M.cfg then
      return M.cfg
    end
    local c = {mode = 0, cam = M.VS_CAMERA, bust = false, live = false, gate = false}
    local mode, cam, bust, live, gate = VRFW.host.command(M.CFG_CMD)
    if type(mode) == "number" then
      c.mode = mode
      c.cam = type(cam) == "number" and cam ~= 0 and cam or c.cam
      c.bust = bust == 1
      c.live = live == 1
      c.gate = gate == 1
    end
    if VictoryRoadDeluxe.PAGE_MODEL_CAPTURE == false then
      c.mode = 0
    elseif VictoryRoadDeluxe.PAGE_MODEL_CAPTURE == true then
      c.mode = 1
    elseif VictoryRoadDeluxe.PAGE_MODEL_CAPTURE == "always" then
      c.mode = 2
    end
    if VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_CAMERA then
      c.cam = VictoryRoadDeluxe.PAGE_MODEL_CAPTURE_CAMERA
    end
    M.CAP_CAM = c.cam
    M.cfg = c
    M.line("PageModel capture settings", "mode", c.mode, "camera", c.cam, "bust", c.bust,
      "live pause", c.live, "quad until drawn", c.gate, "from config", type(mode) == "number")
    return c
  end

  function M.match_off()
    local off = M.settings().mode == 0 and M.in_match()
    if off and not M.matchOffLogged then
      M.matchOffLogged = true
      VRFW.host.command(LOG, "PageModel match: no model")
    end
    return off
  end

  -- which model layer this page uses (only while none is open)
  function M.choose_layer()
    local mode = M.settings().mode
    local cap = mode == 2 or (mode == 1 and M.in_match()) or
      (VictoryRoadDeluxe.PAGE_MODEL_CAPTURE ~= false and M.in_team_drawer())
    if cap and not VRFW.host.layer_exists(M.CAP) then
      if not M.capMissLogged then
        M.capMissLogged = true
        VRFW.logger.new("VictoryRoadDeluxe")("PageModel capture layer missing (menu objects not installed?)")
      end
      cap = false
    end
    local l = cap and M.CAP or M.NORMAL
    if l ~= M.LAYER or M.layerLogged == nil then
      M.LAYER = l
      M.layerLogged = true
      M.capReady = false
      VRFW.host.command(LOG, "PageModel layer", cap and "capture" or "normal", "plate type",
        tostring(type(VictoryRoadDeluxe.player_page) == "table" and VictoryRoadDeluxe.player_page.plateType or nil))
    end
  end

  -- the capture layer once open: only its quad, placed and sized on the page (layout units = screen px, y up)
  function M.cap_setup()
    if M.capReady or not M.capture() then
      return
    end
    M.capReady = true
    for _, m in ipairs(M.CAP_HIDE) do
      Cmd(@crc:CMND_SET_MESH_VISIBLE@, M.LAYER, m, false, 0)                -- CMND_SET_MESH_VISIBLE
    end
    local b = M.in_team_drawer() and M.TEAM_BOX or M.CAP_BOX
    Cmd(VRFW.commands.NODE_POSITION, M.LAYER, 0, M.CAP_MESH, 0, b[1])       -- node position x (parent _pos_chr01 sits at 0, 0)
    Cmd(VRFW.commands.NODE_POSITION, M.LAYER, 0, M.CAP_MESH, 1, -b[2])      -- y (up)
    Cmd(VRFW.commands.NODE_SIZE, M.LAYER, 0, M.CAP_MESH, b[3], b[3])    -- node scale = the quad's size
    local bind = VRFW.host.command(M.BIND_CMD, M.CAP_KEY, M.CAP_MESH)
    M.bindGate = bind == 1
    M.bindOn = M.bindGate or nil
    M.gated = not M.bindGate and M.in_match() and M.settings().gate
    M.quadOn, M.drawnIn = not (M.gated or M.bindGate), M.DRAWN_EVERY
    Cmd(@crc:CMND_SET_MESH_VISIBLE@, M.LAYER, M.CAP_MESH, M.quadOn, 0)
    if M.bindGate then
      VRFW.host.command(LOG, "PageModel capture quad hidden until bound")
    elseif M.gated then
      VRFW.host.command(M.DRAWN_CMD, 1)                -- a new wait for the probe's first draw
      VRFW.host.command(LOG, "PageModel capture quad hidden until drawn")
    end
    local gx, gy = VRFW.host.menu_command(GPOS, M.LAYER, 0, M.CAP_MESH)
    M.line("PageModel capture setup", "box", b[1], b[2], b[3], "node", gx, gy, "drawprio", (Cmd(@crc:CMND_GET_DRAW_PRIORITY@, M.LAYER, 0)))
  end

  function M.cap_swap(why)
    if not M.capture() then
      return
    end
    local r = Cmd(M.SHOW_CAPTURE, M.LAYER, 0, M.CAP_MESH, M.CAP_KEY)
    if why ~= "ready" or not M.swapLogged then
      M.swapLogged = why == "ready"
      M.line("PageModel capture swap", why, r, "model", (Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)), "complete",
        (Cmd(VRFW.commands.MODEL_COMPLETE, M.LAYER, 0, 0)))
    end
  end

  -- the gated quad (M.gated): shown once the probe reports the model drawn into its render texture, hidden again when
  -- it reports no draw
  function M.quad_gate()
    if M.bindGate and M.capture() then      -- waits for the framework's binding, as the build waits for its completion
      local r = VRFW.host.command(M.BOUND_CMD)
      if r == 1 then
        M.bindGate, M.quadOn = false, true
        Cmd(@crc:CMND_SET_MESH_VISIBLE@, M.LAYER, M.CAP_MESH, true, 0)       -- CMND_SET_MESH_VISIBLE
        VRFW.host.command(LOG, "PageModel capture quad shown: bound")
      elseif r ~= 0 then
        M.bindGate = false                                 -- no binding service: the quad stays hidden
        VRFW.host.command(LOG, "PageModel capture quad hidden: no binding", tostring(r))
      end
      return
    end
    if not M.gated or not M.capture() then
      return
    end
    M.drawnIn = (M.drawnIn or M.DRAWN_EVERY) - 1
    if M.drawnIn > 0 then
      return
    end
    M.drawnIn = M.DRAWN_EVERY
    local r = VRFW.host.command(M.DRAWN_CMD, 0)
    local on = r == 1
    if on ~= M.quadOn then
      M.quadOn = on
      Cmd(@crc:CMND_SET_MESH_VISIBLE@, M.LAYER, M.CAP_MESH, on, 0)          -- CMND_SET_MESH_VISIBLE
      VRFW.host.command(LOG, "PageModel capture quad", on and "shown" or "hidden", tostring(r))
    end
  end

  -- The model-set command, read by Clear.
  local SET_MODEL = VRFW.commands.MODEL_SET

  local function Vis(on)
    local h = Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)
    if type(h) == "number" and h ~= 0 then
      Lc(VRFW.commands.MODEL_VISIBLE, h, on)
    end
    M.shown = on
  end

  -- the model component caches the first model's base scale: it is dropped before each new model object
  -- (Features/PlayerPage/menu_chara_model_comp/950_victoryroaddeluxe_model_scale.lua), so the next model is built on the same layer. VictoryRoadDeluxe.PAGE_MODEL_SWAP_IN_PLACE = false
  -- closes and reopens the layer instead.
  M.fresh = false
  function M.mark_fresh()
    M.fresh = true
  end

  local function Clear()
    if M.entryModel then
      Cmd(SET_MODEL, M.LAYER, 0, 0)
      M.entryModel = false
    end
    Lc(FORM_CLEAR)
    Vis(false)
    Cmd(VRFW.commands.SET_MODEL_CHARA, M.LAYER, 0, 0, 0)
    Cmd(CHANGE, M.LAYER, 0, 0, 9, 0)
    M.built, M.chara, M.phase, M.n = nil, 0, nil, 0
  end

  local function CharaOf(hdl)
    if type(hdl) ~= "number" or hdl == 0 then
      return 0
    end
    if type(IsInvalidSoccerCharaHdl) == "function" then
      local ok, bad = pcall(IsInvalidSoccerCharaHdl, hdl)
      if ok and bad == true then
        return 0
      end
    end
    local id = Lc(VRFW.commands.CHARA_STATUS, hdl, 4)
    if type(id) ~= "number" or id == 0 then
      return 0
    end
    local c = Lc(VRFW.commands.PARAM_TO_CHARA, id)
    if type(c) ~= "number" or c == 0 then
      return id
    end
    return c
  end

  -- The pick of a miximax partner in the bank (VRFW.bank_pick PAIR_BASE, docs/framework/bank-pick.md): the base card,
  -- shown with the miximax of the plate's card `hdl` instead of that card, so the player sees the pair before he makes
  -- it. nil outside such a pick, on the base's own card and on a card no look can be built with (M.no_pair).
  M.MIXIMAX_FORM = 1
  function M.pair_base(hdl)
    local base = VRFW.bank_pick ~= nil and VRFW.param.get(VRFW.bank_pick.PAIR_BASE) or nil
    if type(base) ~= "number" or base == 0 or hdl == base or hdl == M.no_pair or type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    return base
  end
  -- The character the model shows for the plate's card `hdl`.
  local function ShownChara(hdl)
    return CharaOf(M.pair_base(hdl) or hdl)
  end

  -- the kit: a team member named through VRFW.plate_member wears his own team's kit (src "member"); else as the team dock's view: the page's team (SetShowTeamDockNo), else the
  -- active team; uniform = CMND_GET_TEAM_SET_INFO(team, 0, 7), else M.KIT.default; number = the member's; flags =
  -- keeper 2 (VictoryRoadDeluxe.page_model.keeper_look) + captain 8; a player (no staff flags) wears his worn outfit, else his
  -- switched-on card look (VRFW.worn_look, src "outfit" / "card look"). loader.log "PageModel kit <chara> <team> <uniform>
  -- <number> <flags> <src>" per build.
  -- The model look: always the default one (0).
  function M.look()
    return 0
  end
  local function Num(...)
    local a, b = VRFW.host.command(...)
    if a == true and type(b) == "number" then
      return b
    end
    return nil
  end
  function M.teams()
    local t = {}
    if type(M.pageDock) == "number" and M.pageDock >= 0 then
      t[#t + 1] = {M.pageDock, "page"}
    end
    if type(M.dock) == "number" and M.dock >= 0 then
      t[#t + 1] = {M.dock, "dock"}
    end
    local act = nil
    if type(MENU_DEF) == "table" and type(MENU_DEF.GetActiveTeamDockNoByMode) == "function" then
      local ok, v = pcall(MENU_DEF.GetActiveTeamDockNoByMode)
      act = ok and type(v) == "number" and v or nil
    end
    if act == nil then
      local v = VRFW.host.command(@crc:CMND_GET_VS_USE_TEAM_SET@)       -- CMND_GET_VS_USE_TEAM_SET
      act = type(v) == "number" and v or nil
    end
    if act ~= nil and act >= 0 then
      t[#t + 1] = {act, "active"}
    end
    return t
  end
  -- the keeper shirt: a starter of the kit's team wears it when his place there is the formation's goalkeeper place
  -- (retail UpdateViewChara3DModel: the place decides, not the player); anyone else (bench, another team's page, the
  -- album) when his best position is goalkeeper
  function M.keeper_look(hdl, team)
    local starter = team >= 0 and VRFW.team_starter_keeper(team, hdl) or nil
    if starter ~= nil then
      return starter
    end
    if type(GetSoccerCharaBestPositionTypeByStHdl) ~= "function" then
      return false
    end
    local okp, p = pcall(GetSoccerCharaBestPositionTypeByStHdl, hdl)
    return okp and p == 1
  end
  function M.kit(hdl)
    local u, team, src = nil, -1, "default"
    -- a team member shown as a temporary character (a line-up viewer names him: VRFW.plate_member): his team's kit
    if type(VRFW.plate_member) == "table" and type(VRFW.plate_member.kit) == "function" then
      local okm, mk, msrc = pcall(VRFW.plate_member.kit)
      if okm and type(mk) == "number" and (mk ~= 0 or msrc == "own") then
        u, src = mk, msrc == "own" and "own" or "member"      -- "own": 0 = his own clothes, as his miniface
      end
    end
    for _, e in ipairs(u == nil and M.teams() or {}) do
      u = Num(@crc:CMND_GET_TEAM_SET_INFO@, e[1], 0, 7)                   -- CMND_GET_TEAM_SET_INFO(team, 0, 7) = kit
      if u ~= nil and u ~= 0 then
        team, src = e[1], e[2]
        break
      end
      u = nil
    end
    if u == nil then
      u = M.KIT.default
    end
    local number, flags = 10, 0
    if type(hdl) == "number" and hdl ~= 0 then
      local member = src == "member"                          -- he plays in the team whose kit he wears
      if team >= 0 then
        local slot = Num(@crc:CMND_GET_TEAM_CHARA_INDEX@, team, 0, hdl)           -- the member's slot in that team
        member = slot ~= nil
        if slot ~= nil then
          number = Num(@crc:CMND_REJECT_ALIGN_HUMAN@, team, 0, slot, 2) or 1     -- his number in that team
        end
        local has, cap = VRFW.host.command(@crc:CMND_GET_TEAM_SET_INFO@, team, 0, 8, hdl)
        if has == true and cap == true then
          flags = flags + 8                                   -- captain
        end
      end
      if M.keeper_look(hdl, team) then
        flags = flags + 2                                     -- keeper shirt
      end
      -- staff look flags as the retail dock view passes them: coach 16, manager 32, alone. Outside a team he plays in
      -- (album, bank, another team's page) his own clothes, uniform 0, as his face icon's fixed role; in it, uniform 0
      -- when the coach costume lookup (M.STAFF_COSTUME(chara, flags, uniform)) finds a costume for the team's kit
      local staff = M.staff_flags(hdl)
      if staff ~= 0 then
        flags = staff
        if not member then
          u, src = 0, "staff own"
        else
          local chara = CharaOf(hdl)
          local has, cos = VRFW.host.command(M.STAFF_COSTUME, chara, flags, u)
          if chara ~= 0 and has == true and type(cos) == "number" and cos ~= 0 then
            u = 0
          end
        end
      else
        -- a player wears his worn outfit, else his card look when switched on (VRFW.worn_look), as in matches
        local worn, from = VRFW.worn_look(hdl, u, flags)
        if from ~= "screen" then
          u, src = worn, from
        end
      end
    end
    return u, number, flags, src, team
  end
  -- the staff look flags: 16 coach, 32 manager, 0 a player. A staff badge he wears (the retail CheckEnableSetDirector /
  -- CheckEnableSetManager, funcLuaCommand(2361903722, hdl, badge) -> ok, has: abl_000002 coach, abl_000003 manager),
  -- else his card's staff role everywhere but on a starter place of the team set in use, as his header and card show
  -- it (VRFW.card_style.header_staff_role, docs/framework/card-style.md «Staff cards»; owner 2026-12-09)
  M.STAFF_FLAGS = {coach = 16, manager = 32}
  function M.staff_flags(hdl)
    for _, s in ipairs({ {@crc:abl_000002@, M.STAFF_FLAGS.coach}, {@crc:abl_000003@, M.STAFF_FLAGS.manager} }) do
      local has, on = VRFW.host.command(VRFW.commands.CHARA_HAS_ABILITY, hdl, s[1])
      if has == true and on == true then
        return s[2]
      end
    end
    local role = VRFW.card_style.header_staff_role(hdl)
    return role ~= nil and M.STAFF_FLAGS[role] or 0
  end

  -- The form cycle: CMND_VRFW_FORM_LIST(hdl) -> n, forms in cycle order; CMND_VRFW_FORM_MODEL(hdl, form) -> model id.
  -- The form policy (armour and fused forms, the slots each form needs, sounds, the fallback key): player_model_forms.toml.
  M.FORMS = @FORMS@
  -- The kit when no team holds one: player_model_forms.toml [kit].
  M.KIT = @KIT@
  M.ARMOUR_FORMS = M.FORMS.armour
  M.FUSED_FORMS = M.FORMS.fused
  M.FORM_SLOTS = M.FORMS.slots
  local FORM_LIST = @crc:CMND_VRFW_FORM_LIST@
  local PLAY_SE = @crc:CMND_SND_PLAY_SE@
  M.forms = M.forms or {0}
  M.fidx = M.fidx or 1
  M.fhdl = M.fhdl or nil
  M.locked_forms = M.locked_forms or 0
  M.entryModel = false
  M.tick, M.form_wait = 0, nil

  -- The learn level card `hdl` still needs for his `slot` ("aura" or "mix"; 0 = open), from the page projection's
  -- aura_need / mix_need (VictoryRoadDeluxe.page.projection); 0 while no projection answers.
  function M.slot_need(hdl, slot)
    local page = VictoryRoadDeluxe.page
    if type(page) ~= "table" or type(page.projection) ~= "function" then
      return 0
    end
    local ok, proj = pcall(page.projection, hdl)
    if not ok or type(proj) ~= "table" then
      return 0
    end
    return tonumber(proj[slot .. "_need"]) or 0
  end

  -- True when form `f` of card `hdl` needs a slot whose learn level he has not reached.
  function M.form_locked(hdl, f)
    for _, slot in ipairs(M.FORM_SLOTS[f] or {}) do
      if M.slot_need(hdl, slot) > 0 then
        return true
      end
    end
    return false
  end

  -- Reads the forms of card `hdl` into the cycle, Normal first chosen; level-locked forms are counted, not listed.
  -- VictoryRoadDeluxe.PAGE_MODEL_FORM_SKIP = {[form] = true} leaves a form out. loader.log "PageModel form list".
  function M.load_forms(hdl)
    M.fhdl, M.forms, M.fidx, M.locked_forms = hdl, {0}, 1, 0
    local skip = type(VictoryRoadDeluxe.PAGE_MODEL_FORM_SKIP) == "table" and VictoryRoadDeluxe.PAGE_MODEL_FORM_SKIP or {}
    local r = {VRFW.host.command(FORM_LIST, hdl)}
    local t, out = {}, {}
    for i = 1, type(r[1]) == "number" and r[1] or 0 do
      local f = r[i + 1]
      if type(f) == "number" then
        if f ~= 0 and skip[f] == true then
          out[#out + 1] = tostring(f)
        elseif f ~= 0 and M.form_locked(hdl, f) then
          M.locked_forms = M.locked_forms + 1
        else
          t[#t + 1] = f
        end
      end
    end
    if #t >= 1 then
      M.forms = t
    end
    M.fidx = M.normal_form_index()
    M.line("PageModel form list", hdl, table.concat(M.forms, ","), "skipped", table.concat(out, ","), "level-locked",
      M.locked_forms)
    M.form_changed("forms")
  end

  -- Tells the page that hosts the model (VictoryRoadDeluxe.page_form_changed) the chosen form changed.
  function M.form_changed(why)
    if type(VictoryRoadDeluxe.page_form_changed) == "function" then
      pcall(VictoryRoadDeluxe.page_form_changed, M.forms[M.fidx or 1] or 0, why)
    end
  end

  -- The chosen form, 0 before a list is read.
  function M.current_form()
    return M.forms[M.fidx or 1] or 0
  end

  -- The entry of a key host (VRFW.key_hosts) this graft's form press is plugged into (Features/PlayerPage/view_forms.toml).
  M.FORM_PRESS = "VictoryRoadDeluxe.page_model_view_forms_press"

  -- The glyph of the key that runs the form press on this menu (a key host entry); nil when none does.
  function M.form_key_glyph()
    return VRFW.key_hosts.glyph_for(M.FORM_PRESS)
  end

  -- A form press was taken: the key acts again after [forms] repeat_frames (frames at 60 fps, timed in real time by
  -- VRFW.key_repeat.wait: the same pace at any frame rate).
  function M.form_pressed()
    M.form_wait = VRFW.key_repeat.wait(M.FORMS.repeat_frames)
    M.form_wait:start()
  end

  -- The next form of the shown player (the key or a badge click); refused with the cannot sound while only level-locked
  -- forms are left. The page sets VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY on its form pages.
  -- Returns true, or false and why the press did nothing.
  function M.form_press(why)
    if M.phase ~= "ready" then
      return false, "model " .. tostring(M.phase)
    end
    if VictoryRoadDeluxe.PAGE_MODEL_FORM_KEY ~= true then
      return false, "no form key on this page"
    end
    if M.form_wait ~= nil and not M.form_wait:over() then
      return false, "repeat wait"
    end
    if #M.forms <= 1 then
      if M.locked_forms > 0 then
        M.form_pressed()
        Lc(PLAY_SE, M.FORMS.cannot_sound)
        return false, "level-locked forms only"
      end
      return false, "one form"
    end
    M.form_pressed()
    M.fidx = M.fidx % #M.forms + 1
    Lc(PLAY_SE, M.FORMS.switch_sound)
    M.line("PageModel form", tostring(why), M.fhdl, M.current_form())
    M.mark_fresh()                          -- built again with the new form
    M.form_changed("key")
    return true
  end

  -- The game's R3: the screen's retail R3 row (CMD_FUNC6 -> CMD_FUNCTION 3108586762, the move detail key) relayed by
  -- the player page block (VictoryRoadDeluxe.on_plate_key), taken while the form page shows a player with more than one
  -- form, also when the «Cambiar forma» key host covers this menu: that key's default pad button is R3 too, and on the
  -- screens of the plate the retail R3 row sits first on the same layers, so only the retail row ever hears the pad press
  -- (owner 2026-12-10, «no funciona RS del mando»). On other pages, and on the page types of [plate.forms] r3_free_pages
  -- (the special moves page: N «Confirmación de supertécnica», owner 2026-12-20), R3 keeps opening the move detail
  -- (VictoryRoadDeluxe.PAGE_MODEL_FORM_R3, set by the page). true = the key is
  -- taken (the screen's move detail does not open too).
  function M.form_key()
    if M.phase ~= "ready" or VictoryRoadDeluxe.PAGE_MODEL_FORM_R3 ~= true or (#M.forms <= 1 and M.locked_forms == 0) then
      return false
    end
    M.form_press("R3")
    return true
  end
  VRFW.host.install_at_init(function()
    if type(VictoryRoadDeluxe.on_plate_key) == "function" then
      VictoryRoadDeluxe.on_plate_key("VictoryRoadDeluxe.page_model.r3", VictoryRoadDeluxe.PLATE_KEY_R3, M.form_key)
    end
  end)

  -- The index of Normal in the shown player's list.
  function M.normal_form_index()
    for i, x in ipairs(M.forms) do
      if x == 0 then
        return i
      end
    end
    return 1
  end

  -- Back to Normal (the page closed, the menu finalized): the next build is Normal. True when another form was chosen.
  function M.reset_form(why)
    local normal = M.normal_form_index()
    if (M.fidx or 1) == normal then
      return false
    end
    M.fidx = normal
    M.line("PageModel form reset", tostring(why), M.fhdl)
    M.form_changed("reset")
    return true
  end

  -- Drops the shown player's form list: the next build reads it again (his Spirit / Mix rows may change while the
  -- page is closed or hidden, e.g. on the skill board, and the list is read only for a player it does not hold yet).
  function M.forget_forms()
    M.forms, M.fidx, M.fhdl, M.locked_forms = {0}, 1, nil, 0
  end

  -- The form press of a key host entry on this menu (Features/PlayerPage/view_forms.toml, VRFW.key_hosts): the next form.
  function VictoryRoadDeluxe.page_model_view_forms_press()
    local ok, refused = M.form_press("key")
    if not ok then
      M.line("PageModel form refused", "key", M.fhdl, refused)
    end
    return ok
  end

  -- The fit values, read once: tallest and shortest shown height, reference height, exponent, medium body height (metres).
  function M.fit_settings()
    if M.fitCfg == nil then
      local tallest, shortest, reference, exponent, medium = VRFW.host.command(M.FIT_CMD)
      if type(tallest) ~= "number" then
        return nil
      end
      M.fitCfg = {tallest = tallest, shortest = shortest, reference = reference, exponent = exponent, medium = medium}
    end
    return M.fitCfg
  end

  -- The fit scale of a model h metres tall (the fit at the top); 1 while the fit values are not answered.
  function M.fit_scale(h)
    local cfg = M.fit_settings()
    if cfg == nil or type(h) ~= "number" or h <= 0 then
      return 1
    end
    local ref, k, lo = cfg.reference, cfg.exponent, cfg.shortest
    local shown = ref * (h / ref) ^ k
    if shown > cfg.tallest then
      shown = cfg.tallest
    end
    if shown < lo then
      shown = lo
    end
    return shown / h
  end
  -- the fit on the built model object: its base scale (read once per build, before any write of ours) x the fit.
  -- First call per build measures (M.fit = {handle, base x, y, z, fit}); later calls write the same values again.
  function M.apply_fit()
    local mh = Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)
    if type(mh) ~= "number" or mh == 0 then
      return false
    end
    local F = M.fit
    if F == nil or F.h ~= mh then
      local bx, by, bz = Lc(SCALE_GET, mh)
      if type(bx) ~= "number" or bx <= 0 then
        bx, by, bz = 1, 1, 1
      end
      by = type(by) == "number" and by > 0 and by or bx
      bz = type(bz) == "number" and bz > 0 and bz or bx
      local h, src = M.height()
      local s = M.fit_scale(h)
      F = {h = mh, bx = bx, by = by, bz = bz, s = s, shown = h * s}
      M.fit = F
      M.fitLog = string.format("%.3f %s base %.3f -> scale %.3f = %.2f m", h, tostring(src), by, s, h * s)
    end
    if F.s ~= 1 then
      Lc(SCALE_SET, mh, F.bx * F.s, F.by * F.s, F.bz * F.s)
    end
    return true
  end

  -- The base of a miximax pick with the look of the pair (M.pair_base); answers his handle, false when the pair has no
  -- look (the card's own model is shown then).
  local function pair_model(card, base)
    M.fhdl, M.forms, M.fidx, M.locked_forms = card, {0}, 1, 0     -- no form cycle on a preview
    M.form_changed("forms")
    local v = VRFW.host.command(FORM_MODEL, base, M.MIXIMAX_FORM, 0, card)
    local made = type(v) == "number" and v ~= 0
    M.line("PageModel miximax preview", "base", base, "partner", card, "model", v)
    if not made then
      M.no_pair, M.fhdl = card, nil
    end
    return made and base or false
  end

  -- Builds the model of the plate's card; answers the character built.
  local function Build(chara)
    local hdl = M.want
    local base = M.pair_base(hdl)
    local pair = base ~= nil and pair_model(hdl, base)
    if base ~= nil and not pair then
      chara = CharaOf(hdl)
    end
    hdl = pair or hdl
    if not pair and type(hdl) == "number" and M.fhdl ~= hdl then   -- another player: his forms, Normal chosen
      M.load_forms(hdl)
    end
    local f = M.current_form()
    local m = 0
    if not pair and type(hdl) == "number" then
      local v = VRFW.host.command(FORM_MODEL, hdl, f)
      m = type(v) == "number" and v or 0
    end
    -- the model id is cleared on the entry before every non-armour build (the model script keeps g_modelCharaModelID)
    Cmd(SET_MODEL, M.LAYER, 0, 0)
    M.entryModel = false
    if m ~= 0 and M.ARMOUR_FORMS[f] == true then
      Cmd(SET_MODEL, M.LAYER, 0, m)
      M.entryModel = true
    end
    if M.capture() then
      Cmd(REGIST, M.LAYER, 0, M.CAP_REGIST, 0)   -- before the chara, as the retail keeper gauge
    end
    Cmd(VRFW.commands.SET_MODEL_CHARA, M.LAYER, 0, chara, 0)
    if not M.capture() then
      Cmd(REGIST, M.LAYER, 0, 4, 0)
    end
    local u, number, flags, src, team = M.kit(hdl)
    Cmd(VRFW.commands.MODEL_KIT, M.LAYER, 0, u, number, flags, 0)
    if team >= 0 then
      Cmd(VRFW.commands.MODEL_BELONG_KIT, M.LAYER, 0, true)    -- a team's kit: as the dock's view (SetScnCharaUserBelongTeamKit)
    end
    if M.kitLogged ~= tostring(hdl) .. ":" .. tostring(u) then
      M.kitLogged = tostring(hdl) .. ":" .. tostring(u)
      VRFW.host.command(LOG, "PageModel kit", tostring(chara), tostring(team), tostring(u), tostring(number),
        tostring(flags), tostring(src))
    end
    Cmd(MV.MOTION, M.LAYER, 0, MV.STAND, 0, 0, 0, 0, 0)
    local body = 0
    local ok, b = Lc(CHARA_INFO, chara, 3, 0)
    if ok == true and type(b) == "number" then
      body = b
    M.yaw = 0                              -- the stick turn starts again at the retail turn
    end
    M.body = body
    M.fit, M.fitLog = nil, nil            -- the fit is written on the model once it is built (M.apply_fit)
    if M.capture() then
      if M.settings().bust then
        Cmd(@crc:CMND_SET_CHARA_MODEL_POS@, M.LAYER, 0, 0, 0, 0, 0)  -- CMND_SET_CHARA_MODEL_POS: the bust camera looks at the origin
      end
      Cmd(M.SET_CAPTURE_CAMERA, M.LAYER, 0, 0, M.CAP_CAM)  -- the model's capture camera (SetupSoccereMenuCharaModel arg 14)
    end
    Cmd(CHANGE, M.LAYER, 0, 0, 9, 0, M.capture() and M.CAP_KEY or 0)
    pcall(M.cap_swap, "build")
    M.framing()
    Vis(false)
    return chara
  end
  M.build = Build

  -- the retail "View appearance" framing (shared ModelView): the menu camera offset at (0, 0, 0) (saved first, given back
  -- on release: M.set_cam), the turn, stand motion and pose.
  function M.framing()
    M.zoom, M.zoomPath = 0, nil            -- every build starts at the page framing
    if M.capture() then                    -- own camera: the retail turn, stand motion and pose only
      Cmd(MV.ROT, M.LAYER, 0, 0, MV.RETAIL.rot_y, 0)
      Cmd(MV.MOTION, M.LAYER, 0, MV.STAND, 0, 0, 0, 0, 0)
      Cmd(MV.POSE_UPD, M.LAYER, 0, MV.POSE_ARG)
      return
    end
    local c = MV.RETAIL.cam
    M.set_cam(c[1] or 0, c[2] or 0, c[3] or 0)
    MV.frame(M.LAYER, 0)
  end

  -- the height of the loaded model (measured at scale 1: the first build of a player / form); returns height, source
  function M.height()
    local mh = Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)
    if type(mh) == "number" and mh ~= 0 then
      local v = Lc(MODEL_H, mh)
      if type(v) == "number" and v > 0.3 and v < 10 then
        return v, "model"
      end
    end
    local t = type(VictoryRoadDeluxe.PAGE_MODEL_BODY_H) == "table" and VictoryRoadDeluxe.PAGE_MODEL_BODY_H[M.body or 0] or 1
    local cfg = M.fit_settings()
    return (type(t) == "number" and t or 1) * (cfg ~= nil and cfg.medium or 1), "body"
  end

  -- the plate is up and shown (this screen's page open, the plate visible); none over the transfer office (shop_menu)
  local function InOffice()
    local okU, uni = pcall(IsUniverseCharaMode)
    if okU and uni == true then
      return false
    end
    return VRFW.menu.presence.ask(@crc:CMND_IS_EXIST_MENU@, @crc:shop_menu@)   -- CMND_IS_EXIST_MENU(shop_menu), kept until a menu opens or closes
  end

  -- hide_in_menus show no model; loader.log "PageModel rules hide <menu crc>" once per change.
  function M.rule_hidden()
    local h = MV.hidden(VictoryRoadDeluxe.PAGE_MODEL_VIEW_RULES)
    if h ~= M.ruleHid then
      M.ruleHid = h
      VRFW.host.command(LOG, "PageModel rules hide", tostring(h))
    end
    if h ~= nil and M.fhdl ~= nil then      -- no form list under a hiding menu: read again when the model builds
      M.forget_forms()
    end
    return h ~= nil
  end

  function M.page_open_now()
    return Lc(CMD_IS_OPEN_OBJ, M.MENU, M.PAGE)
  end
  local function PlateShown()
    if VictoryRoadDeluxe.PAGE_MODEL_PAGE_OK == false or M.match_off() or InOffice() or M.rule_hidden() then
      return false
    end
    if Kept("page", LayersKey(), M.page_open_now) == false then
      return false
    end
    return Cmd(CMD_IS_VISIBLE, M.PLATE, 0) == true
  end

  -- the mod's model / layer are released whenever the plate goes (hidden, page closed, menu finalized); loader.log
  -- "PageModel release <why>". The shared camera offset is given back only while it holds this script's last write and no other
  -- model screen exists; the hidden path releases once.
  M.OTHER_MODEL_MENUS = {@crc:equip_menu@, @crc:victoryroaddeluxe_skill_board_menu@}
  function M.set_cam(x, y, z)
    if M.camSaved == nil then
      local has, cx, cy, cz = VRFW.host.command(MV.CAM_GET, MV.CAM)
      if has == true and type(cx) == "number" then
        M.camSaved = {cx, cy or 0, cz or 0}
      else
        M.camSaved = false
      end
    end
    Lc(MV.CAM_OFS, MV.CAM, x, y, z)
    M.camMine = {x, y, z}
  end

  local function CamStillMine()
    local m = M.camMine
    if type(m) ~= "table" then
      return false
    end
    for _, menu in ipairs(M.OTHER_MODEL_MENUS) do
      if VRFW.menu.presence.ask(@crc:CMND_IS_EXIST_MENU@, menu) then                  -- CMND_IS_EXIST_MENU: that screen owns the camera now
        return false
      end
    end
    local has, cx, cy, cz = VRFW.host.command(MV.CAM_GET, MV.CAM)
    if not (has == true and type(cx) == "number") then
      return false
    end
    local e = 0.001
    return math.abs(cx - m[1]) < e and math.abs((cy or 0) - m[2]) < e and math.abs((cz or 0) - m[3]) < e
  end

  -- one close request per release (M.closing until IS_OPEN answers false); the layer opens again only after the plate
  -- has shown for VictoryRoadDeluxe.PAGE_MODEL_OPEN_FRAMES frames in a row
  if VictoryRoadDeluxe.PAGE_MODEL_OPEN_FRAMES == nil then
    VictoryRoadDeluxe.PAGE_MODEL_OPEN_FRAMES = 6
  end
  M.closing, M.upRun = false, 0
  -- A player's model is built only once the cursor has rested on him for VictoryRoadDeluxe.PAGE_MODEL_BUILD_REST Steps:
  -- a bank or list scrolled through moved the plate to a new player every frame or two and each one loaded a model
  -- (its files and textures) that the next move threw away. The old model is hidden at once (no wrong player shows).
  if VictoryRoadDeluxe.PAGE_MODEL_BUILD_REST == nil then
    VictoryRoadDeluxe.PAGE_MODEL_BUILD_REST = 8
  end
  M.wantTick = 0
  function M.release(why)
    local did = false
    M.zoom, M.zoomPath = 0, nil            -- the next model starts at the page framing
    if M.built ~= nil or M.shown then
      Clear()
      did = true
    end
    -- The layer is closed here on every release, the screen's close included: the menu's own close leaves out a layer
    -- opened by hand, and an instance never closed would hold the closing screen in State 4 for ever.
    if not M.closing and VRFW.host.layer_exists(M.LAYER) and VRFW.host.layers.open(M.LAYER) == true then
      Cmd(@crc:CMND_CLOSE_LAYER@, M.LAYER)          -- closes the page model layer victoryroaddeluxe_page_model once
      M.closing = true
      did = true
    end
    if M.camSaved ~= nil then
      local c = M.camSaved
      if type(c) == "table" and CamStillMine() then
        Lc(MV.CAM_OFS, MV.CAM, c[1], c[2], c[3])
        did = true
      end
      M.camSaved, M.camMine = nil, nil
    end
    if M.liveOn then
      M.liveOn = nil
      VRFW.host.command(M.LIVE_CMD, 0)
      did = true
    end
    if M.bindOn then
      M.bindOn, M.bindGate = nil, false
      VRFW.host.command(M.BIND_CMD, 0, 0)
      did = true
    end
    if did then
      VRFW.host.command(LOG, "PageModel release", tostring(why))
    end
  end

  function M.loading_now()
    return Cmd(CMD_LOADING, M.LAYER)
  end
  function M.step()
    M.tick = M.tick + 1
    pcall(M.rule_hidden)
    if not VictoryRoadDeluxe.PAGE_MODEL_MODEL or not VRFW.host.layer_exists(M.LAYER) then
      return
    end
    local shownNow = PlateShown()
    M.upRun = shownNow and M.upRun + 1 or 0
    if VRFW.host.layers.open(M.LAYER) ~= true then
      M.closing = false
      M.capReady = false
      -- the layer closed with the mod's model built: the reopened layer builds it again
      if M.built ~= nil then
        M.built, M.chara, M.phase, M.n, M.shown, M.entryModel = nil, 0, nil, 0, false, false
        VRFW.host.command(LOG, "PageModel layer closed with the model built: built again when it reopens")
      end
      pcall(M.choose_layer)
      if not VRFW.host.layer_exists(M.LAYER) then
        return
      end
      if M.want ~= nil and M.upRun >= (VictoryRoadDeluxe.PAGE_MODEL_OPEN_FRAMES or 6) then   -- the plate steadily shown
        Cmd(CMD_OPEN, M.LAYER)
      end
      return
    end
    if M.closing then                      -- the mod's close is under way: nothing until it is done
      return
    end
    -- loaded once is kept until a layer changes; a loading layer is asked again each frame until it has loaded
    if Kept("loading", LayersKey(), M.loading_now) == true then
      M.keptKey.loading = nil
      return
    end
    pcall(M.cap_setup)
    local up = shownNow
    if up and M.capture() and (M.settings().live or M.in_team_drawer()) and not M.liveOn then   -- live while the capture page shows
      M.liveOn = true
      VRFW.host.command(M.LIVE_CMD, 1)
    end
    if not up then                        -- hidden (page closed, appearance view, office): none of ours
      M.release("hidden")
      return
    end
    if M.fresh or (M.want ~= M.built and M.built ~= nil) then
      M.fresh = false
      if VictoryRoadDeluxe.PAGE_MODEL_SWAP_IN_PLACE ~= false then
        -- the new model is built on the same component (the scale cache is dropped per build by the component patch
        -- menu_chara_model_comp/950_victoryroaddeluxe_model_scale.lua): no layer close / reopen between players
        Vis(false)
        Lc(FORM_CLEAR)
        M.built, M.phase, M.n = nil, nil, 0
        if M.capture() then
          M.capReady = false
          pcall(M.cap_setup)               -- the quad hidden and bound again for the new model's cell
        end
      else
        Clear()
        Cmd(@crc:CMND_CLOSE_LAYER@, M.LAYER)          -- CMND_CLOSE_LAYER: a new component (no cached scale) next Step
        M.closing = true                  -- a closing layer still answers IS_OPEN: no build on it until it is closed
        return
      end
    end
    if M.want ~= M.built then             -- another player: one build, hidden until complete
      if M.tick - M.wantTick < (VictoryRoadDeluxe.PAGE_MODEL_BUILD_REST or 0) then
        if M.shown then
          Vis(false)
        end
        M.phase = "rest"
        return
      end
      local c = ShownChara(M.want)
      if c == 0 then
        if M.built ~= nil then
          Clear()
        end
        return
      end
      if M.shown then
        Vis(false)
      end
      local busy = (M.chara ~= 0 and Lc(VRFW.commands.MODEL_LOADING, M.chara) == true) or Lc(VRFW.commands.MODEL_LOADING, c) == true
      if busy and M.n < M.WAIT_MAX then
        M.phase, M.n = "wait", M.n + 1
        return
      end
      -- a pair nobody has seen yet: its head texture is built off the game thread, the menu goes on meanwhile
      local base = M.pair_base(M.want)
      if base ~= nil and VRFW.host.command(PAIR_READY, base, M.want) == false then
        M.phase = "wait"
        return
      end
      M.chara = Build(c)
      M.built, M.phase, M.n = M.want, "load", 0
      return
    end
    if M.phase == "load" then
      Vis(false)                          -- the component shows it by itself when it completes
      M.n = M.n + 1
      if Cmd(VRFW.commands.MODEL_COMPLETE, M.LAYER, 0, 0) == true or M.n >= M.WAIT_MAX then
        M.phase, M.n = "settle", 0
        pcall(M.apply_fit)                    -- hidden: the model is shown already fitted
      end
      return
    end
    if M.phase == "settle" then
      Vis(false)
      M.n = M.n + 1
      if M.n >= (VictoryRoadDeluxe.PAGE_MODEL_SETTLE or 2) then
        M.phase = "ready"
        M.camDue = true
        if not M.capture() then
          -- Every menu model component shares one menu camera: its set-up names its own framing there and its end
          -- deletes the camera, also while another component still draws (retail menu_chara_model_comp
          -- RegistCameraInfo / End). Over the skill board and its move list another one may have written last, so
          -- the page names its framing again (the retail command makes the camera when it is gone).
          Lc(VRFW.commands.MENU_CAMERA_SET, M.CAMERA)
        end
        M.framing()
        pcall(M.apply_fit)                      -- once more after the pose / turn of the framing
        VRFW.host.command(LOG, "PageModel fit", tostring(M.chara), "body " .. tostring(M.body), tostring(M.fitLog))
        -- One log line per build: the menu camera offset and eye, where the model layer and the model stand.
        local has, cx, cy, cz = VRFW.host.command(MV.CAM_GET, MV.CAM)
        local eye, ex, ey, ez = VRFW.host.command(VRFW.commands.CAMERA_EYE, MV.CAM)
        local gx, gy, gz = VRFW.host.menu_command(GPOS, M.LAYER, 0, @crc:_pos_base01@)
        local model = Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)
        local placed, mx, my, mz = VRFW.host.command(@crc:CMND_GET_SCN_CHARA_POS@, model)
        M.line("PageModel cam", M.chara, "body", M.body, "view retail camofs", has, cx, cy, cz, "eye", eye, ex, ey, ez,
          "layer", gx, gy, gz, "model", model, placed, mx, my, mz, M.capture() and "capture" or "normal")
        pcall(M.cap_swap, "ready")
        Vis(up)
      end
      return
    end
    if M.phase == "ready" and up then
      if M.shown ~= true then                -- ready and the plate up: the model shows (see M.stick_turn)
        Vis(true)
      end
      pcall(M.stick_turn)
      pcall(M.stick_zoom)
      pcall(M.keep_cam)
      pcall(M.quad_gate)
    end
  end

  -- the menu model camera offset (1752770328) is shared by every menu model: while ours is up its offset is put back
  -- whenever it differs. loader.log "PageModel cam restore <x> <y> <z>" (first times only).
  -- Asked when another menu opened or closed (the other model screens write the offset when they come up) or after
  -- this script wrote it (M.camDue), not every frame.
  M.camDue = true
  function M.keep_cam()
    if VictoryRoadDeluxe.PAGE_MODEL_KEEP_CAMERA == false or M.capture() then
      return
    end
    local key = MenusKey()
    if key ~= nil and key == M.camKey and not M.camDue then
      return
    end
    M.camKey, M.camDue = key, false
    local c = M.zoom_cam()
    local has, x, y, z = VRFW.host.command(MV.CAM_GET, MV.CAM)
    if has ~= true or type(x) ~= "number" then
      return
    end
    local e = 0.001
    if math.abs(x - (c[1] or 0)) < e and math.abs((y or 0) - (c[2] or 0)) < e and math.abs((z or 0) - (c[3] or 0)) < e then
      return
    end
    Lc(MV.CAM_OFS, MV.CAM, c[1] or 0, c[2] or 0, c[3] or 0)
    M.camMine = {c[1] or 0, c[2] or 0, c[3] or 0}
    M.camFix = (M.camFix or 0) + 1
    if M.camFix <= 5 then
      VRFW.host.command(LOG, "PageModel cam restore", tostring(x), tostring(y), tostring(z))
    end
  end

  -- on PERFIL the right stick turns the model about its vertical axis (CMND_GET_ANALOG_VALUE 1440697067, index 2); the
  -- turn is kept while the same player / form stays built. Knobs: VictoryRoadDeluxe.PAGE_MODEL_STICK_TURN = false (off), VictoryRoadDeluxe.PAGE_MODEL_STICK_SPEED
  -- (per-frame delta at full tilt; negative = the other way), VictoryRoadDeluxe.PAGE_MODEL_STICK_DEAD (dead zone). loader.log "PageModel turn <deg>".
  M.yaw = 0
  function M.stick_turn()
    if VictoryRoadDeluxe.PAGE_MODEL_STICK_TURN == false or VictoryRoadDeluxe.PAGE_MODEL_PAGE_FORMS ~= true then
      return
    end
    local x = VRFW.host.command(@crc:CMND_GET_ANALOG_VALUE@, 2)
    local dead = VictoryRoadDeluxe.PAGE_MODEL_STICK_DEAD or 0.2
    if type(x) ~= "number" or math.abs(x) <= dead then
      if M.turning then
        M.turning = false
        VRFW.host.command(LOG, "PageModel turn", string.format("%.1f", M.yaw))
      end
      return
    end
    -- the turn is the retail visual check's model-turn command (CMND_CHARA_MODEL_ROTATE (layer, idx, delta, model
    -- slot, menu)): it turns the model about itself; delta = the stick past the dead zone, squared, x VictoryRoadDeluxe.PAGE_MODEL_STICK_SPEED
    local t = (math.abs(x) - dead) / (1 - dead)
    local d = (VictoryRoadDeluxe.PAGE_MODEL_STICK_SPEED or 1) * t * t * (x > 0 and 1 or -1)
    M.yaw = M.yaw + d
    M.turning = true
    Cmd(@crc:CMND_CHARA_MODEL_ROTATE@, M.LAYER, 0, d, 0, M.MENU)
  end

  -- On PERFIL the right stick's vertical axis (CMND_GET_ANALOG_VALUE index 3, above 0 = up) moves the menu camera:
  -- up = closer, down = farther. The camera only slides (the offset never turns it), so the point it is aimed at keeps
  -- its place on screen: zooming in, that point slides from the body's centre (the page framing) up to the head while
  -- the eye closes in, and at the closest zoom the head sits where the body's centre was, zoom_near metres away;
  -- zooming out backs away from the body's centre. The offset (CMND 284729675) takes the world move through
  -- MV.OFFSET_AXES, as the retail visual check's __UpdateMenuCharaCamera writes it.
  -- M.zoom is the metres moved toward the head from the page framing (below 0 = back); it is kept while the same player
  -- / form stays built. Limits, speed and aim: options.toml [config.player_page] zoom_near, zoom_far, zoom_speed,
  -- zoom_face, zoom_head.
  -- VictoryRoadDeluxe.PAGE_MODEL_STICK_ZOOM = false turns the zoom off. loader.log "PageModel zoom <metres>".
  M.zoom = 0
  -- The zoom limits from options.toml [config.player_page] through CMND_VICTORYROADDELUXE_PAGE_ZOOM_CONFIG, kept once answered;
  -- nil while the command does not answer.
  function M.zoom_settings()
    if M.zoomCfg == nil then
      local near, far, speed, head, face = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_PAGE_ZOOM_CONFIG@)
      if type(near) == "number" and type(far) == "number" and type(speed) == "number" and type(head) == "number"
        and type(face) == "number" then
        M.zoomCfg = {near = near, far = far, speed = speed, head = head, face = face}
        M.line("PageModel zoom config", "near", near, "far", far, "speed", speed, "head", head, "face", face)
      end
    end
    return M.zoomCfg
  end
  -- The camera offset the page wants now: the page framing's offset plus the eye's world move for the zoom metres
  -- (the path's step in or out), through MV.OFFSET_AXES.
  function M.zoom_cam()
    local c = MV.RETAIL.cam
    local p, z = M.zoomPath, M.zoom or 0
    if p == nil or z == 0 then
      return c
    end
    local v, a = z > 0 and p.step_in or p.step_out, MV.OFFSET_AXES
    return {(c[1] or 0) + a[1] * v[1] * z, (c[2] or 0) + a[2] * v[2] * z, (c[3] or 0) + a[3] * v[3] * z}
  end
  -- The height of the built model's face: from the head's joint toward the joint of its fringe (zoom_face of the way),
  -- as the model stands now. A body's height is its kind's, not the model's: a small one of the mods (Hovernyan) counts
  -- 1.45 m, so a share of it aimed over its head. A model without those joints takes that share (zoom_head).
  M.HEAD_JOINT, M.FRINGE_JOINT = @crc:c_head_1_0@, @crc:c_hir1_1_0@
  function M.face_height(mh, base, h, cfg)
    local head, _, hy = Lc(@crc:CMND_GET_SCN_CHARA_POS@, mh, M.HEAD_JOINT)
    if head ~= true or type(hy) ~= "number" then
      return base + h * cfg.head, "share"
    end
    local fringe, _, fy = Lc(@crc:CMND_GET_SCN_CHARA_POS@, mh, M.FRINGE_JOINT)
    if fringe == true and type(fy) == "number" and fy > hy then
      hy = hy + (fy - hy) * cfg.face
    end
    return hy, "joint"
  end
  -- The zoom path from the page framing (camera eye 2225733338 and model place 798245126, as the retail visual check
  -- reads them; the head where the built model has it, the body's centre at half of the shown height): the eye's world move per
  -- zoom metre in (along the eye-to-centre line plus the centre-to-head rise spread over the range) and out (back along
  -- that line), and the zoom range in metres; nil while the model or the camera does not answer.
  function M.zoom_path()   -- one per build, at the first zoom
    local mh = Cmd(VRFW.commands.MODEL_HANDLE, M.LAYER, 0, 0)
    if type(mh) ~= "number" or mh == 0 then
      return nil
    end
    local okm, mx, my, mz = Lc(@crc:CMND_GET_SCN_CHARA_POS@, mh)
    local has, ex, ey, ez = Lc(VRFW.commands.CAMERA_EYE, MV.CAM)
    if okm == false or type(mx) ~= "number" or has == false or type(ex) ~= "number" then
      return nil
    end
    local cfg = M.zoom_settings()
    if cfg == nil then
      return nil
    end
    local h = type(M.fit) == "table" and M.fit.shown or M.height()
    if type(h) ~= "number" or h <= 0 then
      return nil
    end
    local base = (my or 0)
    local centre = base + h * 0.5
    local head, from = M.face_height(mh, base, h, cfg)
    local dx, dy, dz = mx - ex, centre - (ey or 0), (mz or 0) - (ez or 0)
    local len = math.sqrt(dx * dx + dy * dy + dz * dz)
    if len <= 0 then
      return nil
    end
    local ux, uy, uz = dx / len, dy / len, dz / len
    local closer, far = math.max(0, len - cfg.near), cfg.far
    local rise = closer > 0 and (head - centre) / closer or 0
    M.line("PageModel zoom path", M.chara, "eye", ex, ey, ez, "centre", centre, "head", head, from, "in", closer, "out", far)
    return {step_in = {ux, uy + rise, uz}, step_out = {ux, uy, uz}, closer = closer, far = far, speed = cfg.speed}
  end
  -- Writes the zoomed camera offset and keeps it as this script's last write.
  function M.zoom_write()
    local c = M.zoom_cam()
    Lc(MV.CAM_OFS, MV.CAM, c[1] or 0, c[2] or 0, c[3] or 0)
    M.camMine = {c[1] or 0, c[2] or 0, c[3] or 0}
    M.camDue = true
  end
  function M.stick_zoom()
    if M.capture() or VictoryRoadDeluxe.PAGE_MODEL_STICK_ZOOM == false then
      return
    end
    if VictoryRoadDeluxe.PAGE_MODEL_PAGE_FORMS ~= true then
      if (M.zoom or 0) ~= 0 then           -- another page: the page framing again
        M.zoom = 0
        M.zoom_write()
      end
      return
    end
    local y = VRFW.host.command(@crc:CMND_GET_ANALOG_VALUE@, 3)
    local dead = VictoryRoadDeluxe.PAGE_MODEL_STICK_DEAD or 0.2
    if type(y) ~= "number" or math.abs(y) <= dead then
      if M.zooming then
        M.zooming = false
        VRFW.host.command(LOG, "PageModel zoom", string.format("%.2f", M.zoom))
      end
      return
    end
    if M.zoomPath == nil then
      M.zoomPath = M.zoom_path()
      if M.zoomPath == nil then
        return
      end
    end
    local p = M.zoomPath
    local t = (math.abs(y) - dead) / (1 - dead)
    local z = M.zoom + p.speed * t * t * (y > 0 and 1 or -1)
    M.zoom = math.max(-p.far, math.min(p.closer, z))
    M.zooming = true
    M.zoom_write()
  end
  -- True while the camera is off the page framing, closer or farther (plate_pages hides the description box then).
  function M.zoomed()
    return M.shown == true and math.abs(M.zoom or 0) > (VictoryRoadDeluxe.PAGE_MODEL_ZOOM_HIDE or 0.05)
  end

  -- every plate refresh: the player it shows (this screen's plate only)
  VRFW.host.wrap("UpdateCharaStatusPlateInfoByCharaStHdl", function(game_plate)
    return function(a1, a2, a3, ...)
      local r = Pack(game_plate(a1, a2, a3, ...))
      if a1 == M.PLATE and (a2 == nil or a2 == 0) then
        if a3 ~= M.want then
          M.wantTick = M.tick
        end
        M.want = a3
        local redraw = VRFW.plate_redraw
        if M.built ~= a3 then
          M.n = 0
        elseif redraw ~= nil and redraw.handle == a3 then
          -- the build he wears changed (a set of his card shown): rebuilt as a player change, outfit and forms included
          M.fhdl = nil
          M.n = 0
          M.mark_fresh()
          redraw.note("model")
        elseif M.chara ~= 0 then
          -- the same handle now holds another player (the players-universe page re-creates its temporary member on
          -- the freed handle: SetPersonalPlateUniverseCharaParamId): rebuilt as a player change, with his own forms
          local c = ShownChara(a3)
          if c ~= 0 and c ~= M.chara then
            M.fhdl = nil
            M.n = 0
            M.mark_fresh()
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end, {id = "VictoryRoadDeluxe.page_model_plate"})
  -- the page's team (retail OnInit: menu param 2078572769 -> SetShowTeamDockNo; SetPersonalPlateTeamDockNo too)
  VRFW.host.wrap("SetShowTeamDockNo", function(game_show)
    return function(a1, ...)
      if type(a1) == "number" then
        M.pageDock = a1
      end
      return game_show(a1, ...)
    end
  end, {id = "VictoryRoadDeluxe.page_model_show_dock"})
  VRFW.host.wrap("SetPersonalPlateTeamDockNo", function(game_dock)
    return function(a1, ...)
      if type(a1) == "number" then
        M.dock = a1
      end
      return game_dock(a1, ...)
    end
  end, {id = "VictoryRoadDeluxe.page_model_dock"})
  if M.prevPostStep == nil then
    M.prevPostStep = rawget(_ENV, "PostStep") or false
    local function post_step(...)
      local r = {n = 0}
      if type(M.prevPostStep) == "function" then
        r = Pack(M.prevPostStep(...))
      end
      pcall(M.step)
      return table.unpack(r, 1, r.n)
    end
    -- a graft block may run before the host exists: the wrapper is recorded only when the host is up
    local host = type(VRFW) == "table" and type(VRFW.host) == "table" and VRFW.host or nil
    PostStep = host and host.record_wrapper(post_step, M.prevPostStep) or post_step
  end
  VRFW.host.wrap("OnCloseLayer", function(game_close)
    return function(a1, ...)
      local r = Pack(game_close(a1, ...))
      if a1 == M.PAGE then
        M.want = nil
        pcall(M.release, "page closed")
        pcall(M.reset_form, "page closed")   -- the next visit starts Normal
        M.forget_forms()                     -- and reads the player's forms again (an edit on the screen over it)
      end
      return table.unpack(r, 1, r.n)
    end
  end, {id = "VictoryRoadDeluxe.page_model_close"})
  VRFW.host.wrap("FinalizeMenu", function(game_finalize)
    return function(...)
      local r = Pack(game_finalize(...))
      M.want = nil
      pcall(M.release, "finalize")
      pcall(M.reset_form, "finalize")
      return table.unpack(r, 1, r.n)
    end
  end, {id = "VictoryRoadDeluxe.page_model_finalize"})
end)()
-- ===== EVT victoryroaddeluxe_player_model END =====
