--@section Call --- Advanced: Runs funcLuaCommand(cmd, ...) under pcall; answers its results, or nil when it failed.
local function CallResults(ok, ...)   -- the results without the status, no table per call
  if not ok then
    return nil
  end
  return ...
end
local function Call(cmd, ...)
  return CallResults(pcall(funcLuaCommand, cmd, ...))
end
--@section Int --- Advanced: Rounds v to the nearest integer; answers 0 when v is not a number.
local function Int(v)
  if type(v) ~= "number" then
    return 0
  end
  return math.floor(v + 0.5)
end
--@section Pct --- Advanced: n as a percentage of total, as text with at most one decimal; "0" when total is not positive.
local function Pct(n, total)
  if total <= 0 then
    return "0"
  end
  return (string.format("%.1f", n * 100 / total):gsub("%.", ","))
end
--@section Ask --- Advanced: Asks a yes / no question with this menu's input off (opts as VRFW.question.ask); answers true for yes.
local function Ask(text, opts)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  local yes = VRFW.question.ask(text, opts)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  return yes
end
--@section Message --- Advanced: Shows an OK window with this menu's input off; `button` is its button text.
local function Message(text, button)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  VRFW.question.notice(text, {button = button})
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
end
--@section ItemGet --- Advanced: Shows the game's item-obtained window for item `id` with this menu's input off.
local function ItemGet(id)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  VRFW.question.item_get(id)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
end
--@section Close --- Advanced: Stores `result` in the result parameter and closes this menu.
local function Close(result)
  VRFW.param.replace(KEY_RESULT, result)
  funcLuaMenuCommand(C.MENU_ACTIVE, MENU, false)
  funcLuaCommand(C.CLOSE_MENU, MENU)
end
--@section StartCo --- Advanced: Starts fn(arg) as this screen's coroutine, unless one is already running.
local function StartCo(fn, arg)
  if vrfw_co ~= nil then
    return
  end
  vrfw_co = coroutine.create(fn)
  local ok, err = coroutine.resume(vrfw_co, arg)
  if not ok then
    PRINT("@MENU_FILE@: " .. tostring(err))
    Log("error", tostring(err))
    vrfw_co = nil
    funcLuaMenuCommand(C.MENU_ACTIVE, MENU, true)
  elseif coroutine.status(vrfw_co) == "dead" then
    vrfw_co = nil
  end
end
--@section Pack --- Advanced: Packs the arguments; answers {n = count, ...}.
local function Pack(...)
  return {n = select("#", ...), ...}
end
--@section ParamPerMille --- Advanced: Stores `rate` (0..1) in parameter `key` as a per-mille integer.
local function SetParamPerMille(key, rate)
  VRFW.param.replace(key, math.floor(math.max(0, math.min(1, rate)) * 1000 + 0.5), "plain")
end
--@section Cmd --- Advanced: Runs funcLuaMenuCommand(...) under pcall; answers its results, or nil when it failed.
local function CmdResults(ok, ...)    -- the results without the status, no table per call (Cmd runs per frame)
  if not ok then
    return nil
  end
  return ...
end
-- The layer questions VRFW.host.layers answers once per frame entry (the player page asked them ~26 k times a
-- second, audit 2026-11-29 P3): same answers, the command asked only when a layer may have changed.
local CmdLayerOpen, CmdLayerShown = @crc:CMND_IS_OPEN_LAYER@, @crc:CMND_IS_LAYER_VISIBLE@
local function Cmd(cmd, ...)
  if type(funcLuaMenuCommand) ~= "function" then
    return nil
  end
  local layers = VRFW.host and VRFW.host.layers
  if layers ~= nil and (cmd == CmdLayerOpen or cmd == CmdLayerShown) and select("#", ...) <= 2 then
    local layer, instance = ...
    if cmd == CmdLayerOpen then
      return layers.open(layer, instance)
    end
    return layers.shown(layer, instance)
  end
  return CmdResults(pcall(funcLuaMenuCommand, cmd, ...))
end
--@section call --- Advanced: Runs funcLuaCommand(cmd, ...) under pcall; answers its results, or nil when it failed.
local function callResults(ok, ...)   -- the results without the status, no table per call
  if not ok then
    return nil
  end
  return ...
end
local function call(cmd, ...)
  return callResults(pcall(funcLuaCommand, cmd, ...))
end
--@section U32 --- Advanced: Normalises id to an unsigned 32-bit number; 0 when it is not a number.
local function to_u32(id)
  id = tonumber(id) or 0
  if id < 0 then
    id = id + 4294967296
  end
  return id
