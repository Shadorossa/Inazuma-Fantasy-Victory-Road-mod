-- ===== EVT Furor banner BEGIN =====
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Furor = VictoryRoadDeluxe.Furor or {}
VictoryRoadDeluxe.Furor.banner = VictoryRoadDeluxe.Furor.banner or {}
VictoryRoadDeluxe.Furor.banner.KEY = "VictoryRoadDeluxe.furor_gauge"
VictoryRoadDeluxe.Furor.banner.CMD = @crc:CMND_VRFW_TEAM_MOMENTUM@
VictoryRoadDeluxe.Furor.banner.TIMING = @crc:CMND_VICTORYROADDELUXE_FUROR_BANNER@
VictoryRoadDeluxe.Furor.banner.TEXT_KEY = "VictoryRoadDeluxe.furor_phase_banner"
VictoryRoadDeluxe.Furor.banner.ATLAS_PATH = "#/menu/02_btl/furor_banner/furor_banner.g4tx"
VictoryRoadDeluxe.Furor.banner.ATLAS = 3721170083 --[[#/menu/02_btl/furor_banner/furor_banner.g4tx]]
VictoryRoadDeluxe.Furor.banner.SPRITE = @crc:furor_banner_strip@
-- Layout units of the keeper bar locators' space (_pos_hp01 (-335, -107), _pos_hp02 (335, -107), 670 apart).
VictoryRoadDeluxe.Furor.banner.LOCATOR_SPAN = 670
VictoryRoadDeluxe.Furor.banner.TOP = 40
VictoryRoadDeluxe.Furor.banner.HEIGHT = 56
VictoryRoadDeluxe.Furor.banner.SLIDE = 3000
VictoryRoadDeluxe.Furor.banner.WIDTH = 3000
VictoryRoadDeluxe.Furor.banner.TEXT_SCALE = 0.9
VictoryRoadDeluxe.Furor.banner.PROBE_STEP = 100
VictoryRoadDeluxe.Furor.banner.PROBE_WAIT = 2
VictoryRoadDeluxe.Furor.banner.SETTLE = 1
VictoryRoadDeluxe.Furor.banner.SNAP = 2
VictoryRoadDeluxe.Furor.banner.LOGS = 0
VictoryRoadDeluxe.Furor.banner.MAX_LOGS = 30

-- one local for the whole block (the chunk's local budget is shared)
local furor_banner = {
  LAYER = @crc:furor_banner@,
  KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@,
  LOCATORS = {@crc:_pos_hp01@, @crc:_pos_hp02@},
  QUAD = @crc:_camera_telop01@,
  QUAD_W = 350, QUAD_H = 72,                  -- the quad node's size at scale 1 (layout units)
  TEXT = @crc:_text_telop01@,
  TEXT_W = 334, TEXT_H = 70,                  -- the text node's box at scale 1
  TEXTURE_SLOT = @crc:camera_telop01@,        -- the quad's texture slot
  GLOBAL_POS = @crc:CMND_GET_MESH_GLOBAL_POSITION@,
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  IS_LOADING = @crc:CMND_IS_LOADING_LAYER@,
  OPEN_ARRAY = @crc:CMND_OPEN_LAYER_ARRAY@,
  -- Per-instance state (1 strip, 2 text).
  mapping = {}, probe = {}, place = {}, shown = {}, ready = {},
  PAINT = "VictoryRoadDeluxe.furor_banner",   -- the id of the strip's paint and of its atlas wait (VRFW.paint)
  texture_asked = false,                      -- True once the strip atlas was requested.
  text = nil,                                 -- the banner text (read once per HUD)
  init = false,
  why = nil,
  -- The menu feeds: the gauge (VRFW's team_momentum.lua; numbers only in a match) and the banner count (the furor
  -- banner script; one more per phase start). The timing is asked only from a banner start until it ends.
  GAUGE_FEED = "VRFW.feed:VRFW.team_momentum." .. VictoryRoadDeluxe.Furor.banner.KEY,
  BANNER_FEED = "VRFW.feed:VictoryRoadDeluxe.furor_banner",
  listened = false,                           -- the feed subscriptions were asked (once per VM)
  deaf = false,                               -- no feed reaches this VM: every frame asks, as without the feeds
  gauge = nil,                                -- the gauge feed's state: nil (none heard yet), true (match), false
  active = true,                              -- a banner may show: the timing is asked
}

local Banner = {}                    -- this graft's functions

function Banner.Log(...)
  if VictoryRoadDeluxe.Furor.banner.LOGS >= VictoryRoadDeluxe.Furor.banner.MAX_LOGS then
    return
  end
  VictoryRoadDeluxe.Furor.banner.LOGS = VictoryRoadDeluxe.Furor.banner.LOGS + 1
  VictoryRoadDeluxe.Furor.banner.logger = VictoryRoadDeluxe.Furor.banner.logger or VRFW.logger.new("furor_banner")
  VictoryRoadDeluxe.Furor.banner.logger.debug(...)
end

function Banner.Why(why)
  if furor_banner.why ~= why then
    furor_banner.why = why
    Banner.Log("step", why)
  end
end

-- The gauge feed's delivery: numbers while a match runs.
function Banner.Gauge(...)
  furor_banner.gauge = select("#", ...) > 0
end

-- Subscribes this VM to the feeds once.
function Banner.Listen()
  furor_banner.listened = true
  local events = VRFW.menu_event
  local owner = "VictoryRoadDeluxe.furor_banner@" .. tostring(furor_banner):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(furor_banner.GAUGE_FEED, 0, owner, Banner.Gauge)
    if ok or why == events.LATER then
      ok, why = events.on(furor_banner.BANNER_FEED, 0, owner, function() furor_banner.active = true end)
    end
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    furor_banner.deaf = true
    Banner.Log("no menu feed reaches this menu: the gauge and the timing are asked every frame")
  end
end

-- Returns whether a match runs.
function Banner.InMatch()
  if not furor_banner.listened then
    Banner.Listen()
  end
  if furor_banner.gauge ~= nil and not furor_banner.deaf then
    return furor_banner.gauge
  end
  for _, side in ipairs({-1, -2}) do
    local has = VRFW.host.command(VictoryRoadDeluxe.Furor.banner.CMD, VictoryRoadDeluxe.Furor.banner.KEY, side)
    if has == true then
      return true
    end
  end
  return false
end

function Banner.Timing()
  local shown, offset, slide, top, height = VRFW.host.command(VictoryRoadDeluxe.Furor.banner.TIMING)
  if shown ~= true then
    return nil
  end
  return {offset = tonumber(offset) or 0, slide = tonumber(slide) or VictoryRoadDeluxe.Furor.banner.SLIDE,
    top = tonumber(top) or VictoryRoadDeluxe.Furor.banner.TOP, height = tonumber(height) or VictoryRoadDeluxe.Furor.banner.HEIGHT}
end

function Banner.Text()
  if furor_banner.text == nil then
    furor_banner.text = VRFW.host.text(VictoryRoadDeluxe.Furor.banner.TEXT_KEY)
    Banner.Log("text", furor_banner.text)
  end
  return furor_banner.text
end

-- instance 1 = the strip (layer instance 0), 2 = the text (layer instance 1)
function Banner.Node(slot)
  return slot == 1 and furor_banner.QUAD or furor_banner.TEXT
end

function Banner.Global(layer, index, node)
  local x, y = VRFW.host.menu_command(furor_banner.GLOBAL_POS, layer, index, node)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- Measures a slot's mapping.
function Banner.Probe(slot)
  if furor_banner.mapping[slot] ~= nil then
    return furor_banner.mapping[slot] ~= false
  end
  local layer, i, node = furor_banner.LAYER, slot - 1, Banner.Node(slot)
  local p = furor_banner.probe[slot]
  if p == nil then
    furor_banner.probe[slot] = {stage = 1, wait = VictoryRoadDeluxe.Furor.banner.PROBE_WAIT}
    VRFW.host.menu_command(furor_banner.SET_SCALE, layer, 1, 1, 1, i)
    VRFW.host.menu_command(furor_banner.SET_POS, layer, 0, 0, 0, i)
    return false
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return false
  end
  local x, y = Banner.Global(layer, i, node)
  if x == nil then
    furor_banner.mapping[slot] = false
    Banner.Log("slot", slot, "no global position for its node: hidden")
    return false
  end
  local step = VictoryRoadDeluxe.Furor.banner.PROBE_STEP
  if p.stage == 1 then
    p.x1, p.y1, p.stage, p.wait = x, y, 2, VictoryRoadDeluxe.Furor.banner.PROBE_WAIT
    VRFW.host.menu_command(furor_banner.SET_POS, layer, step, step, 0, i)
    return false
  end
  if p.stage == 2 then
    p.x2, p.y2, p.stage, p.wait = x, y, 3, VictoryRoadDeluxe.Furor.banner.PROBE_WAIT
    VRFW.host.menu_command(furor_banner.SET_POS, layer, 0, 0, 0, i)
    VRFW.host.menu_command(furor_banner.SET_SCALE, layer, 2, 2, 1, i)
    return false
  end
  local unit_x, unit_y = (p.x2 - p.x1) / step, (p.y2 - p.y1) / step
  if math.abs(unit_x) < 0.05 or math.abs(unit_y) < 0.05 then
    furor_banner.mapping[slot] = false
    Banner.Log("slot", slot, "position does not move its node: hidden")
    return false
  end
  local node_x, node_y = x - p.x1, y - p.y1
  furor_banner.mapping[slot] = {unit_x = unit_x, unit_y = unit_y, node_x = node_x, node_y = node_y,
    origin_x = p.x1 - node_x, origin_y = p.y1 - node_y}
  Banner.Log("slot", slot, "mapping unit", string.format("%.3f %.3f", unit_x, unit_y), "origin",
    string.format("%.1f %.1f", p.x1 - node_x, p.y1 - node_y))
  return true
end

-- Returns the screen box of the banner.
function Banner.Box()
  local own_x, own_y = Banner.Global(furor_banner.KEEPER_BARS, 0, furor_banner.LOCATORS[1])
  local rival_x = Banner.Global(furor_banner.KEEPER_BARS, 0, furor_banner.LOCATORS[2])
  if own_x == nil or rival_x == nil then
    return nil
  end
  local board_x = (rival_x - own_x) / VictoryRoadDeluxe.Furor.banner.LOCATOR_SPAN
  if math.abs(board_x) < 0.05 then
    return nil
  end
  return (own_x + rival_x) / 2, own_y, board_x
end

-- Computes a slot's local position and scale so that its node's box (width x height layout units of the scoreboard) fits.
function Banner.Target(slot, map, look)
  local centre_x, locator_y, board_x = Banner.Box()
  if centre_x == nil then
    return nil
  end
  local board_y = board_x * map.unit_y / map.unit_x
  local width, height, source_w, source_h
  if slot == 1 then
    width, height = VictoryRoadDeluxe.Furor.banner.WIDTH, look.height
    source_w, source_h = furor_banner.QUAD_W, furor_banner.QUAD_H
  else
    width = furor_banner.TEXT_W * VictoryRoadDeluxe.Furor.banner.TEXT_SCALE
    height = furor_banner.TEXT_H * VictoryRoadDeluxe.Furor.banner.TEXT_SCALE
    source_w, source_h = furor_banner.TEXT_W, furor_banner.TEXT_H
  end
  -- the text box centred on the strip
  local top = look.top + (slot == 1 and 0 or (look.height - height) / 2)
  -- Applies the slide.
  local target_x = centre_x + (look.offset * look.slide - width / 2) * board_x
  local target_y = locator_y - top * board_y
  local sx = width * board_x / (map.unit_x * source_w)
  local sy = height * board_y / (map.unit_y * source_h)
  local px = (target_x - map.origin_x) / map.unit_x - sx * map.node_x / map.unit_x
  local py = (target_y - map.origin_y) / map.unit_y - sy * map.node_y / map.unit_y
  return px, py, sx, sy
end

-- Places a slot.
function Banner.Place(slot, look)
  local layer, i = furor_banner.LAYER, slot - 1
  local map = furor_banner.mapping[slot]
  local place = furor_banner.place[slot]
  if place and place.offset ~= look.offset then
    local px, py, sx, sy = Banner.Target(slot, map, look)
    if px == nil then
      return false
    end
    VRFW.host.menu_command(furor_banner.SET_SCALE, layer, sx, sy, 1, i)
    VRFW.host.menu_command(furor_banner.SET_POS, layer, px, py, 0, i)
    place.px, place.py, place.sx, place.sy, place.offset = px, py, sx, sy, look.offset
    place.wait, place.frames = VictoryRoadDeluxe.Furor.banner.SETTLE, (place.frames or 0) + 1
    return place.frames > 1
  end
  if place and place.wait > 0 then
    place.wait = place.wait - 1
    return place.settled
  end
  if place then
    local x, y = Banner.Global(layer, i, Banner.Node(slot))
    if x ~= nil then
      local origin_x = x - map.unit_x * place.px - place.sx * map.node_x
      local origin_y = y - map.unit_y * place.py - place.sy * map.node_y
      local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
      if math.abs(error_x) <= VictoryRoadDeluxe.Furor.banner.SNAP and math.abs(error_y) <= VictoryRoadDeluxe.Furor.banner.SNAP then
        place.settled = true
      end
      if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
        map.origin_x, map.origin_y = origin_x, origin_y
      end
    end
  end
  local px, py, sx, sy = Banner.Target(slot, map, look)
  if px == nil then
    return false
  end
  if place == nil or math.abs(place.px - px) > 0.05 or math.abs(place.py - py) > 0.05 or math.abs(place.sx - sx) > 0.0005
      or math.abs(place.sy - sy) > 0.0005 then
    VRFW.host.menu_command(furor_banner.SET_SCALE, layer, sx, sy, 1, i)
    VRFW.host.menu_command(furor_banner.SET_POS, layer, px, py, 0, i)
    if place == nil then
      Banner.Log("slot", slot, "pos scale", string.format("%.1f %.1f / %.3f %.3f", px, py, sx, sy))
    end
    place = {px = px, py = py, sx = sx, sy = sy, wait = VictoryRoadDeluxe.Furor.banner.SETTLE, settled = place ~= nil and place.settled,
      offset = look.offset, frames = place ~= nil and place.frames or 0}
    furor_banner.place[slot] = place
  end
  return place.settled or place.frames > 1
end

-- Paints a slot's look on instance i of the layer (a VRFW.paint paint).
function Banner.Paint(slot, layer, i)
  if slot == 1 then
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, VictoryRoadDeluxe.Furor.banner.ATLAS, VictoryRoadDeluxe.Furor.banner.SPRITE, furor_banner.TEXTURE_SLOT, 0, i)
    VRFW.host.menu_command(furor_banner.SET_TEXT, layer, furor_banner.TEXT, "", i)
  else
    VRFW.host.menu_command(furor_banner.MESH_VISIBLE, layer, furor_banner.QUAD, false, i)
    VRFW.host.menu_command(furor_banner.SET_TEXT, layer, furor_banner.TEXT, Banner.Text(), i)
  end
end

function Banner.Hide(slot)
  if furor_banner.shown[slot] then
    furor_banner.shown[slot] = false
    VRFW.host.menu_command(furor_banner.LAYER_VISIBLE, furor_banner.LAYER, slot - 1, false)
  end
end

function Banner.HideAll()
  for slot = 1, 2 do
    Banner.Hide(slot)
  end
end

-- Paints a slot's look through VRFW.paint: now when its instance is set up, else at its setup, and after every reset.
function Banner.Prepare(slot)
  furor_banner.ready[slot] = true
  VRFW.paint.on(furor_banner.LAYER, slot - 1, furor_banner.PAINT, function(layer, i)
    Banner.Paint(slot, layer, i)
  end)
end

-- Returns whether the strip atlas (the mod's own G4TX) is in; asks for it once (VRFW.paint.texture).
function Banner.TextureReady()
  if not furor_banner.texture_asked then
    furor_banner.texture_asked = true
    VRFW.paint.texture(VictoryRoadDeluxe.Furor.banner.ATLAS_PATH, furor_banner.PAINT, function(path)
      Banner.Log("atlas in", path)
    end)
  end
  return VRFW.paint.texture_in(VictoryRoadDeluxe.Furor.banner.ATLAS_PATH)
end

function Banner.Step()
  if VRFW.host.layers.open(furor_banner.KEEPER_BARS, 0) ~= true then
    Banner.Why("keeper bar layer closed")
    Banner.HideAll()
    return
  end
  if not Banner.InMatch() then
    Banner.Why("no gauge answer (no match / module off)")
    Banner.HideAll()
    return
  end
  if VRFW.host.layers.open(furor_banner.LAYER) ~= true then
    for slot = 1, 2 do
      furor_banner.ready[slot], furor_banner.shown[slot] = false, false
      furor_banner.mapping[slot], furor_banner.probe[slot], furor_banner.place[slot] = nil, nil, nil
    end
    furor_banner.init, furor_banner.text = false, nil
    VRFW.host.menu_command(furor_banner.OPEN_ARRAY, furor_banner.LAYER)
    Banner.Why("opening the layer")
    return
  end
  if VRFW.host.menu_command(furor_banner.IS_LOADING, furor_banner.LAYER) == true then
    Banner.Why("layer loading")
    return
  end
  -- Opens the layer with its instances visible at the retail telop's own place.
  if not furor_banner.init then
    furor_banner.init = true
    for slot = 1, 2 do
      VRFW.host.menu_command(furor_banner.LAYER_VISIBLE, furor_banner.LAYER, slot - 1, false)
      furor_banner.shown[slot] = false
    end
    Banner.Log("layer open: instances hidden")
  end
  if not Banner.TextureReady() then
    Banner.Why("strip atlas loading")
    Banner.HideAll()
    return
  end
  for slot = 1, 2 do
    if not furor_banner.ready[slot] then
      Banner.Prepare(slot)
    end
    Banner.Probe(slot)
  end
  local look = (furor_banner.active or furor_banner.deaf) and Banner.Timing() or nil
  if look == nil then
    furor_banner.active = false
    Banner.Why("no banner")
    Banner.HideAll()
    for slot = 1, 2 do
      if furor_banner.place[slot] then
        furor_banner.place[slot].frames = 0
      end
    end
    return
  end
  Banner.Why("drawing")
  for slot = 1, 2 do
    if furor_banner.mapping[slot] and Banner.Place(slot, look) and not furor_banner.shown[slot] then
      furor_banner.shown[slot] = true
      VRFW.host.menu_command(furor_banner.LAYER_VISIBLE, furor_banner.LAYER, slot - 1, true)
      Banner.Log("shown", slot)
    end
  end
end

-- Runs every frame of the match HUD.
@HUD_FRAME@
VRFW.hud_frame.on(function() Banner.Step() end)
-- ===== EVT Furor banner END =====
