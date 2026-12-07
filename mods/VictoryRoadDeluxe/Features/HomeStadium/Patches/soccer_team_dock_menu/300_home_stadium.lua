if type(VictoryRoadDeluxe) == "table" and type(VictoryRoadDeluxe.HomeStadium) == "table" and type(VictoryRoadDeluxe.HomeStadium.owned) == "function" then
  local H = VictoryRoadDeluxe.HomeStadium
  local K = {
    MENU = VRFW.crc32("soccer_team_dock_menu"),
    LIST = VRFW.crc32("team01_02_list_item"),
    CURSOR = VRFW.crc32("cmn05_01_cursor"),
    FRAME = VRFW.crc32("win05_40_sub_image_frame"), -- (the selector's stadium picture)
    IMG_NODE = VRFW.crc32("_tutorial_img01"), -- (the picture mesh of both frames)
    IMG_SPRITE = VRFW.crc32("tutorial_img01"),
    FRAME_BASE = VRFW.crc32("_tutorial_base01"), -- (the frame's lighter plate, hidden)
    PLATE = VRFW.crc32("home_stadium_sel_plate"), -- (vrfw_mp_plate quads)
    LABEL = VRFW.crc32("home_stadium_sel_label"), -- (vrfw_mp_label texts)
    QUAD_NODE = VRFW.crc32("icon_new01"), -- (the quad's sprite node, 36 px)
    TEXT_NODE = VRFW.crc32("_text_cmd_back01"), -- (the label's text node)
    TEXT_MESHES = {VRFW.name_ids._cmd_back_base01, VRFW.name_ids._cmd_back_base01_add, 1859006685, 3449512431},
    TEXT_HINT = VRFW.crc32("VictoryRoadDeluxe.home_stadium_select_hint"), -- (Accept / Back glyphs)
    SPRITE_WINDOW = {3320993727, 4239622167},    -- home_stadium_ui_window (deep blue)
    SPRITE_PLATE = {3320993727, 567774042},      -- home_stadium_ui_plate (light blue-grey)
    SPRITE_ARROW_L = {3320993727, 1162809077},   -- home_stadium_ui_arrow_l (active blue)
    SPRITE_ARROW_R = {3320993727, 3208655766},   -- home_stadium_ui_arrow_r
    SPRITE_ARROW_L_DIM = {3320993727, 2964931413},
    SPRITE_ARROW_R_DIM = {3320993727, 1869179574},   -- home_stadium_ui_arrow_r_dim (list end: nothing after)
    SPRITE_CHECK = {2587461336, VRFW.name_ids.icon_check01},     -- win05_02 icon_check01
    -- commands
    LAYER_POS = VRFW.commands.SET_LAYER_LOCAL_POS, LAYER_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE, SPRITE = VRFW.commands.SET_SPRITE, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,
    TEXT_SET = VRFW.commands.SET_MENU_TEXT_STRING, TEXT_STYLE = VRFW.commands.TEXT_STYLE, TEXT_WIDTH = VRFW.commands.GET_MENU_TEXT_RECT_SIZE, DRAW_PRIORITY = VRFW.commands.SET_DRAW_PRIORITY, VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    OPEN_LAYER = VRFW.commands.OPEN_LAYER, CLOSE_LAYER = VRFW.commands.CLOSE_LAYER,
    PAD = VRFW.commands.VRFW_INPUT_PAD,           -- CMND_VRFW_INPUT_PAD -> held mask (vr_sigs::input)
    KEY = VRFW.commands.VRFW_INPUT_KEY,           -- CMND_VRFW_INPUT_KEY (vk) -> held
    SE_MOVE = VRFW.name_ids.sy0000, SE_GO = VRFW.crc32("sy0080"), SE_BACK = VRFW.crc32("sy0006"),
    TEXT_ROW = VRFW.crc32("VictoryRoadDeluxe.home_stadium_row"),
    TEXT_HELP = VRFW.crc32("VictoryRoadDeluxe.home_stadium_row_help"),
    TEXT_NONE = VRFW.crc32("VictoryRoadDeluxe.home_stadium_none"),
    MAP_NAME = VRFW.commands.GET_MAP_NAME,      -- CMND_GET_MAP_NAME (map)
    LAYER_OPEN_FRAMES = 300,    -- frames a layer may take to open
    SE_NO = VRFW.crc32("sy0003"),
    SOUND = VRFW.commands.SND_PLAY_SE,
    EXIST_LAYER = VRFW.commands.IS_EXIST_LAYER,    -- CMND_IS_EXIST_LAYER (layer)
    STADIUM_TEXTURE = 1232438844,
    FRAME_PICTURE = 952390423,
    LOG_ONCE = 3,
    MENU_CTRL = VRFW.name_ids.MENU_CTRL,
    MOUSE_LEFT = VRFW.crc32("CMD_VRFW_MOUSE_LEFT"),
    MOUSE_RIGHT = VRFW.crc32("CMD_MOUSE_RIGHT_CLICK"), -- (retail row: right click = Back)
  }
  local S = { owned = nil, set = -1, co = nil, from = nil,
    logs = 0, steps = 0 }

  local function once(...)
    if S.logs < K.LOG_ONCE * 4 then
      S.logs = S.logs + 1
      H.log(...)
    end
  end

  local function wait(test)
    for _ = 1, K.LAYER_OPEN_FRAMES do
      local ok, done = pcall(test)
      if ok and done then return true end
      coroutine.yield()
    end
    return false
  end

  local function is_open(layer)
    local yes = VRFW.host.layers.open(layer, 0)
    return yes == true
  end

  -- the team set on screen: the dock's main-chunk local n5, served by the framework host
  local function shown_set()
    local h = VRFW.host and VRFW.host.hosts and VRFW.host.hosts.soccer_team_dock_menu
    local L = h and h.L
    return L and L.n5
  end

  local function picture(layer, map)
    local has, pic = VRFW.host.command(K.STADIUM_TEXTURE, 2, map)
    if has ~= true then return false end
    VRFW.host.menu_command(K.FRAME_PICTURE, layer, 0, K.IMG_NODE, map, pic, K.IMG_SPRITE)
    return true
  end

  local function foreign_stadium()
    local editor = VRFW.team_editor
    local foreign = type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() or nil
    return foreign ~= nil and (foreign.stadium or 0) or nil
  end

  local L = {
    CX = 518, TOP = 214, PAD = 14, GAP = 14,
    FRAME_IMG = {732, 403},
    FRAME_TOPLEFT = {834, 371},           -- its top-left on screen (layer at position 0)
    HINT_GAP = 6, BOTTOM = 14,
    SEL_H = 60,                           -- the name plate (a plain rect, the picture's width)
    ARROW_W = 40, ARROW_H = 48, ARROW_IN = 26,          -- the arrows, ARROW_IN px inside the plate's ends
    NAME_ROOM = 14,                       -- px kept free between the name and each arrow
    NAME_SCALE = 1, NAME_MIN = 0.7,
    CHECK = 40, CHECK_GAP = 10,
    HINT_H = 40, HINT_SCALE = 0.7,
    NUDGE = 10, PULSE = 0.25, NUDGE_FRAMES = 10,
    QUAD = 36,                            -- the quad object's size
    LABEL_LEFT = -384, LABEL_MID_Y = 144, -- the label's text node in its object (left edge, middle)
    TEXT_BOX_W = 384,
    NAME_STYLE = VRFW.crc32("fs_32_b_cc_2d0_001"), -- (blue, centred: the dock list rows' text)
    PRIORITY = {WINDOW = 667, FRAME = 669, PLATE = 670, OVER = 671},
    GUARD = 8,                            -- frames at 60 fps the window ignores input after opening
    ARROW_HOVER = 1.18, NAME_HOVER = 1.08, HINT_HOVER = 0.76, ARROW_HIT = 10,
  }
  -- quads and texts
  local Q_WINDOW, Q_PLATE, Q_SPARE, Q_ARROW_L, Q_ARROW_R, Q_CHECK = 0, 1, 2, 3, 4, 5   -- Q_SPARE: unused, hidden
  local T_NAME, T_HINT = 0, 1
  local QUADS, TEXTS = 6, 2
  local PRIORITY_OF = {[Q_WINDOW] = L.PRIORITY.WINDOW, [Q_PLATE] = L.PRIORITY.PLATE}
  -- the game pad (vr_sigs::input masks) and the Windows virtual keys
  local PAD = {LEFT = 0x80, RIGHT = 0x20, L1 = 0x400, R1 = 0x800, A = 0x4000, B = 0x2000, BACK = 0x1}
  local VK = {LEFT = 0x25, RIGHT = 0x27, PRIOR = 0x21, NEXT = 0x22, ENTER = 0x0D, ESC = 0x1B, BACKSPACE = 0x08}

  local function text_of(id)
    return VRFW.host.text(id)
  end

  -- the picture's box (left, top, width, height), the plate's centre line, the hint's, the window's height
  local function geometry()
    local iw, ih = L.FRAME_IMG[1], L.FRAME_IMG[2]
    local il, it = L.CX - iw / 2, L.TOP + L.PAD
    local sel_y = it + ih + L.GAP + L.SEL_H / 2
    local hint_y = sel_y + L.SEL_H / 2 + L.HINT_GAP + L.HINT_H / 2
    local h = hint_y + L.HINT_H / 2 + L.BOTTOM - L.TOP
    return il, it, iw, ih, sel_y, hint_y, h, iw + 2 * L.PAD
  end

  local function quad(idx, sprite, x, y, w, h)
    VRFW.host.menu_command(K.LAYER_SCALE, K.PLATE, w / L.QUAD, h / L.QUAD, 1, idx)
    VRFW.host.menu_command(K.SPRITE, K.PLATE, sprite[1], sprite[2], K.QUAD_NODE, 0, idx)
    VRFW.host.menu_command(K.LAYER_POS, K.PLATE, x, -y, 0, idx)
    VRFW.host.menu_command(K.DRAW_PRIORITY, K.PLATE, idx, PRIORITY_OF[idx] or L.PRIORITY.OVER, true)
    VRFW.host.menu_command(K.VISIBLE, K.PLATE, idx, true)
  end

  local function hide_quad(idx)
    VRFW.host.menu_command(K.VISIBLE, K.PLATE, idx, false)
  end

  local function label(idx, s, cx, y, scale, room, min, style)
    for _, m in ipairs(K.TEXT_MESHES) do VRFW.host.menu_command(K.MESH_VISIBLE, K.LABEL, m, false, idx) end
    if style ~= nil then VRFW.host.menu_command(K.TEXT_STYLE, K.LABEL, idx, K.TEXT_NODE, style) end
    VRFW.host.menu_command(K.LAYER_SCALE, K.LABEL, 1, 1, 1, idx)
    VRFW.host.menu_command(K.TEXT_SET, K.LABEL, K.TEXT_NODE, s, idx)
    local w = VRFW.host.menu_command(K.TEXT_WIDTH, K.LABEL, idx, K.TEXT_NODE)
    w = (type(w) == "number" and w > 0) and w or 16 * #s
    if room ~= nil and w * scale > room then scale = math.max(min or scale, room / w) end
    VRFW.host.menu_command(K.LAYER_SCALE, K.LABEL, scale, scale, 1, idx)
    local left
    if style ~= nil then
      left = cx - (L.LABEL_LEFT + L.TEXT_BOX_W / 2) * scale      -- the rectangle's centre on cx
    else
      left = cx - w * scale / 2 - L.LABEL_LEFT * scale           -- a left-aligned text: its measured width
    end
    VRFW.host.menu_command(K.LAYER_POS, K.LABEL, left, -y - L.LABEL_MID_Y * scale, 0, idx)
    VRFW.host.menu_command(K.VISIBLE, K.LABEL, idx, s ~= "")
    return w * scale
  end

  local function frame_position(il, it)
    S.frame = {x = il - L.FRAME_TOPLEFT[1], y = -(it - L.FRAME_TOPLEFT[2])}
  end

  local function place_frame()
    local f = S.frame
    if f == nil then return end
    VRFW.host.menu_command(K.LAYER_SCALE, K.FRAME, 1, 1, 1, 0)
    VRFW.host.menu_command(K.LAYER_POS, K.FRAME, f.x, f.y, 0, 0)
    VRFW.host.menu_command(K.MESH_VISIBLE, K.FRAME, K.FRAME_BASE, false, 0)
    VRFW.host.menu_command(K.DRAW_PRIORITY, K.FRAME, 0, L.PRIORITY.FRAME, true)
  end

  local function check_input(cmd)
    return VRFW.input_news.down(cmd, K.MENU_CTRL)
  end

  local function hint_parts(s)
    if S.hint_text == s then return S.hint_w1, S.hint_w2 end
    local a, b = s:match("^(.-%S)%s%s+(%S.*)$")
    local function width(t)
      if t == nil then return nil end
      VRFW.host.menu_command(K.TEXT_SET, K.LABEL, K.TEXT_NODE, t, T_HINT)
      local w = VRFW.host.menu_command(K.TEXT_WIDTH, K.LABEL, T_HINT, K.TEXT_NODE)
      return (type(w) == "number" and w > 0) and w or nil
    end
    S.hint_text, S.hint_w1, S.hint_w2 = s, width(a), width(b)
    return S.hint_w1, S.hint_w2
  end

  local function draw(rows, i, current, look_only)
    local il, it, iw, ih, sel_y, hint_y, h, ww = geometry()
    local hot, P = S.hot, S.ptr
    local st = rows[i]
    quad(Q_WINDOW, K.SPRITE_WINDOW, L.CX, L.TOP + h / 2, ww, h)
    quad(Q_PLATE, K.SPRITE_PLATE, L.CX, sel_y, iw, L.SEL_H)
    local ax = iw / 2 - L.ARROW_IN - L.ARROW_W / 2
    S.arrows = {y = sel_y, [Q_ARROW_L] = L.CX - ax, [Q_ARROW_R] = L.CX + ax}
    local gl = hot == "left" and L.ARROW_HOVER or 1
    local gr = hot == "right" and L.ARROW_HOVER or 1
    quad(Q_ARROW_L, i > 1 and K.SPRITE_ARROW_L or K.SPRITE_ARROW_L_DIM, L.CX - ax, sel_y, L.ARROW_W * gl, L.ARROW_H * gl)
    quad(Q_ARROW_R, i < #rows and K.SPRITE_ARROW_R or K.SPRITE_ARROW_R_DIM, L.CX + ax, sel_y, L.ARROW_W * gr,
      L.ARROW_H * gr)
    local hint = text_of(K.TEXT_HINT)
    local w1, w2 = hint_parts(hint)
    local hs = (hot == "guide_ok" or hot == "guide_back") and L.HINT_HOVER or L.HINT_SCALE
    local hw = label(T_HINT, hint, L.CX, hint_y, hs)
    local room = 2 * (ax - L.ARROW_W / 2 - L.NAME_ROOM)
    local mark = st.map == current
    local cx = L.CX
    if mark then
      room = room - L.CHECK - L.CHECK_GAP
      cx = L.CX + (L.CHECK + L.CHECK_GAP) / 2
    end
    local ns = hot == "accept" and L.NAME_HOVER or 1
    local w = label(T_NAME, st.name, cx, sel_y, L.NAME_SCALE * ns, room * ns, L.NAME_MIN * ns, L.NAME_STYLE)
    if mark then
      quad(Q_CHECK, K.SPRITE_CHECK, cx - math.min(w, room) / 2 - L.CHECK_GAP - L.CHECK / 2, sel_y, L.CHECK, L.CHECK)
    else
      hide_quad(Q_CHECK)
    end
    if P ~= nil then
      P.begin()
      P.rect(il, it, iw, ih, "accept")
      P.box(L.CX, sel_y, iw / 2, L.SEL_H / 2, "accept")
      local aw, ah = L.ARROW_W / 2 + L.ARROW_HIT, L.SEL_H / 2
      if i > 1 then P.box(L.CX - ax, sel_y, aw, ah, "left") end
      if i < #rows then P.box(L.CX + ax, sel_y, aw, ah, "right") end
      local left, top = L.CX - hw / 2, hint_y - L.HINT_H / 2
      if w1 ~= nil and w2 ~= nil then
        -- the split in the middle of the gap between the two guides (hw / hs = the whole line's width at scale 1)
        local split = left + (w1 + (hw / hs - w1 - w2) / 2) * hs
        P.rect(left, top, split - left, L.HINT_H, "guide_ok")
        P.rect(split, top, left + hw - split, L.HINT_H, "guide_back")
      else
        P.rect(left, top, hw, L.HINT_H, "guide_ok")
      end
    end
    if look_only then
      hide_quad(Q_SPARE)
      return
    end
    local ok = false
    if is_open(K.FRAME) then
      place_frame()
      ok = st.map ~= 0 and picture(K.FRAME, st.map) == true
      VRFW.host.menu_command(K.VISIBLE, K.FRAME, 0, ok)
    end
    hide_quad(Q_SPARE)
  end

  local function nudge_start(dir)
    S.nudge = {q = dir < 0 and Q_ARROW_L or Q_ARROW_R, dir = dir, t = 0}
  end

  local function nudge_step()
    local n, a = S.nudge, S.arrows
    if n == nil or a == nil then return end
    n.t = n.t + 1
    local k = n.t < L.NUDGE_FRAMES and math.sin(math.pi * n.t / L.NUDGE_FRAMES) or 0
    local s = (S.hot == (n.q == Q_ARROW_L and "left" or "right") and L.ARROW_HOVER or 1) + L.PULSE * k
    VRFW.host.menu_command(K.LAYER_SCALE, K.PLATE, L.ARROW_W * s / L.QUAD, L.ARROW_H * s / L.QUAD, 1, n.q)
    VRFW.host.menu_command(K.LAYER_POS, K.PLATE, a[n.q] + n.dir * L.NUDGE * k, -a.y, 0, n.q)
    if k == 0 then S.nudge = nil end
  end

  local function open_layers(on)
    for i = 0, QUADS - 1 do
      if on then VRFW.host.menu_command(K.OPEN_LAYER, K.PLATE, i) else VRFW.host.menu_command(K.CLOSE_LAYER, K.PLATE, i) end
    end
    for i = 0, TEXTS - 1 do
      if on then VRFW.host.menu_command(K.OPEN_LAYER, K.LABEL, i) else VRFW.host.menu_command(K.CLOSE_LAYER, K.LABEL, i) end
    end
    if on then VRFW.host.menu_command(K.OPEN_LAYER, K.FRAME, 0) else VRFW.host.menu_command(K.CLOSE_LAYER, K.FRAME, 0) end
  end

  -- the pad and the keys held this frame
  local function buttons()
    local held = VRFW.host.command(K.PAD)
    held = (type(held) == "number" and held >= 0) and held or 0
    local function pad(m) return math.floor(held / m) % 2 == 1 end
    local function key(vk)
      local v = VRFW.host.command(K.KEY, vk)
      return v == true
    end
    return {
      left = pad(PAD.LEFT) or key(VK.LEFT), right = pad(PAD.RIGHT) or key(VK.RIGHT),
      l1 = pad(PAD.L1) or key(VK.PRIOR), r1 = pad(PAD.R1) or key(VK.NEXT),
      ok = pad(PAD.A) or key(VK.ENTER),
      back = pad(PAD.B) or pad(PAD.BACK) or key(VK.ESC) or key(VK.BACKSPACE) or check_input(K.MOUSE_RIGHT),
      mouse = check_input(K.MOUSE_LEFT),
    }
  end

  local function dock_cursor(a1, on)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, K.CURSOR, 0, on, K.MENU)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, K.CURSOR, 0, on)
  end

  local function pick(a1)
    local set = shown_set()
    local function back()
      open_layers(false)
      dock_cursor(a1, true)
      VRFW.menu_input.set(K.MENU, true)
      funcLuaMenuCommand(VRFW.commands.SET_ENABLE_CTRL_FOCUS, a1, true)
    end
    if foreign_stadium() ~= nil then
      H.log("dock: the team on screen is not one of the player's: its own stadium stays")
      VRFW.host.command(K.SOUND, K.SE_NO)
      back()
      return
    end
    if type(set) ~= "number" or set < 0 then
      H.log("dock: no team on screen")
      VRFW.host.command(K.SOUND, K.SE_NO)
      back()
      return
    end
    local current = H.get(set)
    local rows, sel = { { map = 0, name = text_of(K.TEXT_NONE) } }, 1
    for _, st in ipairs(H.owned()) do
      rows[#rows + 1] = st
      if st.map == current then sel = #rows end
    end
    S.set = set
    H.log("team", set, "selector:", #rows - 1, "owned stadium(s), current", string.format("0x%08X", current))
    VRFW.menu_input.set(K.MENU, false)
    dock_cursor(a1, false)
    open_layers(true)
    wait(function() return is_open(K.FRAME) end)
    local il, it = geometry()
    frame_position(il, it)
    VRFW.host.command(K.SOUND, K.SE_GO)
    S.hot, S.ptr = nil, type(VRFW.pointer.new) == "function" and VRFW.pointer.new() or nil
    if S.ptr ~= nil then S.ptr.reset() end
    local P = S.ptr
    draw(rows, sel, current)
    local function move(step)
      if sel + step < 1 or sel + step > #rows then return false end
      sel = sel + step
      VRFW.host.command(K.SOUND, K.SE_MOVE)
      draw(rows, sel, current)
      nudge_start(step)
      return true
    end
    local function accept()
      local map = rows[sel].map
      if H.set(set, map) then
        VRFW.host.command(K.SOUND, K.SE_GO)
        H.log("team", set, "home stadium", string.format("0x%08X", map))
      else
        VRFW.host.command(K.SOUND, K.SE_NO)
      end
    end
    local prev = {left = true, right = true, l1 = true, r1 = true, ok = true, back = true}
    local guard, beat = VRFW.key_repeat.wait(L.GUARD), VRFW.key_repeat.new()   -- real time, any frame rate
    S.nudge = nil
    while true do
      coroutine.yield()
      nudge_step()
      local b = buttons()
      local p = prev
      local function edge(k) return b[k] and not p[k] end
      prev = b
      local ev = P ~= nil and P.poll() or {}
      local owned = P ~= nil and P.owns()
      if ev.changed then
        S.hot = ev.hot
        draw(rows, sel, current, true)
        if ev.hot ~= nil and ev.moved and guard:over() then VRFW.host.command(K.SOUND, K.SE_MOVE) end
      end
      guard:start()
      if not guard:over() then
        -- the opening input is ignored
      elseif edge("back") then
        VRFW.host.command(K.SOUND, K.SE_BACK)
        break
      elseif ev.click == "accept" or ev.click == "guide_ok" then
        accept()
        break
      elseif ev.click == "guide_back" then
        VRFW.host.command(K.SOUND, K.SE_BACK)
        break
      elseif ev.click == "left" or ev.click == "right" then
        move(ev.click == "left" and -1 or 1)
      elseif ev.wheel ~= nil then
        move(ev.wheel)
      elseif edge("ok") and not owned then
        accept()
        break
      else
        local dir = (b.left and -1) or (b.right and 1) or nil
        local step = beat:beat(dir, true) ~= nil and dir or nil   -- real-time repeat (VRFW.key_repeat)
        if dir == nil then
          step = (edge("l1") and -1) or (edge("r1") and 1) or nil
        end
        if step ~= nil and move(step) and P ~= nil then
          P.key_step()             -- the keys lead again: the hover look goes
          if S.hot ~= nil then
            S.hot = nil
            draw(rows, sel, current, true)
          end
        end
      end
    end
    S.ptr, S.hot = nil, nil
    S.nudge = nil
    open_layers(false)
    wait(function()
      local b = buttons()
      return not (b.back or b.ok or b.mouse)
    end)
    coroutine.yield()
    back()
  end

  -- the selector starts in a coroutine of this file (button decide, OnEnter, OnDecideFocus), one at a time
  local function start(a1, why)
    if S.co ~= nil then return true end
    H.log("dock: selector requested by", why)
    S.from = a1
    S.co = coroutine.create(function() pick(a1) end)
    return true
  end

  -- The «Estadio local» block above FORMACIÓN (Menus/home_stadium_block.toml, owner 2026-12-06): Basic QOL's dock panel
  -- places it (a twin of the FORMACIÓN box, as wide as FORMACIÓN and CONF. DE EQUIPO together: owner 2026-12-06);
  -- this file writes its title and the team's stadium on events only (its open, a team switch, the selector closing)
  -- and opens the selector on Enter.
  local B = {
    LAYER = VRFW.crc32("home_stadium_dock_button"),
    FORMATION = VRFW.crc32("team00_12_formation_style"),
    TITLE_ATLAS = VRFW.crc32("#/menu/107_vs/vs01/vs01_21/<LG>/vs01_21.g4tx"),   -- the VS screen's stadium title
    TITLE = VRFW.crc32("victoryroaddeluxe_gtxt_home_stadium01"),   -- gtxt_stadium01 re-centred on a 480x72 canvas (Images/home_stadium_title)
    TITLE_SLOT = VRFW.crc32("gtxt_formation01"),     -- the copied box's title slot
    NAME_NODE = VRFW.crc32("_text_formation01"),     -- its gold text
    BOX = VRFW.crc32("_base_formation01"),
    BOX_BLANK = VRFW.crc32("_base_formation_blank_stop01"),
    SETTINGS = VRFW.crc32("team00_14_build_type_icon"), -- CONF. DE EQUIPO: the block reaches its box's right edge
  }

  -- True while Basic QOL's dock panel can place the block (else the dock list row stays).
  local function block_placed()
    return type(BasicQOL) == "table" and type(BasicQOL.add_dock_button) == "function"
  end

  -- opening: called from the block's own OnOpenLayer, where IS_OPEN_LAYER still answers false for it
  local function dress_block(why, opening)
    if not opening and not is_open(B.LAYER) then return end
    VRFW.host.menu_command(K.MESH_VISIBLE, B.LAYER, B.BOX, true, 0)
    VRFW.host.menu_command(K.MESH_VISIBLE, B.LAYER, B.BOX_BLANK, false, 0)
    VRFW.host.menu_command(K.SPRITE, B.LAYER, B.TITLE_ATLAS, B.TITLE, B.TITLE_SLOT, 0, 0)
    local set = shown_set()
    if type(set) ~= "number" then return end
    local map = foreign_stadium() or H.get(set)
    local name = nil
    if map ~= 0 then
      local n = VRFW.host.command(K.MAP_NAME, map)
      name = type(n) == "string" and n or nil
    end
    VRFW.host.menu_command(K.TEXT_SET, B.LAYER, B.NAME_NODE, name or text_of(K.TEXT_NONE) or "", 0)
    once("dock: block team", set, "stadium", string.format("0x%08X", map), "(" .. tostring(why) .. ")")
  end

  local function tick()
    if S.co == nil then return end
    local ok, err = coroutine.resume(S.co)
    if not ok then
      H.log("dock: selector error", tostring(err))
      pcall(open_layers, false)
      pcall(dock_cursor, S.from, true)
      VRFW.menu_input.set(K.MENU, true)
      VRFW.host.menu_command(VRFW.commands.SET_ENABLE_CTRL_FOCUS, S.from, true)
    end
    if not ok or coroutine.status(S.co) == "dead" then
      S.co = nil
      pcall(dress_block, "selector closed")
    end
  end

  -- Without Basic QOL «Home stadium» is a full row of the dock list, declared on the framework's dock rows
  -- (docs/framework/team-dock.md); with it the block above FORMACIÓN takes its place.
  if type(VRFW.team_dock) == "table" and type(VRFW.team_dock.half_rows) == "table" then
    VRFW.team_dock.half_rows.add({
      id = "VictoryRoadDeluxe.home_stadium",
      place = "end",
      cells = { { value = "home_stadium", name = K.TEXT_ROW, help = K.TEXT_HELP } },
      when = function() return not block_placed() end,
      decide = function() start(K.LIST, "the list row") end,
    })
  else
    H.log("dock: VRFW.team_dock.half_rows is missing: no home stadium row")
  end

  if VRFW.host ~= nil then
    local STEM = "soccer_team_dock_menu"
    VRFW.host.on(STEM, "OnInit", { id = "VictoryRoadDeluxe.home_stadium_block", phase = "after", fn = function()
      if block_placed() then
        BasicQOL.add_dock_button({
          id = "VictoryRoadDeluxe.home_stadium", layer = B.LAYER, help = K.TEXT_HELP, twin = B.FORMATION,
          span = B.SETTINGS,
        })
      end
    end })
    VRFW.host.on(STEM, "OnOpenLayer", { id = "VictoryRoadDeluxe.home_stadium_block_open", phase = "after",
      fn = function(_, layer)
        if layer == B.LAYER then pcall(dress_block, "open", true) end
      end })
    VRFW.host.on(STEM, "UpdateTeamDockNo", { id = "VictoryRoadDeluxe.home_stadium_block_team", phase = "after",
      fn = function() pcall(dress_block, "team switch") end })
    VRFW.host.on(STEM, "OnEnter", { id = "VictoryRoadDeluxe.home_stadium_block_enter", phase = "around",
      fn = function(nxt, layer, ...)
        if layer == B.LAYER then return start(B.LAYER, "the block") and 1 end
        return nxt(layer, ...)
      end })
    VRFW.host.on(STEM, "OnDecideFocus", { id = "VictoryRoadDeluxe.home_stadium_block_decide", phase = "around",
      fn = function(nxt, layer, ...)
        if layer == B.LAYER then start(B.LAYER, "the block (pointer)") return end
        return nxt(layer, ...)
      end })
  end

  local installed = false
  local function install(why)
    if installed then return end
    installed = true
    -- VRFW.host.chain records the wrapper (VRFW.host.record_wrapper): the host then knows its Step dispatcher still runs
    -- under it. A wrapper set with rawset read as a replacement, so the host hooked Step again over it and every frame's
    -- Step went through the dispatcher twice (loader.log 2026-11-24: «Step: the function the host hooked again calls the
    -- host's dispatcher»).
    -- frame-calls: steps the stadium selector coroutine only while one runs (S.co, made by the row or a decide); idle
    -- frames call nothing; an arrow press nudges its arrow once over NUDGE_FRAMES (event-driven, no idle pulse)
    local ok, missing = VRFW.host.chain("Step", function(prev)
      return function(...)
        local r = table.pack(prev(...))
        pcall(tick)
        return table.unpack(r, 1, r.n)
      end
    end)
    if not ok then
      H.log("dock: no Step to wrap (" .. tostring(why) .. ", " .. tostring(missing) .. "): the selector cannot run")
      return
    end
    H.log("dock: Step wrapped (" .. tostring(why) .. ")")
  end

  if VRFW.host ~= nil then
    VRFW.host.on("soccer_team_dock_menu", "@edit", { id = "VictoryRoadDeluxe.home_stadium_dock_install", fn = function() install("host") end })
  end
end
