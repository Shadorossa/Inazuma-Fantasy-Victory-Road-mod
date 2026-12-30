-- lua_patch.scope: menus (guards the menu input and registers host.on handlers in every menu)

--            nearest in x to the element. The menu is set inactive meanwhile (MENU_ACTIVE false: it sees none of the
-- Safety: refused (buzzer) while a message window is open, a fade runs, the game saves, a reserved slot's game (a mod's
if VRFW.top_bar == nil then
  local TB = {
    Y = 34, SIZE = 46, CELL_K = 1.55, GAP = 6, RIGHT = 1892, PLATE = 60, -- row geometry (screen px; fits a short header bar of 67 px)
    HOVER_SCALE = 1.06,                                  -- the highlighted icon grows a little (Windows-like: subtle)
    HOLD = 42, SEL_FRAMES = 300, CHECK_EVERY = 6, MAX = 8,   -- MAX: set at Init from the layer count
    NAV_IDLE = 600,                                      -- frames without a key before the bar's focus leaves
    -- HOLD, SEL_FRAMES, NAV_IDLE, DROP_GRACE and the host's open_hold are frames at 60 fps, timed in real time
    -- (VRFW.key_repeat.wait) so they last the same at any frame rate
    NAV_WAIT = 4,                                        -- frames an UP may take to move the menu's focus
    DEBUG = false,   -- release the "dbg" lines of loader.log only with true
    DEFER_MAX = 3600,                                    -- title: frames a deferred target may wait, then dropped
    DIRECT = true,
    DROP_CELL = 60, DROP_H = 56, DROP_ICON = 38, DROP_PAD = 6, DROP_GAP = 4, DROP_MAX = 6,
    SCREEN_W = 1920, SCREEN_MARGIN = 8,
    DROP_GRACE = 15,                                     -- frames (~250 ms) the pointer may be off icon + dropdown
    dsel = nil, dshut = false, has_drop = false, xs = {}, ws = {}, drop_drawn = false, drop_out = nil,
    on = false, menu = nil, entries = {}, shown = false, sel = nil, sel_wait = nil, hold_wait = nil, held_long = false, mouse = false,
    px = nil, py = nil, prev = {},
    co = nil, frame = 0, wrapped = false, logn = 0, cur = {}, block = false,
    tex_ready = false, tex_drawn = false, tex_out = {}, dbg_open = nil, dbg_steps = 0, dbg_gpos = false, dbg_ptr = false,
    has_back = false, back_on = false, back_n = 0,
    own = nil, own_n = 0,   -- the screen's own actions (VRFW.top_bar.screen_actions): their list and how many are shown
    leaving = {},           -- handlers run once when a shortcut leaves this VM's screen (VRFW.top_bar.on_leaving), by id
    fev = 0, flayer = nil, fidx = nil, nav = false, nav_from = nil, up = nil, release = nil, self_focus = false,
    defer_t = 0, right = 1892, rank_log = false,
    PRIO = {vrfw_topbar_back = 1006, vrfw_topbar_plate = 1007, vrfw_topbar_icon = 1008, vrfw_topbar_hint = 1009,
            vrfw_topbar_drop_plate = 1010, vrfw_topbar_drop_icon = 1011, vrfw_topbar_drop_label = 1012},
    raised = false, fading = false,
  }
  --- Internal: State of the top bar: icon strip with drop-downs drawn on menu screens.
  VRFW.top_bar = TB

  local L_ICON, L_PLATE = VRFW.name_ids.vrfw_topbar_icon, VRFW.name_ids.vrfw_topbar_plate
  local L_BACK = 2725852830 --[[vrfw_topbar_back: the glass strip of a standalone row]]
  local L_DPLATE = 2487596098 --[[vrfw_topbar_drop_plate: instance 0 the dropdown's panel, 1 the row highlight]]
  local L_DICON = 1799961878 --[[vrfw_topbar_drop_icon: the dropdown's row icons]]
  local L_DLABEL = 3950785521 --[[vrfw_topbar_drop_label: the row labels (the styling mod's object; hidden at setup)]]
  local HEADER = VRFW.name_ids.mainmenu90_01_header            
  local NODE_POS = VRFW.commands.NODE_POSITION
  local NODE_QUAD = VRFW.name_ids.icon_new01        -- icon_new01 (the cmn01_10 quad's sprite node)
  local Q = 36                        -- cmn01_10 quad size
  local VRFW_Cmd = VRFW.commands -- the D6 MENU_ACTIVE line of C keeps its HEAD text
  local C = {
    LAYER_NUM = VRFW.commands.GET_CREATE_LAYER_NUM, DRAW_PRIO = VRFW.commands.SET_DRAW_PRIORITY --[[CMND_SET_DRAW_PRIORITY (layer, idx, prio, children)]], IS_OPEN = VRFW.commands.IS_OPEN_MENU_OBJECT, EXISTS = VRFW.commands.IS_EXIST_MENU_OBJECT,
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE, SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE, POS = VRFW.commands.SET_LAYER_LOCAL_POS, SPRITE = 558735651,
    CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, MENU_CTRL = 1332654303, ANALOG_CTRL = 2748927068 --[[MENU_CTRL_WITH_ANALOG_MOVE_FOCUS]],
    KEY = 333012723 --[[CMD_VRFW_TOPBAR_ON]],
    OPEN = 4165572102 --[[CMD_VRFW_TOPBAR_OPEN: the bar's open button, a mod's rebindable input action, e.g. L3 / N]],
    INPUT_ACTION = VRFW.commands.VRFW_INPUT_ACTION --[[CMND_VRFW_INPUT_ACTION (command or action id) -> the action's declaration]],
    CLICK = 749879980 --[[CMD_VRFW_MOUSE_LEFT]], MOVED = 3272825600, GPOS = 4002164178,
    ENTER_CLICK = VRFW.name_ids.CMD_ENTER_CLICK --[[CMD_ENTER_CLICK: mouse, Enter, A]], ENTER = 1981080283 --[[CMD_ENTER: Enter, A]],
    CANCEL = VRFW.name_ids.CMD_CANCEL --[[CMD_CANCEL: Esc, B]],
    UP = 1197218715, DOWN = 3259546669, LEFT = 2765147006, RIGHT = 2075023265,
    FOCUS_SET = VRFW.commands.SET_FOCUS --[[(layer, idx, on): the control focus on / off an element (retail ChangeFocusToNextLayer)]],
    SE = VRFW.commands.SND_PLAY_SE, SE_GO = 766561556 --[[sy0080]], SE_NO = 2086672038 --[[sy0003]], SE_MOVE = 3848881948,
    SE_BACK = VRFW.name_ids.sy0006 --[[sy0006]],
    MENU_ACTIVE = 1558704558, MSG_BUSY = 898725220, IS_FADE = VRFW_Cmd.BRIGHT_IS_FADE, SAVE_WORKING = 1979970074,
    SESSION = VRFW.commands.VRFW_SESSION_STATE, SLOT_ACTIVE = VRFW.commands.VRFW_SLOT_ACTIVE,
    SLOT_RESERVED = VRFW.commands.VRFW_SLOT_RESERVED,
    TB_HOST = {VRFW.commands.VRFW_MENU_TOPBAR_HOST, VRFW.commands.VRFW_MENU_TOPBAR_HOST},
    TB_TITLE = {VRFW.commands.VRFW_MENU_TOPBAR_TITLE, VRFW.commands.VRFW_MENU_TOPBAR_TITLE},
    FADE_DONE = 2259183189, BUSY = 2736534827,
    GAME_RESET = VRFW.commands.GAME_RESET,
    CARRY = VRFW.commands.VRFW_SLOT_CARRY,
  }
  C.NAV = {C.UP, C.DOWN, C.LEFT, C.RIGHT}
  C.CTRL_FOCUS_ACTIVE = VRFW.commands.IS_CTRL_FOCUS_ACTIVE --[[CMND_IS_CTRL_FOCUS_ACTIVE (layer)]]
  C.FOCUS_INDEX = VRFW.commands.FOCUS_INDEX
  C.LAYER_EXISTS = VRFW.commands.IS_EXIST_LAYER --[[CMND_IS_EXIST_LAYER (layer)]]
  C.PLAY_ANIME = VRFW.commands.PLAY_ANIME_TYPE --[[CMND_PLAY_ANIME_TYPE (layer, idx, type, state, set)]]
  C.ATTACH_TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE --[[CMND_SET_LAYER_ATTACH_LOCATOR_TRACE (layer, idx, locator, on)]]
  C.ANIME_FOCUS, C.ANIME_SET_BUTTON = VRFW.name_ids.Focus, VRFW.name_ids.button
  C.LOCATOR_CURSOR = 3313461902 --[[cursor]]
  C.PAD, C.VKEY = VRFW.commands.VRFW_INPUT_PAD, VRFW.commands.VRFW_INPUT_KEY
  C.DEV = {
    [C.OPEN] = {pad = 0x2, vk = {0x4E}}, [C.UP] = {pad = 0x10, vk = {0x26}}, [C.RIGHT] = {pad = 0x20, vk = {0x27}},
    [C.DOWN] = {pad = 0x40, vk = {0x28}}, [C.LEFT] = {pad = 0x80, vk = {0x25}},
    [C.ENTER] = {pad = 0x4000, vk = {0x0D}}, [C.CANCEL] = {pad = 0x2000, vk = {0x1B}},
    [C.CLICK] = {vk = {0x01 --[[VK_LBUTTON]]}}, [C.ENTER_CLICK] = {pad = 0x4000, vk = {0x0D}},
  }
  local K = {
    BUSY = 2173683199,      -- vrfw_top_bar_busy: a shortcut is in flight (any VM)
    TARGET = 2566540065,
    STEP = 229413441,
    DEFER = 3408963264,
    DIRECT = 1469556327,
    NAV = 1768396853,       -- vrfw_top_bar_nav: exists while the bar navigates (read by a guard when it starts)
    HIDE = 1455983968,
  }
  --- Internal: The parameter that exists while a shortcut is in flight (VRFW.menu.busy reads it).
  TB.BUSY_KEY = K.BUSY
  --- Advanced: The parameter (VRFW.param.get_u32) with the root menu (crc32) the last shortcut was pressed in; none when it cannot be opened again (a game mode's own screen).
  TB.FROM = "vrfw_top_bar_from"
  local TT = {known = false, go = nil, box = nil, item = nil, clear = {}, session = {}}
  local BLOCK_MENUS = {VRFW.name_ids.sub_window}
  local TITLE = "title_menu_2"

  local logger
  local function Log(...)
    if TB.logn >= (TB.DEBUG and 200 or 60) then return end
    --- Internal: count of top-bar log lines written.
    TB.logn = TB.logn + 1
    local p = {}
    for i = 1, select("#", ...) do p[#p + 1] = tostring((select(i, ...))) end
    logger = logger or VRFW.logger.new("EVT top_bar")
    logger.debug(tostring(TB.name) .. " " .. table.concat(p, " "))
  end

  -- A wait of `frames` frames at 60 fps, started now (VRFW.key_repeat.wait).
  local function StartedWait(frames)
    local wait = VRFW.key_repeat.wait(frames)
    wait:start()
    return wait
  end

  -- True once the bar's focus had no key for NAV_IDLE (its wait starts on the first ask after a key).
  local function NavIdle()
    if TB.nav_idle == nil then
      TB.nav_idle = StartedWait(TB.NAV_IDLE)
    end
    return TB.nav_idle:over()
  end

  local function Crc(s)
    local n = tonumber(s)
    if n ~= nil then return n end
    return CRC32(s)
  end

  local function P(k, v)
    if k == nil then return end                       -- a hand-off param no mod declared
    if VRFW.param.has(k) then VRFW.param.clear(k) end
    if v ~= nil then VRFW.param.set(k, v) end
  end

  local function Clear(...)
    for i = 1, select("#", ...) do P((select(i, ...)), nil) end
  end

  local function Take(k)
    return VRFW.param.take(k)
  end

  -- the menu this VM runs, from the script stem the loader gives the patch files ("soccer_top_menu_1.03.98.00")
  local stem = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  if type(stem) == "string" then
    --- Internal: menu stem name the top bar is running in.
    TB.name = stem:gsub("_%d+%.%d+%.%d+[%.%d]*$", "")
  end
  --- Internal: host rules of the top bar read from the menu rules.
  TB.host = {}

  local function Rules(ids, ...)
    for _, id in ipairs(ids) do
      local r = table.pack(VRFW.host.command(id, ...))
      if r[1] ~= nil then return table.unpack(r, 1, r.n) end
    end
    return nil
  end

  local function Nums(s)
    local out = {}
    for n in tostring(s or ""):gmatch("[^,%s]+") do out[#out + 1] = tonumber(n) end
    return out
  end

  local function LoadRules()
    local known, gate, leave, session, dpad, open, rank_centre, standalone, rplate, rnode, rcx, ravoid, open_yield,
      variants, open_hold, active_only, plates = Rules(C.TB_HOST, TB.name or "")
    TB.host = {}
    --- Internal: atlas name of the top-bar plates, or nil.
    TB.plates_atlas = (type(plates) == "string" and plates ~= "") and plates or nil
    local function nz(v) return (type(v) == "number" and v ~= 0) and v or nil end
    --- Internal: rank plate rules (plate, node, centre_x, avoid), each nil when 0.
    TB.rank = {plate = nz(rplate), node = nz(rnode), centre_x = nz(rcx), avoid = nz(ravoid)}
    if known == true then
      TB.host = {gate = gate ~= "" and gate or nil, leave = leave ~= "" and leave or nil, session = session == true,
                 dpad = dpad ~= false, open = open == true, rank_centre = rank_centre == true,
                 standalone = (standalone ~= nil and standalone ~= "") and CRC32(standalone) or nil,
                 open_yield = Nums(open_yield), variants = Nums(variants),
                 open_hold = (type(open_hold) == "number" and open_hold > 0) and open_hold or 0, active_only = active_only == true}
    end
    local oka, act = pcall(funcLuaCommand, C.INPUT_ACTION, "CMD_VRFW_TOPBAR_OPEN")
    if oka and type(act) == "table" and act.declared == 1 then
      TB.open_raw = false
      C.DEV[C.OPEN] = {pad = (type(act.pad_mask) == "number" and act.pad_mask > 0) and act.pad_mask or nil,
                       vk = (type(act.vk) == "number" and act.vk > 0) and {act.vk} or {}}
    else
      TB.open_raw = true
      C.DEV[C.OPEN] = {pad = 0x2, vk = {0x4E}}
    end
    if TB.host.open then
      Log("open button", TB.open_raw and "LS / N read from the devices (no action declares CMD_VRFW_TOPBAR_OPEN)"
        or ("action " .. tostring(act.id) .. ", default pad mask " .. tostring(act.pad_mask) .. " vk " .. tostring(act.vk)))
    end
    local tk, go, box, fitem, clear, sess = Rules(C.TB_TITLE)
    TT.known = tk == true
    TT.go = (tk == true and type(go) == "number" and go ~= 0) and go or nil
    TT.box = (type(box) == "number" and box ~= 0) and box or nil
    TT.item = (type(fitem) == "number" and fitem ~= 0) and fitem or nil
    TT.clear, TT.session = Nums(clear), Nums(sess)
  end

  --- Advanced: True in a menu whose game must not be kept: every shortcut then goes through the title with no save, and the title reads the save again.
  TB.unsaved_exit = false

  --- Advanced: The next title presses title item `item` (crc32) by itself, behind the black screen, as for a shortcut that cannot skip the title. Without a [VRFW.MenuTopBarTitle] the title just opens. Call only from a callback.
  function TB.press_on_title(item)
    P(TT.go, item)
  end

  local function HostFn(name)
    if type(name) ~= "string" then return nil end
    local f = _G[name]
    if f == nil and name:find(".", 1, true) then
      f = _G
      for part in name:gmatch("[^%.]+") do
        if type(f) ~= "table" then return nil end
        f = f[part]   -- an indexed read: a lazy library of the name loads (docs/plans/lua-patch-lazy-load.md)
      end
    end
    return type(f) == "function" and f or nil
  end

  local function ResolveMenu()
    if TB.menu_ok then return end
    local vs = TB.host.variants or {}
    if #vs == 0 then TB.menu_ok = true return end
    local cands = {TB.self_crc}
    for _, v in ipairs(vs) do cands[#cands + 1] = v end
    for _, m in ipairs(cands) do
      if funcLuaMenuCommand(C.EXISTS, m) == true then
        TB.menu, TB.menu_ok = m, true
        if VRFW.top_bar.guard ~= nil and VRFW.top_bar.guard.menus ~= nil then VRFW.top_bar.guard.menu = m end
        Log("menu", m, m == TB.self_crc and "(the script's own)" or "(a variant)")
        return
      end
    end
  end

  TB.refresh_due = true
  --- VRFW.top_bar.changed(): the bar reads its state again at its next check, for a change no layer or menu change shows (a host's gate answer, the hide switch). Call only from OnInit, Step or another callback.
  function VRFW.top_bar.changed()
    TB.refresh_due = true
  end
  TB.CHANGED_EVENT = "VRFW.top_bar.changed"     -- the same news from another menu's script (VRFW.top_bar.hide)


  --   * the VM's own MENU_ACTIVE(menu, b) calls for its menu are recorded as the menu's wish (in the VM only);
  -- a mod's grid under it): its script's menu, the menus its own Lua switches with MENU_ACTIVE (learned: a script
  -- whose stem is not its menu's name, e.g.
  -- menu event of the bar's navigation (payload: on); the guards of the other menus act on it in their next Step
  local NAV_EVENT = "VRFW.top_bar.nav"
  local GD = VRFW.top_bar.guard or {}
  --- Internal: Guard that keeps the menu cursor off while the top bar owns the input.
  VRFW.top_bar.guard = GD
  GD.raw, GD.menu, GD.off, GD.alive, GD.due, GD.beating = GD.raw, nil, false, false, false, false
  -- the menu's own wish (its Lua's last MENU_ACTIVE for itself in this VM; none = active, the state a menu opens in).
  local function Wish(m) return GD.wishes == nil or GD.wishes[m] ~= false end
  local function Targets()
    local out, seen = {}, {}
    local function add(m)
      if m ~= nil and not seen[m] then
        seen[m] = true
        if funcLuaMenuCommand(C.EXISTS, m) == true then out[#out + 1] = m end
      end
    end
    add(GD.menu)
    for m in pairs(GD.menus or {}) do add(m) end
    for m in pairs(GD.learned or {}) do add(m) end
    if #out == 0 and type(TB.name) == "string" then
      local n = TB.name
      for _ = 1, 3 do
        local shorter = n:match("^(.+)_[^_]+$")
        if shorter == nil or not shorter:find("_", 1, true) then break end
        n = shorter
        local m = CRC32(n)
        if funcLuaMenuCommand(C.EXISTS, m) == true then
          out[#out + 1] = m
          GD.learned = GD.learned or {}
          GD.learned[m] = true
          Log("top bar focus: menu of", TB.name, "is", n)
          break
        end
      end
    end
    return out
  end
  --- Internal: Takes the bar's navigation news (menu event VRFW.top_bar.nav): the guard acts on it in its next Step.
  function GD.heard(on)
    GD.alive, GD.due = on == true, true
  end
  --- Internal: Tells every guard that the bar navigates (on) or gave the input back: once per change, never per frame.
  function GD.beat(on)
    on = on == true
    if on == GD.beating then
      return
    end
    GD.beating = on
    if on then
      VRFW.param.set(K.NAV, 1)
    elseif VRFW.param.has(K.NAV) then
      VRFW.param.clear(K.NAV)
    end
    GD.heard(on)                         -- this script's own guard (a sender never gets its own event)
    VRFW.menu_event.emit(NAV_EVENT, on)
  end
  --- Internal: Hides the focus cursors that are on, remembering them for focus_show.
  function GD.focus_hide()
    --- Internal: cursor layers hidden by the guard.
    GD.hidden = {}
    for layer, on in pairs(GD.cursor_on or {}) do
      local okf, act = pcall(GD.raw, C.CTRL_FOCUS_ACTIVE, layer)
      local oki, idx = pcall(GD.raw, C.FOCUS_INDEX, layer)
      if okf and act == true and oki and type(idx) == "number" and on[idx] == true then
        pcall(GD.raw, C.PLAY_ANIME, layer, idx, C.ANIME_FOCUS, 2, C.ANIME_SET_BUTTON)
        pcall(GD.raw, C.ATTACH_TRACE, layer, idx, C.LOCATOR_CURSOR, false)
        GD.hidden[#GD.hidden + 1] = {layer = layer, idx = idx}
        Log("top bar focus: focus look of", TB.name, "hidden", layer, idx)
      end
    end
  end
  --- Internal: Shows again the cursors focus_hide remembered.
  function GD.focus_show()
    local hidden = GD.hidden or {}
    GD.hidden = {}
    for _, h in ipairs(hidden) do
      local oke, exists = pcall(GD.raw, C.LAYER_EXISTS, h.layer)
      local on = GD.cursor_on ~= nil and GD.cursor_on[h.layer] or nil
      if oke and exists == true and on ~= nil and on[h.idx] == true then
        pcall(GD.raw, C.ATTACH_TRACE, h.layer, h.idx, C.LOCATOR_CURSOR, true)
        local okf, act = pcall(GD.raw, C.CTRL_FOCUS_ACTIVE, h.layer)
        local oki, idx = pcall(GD.raw, C.FOCUS_INDEX, h.layer)
        if okf and act == true and oki and idx == h.idx then
          pcall(GD.raw, C.PLAY_ANIME, h.layer, h.idx, C.ANIME_FOCUS, 0, C.ANIME_SET_BUTTON)
        end
        Log("top bar focus: focus look of", TB.name, "restored", h.layer, h.idx)
      end
    end
  end
  local function GuardStep()
    if GD.menu == nil or not GD.due then return end
    GD.due = false
    local alive = GD.alive
    if alive and not GD.off then
      GD.focus_hide()
      GD.off = true
      GD.held = {}
      for _, m in ipairs(Targets()) do
        if Wish(m) then
          GD.raw(C.MENU_ACTIVE, m, false)
          GD.held[#GD.held + 1] = m
        end
      end
      if #GD.held > 0 then Log("top bar focus: input of", TB.name, "suspended (" .. #GD.held .. " menu(s))") end
    elseif not alive and GD.off then
      GD.off = false
      local n = 0
      for _, m in ipairs(GD.held or {}) do
        if Wish(m) and funcLuaMenuCommand(C.EXISTS, m) == true then
          GD.raw(C.MENU_ACTIVE, m, true)
          n = n + 1
        end
      end
      if n > 0 then Log("top bar focus: input of", TB.name, "restored (" .. n .. " menu(s))") end
      GD.held = {}
      GD.focus_show()
    end
  end
  local function Guard()
    if GD.installed or type(TB.name) ~= "string" or TB.name == "?" or TB.name:find("^title") then return end
    --- Internal: true once the guard is installed.
    GD.installed = true
    --- Internal: crc32 of the menu stem the guard protects.
    GD.menu = CRC32(TB.name)
    --- Internal: set of menu crcs the guard covers.
    GD.menus = {[GD.menu] = true}   -- + the host's `variants` (Init, after the rules are read)
    local raw = funcLuaMenuCommand
    --- Internal: the original funcLuaMenuCommand kept by the guard.
    GD.raw = raw
    funcLuaMenuCommand = function(id, ...)
      if id == C.ATTACH_TRACE and select("#", ...) >= 4 then
        local layer, idx, locator, on = ...
        if locator == C.LOCATOR_CURSOR and type(layer) == "number" and type(idx) == "number" then
          GD.cursor_on = GD.cursor_on or {}
          local t = GD.cursor_on[layer]
          if on == true then
            if t == nil then t = {} GD.cursor_on[layer] = t end
            t[idx] = true
          elseif t ~= nil then
            t[idx] = nil
            if next(t) == nil then GD.cursor_on[layer] = nil end
          end
        end
      end
      if id == C.MENU_ACTIVE and select("#", ...) >= 2 then
        local m, b = ...
        if type(m) == "number" then
          -- every menu this VM's Lua switches is one of its menus (learned), with its own wish
          local mine = GD.menus ~= nil and GD.menus[m] == true
          if mine then GD.menu, GD.wish = m, b == true end
          GD.learned = GD.learned or {}
          GD.wishes = GD.wishes or {}
          GD.learned[m], GD.wishes[m] = true, b == true
          if b == true and GD.off then
            local held = false
            for _, x in ipairs(GD.held or {}) do if x == m then held = true break end end
            if not held then GD.held = GD.held or {} GD.held[#GD.held + 1] = m end
            return raw(id, m, false)            -- the bar has the focus: the wish is kept for later
          end
        end
      end
      return raw(id, ...)
    end
    -- the hide switch another menu's script turns (VRFW.top_bar.hide). Both subscriptions are bound to no menu (0): they
    -- last as long as this script's Lua state, whether or not its stem names an open menu object (one that names none
    -- was dropped at the first event sent anywhere, menu-event.md)
    VRFW.menu_event.on(TB.CHANGED_EVENT, 0, "VRFW.top_bar.changed@" .. TB.name, VRFW.top_bar.changed)
    -- the bar's navigation news, and its state when this menu starts while the bar navigates (one read per open)
    VRFW.menu_event.on(NAV_EVENT, 0, "VRFW.top_bar.guard@" .. TB.name, GD.heard)
    if VRFW.param.has(K.NAV) then GD.heard(true) end
    -- Runs the guard after the game's step and passes its answers on (no table per frame); it calls the game only in the
    -- Step after a navigation change (GD.due).
    local function guarded(...)
      local ok, err = pcall(GuardStep)
      if not ok then Log("guard error", err) GD.menu = nil end
      return ...
    end
    VRFW.host.wrap("Step", function(game_step)
      return function(...)
        return guarded(game_step(...))
      end
    end, { id = "VRFW.top_bar.guard_step" })
  end

  -- The bar's own code (010_top_bar_body.lua, VRFW.top_bar_ui): installed in this VM the first time a menu that shows
  -- the bar inits; a menu without the bar never loads it. A missing body is said once, never silently.
  local body
  local function Body()
    if body ~= nil then return body end
    local ui = VRFW.top_bar_ui
    if type(ui) ~= "table" or type(ui.install) ~= "function" then
      if not TB.body_missing then
        --- Internal: true once the missing body was logged in this VM.
        TB.body_missing = true
        VRFW.logger.new("EVT top_bar").warn(tostring(TB.name) .. ": 010_top_bar_body.lua (VRFW.top_bar_ui) is not loaded in this menu: no top bar")
      end
      return nil
    end
    body = ui.install({
      TB = TB, C = C, K = K, TT = TT, Log = Log, P = P, Clear = Clear, Take = Take, Crc = Crc, HostFn = HostFn,
      ResolveMenu = ResolveMenu, NavIdle = NavIdle, StartedWait = StartedWait, L_ICON = L_ICON, L_PLATE = L_PLATE,
      L_BACK = L_BACK, L_DPLATE = L_DPLATE, L_DICON = L_DICON, HEADER = HEADER, NODE_POS = NODE_POS,
      NODE_QUAD = NODE_QUAD, Q = Q, BLOCK_MENUS = BLOCK_MENUS,
    })
    return body
  end

  local function Init()
    --- Internal: counter of top-bar initialisations.
    TB.init_seq = (TB.init_seq or 0) + 1
    pcall(Guard)
    TB.on, TB.shown, TB.sel, TB.hold_wait, TB.co, TB.cur, TB.block = false, false, nil, nil, nil, {}, false
    TB.mouse, TB.px, TB.py, TB.prev = false, nil, nil, {}
    TB.tex_ready, TB.tex_drawn, TB.dbg_open, TB.dbg_steps, TB.dbg_gpos, TB.dbg_ptr = false, false, nil, 0, false, false
    TB.nav, TB.up, TB.release, TB.defer_t = false, nil, nil, 0
    TB.right, TB.rank_log, TB.rank_hide, TB.open_wait, TB.open_long, TB.menu_ok = TB.RIGHT, false, false, nil, false, false
    TB.raised, TB.fading = false, false
    if type(funcLuaMenuCommand) ~= "function" or TB.name == nil or type(CRC32) ~= "function" then return end
    LoadRules()
    if VRFW.param.has(K.DIRECT) then
      VRFW.param.clear(K.DIRECT)
      local okc, last = pcall(funcLuaCommand, C.CARRY, 2)
      if tostring(TB.name):find("^title") then
        Log("direct: the title runs after all (carry:", tostring(okc and last or "?"), ")")
      else
        Log("direct: landed on", TB.name, "(carry:", tostring(okc and last or "?"), ")")
      end
    end
    if TB.name == TITLE then
      local B = Body()
      if B == nil then return end
      TB.on = true
      if VRFW.param.has(K.HIDE) then VRFW.param.clear(K.HIDE) end   -- stale after a reset
      B.WrapStep(B.DeferPoll)
      if VRFW.param.has(K.DEFER) then Log("title: a deferred target is waiting") end
      return
    end
    local n = funcLuaMenuCommand(C.LAYER_NUM, L_ICON)
    if type(n) ~= "number" or n <= 0 then return end
    local B = Body()
    if B == nil then return end
    --- Internal: maximum number of top-bar entries.
    TB.MAX = n
    TB.menu, TB.self_crc = CRC32(TB.name), CRC32(TB.name)
    if VRFW.top_bar.guard ~= nil and VRFW.top_bar.guard.menus ~= nil then
      for _, v in ipairs(TB.host.variants or {}) do VRFW.top_bar.guard.menus[v] = true end
    end
    ResolveMenu()
    local nb = funcLuaMenuCommand(C.LAYER_NUM, L_BACK)
    TB.has_back, TB.back_on = type(nb) == "number" and nb > 0, false
    --- Internal: instances of the back layer (0: the standalone strip).
    TB.back_n = type(nb) == "number" and nb or 0
    if VRFW.param.has(K.BUSY) then VRFW.param.clear(K.BUSY) end -- stale after a reset
    if VRFW.param.has(K.NAV) then VRFW.param.clear(K.NAV) end   -- no focus at a hub's start
    local nd, np = funcLuaMenuCommand(C.LAYER_NUM, L_DICON), funcLuaMenuCommand(C.LAYER_NUM, L_DPLATE)
    --- Internal: true when the menu has the drop-down layers.
    TB.has_drop = type(nd) == "number" and nd > 0 and type(np) == "number" and np > 0
    TB.dsel, TB.dshut, TB.drop_drawn = nil, false, TB.has_drop   -- drawn = hide its quads at the first Draw
    --- Internal: drop-down state, nil when closed.
    TB.drop_out = nil
    --- Internal: top-bar entries loaded from the declarations.
    TB.entries = B.LoadEntries()
    TB.xs, TB.ws = {}, {}
    B.Layout()
    --- Internal: texture of the top-bar plates, or nil.
    TB.plate_tex = nil
    B.LoadAtlases()
    if TB.plates_atlas ~= nil then
      TB.plate_tex = CRC32(TB.plates_atlas)
    else
      for _, e in ipairs(TB.entries) do
        if e.tex_crc ~= nil then TB.plate_tex = e.tex_crc break end
      end
      if TB.plate_tex ~= nil then
        Log("WARN no [VRFW.TopBarStyle] PlatesAtlas declared: the plates are read from the first icon's atlas")
      end
    end
    --- Internal: true when the top bar has at least one entry.
    TB.on = #TB.entries > 0
    local ng = 0
    for _, e in ipairs(TB.entries) do if e.kind == "group" then ng = ng + 1 end end
    Log("init", n, "entries", #TB.entries, "groups", ng, "dropdown layers", tostring(TB.has_drop), "gate", tostring(TB.host.gate), "leave", tostring(TB.host.leave),
      "session", tostring(TB.host.session), "title hand-off", tostring(TT.go ~= nil), "variants",
      #(TB.host.variants or {}), "open_hold", tostring(TB.host.open_hold), "active_only", tostring(TB.host.active_only),
      "plates", tostring(TB.plates_atlas or "first icon"))
    if TB.on and not TB.wrapped then
      B.WrapFocus()
      B.WrapStep(B.Poll)
    end
  end

  --- VRFW.top_bar.screen_actions(list): the screen's own actions, shown centred in the bar before the shortcuts
  --- (docs/framework/top-bar.md §19). Each item: {key = "<id>", icon = "<atlas>:<sprite>", aspect = <w / h>, run = fn}
  --- (run(entry) is called in the screen's VM when the action is picked). Called from the screen's OnInit (the bar
  --- reads it at its Init) or later (the row is laid out again). nil or {} = none.
  function VRFW.top_bar.screen_actions(list)
    TB.own = type(list) == "table" and list or nil
    if TB.name == nil or TB.self_crc == nil or TB.self_crc ~= CRC32(TB.name) then return end
    local B = Body()   -- loaded: self_crc is set only after it
    TB.entries = B.LoadEntries()
    TB.xs, TB.ws = {}, {}
    B.Layout()
    B.LoadAtlases()
    TB.on = #TB.entries > 0
    if TB.on and not TB.wrapped then
      B.WrapFocus()
      B.WrapStep(B.Poll)
    end
    Log("screen actions", TB.own_n, "of", #(TB.own or {}))
  end

  --- VRFW.top_bar.on_leaving(id, fn): fn(entry key) runs once in this VM when a shortcut of the bar leaves the screen
  --- (reset, direct or title path; not a host's own `leave`), with the screen still open, before an entered mode ends
  --- and before the game's save (docs/framework/top-bar.md §20). Same id again replaces it; fn = nil removes it.
  function VRFW.top_bar.on_leaving(id, fn)
    TB.leaving[tostring(id)] = type(fn) == "function" and fn or nil
  end

  local init = OnInit
  if type(init) == "function" then
    OnInit = function(...)
      local r = table.pack(init(...))
      local ok, err = pcall(Init)
      if not ok then Log("init error", err) TB.on = false end
      return table.unpack(r, 1, r.n)
    end
    VRFW.host.record_wrapper(OnInit, init)
  end
  local setup = OnSetupLayer
  if type(setup) == "function" then
    OnSetupLayer = function(a1, a2, ...)
      if a1 == L_ICON or a1 == L_PLATE or a1 == L_BACK or a1 == L_DPLATE or a1 == L_DICON or a1 == L_DLABEL then
        VRFW.host.menu_command(C.VISIBLE, a1, a2, false)
        return
      end
      return setup(a1, a2, ...)
    end
    VRFW.host.record_wrapper(OnSetupLayer, setup)
  end
  local open = OnOpenLayer
  if type(open) == "function" then
    OnOpenLayer = function(a1, a2, ...)
      if a1 == L_ICON or a1 == L_PLATE or a1 == L_BACK or a1 == L_DPLATE or a1 == L_DICON or a1 == L_DLABEL then
        TB.draw_due = true   -- one Draw at the next Step for all opened instances (a Draw each: 3 k commands)
        return
      end
      return open(a1, a2, ...)
    end
    VRFW.host.record_wrapper(OnOpenLayer, open)
  end
  local VH = VRFW.host
  if type(TB.name) == "string" and type(VH) == "table" and type(VH.on) == "function" then
    local function ours(a1) return a1 == L_ICON or a1 == L_PLATE or a1 == L_BACK or a1 == L_DPLATE or a1 == L_DICON or a1 == L_DLABEL end
    -- a bar that goes while it navigates gives every guard its menu back
    pcall(VH.on, TB.name, "FinalizeMenu", {hosted_only = true, id = "VRFW.top_bar_nav_end", phase = "before", create = true, fn = function()
      pcall(GD.beat, false)
    end})
    -- Only the points this script defines (title_main has none of the three): a handler on a missing point never runs,
    -- and the host noted that at every opening of such a menu.
    if type(OnInit) == "function" then pcall(VH.on, TB.name, "OnInit", {hosted_only = true, id = "VRFW.top_bar_init", phase = "around", fn = function(nxt, ...)
      local seq = TB.init_seq
      local r = table.pack(nxt(...))
      if TB.init_seq == seq then
        local ok, err = pcall(Init)
        if not ok then Log("init error", err) TB.on = false end
      end
      return table.unpack(r, 1, r.n)
    end}) end
    if type(OnSetupLayer) == "function" then pcall(VH.on, TB.name, "OnSetupLayer", {hosted_only = true, id = "VRFW.top_bar_setup", phase = "around", fn = function(nxt, a1, a2, ...)
      if ours(a1) then
        VRFW.host.menu_command(C.VISIBLE, a1, a2, false)
        return
      end
      return nxt(a1, a2, ...)
    end}) end
    if type(OnOpenLayer) == "function" then pcall(VH.on, TB.name, "OnOpenLayer", {hosted_only = true, id = "VRFW.top_bar_open", phase = "around", fn = function(nxt, a1, a2, ...)
      if ours(a1) then
        TB.draw_due = true
        return
      end
      return nxt(a1, a2, ...)
    end}) end
  end
end

if VRFW.top_bar.root_state == nil then
  --- Advanced: The next state that opens root menu `menu` (crc32) again, for VRFW.reset.straight: { menu, vs, title_mode } as the
  --- shortcuts declare it (`action.direct`), else the menu alone. Call only from a callback.
  function VRFW.top_bar.root_state(menu)
    menu = VRFW.ids.unsigned(menu)
    local n = VRFW.host.command(VRFW.commands.VRFW_MENU_ENTRY_COUNT, "top_bar")
    for i = 1, type(n) == "number" and n or 0 do
      local e = table.pack(VRFW.host.command(VRFW.commands.VRFW_MENU_ENTRY, "top_bar", i))
      local own, vs, mode = e[21], e[22] == true, e[23]
      if e[24] == true then
        local opens = VRFW.ids.unsigned_or(own, 0) == menu
        for name in tostring(vs and e[8] or ""):gmatch("[^,%s]+") do
          opens = opens or VRFW.ids.unsigned(VRFW.crc32(name)) == menu
        end
        if opens then
          return { menu = not vs and menu or nil, vs = vs, title_mode = type(mode) == "number" and mode >= 0 and mode or nil }
        end
      end
    end
    return { menu = menu }
  end
end

if VRFW.top_bar.step == nil then
  local TARGET, STEP = VRFW.name_ids.vrfw_top_bar_target, VRFW.name_ids.vrfw_top_bar_step
  local function U32(v) return VRFW.ids.unsigned_or(v, v) end
  local function Get(k)
    if not VRFW.param.has(k) then return nil end
    return U32(VRFW.param.get(k))
  end
  local function Clear(k)
    if VRFW.param.has(k) then VRFW.param.clear(k) end
  end
  local step_logger
  local function Log(...)
    local p = {}
    for i = 1, select("#", ...) do p[#p + 1] = tostring((select(i, ...))) end
    step_logger = step_logger or VRFW.logger.new("EVT top_bar step")
    step_logger.debug(table.concat(p, " "))
  end
  --- Internal: Applies a pending top-bar target for this frame; answers whether there was one to apply.
  function VRFW.top_bar.step(step)
    if type(CRC32) ~= "function" then return false end
    local target = Get(TARGET)
    if target == nil then return false end
    local ok, n = pcall(funcLuaCommand, VRFW.commands.VRFW_MENU_ENTRY_COUNT, "top_bar")
    if not ok or type(n) ~= "number" then return false end
    for i = 1, n do
      local key, _t, _i, _k, _v, _o, _c, _m, steps = funcLuaCommand(VRFW.commands.VRFW_MENU_ENTRY, "top_bar", i)
      if key ~= nil and U32(CRC32(key)) == target then
        local list = {}
        for s in tostring(steps or ""):gmatch("[^,%s]+") do list[#list + 1] = s end
        local done = Get(STEP) or 0
        if list[done + 1] ~= step then return false end
        if done + 1 >= #list then
          Clear(TARGET)
          Clear(STEP)
        else
          Clear(STEP)
          VRFW.param.set(STEP, done + 1)
        end
        Log(key, "takes", step, done + 1, "of", #list)
        return true
      end
    end
    return false
  end
end

if VRFW.top_bar.hide == nil then
  --- Internal: Hides or shows the top bar; answers true.
  function VRFW.top_bar.hide(on)
    local HIDE = 1455983968 --[[vrfw_top_bar_hidden]]
    if type(VRFW.top_bar.changed) == "function" then VRFW.top_bar.changed() end
    if VRFW.menu_event ~= nil then VRFW.menu_event.emit("VRFW.top_bar.changed", on == true) end
    if on then
      VRFW.param.set(HIDE, 1)
    elseif VRFW.param.has(HIDE) then
      VRFW.param.clear(HIDE)
    end
    return true
  end
end