end
--@section Pointer --- Advanced: Mouse pointer hit-zone tracker for menus.
--- Advanced: Namespace: mouse pointer tracker for menus; holds new().
VRFW.pointer = VRFW.pointer or {}
--- Advanced: Creates a mouse pointer tracker; answers a table with zone setters (rect, box, inst, point), position, at, poll, reset and use_stick.
VRFW.pointer.new = VRFW.pointer.new or function()
  local P = {zones = {}, shift = 0, on = false, x = nil, y = nil, hot = nil, hot_zone = nil, prev = {}, edge_beat = nil, REPEAT = 10,
    news = nil, news_zones = nil, rx = nil, ry = nil, stick = nil, by_stick = false,
    taken = false, up_at = nil, RELEASE_MS = 150}
  local MOVED, GPOS, CHECK, CTRL = 3272825600, VRFW.commands.LAYER_GLOBAL_POSITION, @crc:CMND_CHECK_INPUT_CMD@, @crc:MENU_CTRL@
  local LEFT, CLICK = @crc:CMD_VRFW_MOUSE_LEFT@, @crc:CMD_ENTER_CLICK@
  local W_UP, W_DOWN = @crc:CMD_VRFW_WHEEL_UP@, @crc:CMD_VRFW_WHEEL_DOWN@
  local NAV = {@crc:CMD_UP@, @crc:CMD_DOWN@, @crc:CMD_LEFT@, @crc:CMD_RIGHT@}
  local CTRLS = {CTRL, @crc:MENU_CTRL_WITH_ANALOG_MOVE_FOCUS@ --[[analog-move control: the stick's menu moves]]}
  -- the game keeps one menu controller on at a time: a pointer command is asked on each
  local POINTER_CTRLS = {CTRLS[1], CTRLS[2], @crc:MENU_CTRL_SEPARATE_CROSS_KEY@}
  local STICK_X, STICK_Y = 2, 3        -- CMND_GET_ANALOG_VALUE indices of the right stick (y above 0 = up)
  -- The input news version of this VM (VRFW.input_news), nil where the library is missing: the keys every frame.
  local function News()
    local news = VRFW.input_news
    return news ~= nil and news.version() or nil
  end
  local function M(cmd, ...)
    local ok, a, b = pcall(funcLuaMenuCommand, cmd, ...)
    if ok then return a, b end
    return nil
  end
  local function Ask(cmd, ...)
    local ok, r = pcall(funcLuaCommand, cmd, ...)
    if ok then return r end
    return nil
  end
  -- A key's level: through VRFW.input_news.down, so a pointer move alone (no key news) asks the game no key again.
  local function In(cmd, ctrl)
    local news = VRFW.input_news
    if news ~= nil then
      return news.down(cmd, ctrl or POINTER_CTRLS) == true
    end
    for _, c in ipairs(ctrl and {ctrl} or POINTER_CTRLS) do
      if Ask(CHECK, c, cmd) == true then return true end
    end
    return false
  end
  local function Edge(cmd, ctrl)
    local key = ctrl and (tostring(ctrl) .. ":" .. tostring(cmd)) or cmd
    local now = In(cmd, ctrl)
    local was = P.prev[key]
    P.prev[key] = now
    return now and not was
  end
  -- True while a left press the pointer answered (a zone's click) is down, and for RELEASE_MS after its release: the game
  -- reports Accept (OnEnter / OnDecideFocus) again when the button goes up, and that one belongs to the same click.
  local function Taken()
    if not P.taken then return false end
    if In(LEFT) then
      P.up_at = nil
      return true
    end
    local now = tonumber(Ask(VRFW.commands.VRFW_CLOCK_MS)) or 0
    P.up_at = P.up_at or now
    if now - P.up_at > P.RELEASE_MS then
      P.taken, P.up_at = false, nil
    end
    return P.taken
  end
  --- Starts a new list of pointer zones for this frame.
  function P.begin()
    P.zones, P.shift = {}, 0
  end
  --- The zones added after it, until the next P.begin, sit on layers of this anchor and rate (VRFW.screen_space.shift);
  --- without it they sit on centred layers.
  function P.anchor(anchor, rate)
    P.shift = VRFW.screen_space.shift(anchor, rate)
  end
  --- Adds a zone by top-left corner and size; `id` is what P.at answers, `edge` as in P.poll.
  function P.rect(x, y, w, h, id, edge)
    x = x + P.shift
    P.zones[#P.zones + 1] = {x, y, x + w, y + h, id = id, edge = edge}
  end
  --- Adds a zone by centre and half sizes; `id` and `edge` as in P.rect.
  function P.box(cx, cy, hw, hh, id, edge)
    P.rect(cx - hw, cy - hh, 2 * hw, 2 * hh, id, edge)
  end
  --- Adds a zone that follows instance idx of a layer, with half sizes hw and hh.
  function P.inst(layer, idx, hw, hh, id, edge)
    P.zones[#P.zones + 1] = {layer = layer, idx = idx, shift = P.shift, hw = hw, hh = hh, id = id, edge = edge}
  end
  --- Adds a point zone (a node of a board drawn in perspective): the pointer takes the nearest point within `r` px.
  function P.point(cx, cy, r, id, edge)
    cx = cx + P.shift
    P.zones[#P.zones + 1] = {cx - r, cy - r, cx + r, cy + r, cx = cx, cy = cy, r = r, id = id, edge = edge}
  end
  --- The pointer position in the design px of centred layers: x, y, or nil when it is not available.
  function P.position()
    return VRFW.screen_space.pointer()
  end
  -- The point zone nearest to (x, y) within its radius, or nil.
  local function NearestPoint(x, y)
    local best, best_d = nil, nil
    for _, z in ipairs(P.zones) do
      if z.r ~= nil then
        local d = (x - z.cx) ^ 2 + (y - z.cy) ^ 2
        if d <= z.r * z.r and (best_d == nil or d < best_d) then
          best, best_d = z, d
        end
      end
    end
    return best
  end
  --- The topmost zone under (x, y), or under the last pointer position; nil when there is none. A box or layer zone
  --- wins over a point zone; among point zones the nearest point wins.
  function P.at(x, y)
    if x == nil then x, y = P.x, P.y end
    if x == nil then return nil end
    for i = #P.zones, 1, -1 do
      local z = P.zones[i]
      if z.layer ~= nil then
        local gx, gy = M(GPOS, z.layer, z.idx)
        if type(gx) == "number" and type(gy) == "number" and math.abs(x - gx - z.shift) <= z.hw and math.abs(-y - gy) <= z.hh then
          return z
        end
      elseif z.r == nil and x >= z[1] and x < z[3] and y >= z[2] and y < z[4] then   -- point zones: NearestPoint
        return z
      end
    end
    return NearestPoint(x, y)
  end
  --- Lets the right stick move the pointer: `speed` px a second at full tilt past the dead zone `dead` (0..1); the
  --- pointer stays inside the box and point zones' bounds widened by `margin` px and starts at `from()` (x, y) or the last place.
  --- nil turns it off. The stick is read in a frame with input news and then every frame while it is tilted.
  function P.use_stick(speed, dead, margin, from)
    if type(speed) ~= "number" or type(dead) ~= "number" then
      P.stick, P.by_stick = nil, false
      return
    end
    P.stick = {speed = speed, dead = dead, margin = margin or 0, from = from, moving = false}
  end
  -- (Enter / A with the pointer resting on empty space is a key Accept on the current selection)
  --- True when this press belongs to the pointer: a left click (its release too, when it hit a zone), or a click over a
  --- zone while the pointer is on.
  function P.owns()
    return In(LEFT) or Taken() or (P.on and In(CLICK) and P.at() ~= nil)
  end
  --- Clears the hovered zone.
  function P.forget()
    P.hot, P.hot_zone = nil, nil
  end
  --- Hands the cursor to the keys for this frame: pointer off, hover cleared, position remembered.
  function P.key_step()
    P.on, P.hot, P.hot_zone, P.by_stick = false, nil, nil, false
    local news = News()
    if news ~= nil and news == P.news then return end   -- the pointer has not moved since it was read
    P.news = news
    local x, y = P.position()
    if x ~= nil then P.x, P.y, P.rx, P.ry = x, y, x, y end
  end
  --- Clears the zones, the hover and the edge state, and remembers the pointer position.
  function P.reset()
    P.zones, P.on, P.hot, P.hot_zone, P.prev, P.edge_beat = {}, false, nil, nil, {}, nil
    P.news, P.news_zones, P.by_stick = nil, nil, false
    P.x, P.y = P.position()
    P.rx, P.ry = P.x, P.y
    if P.stick ~= nil then
      P.stick.moving = false
    end
    for _, c in ipairs({LEFT, CLICK, W_UP, W_DOWN}) do Edge(c) end
    P.taken, P.up_at = In(LEFT), nil      -- a button still down from the screen before: its release is no Accept here
    for _, ctrl in ipairs(CTRLS) do
      for _, c in ipairs(NAV) do Edge(c, ctrl) end
    end
  end
  -- An edge zone under the pointer gives its edge at once, then every REPEAT frames' time at 60 fps (VRFW.key_repeat:
  -- real time, the same pace at any frame rate).
  local function EdgeRepeat(ev, z)
    local edge = z ~= nil and z.edge or nil
    if P.edge_beat == nil then
      local R = VRFW.key_repeat
      P.edge_beat = R.new(R.frames_ms(P.REPEAT), R.frames_ms(P.REPEAT))
    end
    if P.edge_beat:beat(edge ~= nil and z or nil, true) ~= nil then
      ev.edge = edge
    end
  end
  -- The box and point zones' bounds widened by `margin`: where the stick pointer may go; nil when there is none.
  local function Bounds(margin)
    local b = nil
    for _, z in ipairs(P.zones) do
      if z.layer == nil then
        b = b or {z[1], z[2], z[3], z[4]}
        b[1], b[2], b[3], b[4] = math.min(b[1], z[1]), math.min(b[2], z[2]), math.max(b[3], z[3]), math.max(b[4], z[4])
      end
    end
    if b ~= nil then
      b[1], b[2], b[3], b[4] = b[1] - margin, b[2] - margin, b[3] + margin, b[4] + margin
    end
    return b
  end
  -- One frame of the right stick as a pointer (P.use_stick): moves P.x, P.y and marks ev.moved / ev.stick.
  local function StickStep(ev)
    local s = P.stick
    local ax, ay = tonumber(Ask(VRFW.commands.ANALOG_VALUE, STICK_X)) or 0, tonumber(Ask(VRFW.commands.ANALOG_VALUE, STICK_Y)) or 0
    local tilt = math.sqrt(ax * ax + ay * ay)
    if tilt <= s.dead then
      s.moving = false
      return
    end
    s.moving = true
    if not P.by_stick then
      local fx, fy = nil, nil
      if s.from ~= nil then fx, fy = s.from() end
      P.x, P.y = fx or P.x, fy or P.y
    end
    local b = Bounds(s.margin)
    if P.x == nil or b == nil then return end
    local step = s.speed * (tonumber(Ask(VRFW.commands.FRAME_SECONDS)) or 0) * (tilt - s.dead) / ((1 - s.dead) * tilt)
    P.x = math.max(b[1], math.min(b[3], P.x + ax * step))
    P.y = math.max(b[2], math.min(b[4], P.y - ay * step))
    P.on, P.by_stick, ev.moved, ev.stick = true, true, true, true
  end
  -- A frame with no input news and the same zones: no key, click or move to read; the hover stays, an edge zone repeats.
  local function quiet()
    local ev = {changed = false, hot = P.hot}
    local z = P.hot_zone
    EdgeRepeat(ev, z)
    return ev
  end
  --- One frame of pointer input; answers this frame's event table. The keys and the pointer are read only in a frame with input news (VRFW.input_news) or new zones; a quiet frame answers the kept hover.
  function P.poll()
    local news = News()
    local tilted = P.stick ~= nil and P.stick.moving
    if news ~= nil and news == P.news and P.news_zones == #P.zones and not tilted then
      return quiet()
    end
    P.news, P.news_zones = news, #P.zones
    local ev = {}
    local x, y = P.position()
    if x ~= nil then
      local moved = M(MOVED) == true
      if not moved and P.rx ~= nil and (math.abs(x - P.rx) > 1 or math.abs(y - P.ry) > 1) then
        moved = true
      end
      P.rx, P.ry = x, y
      if moved then
        P.x, P.y, P.by_stick = x, y, false   -- the mouse takes the pointer back from the stick
        P.on, ev.moved = true, true
      elseif not P.by_stick then
        P.x, P.y = x, y
      end
    end
    if P.stick ~= nil and not ev.moved then
      StickStep(ev)
    end
    for _, ctrl in ipairs(CTRLS) do
      for _, c in ipairs(NAV) do
        if Edge(c, ctrl) then
          ev.keys = true
        end
      end
    end
    if ev.keys and not ev.moved then
      P.on = false
    end
    local left, click = Edge(LEFT), Edge(CLICK)
    local taken = Taken()                 -- read every news frame, so the release is timed from the frame it came
    if left then
      P.on, ev.left = true, true
    end
    local z = P.on and P.at() or nil
    local id = z and z.id or nil
    ev.changed = id ~= P.hot
    P.hot, P.hot_zone, ev.hot = id, z, id
    if z ~= nil and (ev.moved or left) then
      ev.hover = id
    end
    if left then
      P.taken, P.up_at = z ~= nil, nil
      if z ~= nil then
        ev.click = id
      else
        ev.miss = true                 -- a mouse click on empty space: nothing
      end
    elseif click and P.on and not taken then
      if z ~= nil then
        ev.click = id
      else
        P.on, P.hot = false, nil
      end
    end
    if In(W_DOWN) then
      ev.wheel = 1
    elseif In(W_UP) then
      ev.wheel = -1
    end
    EdgeRepeat(ev, z)
    return ev
  end
  return P
end
--@section Keys --- Advanced: Menu key constants and press tracking.
--- Advanced: Constants: command hashes of the menu keys, plus held(cmd, ctrl) and new_press().
VRFW.keys = VRFW.keys or (function()
  local K = {
    UP = 1197218715, DOWN = 3259546669, LEFT = 2765147006, RIGHT = 2075023265,   -- CMD_UP / DOWN / LEFT / RIGHT
    ENTER = 1981080283,          -- CMD_ENTER: Enter, A
    ENTER_CLICK = @crc:CMD_ENTER_CLICK@,    -- CMD_ENTER_CLICK: the mouse's left button, Enter, A
    BACK = 3011112225,           -- CMD_BACK
    CANCEL = @crc:CMD_CANCEL@,         -- CMD_CANCEL: Esc, B
    FUNC3 = 3421673595, FUNC4 = 1435897304,                    -- CMD_FUNC3 / CMD_FUNC4
    L1 = 3966226594, R1 = 942075773, L2 = 1970176280, R2 = 2704260807,   -- CMD_FUNCL1 / R1 / L2 / R2
    MOUSE_LEFT = 749879980,      -- CMD_VRFW_MOUSE_LEFT: the mouse's left button alone
    MOUSE_RIGHT_CLICK = 3473063670,                            -- CMD_MOUSE_RIGHT_CLICK
    WHEEL_UP = 2649361876, WHEEL_DOWN = 1098743808,            -- CMD_VRFW_WHEEL_UP / _DOWN
    MENU_CTRL = 1332654303,      -- the menu control
    MENU_CTRL_ANALOG = 2748927068,   -- MENU_CTRL_WITH_ANALOG_MOVE_FOCUS: the stick's menu moves
    CHECK_INPUT = 4265778440,    -- CMND_CHECK_INPUT_CMD (control, command) -> true while held
  }
  K.CONTROLS = {K.MENU_CTRL, K.MENU_CTRL_ANALOG}
  --- True when input cmd is held; with ctrl, on that controller only. The game is asked only in a frame with input news (VRFW.input_news.down); a quiet frame answers the last read.
  function K.held(cmd, ctrl)
    -- a screen's per-frame key read asked the game every frame (owner log 2026-12-09: ~330,000 checks of the player
    -- page's arrow keys in two hours)
    local news = VRFW.input_news
    if news ~= nil then
      return news.down(cmd, ctrl or K.CONTROLS)
    end
    if ctrl ~= nil then
      local ok, r = pcall(funcLuaCommand, K.CHECK_INPUT, ctrl, cmd)
      return ok and r == true
    end
    for _, c in ipairs(K.CONTROLS) do
      local ok, r = pcall(funcLuaCommand, K.CHECK_INPUT, c, cmd)
      if ok and r == true then
        return true
      end
    end
    return false
  end
  --- A press tracker; answers a table with pressed(cmd, ctrl) and reset().
  function K.new_press()
    local held = {}
    local T = {}
    --- True on the frame cmd goes down, once per press.
    function T.pressed(cmd, ctrl)
      local key = tostring(ctrl or "any") .. ":" .. tostring(cmd)
      local now = K.held(cmd, ctrl)
      local was = held[key]
      held[key] = now
      return now and not was
    end
    --- Treats every key as already held, so a key still down after a reset is no press.
    function T.reset()
      held = setmetatable({}, {__index = function() return true end})
    end
    return T
  end
  return K
end)()
--@section CharaModel --- Advanced: 3D character model preview on a menu layer.
--- Advanced: Namespace: 3D character model preview helper for menus; holds new().
VRFW.chara_model = VRFW.chara_model or {}
--- Advanced: Creates a character model preview (layer, opts: log, logs = its line cap, ...); answers a table with show(pid), show_chara(chara, motion[, pack, fallback, speed, hidden, kit, model]), hide, conceal, reveal, release, ok, idle and step; `ready` is true once a show_chara model is built, posing and shown (or kept hidden).
VRFW.chara_model.new = VRFW.chara_model.new or function(layer, opts)
  opts = opts or {}
  local M = {pid = nil, chara = nil, pend = nil, build = nil, hide_build = false, logs = 0, failed = false, ready = false,
    SHADOW = opts.shadow or @crc:mainmenu01_08_chara_3d_shadow@, POSE = opts.pose or 2328706751,
    SETTLE = opts.settle or 2, MIN = opts.min or 6, MAX = opts.max or 120, SLOT = opts.slot or 0}
  M.KEY = opts.key or M.SLOT
  local FREE_FRAMES = opts.free_frames or 2
  -- Plays a clip on a built scene character (handle, clip): the call retail ChangeCharaModel makes for its motions.
  -- The menu command 0x0AC1B4A8 only hands the clip to the view's SetMotionAdd, which keeps it for the NEXT
  -- ChangeCharaModel: sent after a build it played nothing on that build and leaked into the next one.
  local PLAY = VRFW.commands.SCN_CHARA_SET_MOTION
  -- The model stays hidden from its build until its clip is confirmed playing alone (CMND_GET_IS_PLAY_MOTION on the
  -- character's object), then one step more, so the frame it shows has a pose of the clip: shown in the step of the
  -- play (with the pack's attach), the first frame drew the bind pose (T-pose; owner 2026-12-06).
  -- The clip and its speed go to the model only once its scene object is live (117654406 answers it): MODEL_COMPLETE
  -- turns true a step or more before that, and a speed sent then was lost («speed 1 not set (... no live scene
  -- object)», owner log 2026-12-06 17:08), as a clip sent then may be (the model drew its bind pose until the next).
  local IS_PLAYING = VRFW.commands.GET_IS_PLAY_MOTION   -- (object, clip) -> playing
  local OBJECT_OF = 117654406                            -- (scene handle) -> ok, the character's object
  local function MC(cmd, ...)
    local ok, a, b = pcall(funcLuaMenuCommand, cmd, ...)
    if ok then return a, b end
    return nil
  end
  local function Log(...)
    if opts.log ~= nil and M.logs < (opts.logs or 12) then
      M.logs = M.logs + 1
      pcall(opts.log, "model", ...)
    end
  end
  local function Visible(on)
    local h = MC(VRFW.commands.MODEL_HANDLE, layer, 0, M.SLOT)
    if type(h) == "number" and h ~= 0 then
      pcall(funcLuaCommand, VRFW.commands.MODEL_VISIBLE, h, on)
    end
  end
  local function Ready()
    return MC(VRFW.commands.MODEL_COMPLETE, layer, 0, M.SLOT) == true
  end
  local function Loading(chara)
    local ok, l = pcall(funcLuaCommand, VRFW.commands.MODEL_LOADING, chara)
    return ok and l == true
  end
  local function BuildDone()
    return M.build == nil or M.build.done
  end
  -- Returns the character's body type, as retail shop_menu_buy passes it to SetupCharaModel.
  local function BodyType(chara)
    local ok, has, v = pcall(funcLuaCommand, @crc:CMND_GET_CHARA_INFO@, chara, 3, 0)
    if ok and has == true and type(v) == "number" then
      return v
    end
    return 0
  end
  -- The instance's entry model (VRFW.commands.MODEL_SET): a form's model id (an armour on the player, from
  -- CMND_VRFW_FORM_MODEL) set before the character, as retail's model script reads it; cleared again for the next build
  -- that has none (the script keeps it).
  local function Entry(model)
    if model ~= 0 or M.entry then
      MC(VRFW.commands.MODEL_SET, layer, 0, model)
      M.entry = model ~= 0
    end
  end
  local function Setup(chara, pid, motion, n, uniform, flags, model)
    Entry(model or 0)
    MC(VRFW.commands.SET_MODEL_CHARA, layer, 0, chara, M.SLOT)
    MC(@crc:CMND_SET_SCN_CHARA_REGIST_TYPE@, layer, 0, 4, M.SLOT)
    MC(VRFW.commands.MODEL_KIT, layer, 0, uniform, motion, flags, M.SLOT)
    MC(@crc:CMND_SET_CHARA_MODEL_SHADOW@, layer, 0, M.SHADOW, M.SLOT, M.SLOT)
    MC(@crc:CMND_CHARA_MODEL_CHANGE@, layer, 0, 0, 9, M.SLOT, M.KEY)
    if opts.bodies ~= nil and opts.bodies[n] then   -- only a body type the pose lists (see CRASH GUARD above)
      MC(VRFW.commands.MODEL_POSE, layer, 0, M.POSE, n, M.SLOT)
    end
  end
  local function BuildStep()
    local B = M.build
    if B == nil or B.done then
      return
    end
    B.n = B.n + 1
    if not Ready() then
      B.seen, B.ok = true, 0
    elseif B.seen or B.n >= M.MIN then
      B.ok = B.ok + 1
    end
    if B.ok >= M.SETTLE or B.n >= M.MAX then
      B.done = true
      if not B.seen and B.ok < M.SETTLE then
        M.failed = true
      end
      Log("ready", B.n, tostring(B.seen), tostring(B.ok >= M.SETTLE))
    end
  end
  local function PendStep()
    local P = M.pend
    if P == nil then
      if M.hide_build then
        Visible(false)
        M.hide_build = not BuildDone()
      end
      return
    end
    M.hide_build = false
    P.n = P.n + 1
    if not P.built then
      if P.n < M.MAX and (not BuildDone() or Loading(P.chara)) then
        Visible(false)
        return
      end
      local ok, err = pcall(Setup, P.chara, P.pid, P.motion, P.body, P.uniform, P.flags, P.model)
      Visible(false)
      P.built, P.n = true, 0
      M.build = {n = 0, seen = false, ok = 0, done = false}
      -- a new model plays at its clips' own speed: a speed set on the model before is not on this one
      M.sped = false
      M.pid, M.chara, M.clip, M.pack, M.speed = P.pid, P.chara, P.clip, P.pack, P.speed
      M.uniform, M.flags, M.model = P.uniform, P.flags, P.model or 0
      Log("build", P.pid, P.chara, P.motion, string.format("uniform 0x%08X flags %d", P.uniform, P.flags), tostring(ok),
        tostring(err))
      return
    end
    if not BuildDone() then
      Visible(false)
      return
    end
    local h = MC(VRFW.commands.MODEL_HANDLE, layer, 0, M.SLOT)
    if type(h) ~= "number" or h == 0 then
      h = nil
    end
    if M.pack ~= nil then
      -- A clip of another motion pack needs that pack on the model (docs/framework/model-card.md §4). No wait after the
      -- attach: a clip played before its pack is on the model still plays once the pack is (build train 27: the clip
      -- leaked into the next build played in that build, before its pack's attach, and the model moved).
      local done, why = false, "no model handle"
      if h ~= nil then
        done, why = VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_PACK, h, M.pack)
      end
      Log("pack", M.pack, tostring(done), tostring(why))
      if done ~= true then
        M.clip = P.fallback
      end
      M.pack = nil
    end
    if P.posing == nil and P.live == nil then
      -- the clip and its speed wait for the model's live scene object (hidden meanwhile)
      local object = false
      if h ~= nil then
        local ok, has, o = pcall(funcLuaCommand, OBJECT_OF, h)
        object = (ok and has == true and type(o) == "number" and o ~= 0) and o or false
      end
      P.waited = (P.waited or 0) + 1
      if not object and P.waited < M.MAX then
        Visible(false)
        return
      end
      P.live = object
      Log("live", P.waited, tostring(object ~= false))
    end
    if P.posing == nil then
      local played = false
      if M.clip ~= nil and h ~= nil then
        played = pcall(funcLuaCommand, PLAY, h, M.clip)
        Log("play", string.format("%08X", M.clip % 4294967296), tostring(played))
      end
      -- The clips' speed, set once on the built model; a model a speed was set on goes back to 1 when none is asked.
      local speed = M.speed or (M.sped and 1 or nil)
      if speed ~= nil and h ~= nil then
        local done, why = VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_SPEED, h, speed)
        M.sped = done == true and speed ~= 1
        Log("speed", speed, tostring(done), tostring(why))
      end
      -- no clip of ours: the build's own motion has played since the build; else wait for the clip's first pose
      P.posing = { n = 0, playing = not played, object = P.live or nil }
      if played then
        Visible(false)
        return
      end
    end
    local S = P.posing
    if not S.playing then
      S.n = S.n + 1
      if S.object == nil and h ~= nil then
        local ok, has, object = pcall(funcLuaCommand, OBJECT_OF, h)
        S.object = (ok and has == true and type(object) == "number" and object ~= 0) and object or false
      end
      local ok, playing = false, false
      if S.object then
        ok, playing = pcall(funcLuaCommand, IS_PLAYING, S.object, M.clip)
        -- alone: the motion it replaced no longer fades out under it (a mix of both poses)
        playing = ok and playing == true
          and (h == nil or (VRFW.host.command(VRFW.commands.VRFW_MODEL_CARD_SETTLE, h, M.clip) or 0) == 0)
      end
      if not (ok and playing == true) and S.n < M.MAX then
        Visible(false)
        return
      end
      S.playing = true
      Log("posing", string.format("%08X", M.clip % 4294967296), S.n, tostring(ok and playing == true))
      -- confirmed this step: shown on the next one, after an animation update of the clip
      if ok and playing == true then
        Visible(false)
        return
      end
    end
    -- a model built hidden (show_chara's `hidden`: a preload) stays hidden, ready for reveal()
    if not P.hidden then
      Visible(true)
    end
    M.pend, M.ready = nil, true
    Log(P.hidden and "ready hidden" or "shown", P.pid, P.n)
  end
  --- True while the model view has not failed.
  function M.ok()
    return not M.failed
  end
  --- True when nothing is under way (no show, build, release or free frames pending): a frame may skip step().
  function M.idle()
    return M.pend == nil and BuildDone() and not M.hide_build and not M.release_wanted and (M.free_frames or 0) <= 0
  end
  --- Hides the model and cancels a pending show.
  function M.hide()
    M.pend = nil
    M.hide_build = not BuildDone()
    if M.pid ~= nil then
      Visible(false)
    end
  end
  -- a build or a model load of this slot still under way (retail SetupCharaModel never changes a model mid-load)
  local function Busy()
    return not BuildDone() or (M.chara ~= nil and Loading(M.chara))
  end
  -- Hides the model and frees the slot.
  local function Free()
    Visible(false)
    Entry(0)
    MC(VRFW.commands.SET_MODEL_CHARA, layer, 0, 0, M.SLOT)
    -- Clears the slot's own model key.
    MC(@crc:CMND_CHARA_MODEL_CHANGE@, layer, 0, 0, 9, M.SLOT, M.KEY)
    Log("released", M.pid)
    M.pid, M.chara, M.build, M.release_wanted, M.ready = nil, nil, nil, false, false
    M.free_frames = FREE_FRAMES
  end
  --- Releases the slot's model, like retail shop ResetCharaModel.
  function M.release()
    M.pend, M.hide_build = nil, false
    if M.pid == nil then
      M.release_wanted = false
      return
    end
    if Busy() then
      Visible(false)
      if not M.release_wanted then
        M.release_wanted = true
        Log("release waits for the load", M.pid)
      end
      return
    end
    Free()
  end
  --- Returns true once nothing is held.
  function M.released()
    return M.pid == nil and not M.release_wanted and (M.free_frames or 0) <= 0
  end
  --- Shows player param pid in the model view, building it when needed.
  function M.show(pid)
    M.release_wanted = false
    local P = M.pend
    if P ~= nil and P.pid == pid then
      return
    end
    if P == nil and M.pid == pid then
      if BuildDone() then
        Visible(true)
      else
        M.pend = {pid = pid, chara = M.chara, n = 0, built = true}
      end
      return
    end
    local ok, chara = pcall(funcLuaCommand, VRFW.commands.PARAM_TO_CHARA, pid)
    if not ok or type(chara) ~= "number" or chara == 0 then
      Log("none", pid)
      M.hide()
      return
    end
    local motion = 1
    local ok2, has, v = pcall(funcLuaCommand, @crc:CMND_GET_CHARA_INFO@, pid, 21)
    if ok2 and has == true and type(v) == "number" and v ~= 0 then
      motion = v
    end
    local body = BodyType(chara)
    if opts.bodies == nil or not opts.bodies[body] then
      Log("skip body", pid, chara, body, tostring(opts.bodies ~= nil))
      M.hide()
      return
    end
    -- Reads the uniform and look options of the kit.
    local uniform, flags = opts.uniform or 0, opts.look or 0
    if opts.kit ~= nil then
      local okk, u, f = pcall(opts.kit, pid)
      if okk and type(u) == "number" and u ~= 0 then
        uniform = u
      end
      if okk and type(f) == "number" then
        for _, bit in ipairs({2, 16, 32}) do
          if math.floor(f / bit) % 2 == 1 and math.floor(flags / bit) % 2 == 0 then
            flags = flags + bit
          end
        end
      end
    end
    Visible(false)
    M.pend = {pid = pid, chara = chara, motion = motion, body = body, uniform = uniform, flags = flags, n = 0,
      built = false}
    PendStep()
  end
  --- Shows character id chara itself, for a model of its own (a spirit, a prop): no pose; motion = its stand clip or nil.
  --- pack: a motion pack path loaded onto the model before motion plays; fallback: the clip played when it does not load;
  --- speed: the speed its clips play at (nil = their own speed); hidden: built, posed and kept hidden (a preload; show it
  --- with reveal()); kit: {uniform, flags[, hdl]} the player wears (SetupCharaModel's uniform and look flags; nil =
  --- uniform 0, his default clothes; hdl = the saved player, whose worn outfit or card look wins: VRFW.worn_look); model: the entry model id the character is built on (a form's model, CMND_VRFW_FORM_MODEL;
  --- nil or 0 = none).
  function M.show_chara(chara, motion, pack, fallback, speed, hidden, kit, model)
    M.release_wanted = false
    if type(chara) ~= "number" or chara == 0 then
      M.hide()
      return
    end
    local uniform, flags = kit ~= nil and kit.uniform or 0, kit ~= nil and kit.flags or 0
    if kit ~= nil and kit.hdl ~= nil then uniform = VRFW.worn_look(kit.hdl, uniform, flags) end
    model = type(model) == "number" and model or 0
    local P = M.pend
    if P ~= nil and P.pid == chara and P.uniform == uniform and P.flags == flags and (P.model or 0) == model then
      P.hidden = hidden == true
      return
    end
    if P == nil and M.pid == chara and M.uniform == uniform and M.flags == flags and (M.model or 0) == model then
      if BuildDone() and M.ready then
        if hidden ~= true then
          Visible(true)
        end
      else
        -- built but its clip not confirmed (a show cancelled mid-way): its clip plays again before it shows
        M.ready = false
        M.pend = {pid = chara, chara = M.chara, n = 0, built = true, hidden = hidden == true, uniform = uniform,
          flags = flags, model = model}
      end
      return
    end
    Visible(false)
    M.failed, M.ready = false, false   -- a new character gets its own build check
    M.pend = {pid = chara, chara = chara, motion = 1, body = -1, uniform = uniform, flags = flags, clip = motion,
      pack = pack, fallback = fallback, speed = speed, n = 0, built = false, hidden = hidden == true, model = model}
    PendStep()
  end
  --- Hides the model without cancelling its show: a build under way goes on and ends hidden (ready for reveal()).
  function M.conceal()
    if M.pend ~= nil then
      M.pend.hidden = true
    end
    if M.pid ~= nil then
      Visible(false)
    end
  end
  --- Shows a ready model (true), or lets a show under way end shown (false).
  function M.reveal()
    if M.pend == nil and M.ready then
      Visible(true)
      return true
    end
    if M.pend ~= nil then
      M.pend.hidden = false
    end
    return false
  end
  --- One frame of the model view: advances the build and a pending release.
  function M.step()
    BuildStep()
    if M.release_wanted then
      Visible(false)
      if not Busy() then
        Free()
      end
      return
    end
    if (M.free_frames or 0) > 0 then
      M.free_frames = M.free_frames - 1
    end
    PendStep()
  end
  return M
end
--@section MysteryCard --- Advanced: A player card drawn as an unknown card, a «?» glyph on a plain base with its player parts hidden.
--- Advanced: Namespace of the unknown card look of a filled player card (layer, idx); size 1 = the large card, 2 = the small one.
VRFW.mystery_card = VRFW.mystery_card or (function()
  local Card = {
    SPRITE = VRFW.commands.SET_SPRITE --[[(layer, atlas, sprite, texture slot, 0, idx)]],
    MESH = @crc:CMND_SET_MESH_VISIBLE@ --[[(layer, mesh, on, idx)]],
    NODE = VRFW.commands.NODE_VISIBLE --[[(layer, node, on, idx)]],
    NODE_SIZE = VRFW.commands.NODE_SIZE --[[(layer, idx, node, width, height)]],
    NODE_POS = VRFW.commands.NODE_POSITION --[[(layer, idx, node, axis 0 x / 1 y, value)]],
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@ --[[(layer, text, string, idx)]],
    NAME = @crc:_text_chr01@,
    -- the player parts by size: face, element, its base, position and gradient
    FACE = {{@crc:_icon_chr_dmy_l01@, @crc:_icon_chr_type_dmy_l01@, @crc:_icon_base_l01@, @crc:_icon_chr_position_dmy_l01@,
             @crc:_icon_chr_gradation_l01@},
            {@crc:_icon_chr_dmy_s01@, @crc:_icon_chr_type_dmy_s01@, @crc:_icon_base_s01@, @crc:_icon_chr_position_dmy_s01@,
             @crc:_icon_chr_gradation_s01@}},
    -- the parts a card fill switches on itself: level, captain, grey-out and the frames
    FILLED = {{@crc:_num_chr_dmy_l01@, @crc:_num_chr_dmy_l02@, @crc:_gtxt_lv_l01@, @crc:_icon_captain01@, @crc:_icon_chr_grayout01@,
               @crc:_seasonal_frame_l01@, @crc:_avatar_frame_l01@, @crc:_basara_avatar_l01@},
              {@crc:_num_chr_dmy_s01@, @crc:_num_chr_dmy_s02@, @crc:_gtxt_lv_s01@, @crc:_icon_captain02@, @crc:_icon_chr_grayout01_s@,
               @crc:_seasonal_frame_s01@, @crc:_avatar_frame_s01@, @crc:_basara_avatar_s01@}},
    -- the staff marks and the card tags of both sizes
    STAFF = {@crc:_leader_base01@, @crc:_leader_base02@, @crc:_gtxt_leader01@, @crc:_gtxt_leader02@, @crc:_icon_ai_role_dmy01@,
             @crc:_icon_ai_role_dmy02@, @crc:_icon_synergy_l01@, @crc:_icon_synergy_l02@, @crc:_icon_synergy_s01@,
             @crc:_icon_synergy_s02@, @crc:_icon_teamdock01@, @crc:_icon_card01@, @crc:_icon_card02@, @crc:_icon_lock01@,
             @crc:_icon_lock02@},
    STAFF_NODES = {@crc:_pos_leader01@, @crc:_pos_leader02@, @crc:_pos_ai_role01@, @crc:_pos_ai_role02@},
    BASE = {@crc:_icon_chr_base_l01@, @crc:_icon_chr_base_s01@},
    BASE_SLOT = {@crc:icon_chr_base01_l01@, @crc:icon_chr_base01_s01@},
    MARK = {@crc:_icon_chr_def01_l@, @crc:_icon_chr_def01_s@},
    MARK_SLOT = {@crc:icon_chr_def01_l@, @crc:icon_chr_def01_s@},
  }
  local function M(cmd, ...)
    return VRFW.host.try_menu_command(cmd, ...)
  end
  -- the atlas and sprite ids of a picture "<atlas>:<sprite>", or nil for an empty or malformed one
  local function Picture(pic)
    if type(pic) ~= "string" then
      return nil
    end
    -- both captures: `x and pic:match(...)` would keep only the first one, so the sprite was always nil
    local atlas, sprite = pic:match("^(.*):([^:]+)$")
    if atlas == nil or atlas == "" then
      return nil
    end
    return VRFW.crc32(atlas), VRFW.crc32(sprite)
  end
  local function Meshes(layer, idx, list, on)
    for _, m in ipairs(list) do
      M(Card.MESH, layer, m, on, idx)
    end
  end
  --- Advanced: Draws card (layer, idx) of size `size` as an unknown card: look.mark = "<atlas>:<sprite>" of the glyph, look.w /
  --- look.h its size in px, look.base = "<atlas>:<sprite>" of the base ("" keeps the card's own). Call after the card's fill.
  function Card.show(layer, idx, look, size)
    local s = size == 1 and 1 or 2
    Meshes(layer, idx, Card.FACE[s], false)
    Meshes(layer, idx, Card.FILLED[s], false)
    Meshes(layer, idx, Card.STAFF, false)
    for _, n in ipairs(Card.STAFF_NODES) do
      M(Card.NODE, layer, n, false, idx)
    end
    M(Card.TEXT, layer, Card.NAME, "", idx)
    local ba, bs = Picture(look.base)
    if ba ~= nil then
      M(Card.SPRITE, layer, ba, bs, Card.BASE_SLOT[s], 0, idx)
    end
    M(Card.MESH, layer, Card.BASE[s], true, idx)
    local ma, ms = Picture(look.mark)
    if ma == nil or type(look.w) ~= "number" or type(look.h) ~= "number" then
      return false
    end
    M(Card.NODE_SIZE, layer, idx, Card.MARK[s], look.w, look.h)
    M(Card.NODE_POS, layer, idx, Card.MARK[s], 0, -look.w / 2)
    M(Card.NODE_POS, layer, idx, Card.MARK[s], 1, look.h / 2)
    M(Card.SPRITE, layer, ma, ms, Card.MARK_SLOT[s], 0, idx)
    M(Card.MESH, layer, Card.MARK[s], true, idx)
    return true
  end
  --- Advanced: Gives card (layer, idx) its player parts back before a fill: the face parts and the base on, the glyph off.
  function Card.restore(layer, idx, size)
    local s = size == 1 and 1 or 2
    Meshes(layer, idx, Card.MARK, false)
    Meshes(layer, idx, Card.FACE[s], true)
    M(Card.MESH, layer, Card.BASE[s], true, idx)
  end
  --- Advanced: Switches the face parts of card (layer, idx) off again, since a late face texture load switches them back on.
  function Card.rehide(layer, idx, size)
    Meshes(layer, idx, Card.FACE[size == 1 and 1 or 2], false)
  end
  return Card
end)()
