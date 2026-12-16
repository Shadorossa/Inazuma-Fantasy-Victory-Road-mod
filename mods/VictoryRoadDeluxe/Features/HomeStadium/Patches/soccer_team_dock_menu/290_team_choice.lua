-- The window in which a team of «Plantilla de equipo» picks one of the things it has (its home stadium, its ball): a
-- picture, its name between two arrows and the button guide. Each choice gives its rows, its picture and where it is
-- saved; this file draws the window and runs its keys, pad and pointer. Its layers: Menus/home_stadium_picker.toml.
if type(VictoryRoadDeluxe) == "table" and VRFW.host ~= nil then
  --- The window of a team's choices (C.start).
  VictoryRoadDeluxe.TeamChoice = VictoryRoadDeluxe.TeamChoice or {}
  local C = VictoryRoadDeluxe.TeamChoice
  local ATLAS = VRFW.crc32("#/menu/220_img/home_stadium_ui/home_stadium_ui.g4tx")
  local K = {
    MENU = VRFW.crc32("soccer_team_dock_menu"),
    CURSOR = VRFW.crc32("cmn05_01_cursor"),
    PLATE = VRFW.crc32("home_stadium_sel_plate"), -- (vrfw_mp_plate quads)
    LABEL = VRFW.crc32("home_stadium_sel_label"), -- (vrfw_mp_label texts)
    QUAD_NODE = VRFW.crc32("icon_new01"), -- (the quad's sprite node, 36 px)
    TEXT_NODE = VRFW.crc32("_text_cmd_back01"), -- (the label's text node)
    TEXT_MESHES = {VRFW.name_ids._cmd_back_base01, VRFW.name_ids._cmd_back_base01_add, VRFW.name_ids._btn_bar01, VRFW.name_ids._btn_bar_base01},
    TEXT_HINT = VRFW.crc32("VictoryRoadDeluxe.home_stadium_select_hint"), -- (Accept / Back glyphs)
    SPRITE_WINDOW = {ATLAS, VRFW.name_ids.home_stadium_ui_window},    -- deep blue
    SPRITE_PLATE = {ATLAS, VRFW.name_ids.home_stadium_ui_plate},      -- light blue-grey
    SPRITE_ARROW_L = {ATLAS, VRFW.name_ids.home_stadium_ui_arrow_l},   -- active blue
    SPRITE_ARROW_R = {ATLAS, VRFW.name_ids.home_stadium_ui_arrow_r},
    SPRITE_ARROW_L_DIM = {ATLAS, VRFW.name_ids.home_stadium_ui_arrow_l_dim},
    SPRITE_ARROW_R_DIM = {ATLAS, VRFW.name_ids.home_stadium_ui_arrow_r_dim},   -- list end: nothing after
    SPRITE_CHECK = {VRFW.crc32("#/menu/10_win/win05/win05_02/win05_02.g4tx"), VRFW.name_ids.icon_check01},
    -- commands
    LAYER_POS = VRFW.commands.SET_LAYER_LOCAL_POS, LAYER_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE, SPRITE = VRFW.commands.SET_SPRITE, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,
    TEXT_SET = VRFW.commands.SET_MENU_TEXT_STRING, TEXT_STYLE = VRFW.commands.TEXT_STYLE, TEXT_WIDTH = VRFW.commands.GET_MENU_TEXT_RECT_SIZE, DRAW_PRIORITY = VRFW.commands.SET_DRAW_PRIORITY, VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    OPEN_LAYER = VRFW.commands.OPEN_LAYER, CLOSE_LAYER = VRFW.commands.CLOSE_LAYER,
    PAD = VRFW.commands.VRFW_INPUT_PAD,           -- CMND_VRFW_INPUT_PAD -> held mask (vr_sigs::input)
    KEY = VRFW.commands.VRFW_INPUT_KEY,           -- CMND_VRFW_INPUT_KEY (vk) -> held
    SE_MOVE = VRFW.name_ids.sy0000, SE_GO = VRFW.crc32("sy0080"), SE_BACK = VRFW.crc32("sy0006"),
    LAYER_OPEN_FRAMES = 300,    -- frames a layer may take to open
    SE_NO = VRFW.crc32("sy0003"),
    SOUND = VRFW.commands.SND_PLAY_SE,
    MENU_CTRL = VRFW.name_ids.MENU_CTRL,
    MOUSE_LEFT = VRFW.crc32("CMD_VRFW_MOUSE_LEFT"),
    MOUSE_RIGHT = VRFW.crc32("CMD_MOUSE_RIGHT_CLICK"), -- (retail row: right click = Back)
  }
  local S = { co = nil, from = nil, spec = nil }

  local function wait(test)
    for _ = 1, K.LAYER_OPEN_FRAMES do
      local ok, done = pcall(test)
      if ok and done then return true end
      coroutine.yield()
    end
    return false
  end

  --- Whether layer `layer` is open.
  function C.is_open(layer)
    return VRFW.host.layers.open(layer, 0) == true
  end

  --- The team set on screen: the dock's main-chunk local n5, served by the framework host.
  function C.shown_set()
    return VRFW.host.local_value("soccer_team_dock_menu", "n5")
  end

  --- The team on screen when it is not one of the player's (the team editor's); nil for his own.
  function C.foreign_team()
    local editor = VRFW.team_editor
    return type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() or nil
  end

  local L = {
    CX = 518, TOP = 214, PAD = 14, GAP = 14,
    PICTURE = {732, 403},
    HINT_GAP = 6, BOTTOM = 14,
    SEL_H = 60,                           -- the name plate (a plain rect, the picture's width)
    ARROW_W = 40, ARROW_H = 48, ARROW_IN = 26,          -- the arrows, ARROW_IN px inside the plate's ends
    NAME_ROOM = 14,                       -- px kept free between the name and each arrow
    NAME_SCALE = 1, NAME_MIN = 0.7,
    CHECK = 40, CHECK_GAP = 10,
    HINT_H = 40, HINT_SCALE = 0.7,
    NOTE_H = 34, NOTE_SCALE = 0.6, NOTE_MIN = 0.4,   -- the line under the plate when there is nothing else to pick
    NUDGE = 10, PULSE = 0.25, NUDGE_FRAMES = 10,
    QUAD = 36,                            -- the quad object's size
    LABEL_LEFT = -384, LABEL_MID_Y = 144, -- the label's text node in its object (left edge, middle)
    TEXT_BOX_W = 384,
    NAME_STYLE = VRFW.crc32("fs_32_b_cc_2d0_001"), -- (blue, centred: the dock list rows' text)
    PRIORITY = {WINDOW = 667, PICTURE = 669, PLATE = 670, OVER = 671},
    GUARD = 8,                            -- frames at 60 fps the window ignores input after opening
    ARROW_HOVER = 1.18, NAME_HOVER = 1.08, HINT_HOVER = 0.76, ARROW_HIT = 10,
  }
  -- quads and texts
  local Q_WINDOW, Q_PLATE, Q_PICTURE, Q_ARROW_L, Q_ARROW_R, Q_CHECK = 0, 1, 2, 3, 4, 5   -- Q_PICTURE: a picture that is a sprite
  local T_NAME, T_HINT, T_NOTE = 0, 1, 2
  local QUADS, TEXTS = 6, 3
  local PRIORITY_OF = {[Q_WINDOW] = L.PRIORITY.WINDOW, [Q_PLATE] = L.PRIORITY.PLATE, [Q_PICTURE] = L.PRIORITY.PICTURE}
  -- the game pad (vr_sigs::input masks) and the Windows virtual keys
  local PAD = {LEFT = 0x80, RIGHT = 0x20, L1 = 0x400, R1 = 0x800, A = 0x4000, B = 0x2000, BACK = 0x1}
  local VK = {LEFT = 0x25, RIGHT = 0x27, PRIOR = 0x21, NEXT = 0x22, ENTER = 0x0D, ESC = 0x1B, BACKSPACE = 0x08}

  local function text_of(id)
    return VRFW.host.text(id)
  end

  -- the picture's box (left, top, width, height), the plate's centre line, the hint's, the window's height, its width
  -- and the centre line of the note under the plate (`note`: the window shows one)
  local function geometry(note)
    local iw, ih = L.PICTURE[1], L.PICTURE[2]
    local il, it = L.CX - iw / 2, L.TOP + L.PAD
    local sel_y = it + ih + L.GAP + L.SEL_H / 2
    local note_y = sel_y + L.SEL_H / 2 + L.HINT_GAP + L.NOTE_H / 2
    local hint_y = (note and note_y + L.NOTE_H / 2 or sel_y + L.SEL_H / 2) + L.HINT_GAP + L.HINT_H / 2
    local h = hint_y + L.HINT_H / 2 + L.BOTTOM - L.TOP
    return il, it, iw, ih, sel_y, hint_y, h, iw + 2 * L.PAD, note_y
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
    local spec = S.spec
    -- one row only: the arrows are off and a line under the plate says why (spec.alone)
    local note = #rows == 1 and spec.alone ~= nil and text_of(spec.alone) or ""
    local il, it, iw, ih, sel_y, hint_y, h, ww, note_y = geometry(note ~= "")
    local hot, P = S.hot, S.ptr
    local st = rows[i]
    quad(Q_WINDOW, K.SPRITE_WINDOW, L.CX, L.TOP + h / 2, ww, h)
    quad(Q_PLATE, K.SPRITE_PLATE, L.CX, sel_y, iw, L.SEL_H)
    label(T_NOTE, note, L.CX, note_y, L.NOTE_SCALE, iw - 2 * L.PAD, L.NOTE_MIN)
    local ax = iw / 2 - L.ARROW_IN - L.ARROW_W / 2
    S.arrows = {y = sel_y, [Q_ARROW_L] = L.CX - ax, [Q_ARROW_R] = L.CX + ax}
    local gl = hot == "left" and i > 1 and L.ARROW_HOVER or 1
    local gr = hot == "right" and i < #rows and L.ARROW_HOVER or 1
    quad(Q_ARROW_L, i > 1 and K.SPRITE_ARROW_L or K.SPRITE_ARROW_L_DIM, L.CX - ax, sel_y, L.ARROW_W * gl, L.ARROW_H * gl)
    quad(Q_ARROW_R, i < #rows and K.SPRITE_ARROW_R or K.SPRITE_ARROW_R_DIM, L.CX + ax, sel_y, L.ARROW_W * gr,
      L.ARROW_H * gr)
    local hint = text_of(K.TEXT_HINT)
    local w1, w2 = hint_parts(hint)
    local hs = (hot == "guide_ok" or hot == "guide_back") and L.HINT_HOVER or L.HINT_SCALE
    local hw = label(T_HINT, hint, L.CX, hint_y, hs)
    local room = 2 * (ax - L.ARROW_W / 2 - L.NAME_ROOM)
    local mark = st.value == current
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
      -- an arrow that is off still answers a click: «nothing that way» (move)
      local aw, ah = L.ARROW_W / 2 + L.ARROW_HIT, L.SEL_H / 2
      P.box(L.CX - ax, sel_y, aw, ah, "left")
      P.box(L.CX + ax, sel_y, aw, ah, "right")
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
    if look_only then return end
    local sprite = spec.picture.draw({ x = il, y = it, w = iw, h = ih }, st, L.PRIORITY.PICTURE)
    if sprite ~= nil then
      quad(Q_PICTURE, sprite[1], il + iw / 2, it + ih / 2, sprite[2], sprite[2])
    else
      hide_quad(Q_PICTURE)
    end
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
    VRFW.host.menu_command(on and K.OPEN_LAYER or K.CLOSE_LAYER, S.spec.picture.layer, 0)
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
    local spec = S.spec
    local set = C.shown_set()
    local function back()
      open_layers(false)
      dock_cursor(a1, true)
      VRFW.menu_input.set(K.MENU, true)
      funcLuaMenuCommand(VRFW.commands.SET_ENABLE_CTRL_FOCUS, a1, true)
    end
    local foreign = C.foreign_team() ~= nil
    if foreign or type(set) ~= "number" or set < 0 then
      spec.log("dock:", foreign and "the team on screen is not one of the player's: nothing to choose" or "no team on screen")
      VRFW.host.command(K.SOUND, K.SE_NO)
      back()
      return
    end
    local rows, current = spec.rows(set)
    local sel = 1
    for i, row in ipairs(rows) do
      if row.value == current then sel = i end
    end
    spec.log("team", set, "selector:", #rows, "row(s), current", tostring(current))
    VRFW.menu_input.set(K.MENU, false)
    dock_cursor(a1, false)
    open_layers(true)
    wait(function() return C.is_open(spec.picture.layer) end)
    VRFW.host.command(K.SOUND, K.SE_GO)
    S.hot, S.ptr = nil, type(VRFW.pointer.new) == "function" and VRFW.pointer.new() or nil
    if S.ptr ~= nil then S.ptr.reset() end
    local P = S.ptr
    draw(rows, sel, current)
    -- a step past either end moves nothing: on a new press its arrow shakes with the «no» sound (held keys stay quiet)
    local function move(step, fresh)
      if sel + step < 1 or sel + step > #rows then
        if fresh then
          VRFW.host.command(K.SOUND, K.SE_NO)
          nudge_start(step)
        end
        return false
      end
      sel = sel + step
      VRFW.host.command(K.SOUND, K.SE_MOVE)
      draw(rows, sel, current)
      nudge_start(step)
      return true
    end
    local function accept()
      VRFW.host.command(K.SOUND, spec.save(set, rows[sel].value) and K.SE_GO or K.SE_NO)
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
        move(ev.click == "left" and -1 or 1, true)
      elseif ev.wheel ~= nil then
        move(ev.wheel, false)
      elseif edge("ok") and not owned then
        accept()
        break
      else
        local dir = (b.left and -1) or (b.right and 1) or nil
        local step = beat:beat(dir, true) ~= nil and dir or nil   -- real-time repeat (VRFW.key_repeat)
        local fresh = edge(dir == -1 and "left" or "right")
        if dir == nil then
          step = (edge("l1") and -1) or (edge("r1") and 1) or nil
          fresh = true
        end
        if step ~= nil and move(step, fresh) and P ~= nil then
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

  --- Opens the window of choice `spec` over the dock, whose focus on layer `layer` comes back when it closes. One at a
  --- time. `spec`: `log(...)`; `rows(set)` -> the rows { value, name, … } and the team's current value; `save(set,
  --- value)` -> saved; `picture` = { layer, draw(box, row, priority) } (layer: its own one, opened with the window; draw
  --- answers { sprite, side } for a picture that is a sprite of the window); `alone` (optional): the text id of the line
  --- shown under the name when it is the only row (why there is nothing else to pick); `closed()` after it.
  function C.start(spec, layer)
    if S.co ~= nil then return true end
    S.from, S.spec = layer, spec
    S.co = coroutine.create(function() pick(layer) end)
    return true
  end

  local function tick()
    if S.co == nil then return end
    local ok, err = coroutine.resume(S.co)
    if not ok then
      S.spec.log("dock: selector error", tostring(err))
      pcall(open_layers, false)
      pcall(dock_cursor, S.from, true)
      VRFW.menu_input.set(K.MENU, true)
      VRFW.host.menu_command(VRFW.commands.SET_ENABLE_CTRL_FOCUS, S.from, true)
    end
    if not ok or coroutine.status(S.co) == "dead" then
      local spec = S.spec
      S.co, S.spec = nil, nil
      if spec.closed ~= nil then pcall(spec.closed) end
    end
  end

  local installed = false
  local function install()
    if installed then return end
    installed = true
    -- VRFW.host.chain records the wrapper (VRFW.host.record_wrapper): the host then knows its Step dispatcher still runs
    -- under it (a wrapper set with rawset read as a replacement, and the host hooked Step again over it).
    -- frame-calls: steps the window's coroutine only while one runs (S.co, made by C.start); idle frames call nothing;
    -- an arrow press nudges its arrow once over NUDGE_FRAMES (event-driven, no idle pulse)
    local ok, missing = VRFW.host.chain("Step", function(prev)
      return function(...)
        local r = table.pack(prev(...))
        pcall(tick)
        return table.unpack(r, 1, r.n)
      end
    end)
    if not ok then VRFW.host.command(VRFW.commands.VRFW_LOG, "team_choice", "no Step to wrap:", tostring(missing), ": no window opens") end
  end

  VRFW.host.on("soccer_team_dock_menu", "@edit", { id = "VictoryRoadDeluxe.team_choice_install", fn = install })
end
