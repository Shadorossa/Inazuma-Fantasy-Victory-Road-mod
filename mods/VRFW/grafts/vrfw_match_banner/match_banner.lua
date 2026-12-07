-- ===== EVT VRFW match banner BEGIN =====
VRFW = VRFW or {}
VRFW.match_banner = VRFW.match_banner or {}
VRFW.match_banner.STATE = @crc:CMND_VRFW_RULE_BANNER@
-- Layout units of the keeper bar locators' space (_pos_hp01 (-335, -107), _pos_hp02 (335, -107), 670 apart).
VRFW.match_banner.LOCATOR_SPAN = 670
VRFW.match_banner.TOP = 40               -- the strip's top under the keeper bar locators
VRFW.match_banner.HEIGHT = 72            -- the strip's height (the retail telop's own)
VRFW.match_banner.WIDTH = 1100           -- the strip's width
VRFW.match_banner.SLIDE = 2200           -- how far it slides in and out
VRFW.match_banner.IN_MS = 350
VRFW.match_banner.OUT_MS = 350
VRFW.match_banner.TEXT_SCALE = 0.9
VRFW.match_banner.PROBE_STEP = 100
VRFW.match_banner.PROBE_WAIT = 2
VRFW.match_banner.SETTLE = 1
VRFW.match_banner.SNAP = 2
VRFW.match_banner.LOGS = 0
VRFW.match_banner.MAX_LOGS = 30

