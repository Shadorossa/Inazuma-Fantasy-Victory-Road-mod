-- lua_patch.scope: lazy

-- VRFW.pointer: the mouse pointer hit-zone tracker of the menus, defined in every menu script so a Lua patch can use it
-- (docs/framework/pointer.md). A graft-built screen gets the same tracker from the graft library section «Pointer».
--- Advanced: Namespace: mouse pointer tracker for menus; holds new().
VRFW.pointer = VRFW.pointer or {}
--- Advanced: Creates a mouse pointer tracker; answers a table with zone setters (rect, box, inst, point), position, at, poll, reset and use_stick.
VRFW.pointer.new = VRFW.pointer.new or function()
  local P = {zones = {}, shift = 0, on = false, x = nil, y = nil, hot = nil, hot_zone = nil, prev = {}, edge_beat = nil, REPEAT = 10,
    news = nil, news_zones = nil, rx = nil, ry = nil, stick = nil, by_stick = false,
    taken = false, up_at = nil, RELEASE_MS = 150}
  local MOVED, GPOS, CHECK, CTRL = 3272825600, VRFW.commands.LAYER_GLOBAL_POSITION, VRFW.commands.CHECK_INPUT_CMD, VRFW.name_ids.MENU_CTRL
  local LEFT, CLICK = VRFW.name_ids.CMD_VRFW_MOUSE_LEFT, VRFW.name_ids.CMD_ENTER_CLICK
  local W_UP, W_DOWN = VRFW.name_ids.CMD_VRFW_WHEEL_UP, VRFW.name_ids.CMD_VRFW_WHEEL_DOWN
  local NAV = {VRFW.name_ids.CMD_UP, VRFW.name_ids.CMD_DOWN, VRFW.name_ids.CMD_LEFT, VRFW.name_ids.CMD_RIGHT}
  local CTRLS = {CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS --[[analog-move control: the stick's menu moves]]}
  -- the game keeps one menu controller on at a time: a pointer command is asked on each
  local POINTER_CTRLS = {CTRLS[1], CTRLS[2], VRFW.name_ids.MENU_CTRL_SEPARATE_CROSS_KEY}
  local STICK_X, STICK_Y = 2, 3        -- CMND_GET_ANALOG_VALUE indices of the right stick (y above 0 = up)
  -- The input news version of this VM (VRFW.input_news), nil where the library is missing: the keys every frame.
  local function News()
    local news = VRFW.input_news
    return news ~= nil and news.version() or nil
  end
  local function M(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end
  local function Ask(cmd, ...)
    return VRFW.host.command(cmd, ...)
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
  --- True when this press is the mouse's left button (not Enter / A taken as a click while the pointer is on), its release too.
  function P.mouse_left()
    return In(LEFT) or Taken()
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