-- one local for the whole block (the chunk's local budget is shared): the constants, the state and the functions
local match_banner = {
  LAYER = @crc:vrfw_match_banner@,
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  LOCATORS = {@crc:_pos_hp01@, @crc:_pos_hp02@},
  QUAD = @crc:_camera_telop01@,
  QUAD_W = 350, QUAD_H = 72,                  -- the quad node's size at scale 1 (layout units)
  TEXT = @crc:_text_telop01@,
  TEXT_W = 334, TEXT_H = 70,                  -- the text node's box at scale 1
  GLOBAL_POS = @crc:CMND_GET_MESH_GLOBAL_POSITION@,
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  IS_OPEN = @crc:CMND_IS_OPEN_LAYER@,
  IS_LOADING = @crc:CMND_IS_LOADING_LAYER@,
  OPEN_ARRAY = @crc:CMND_OPEN_LAYER_ARRAY@,
  TEXT_ID = @crc:CMND_VRFW_TEXT_ID@,
  TEXT_GET = @crc:CMND_TEXT_GET@,
  -- Per-instance state (1 strip, 2 text).
  mapping = {}, probe = {}, place = {}, shown = {}, ready = {},
  texts = {},                                 -- text key -> the text in the game's language
  key = nil,                                  -- the text key on the text instance now
  init = false,
  why = nil,
  FEED = "VRFW.feed:VRFW.match_banner",       -- the banners shown so far (Rust, at each banner's start)
  listened = false,                           -- the feed subscription was asked (once per VM)
  deaf = false,                               -- no feed reaches this VM: every frame asks, as without the feed
  active = false,                             -- a banner may show: the state is asked each frame until it ends
}

function match_banner.Log(...)
  if VRFW.match_banner.LOGS >= VRFW.match_banner.MAX_LOGS then
    return
  end
  VRFW.match_banner.LOGS = VRFW.match_banner.LOGS + 1
  VRFW.match_banner.logger = VRFW.match_banner.logger or VRFW.logger.new("match_banner")
  VRFW.match_banner.logger.debug(...)
end

function match_banner.Why(why)
  if match_banner.why ~= why then
    match_banner.why = why
    match_banner.Log("step", why)
  end
end

-- The banner now: {offset, key}, or nil. offset -1 = out at the left, 0 = in place, 1 = out at the right.
function match_banner.Look()
  local shown, since, length, key = VRFW.host.command(VRFW.match_banner.STATE)
  if shown ~= true or type(key) ~= "string" or key == "" then
    return nil
  end
  since, length = tonumber(since) or 0, tonumber(length) or 0
  local s = VRFW.match_banner
  local offset = 0
  if since < s.IN_MS then
    offset = -(1 - VRFW.tween.ease("smoothstep", since / s.IN_MS))
  elseif since > length - s.OUT_MS then
    offset = VRFW.tween.ease("smoothstep", (since - (length - s.OUT_MS)) / s.OUT_MS)
  end
  return {offset = offset, key = key, top = s.TOP, height = s.HEIGHT, slide = s.SLIDE}
end

function match_banner.Text(key)
  if match_banner.texts[key] == nil then
    local id = VRFW.host.command(match_banner.TEXT_ID, key)
    local s = (type(id) == "number" and id ~= 0) and VRFW.host.command(match_banner.TEXT_GET, id) or nil
    match_banner.texts[key] = type(s) == "string" and s or ""
    match_banner.Log("text", key, match_banner.texts[key])
  end
  return match_banner.texts[key]
end

-- instance 1 = the strip (layer instance 0), 2 = the text (layer instance 1)
function match_banner.Node(slot)
  return slot == 1 and match_banner.QUAD or match_banner.TEXT
end

function match_banner.Global(layer, index, node)
  local x, y = VRFW.host.menu_command(match_banner.GLOBAL_POS, layer, index, node)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- Measures a slot's mapping (layer local units -> screen) over a few frames.
function match_banner.Probe(slot)
  if match_banner.mapping[slot] ~= nil then
    return match_banner.mapping[slot] ~= false
  end
  local layer, i, node = match_banner.LAYER, slot - 1, match_banner.Node(slot)
  local p = match_banner.probe[slot]
  if p == nil then
    match_banner.probe[slot] = {stage = 1, wait = VRFW.match_banner.PROBE_WAIT}
    VRFW.host.menu_command(match_banner.SET_SCALE, layer, 1, 1, 1, i)
    VRFW.host.menu_command(match_banner.SET_POS, layer, 0, 0, 0, i)
    return false
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return false
  end
  local x, y = match_banner.Global(layer, i, node)
  if x == nil then
    match_banner.mapping[slot] = false
    match_banner.Log("slot", slot, "no global position for its node: hidden")
    return false
  end
  local step = VRFW.match_banner.PROBE_STEP
  if p.stage == 1 then
    p.x1, p.y1, p.stage, p.wait = x, y, 2, VRFW.match_banner.PROBE_WAIT
    VRFW.host.menu_command(match_banner.SET_POS, layer, step, step, 0, i)
    return false
  end
  if p.stage == 2 then
    p.x2, p.y2, p.stage, p.wait = x, y, 3, VRFW.match_banner.PROBE_WAIT
    VRFW.host.menu_command(match_banner.SET_POS, layer, 0, 0, 0, i)
    VRFW.host.menu_command(match_banner.SET_SCALE, layer, 2, 2, 1, i)
    return false
  end
  local unit_x, unit_y = (p.x2 - p.x1) / step, (p.y2 - p.y1) / step
  if math.abs(unit_x) < 0.05 or math.abs(unit_y) < 0.05 then
    match_banner.mapping[slot] = false
    match_banner.Log("slot", slot, "position does not move its node: hidden")
    return false
  end
  local node_x, node_y = x - p.x1, y - p.y1
  match_banner.mapping[slot] = {unit_x = unit_x, unit_y = unit_y, node_x = node_x, node_y = node_y,
    origin_x = p.x1 - node_x, origin_y = p.y1 - node_y}
  return true
end

-- Returns the screen centre x, the locators' y and the scoreboard's scale.
function match_banner.Box()
  local own_x, own_y = match_banner.Global(match_banner.KEEPER_BARS, 0, match_banner.LOCATORS[1])
  local rival_x = match_banner.Global(match_banner.KEEPER_BARS, 0, match_banner.LOCATORS[2])
  if own_x == nil or rival_x == nil then
    return nil
  end
  local board_x = (rival_x - own_x) / VRFW.match_banner.LOCATOR_SPAN
  if math.abs(board_x) < 0.05 then
    return nil
  end
  return (own_x + rival_x) / 2, own_y, board_x
end

-- A slot's local position and scale so that its node's box fits the banner's box.
function match_banner.Target(slot, map, look)
  local centre_x, locator_y, board_x = match_banner.Box()
  if centre_x == nil then
    return nil
  end
  local board_y = board_x * map.unit_y / map.unit_x
  local width, height, source_w, source_h
  if slot == 1 then
    width, height = VRFW.match_banner.WIDTH, look.height
    source_w, source_h = match_banner.QUAD_W, match_banner.QUAD_H
  else
    width = VRFW.match_banner.WIDTH * VRFW.match_banner.TEXT_SCALE
    height = match_banner.TEXT_H * VRFW.match_banner.TEXT_SCALE
    source_w, source_h = match_banner.TEXT_W, match_banner.TEXT_H
  end
  local top = look.top + (slot == 1 and 0 or (look.height - height) / 2)
  local target_x = centre_x + (look.offset * look.slide - width / 2) * board_x
  local target_y = locator_y - top * board_y
  local sx = width * board_x / (map.unit_x * source_w)
  local sy = height * board_y / (map.unit_y * source_h)
  local px = (target_x - map.origin_x) / map.unit_x - sx * map.node_x / map.unit_x
  local py = (target_y - map.origin_y) / map.unit_y - sy * map.node_y / map.unit_y
  return px, py, sx, sy
end

-- Places a slot; answers whether it sits where it should (shown from then on).
function match_banner.Place(slot, look)
  local layer, i = match_banner.LAYER, slot - 1
  local map = match_banner.mapping[slot]
  local place = match_banner.place[slot]
  if place and place.wait > 0 then
    place.wait = place.wait - 1
    return place.settled
  end
  if place then
    local x, y = match_banner.Global(layer, i, match_banner.Node(slot))
    if x ~= nil then
      local origin_x = x - map.unit_x * place.px - place.sx * map.node_x
      local origin_y = y - map.unit_y * place.py - place.sy * map.node_y
      local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
      if math.abs(error_x) <= VRFW.match_banner.SNAP and math.abs(error_y) <= VRFW.match_banner.SNAP then
        place.settled = true
      end
      if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
        map.origin_x, map.origin_y = origin_x, origin_y
      end
    end
  end
  local px, py, sx, sy = match_banner.Target(slot, map, look)
  if px == nil then
    return false
  end
  if place == nil or math.abs(place.px - px) > 0.05 or math.abs(place.py - py) > 0.05 or math.abs(place.sx - sx) > 0.0005
      or math.abs(place.sy - sy) > 0.0005 then
    VRFW.host.menu_command(match_banner.SET_SCALE, layer, sx, sy, 1, i)
    VRFW.host.menu_command(match_banner.SET_POS, layer, px, py, 0, i)
    place = {px = px, py = py, sx = sx, sy = sy, wait = VRFW.match_banner.SETTLE,
      settled = place ~= nil and place.settled, frames = place ~= nil and place.frames + 1 or 0}
    match_banner.place[slot] = place
  end
  return place.settled or place.frames > 1
end

-- The strip keeps the retail telop's quad, without text; the text instance shows the text only.
function match_banner.Prepare(slot)
  local layer, i = match_banner.LAYER, slot - 1
  match_banner.ready[slot] = true
  if slot == 1 then
    VRFW.host.menu_command(match_banner.SET_TEXT, layer, match_banner.TEXT, "", i)
  else
    VRFW.host.menu_command(match_banner.MESH_VISIBLE, layer, match_banner.QUAD, false, i)
  end
end

function match_banner.Hide(slot)
  if match_banner.shown[slot] then
    match_banner.shown[slot] = false
    VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, false)
  end
end

function match_banner.HideAll()
  for slot = 1, 2 do
    match_banner.Hide(slot)
    if match_banner.place[slot] then
      match_banner.place[slot].frames = 0
    end
  end
end

-- Subscribes this VM to the feed once; a VM no feed reaches asks every frame.
function match_banner.Listen()
  match_banner.listened = true
  local events = VRFW.menu_event
  local owner = "VRFW.match_banner@" .. tostring(match_banner):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(match_banner.FEED, 0, owner, function() match_banner.active = true end,
      function() match_banner.active = true end)
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    match_banner.deaf = true
    match_banner.Log("no menu feed reaches this menu: the banner state is asked every frame")
  end
end

function match_banner.Step()
  if not match_banner.listened then
    match_banner.Listen()
  end
  if not (match_banner.active or match_banner.deaf) then
    return
  end
  local look = match_banner.Look()
  if look == nil then
    match_banner.active = false
    match_banner.Why("no banner")
    match_banner.HideAll()
    return
  end
  if VRFW.host.menu_command(match_banner.IS_OPEN, match_banner.KEEPER_BARS, 0) ~= true then
    match_banner.Why("keeper bar layer closed")
    match_banner.HideAll()
    return
  end
  if VRFW.host.menu_command(match_banner.IS_OPEN, match_banner.LAYER) ~= true then
    for slot = 1, 2 do
      match_banner.ready[slot], match_banner.shown[slot] = false, false
      match_banner.mapping[slot], match_banner.probe[slot], match_banner.place[slot] = nil, nil, nil
    end
    match_banner.init, match_banner.key = false, nil
    VRFW.host.menu_command(match_banner.OPEN_ARRAY, match_banner.LAYER)
    match_banner.Why("opening the layer")
    return
  end
  if VRFW.host.menu_command(match_banner.IS_LOADING, match_banner.LAYER) == true then
    match_banner.Why("layer loading")
    return
  end
  if not match_banner.init then
    match_banner.init = true
    for slot = 1, 2 do
      VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, false)
      match_banner.shown[slot] = false
    end
  end
  for slot = 1, 2 do
    if not match_banner.ready[slot] then
      match_banner.Prepare(slot)
    end
    match_banner.Probe(slot)
  end
  if match_banner.key ~= look.key then
    match_banner.key = look.key
    VRFW.host.menu_command(match_banner.SET_TEXT, match_banner.LAYER, match_banner.TEXT, match_banner.Text(look.key), 1)
  end
  match_banner.Why("drawing")
  for slot = 1, 2 do
    if match_banner.mapping[slot] and match_banner.Place(slot, look) and not match_banner.shown[slot] then
      match_banner.shown[slot] = true
      VRFW.host.menu_command(match_banner.LAYER_VISIBLE, match_banner.LAYER, slot - 1, true)
    end
  end
end

-- Runs every frame of the match HUD.
@HUD_FRAME@
-- frame-calls: asks the banner state only from a banner's start (the feed VRFW.match_banner) until it ends; idle frames call nothing
VRFW.hud_frame.on(function() match_banner.Step() end)
-- ===== EVT VRFW match banner END =====
