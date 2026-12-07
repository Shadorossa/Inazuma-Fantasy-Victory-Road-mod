-- ===== EVT VictoryRoadDeluxe keeper barrier hud BEGIN =====
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.GoalkeeperBarrier = VictoryRoadDeluxe.GoalkeeperBarrier or {}
VictoryRoadDeluxe.GoalkeeperBarrier.hud = VictoryRoadDeluxe.GoalkeeperBarrier.hud or {}
VictoryRoadDeluxe.GoalkeeperBarrier.hud.CMD = @crc:CMND_VICTORYROADDELUXE_KEEPER_BARRIER_GET@
-- Places each keeper bar in its locator's space (layout units, y up).
VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_LEFT = -182
VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_TOP = 12
VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_WIDTH = 364
VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_HEIGHT = 24
VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOCATOR_SPAN = 670           -- x distance from _pos_hp01 (-335) to _pos_hp02 (335), layout units
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHARE = {25, 25}             -- per side: the barrier share of the bar in % (from the command)
VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_RATE = @crc:CMND_GET_SOCCER_TEAM_INFO@        -- the retail keeper bar fill: (3 own / 4 rival) -> ok, rate 0..1
VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DX = 0                 -- extra offset of the rival's segment (layout units)
VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DY = 0
VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_STEP = 100
VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_WAIT = 2               -- frames between a probe change and its reading
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SETTLE = 1                   -- frames between a placement and its check
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SNAP = 2                     -- screen units: a segment this close to its target is shown
VictoryRoadDeluxe.GoalkeeperBarrier.hud.FILL_FRAMES = 10             -- frames after a show in which the meshes are set up every frame
VictoryRoadDeluxe.GoalkeeperBarrier.hud.FILL_EVERY = 30
VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_TRIES = 6
VictoryRoadDeluxe.GoalkeeperBarrier.hud.UNIT_TOLERANCE = 0.02        -- relative difference of the x and y units accepted as uniform
VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOGS = 0
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN = {false, false}
VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST = {nil, nil}
VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING = {nil, nil}         -- per instance: measured mapping, false = not measurable
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITE = {nil, nil}
-- generated BEGIN
VictoryRoadDeluxe.GoalkeeperBarrier.hud.STEPS = 29
VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_X = {11, 263}
VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_ROW = 8
VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_W = 89
VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_H = 7
VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITES = {
  [0] = {@crc:goalkeeper_barrier_own_01@, @crc:goalkeeper_barrier_own_02@, @crc:goalkeeper_barrier_own_03@, @crc:goalkeeper_barrier_own_04@, @crc:goalkeeper_barrier_own_05@, @crc:goalkeeper_barrier_own_06@, @crc:goalkeeper_barrier_own_07@, @crc:goalkeeper_barrier_own_08@, @crc:goalkeeper_barrier_own_09@, @crc:goalkeeper_barrier_own_10@, @crc:goalkeeper_barrier_own_11@, @crc:goalkeeper_barrier_own_12@, @crc:goalkeeper_barrier_own_13@, @crc:goalkeeper_barrier_own_14@, @crc:goalkeeper_barrier_own_15@, @crc:goalkeeper_barrier_own_16@, @crc:goalkeeper_barrier_own_17@, @crc:goalkeeper_barrier_own_18@, @crc:goalkeeper_barrier_own_19@, @crc:goalkeeper_barrier_own_20@, @crc:goalkeeper_barrier_own_21@, @crc:goalkeeper_barrier_own_22@, @crc:goalkeeper_barrier_own_23@, @crc:goalkeeper_barrier_own_24@, @crc:goalkeeper_barrier_own_25@, @crc:goalkeeper_barrier_own_26@, @crc:goalkeeper_barrier_own_27@, @crc:goalkeeper_barrier_own_28@, @crc:goalkeeper_barrier_own_29@},
  [1] = {@crc:goalkeeper_barrier_rival_01@, @crc:goalkeeper_barrier_rival_02@, @crc:goalkeeper_barrier_rival_03@, @crc:goalkeeper_barrier_rival_04@, @crc:goalkeeper_barrier_rival_05@, @crc:goalkeeper_barrier_rival_06@, @crc:goalkeeper_barrier_rival_07@, @crc:goalkeeper_barrier_rival_08@, @crc:goalkeeper_barrier_rival_09@, @crc:goalkeeper_barrier_rival_10@, @crc:goalkeeper_barrier_rival_11@, @crc:goalkeeper_barrier_rival_12@, @crc:goalkeeper_barrier_rival_13@, @crc:goalkeeper_barrier_rival_14@, @crc:goalkeeper_barrier_rival_15@, @crc:goalkeeper_barrier_rival_16@, @crc:goalkeeper_barrier_rival_17@, @crc:goalkeeper_barrier_rival_18@, @crc:goalkeeper_barrier_rival_19@, @crc:goalkeeper_barrier_rival_20@, @crc:goalkeeper_barrier_rival_21@, @crc:goalkeeper_barrier_rival_22@, @crc:goalkeeper_barrier_rival_23@, @crc:goalkeeper_barrier_rival_24@, @crc:goalkeeper_barrier_rival_25@, @crc:goalkeeper_barrier_rival_26@, @crc:goalkeeper_barrier_rival_27@, @crc:goalkeeper_barrier_rival_28@, @crc:goalkeeper_barrier_rival_29@},
}
-- generated END

local BARRIER_LAYER = @crc:victoryroaddeluxe_barrier@
local BARRIER_KEEPER_BARS = @crc:soccer00_01_kp_scoreboard_kp@
local BARRIER_MESH_FRAME = @crc:_hp_base01@
local BARRIER_MESH_FILL = @crc:_hp_bar02@
local BARRIER_MESH_LABEL = @crc:_gtxt_stamina01@
local BARRIER_MESH_TRAIL = @crc:_hp_empty01@
local BARRIER_ATLAS = 1653991639 --[[#/menu/02_btl/goalkeeper_barrier_hud/goalkeeper_barrier_hud.g4tx: the mod's own atlas]]
local BARRIER_TEXTURE_SLOT = @crc:hp_base01@ -- the frame's texture slot
-- Measured placement.
local barrier_hud = {
  DRAW_NODE = @crc:_hp_base01@, -- the frame quad that draws the segment
  LOCATORS = {@crc:_pos_hp01@, @crc:_pos_hp02@},
  GLOBAL_POS = @crc:CMND_GET_MESH_GLOBAL_POSITION@,
  SET_POS = @crc:CMND_SET_LAYER_LOCAL_POS@,
  SET_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,
  probe = {nil, nil},
  place = {nil, nil},
  fill = {0, 0},
  fill_logged = {false, false},
  tries = {0, 0},         -- per instance: probes made
  state = {nil, nil},     -- per side: what it draws, logged on a change
  -- The barrier script's menu feed: own %, rival % (-1 = none), share %, own / rival keeper bar known (1 / 0).
  FEED = "VRFW.feed:VictoryRoadDeluxe.keeper_barrier",
  feed = {},              -- the last delivered numbers
  heard = false,          -- a delivery came: the barrier is read from it; the command only hands the keeper bar over
  listened = false,       -- the feed subscription was asked (once per VM)
  sent = {nil, nil},      -- per side: the keeper bar rate last handed to the script
}
-- The source gauge's frame quad _hp_base01.
local BARRIER_SOURCE_X, BARRIER_SOURCE_Y, BARRIER_SOURCE_W, BARRIER_SOURCE_H = 94, -816, 476, 44
local barrier_ready = {false, false, init = false}

local Barrier = {}                    -- this graft's functions

function Barrier.Log(...)
  if VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOGS >= 40 or type(funcLuaCommand) ~= "function" then
    return
  end
  VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOGS = VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOGS + 1
  VictoryRoadDeluxe.GoalkeeperBarrier.hud.logger = VictoryRoadDeluxe.GoalkeeperBarrier.hud.logger or VRFW.logger.new("keeper_barrier_hud")
  VictoryRoadDeluxe.GoalkeeperBarrier.hud.logger.debug(...)
end

-- Returns the barrier of side 1 (own) or 2 (rival).
-- The feed's delivery: the barriers changed (no numbers: no match).
function Barrier.Feed(...)
  local feed, n = barrier_hud.feed, select("#", ...)
  for i = 1, n do
    feed[i] = select(i, ...)
  end
  for i = #feed, n + 1, -1 do
    feed[i] = nil
  end
  barrier_hud.heard = true
end

-- Subscribes this VM to the feed once; until a delivery comes (or in a VM no feed reaches) the barrier is asked.
function Barrier.Listen()
  barrier_hud.listened = true
  local events = VRFW.menu_event
  local owner = "VictoryRoadDeluxe.goalkeeper_barrier_hud@" .. tostring(barrier_hud):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(barrier_hud.FEED, 0, owner, Barrier.Feed)
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    Barrier.Log("no menu feed reaches this menu: the barrier is asked every frame")
  end
end

-- The barrier % of a side (1 own, 2 rival) from the feed; the keeper bar goes to the script only when it changed or
-- the script does not know it.
function Barrier.FedValue(side, bar_rate)
  local feed = barrier_hud.feed
  if feed[1] == nil then
    barrier_hud.sent[side] = nil
    return nil
  end
  if bar_rate ~= nil and (bar_rate ~= barrier_hud.sent[side] or feed[3 + side] ~= 1) then
    barrier_hud.sent[side] = bar_rate
    VRFW.host.command(VictoryRoadDeluxe.GoalkeeperBarrier.hud.CMD, side == 1 and -1 or -2, bar_rate)
  end
  local percent, share = feed[side], feed[3]
  if type(share) == "number" and share > 0 and share <= 100 then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHARE[side] = share
  end
  if type(percent) ~= "number" or percent < 0 then
    return nil
  end
  return math.max(0, math.min(100, percent))
end

function Barrier.Value(side)
  if type(funcLuaCommand) ~= "function" then
    return nil
  end
  -- Reads the keeper bar as the scoreboard draws it (the retail UpdateScoreboardKeeperHp's own read).
  local has_bar, bar_rate = VRFW.host.command(VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_RATE, side == 1 and 3 or 4)
  if not has_bar or type(bar_rate) ~= "number" then
    bar_rate = nil
  end
  if not barrier_hud.listened then
    Barrier.Listen()
  end
  if barrier_hud.heard then
    return Barrier.FedValue(side, bar_rate)
  end
  local has, percent, _, _, _, share = VRFW.host.command(VictoryRoadDeluxe.GoalkeeperBarrier.hud.CMD, side == 1 and -1 or -2, bar_rate)
  if has ~= true or type(percent) ~= "number" then
    return nil
  end
  if type(share) == "number" and share > 0 and share <= 100 then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHARE[side] = share
  end
  return math.max(0, math.min(100, percent))
end

-- Returns the left edge of a segment (FOOTBALL_BARRIER_QUAD_*).
function Barrier.SegmentLeft(i, width)
  return VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_LEFT + VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_X[i + 1]
end

-- the top of the quad in its locator's space (layout units, y up)
function Barrier.QuadTop()
  return VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_TOP - VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_ROW
end

function Barrier.LayerPos(i, width)
  local sx, sy = width / BARRIER_SOURCE_W, VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_H / BARRIER_SOURCE_H
  local left = Barrier.SegmentLeft(i, width)
  local dx, dy = 0, 0
  if i == 1 then
    dx, dy = VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DX, VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DY
  end
  return left - BARRIER_SOURCE_X * sx + dx, Barrier.QuadTop() - BARRIER_SOURCE_Y * sy + dy, sx, sy
end

function Barrier.Global(layer, index, node)
  local x, y = VRFW.host.menu_command(barrier_hud.GLOBAL_POS, layer, index, node)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- Measures the mapping at position 0 and scale 1, position step and scale 1, and position 0 and scale 2.
function Barrier.Probe(i)
  if VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING[i + 1] ~= nil then
    return true
  end
  local p = barrier_hud.probe[i + 1]
  if p == nil then
    barrier_hud.probe[i + 1] = {stage = 1, wait = VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_WAIT}
    VRFW.host.menu_command(barrier_hud.SET_SCALE, BARRIER_LAYER, 1, 1, 1, i)
    VRFW.host.menu_command(barrier_hud.SET_POS, BARRIER_LAYER, 0, 0, 0, i)
    return false
  end
  if p.wait > 0 then
    p.wait = p.wait - 1
    return false
  end
  local x, y = Barrier.Global(BARRIER_LAYER, i, barrier_hud.DRAW_NODE)
  if x == nil then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING[i + 1] = false
    Barrier.Log("instance", i, "no global position for the frame node: static placement")
    return true
  end
  local step = VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_STEP
  if p.stage == 1 then
    p.x1, p.y1, p.stage, p.wait = x, y, 2, VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_WAIT
    VRFW.host.menu_command(barrier_hud.SET_POS, BARRIER_LAYER, step, step, 0, i)
    return false
  end
  if p.stage == 2 then
    p.x2, p.y2, p.stage, p.wait = x, y, 3, VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_WAIT
    VRFW.host.menu_command(barrier_hud.SET_POS, BARRIER_LAYER, 0, 0, 0, i)
    VRFW.host.menu_command(barrier_hud.SET_SCALE, BARRIER_LAYER, 2, 2, 1, i)
    return false
  end
  local unit_x, unit_y = (p.x2 - p.x1) / step, (p.y2 - p.y1) / step
  if math.abs(unit_x) < 0.05 or math.abs(unit_y) < 0.05 then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING[i + 1] = false
    Barrier.Log("instance", i, "position does not move the frame node", string.format("%.3f %.3f", unit_x, unit_y),
      "static placement")
    return true
  end
  -- The scoreboard's open animation still moving the node shows as x and y units that differ.
  barrier_hud.tries[i + 1] = barrier_hud.tries[i + 1] + 1
  if math.abs(unit_x - unit_y) > VictoryRoadDeluxe.GoalkeeperBarrier.hud.UNIT_TOLERANCE * math.max(math.abs(unit_x), math.abs(unit_y))
      and barrier_hud.tries[i + 1] < VictoryRoadDeluxe.GoalkeeperBarrier.hud.PROBE_TRIES then
    Barrier.Log("instance", i, "probe", barrier_hud.tries[i + 1], "units differ",
      string.format("%.3f %.3f", unit_x, unit_y), "measuring again")
    barrier_hud.probe[i + 1] = nil
    return false
  end
  local node_x, node_y = x - p.x1, y - p.y1
  Barrier.Log("instance", i, "frame node point", string.format("%.1f %.1f", node_x / unit_x, node_y / unit_y))
  VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING[i + 1] = {unit_x = unit_x, unit_y = unit_y, node_x = node_x, node_y = node_y,
    origin_x = p.x1 - node_x, origin_y = p.y1 - node_y}
  VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST[i + 1] = nil
  Barrier.Log("instance", i, "mapping unit", string.format("%.3f %.3f", unit_x, unit_y), "origin",
    string.format("%.1f %.1f", p.x1 - node_x, p.y1 - node_y))
  return true
end

-- Computes the measured position from the locators.
function Barrier.MeasuredPos(i, width, map)
  local own_x, own_y = Barrier.Global(BARRIER_KEEPER_BARS, 0, barrier_hud.LOCATORS[1])
  local rival_x, rival_y = Barrier.Global(BARRIER_KEEPER_BARS, 0, barrier_hud.LOCATORS[2])
  if own_x == nil or rival_x == nil then
    return nil
  end
  local board_x = (rival_x - own_x) / VictoryRoadDeluxe.GoalkeeperBarrier.hud.LOCATOR_SPAN
  if math.abs(board_x) < 0.05 then
    return nil
  end
  local board_y = board_x * map.unit_y / map.unit_x
  local target_x, target_y
  local left = Barrier.SegmentLeft(i, width)
  if i == 0 then
    target_x = own_x + left * board_x
    target_y = own_y + Barrier.QuadTop() * board_y
  else
    target_x = rival_x + (left + VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DX) * board_x
    target_y = rival_y + (Barrier.QuadTop() + VictoryRoadDeluxe.GoalkeeperBarrier.hud.RIVAL_DY) * board_y
  end
  local sx = width * board_x / (map.unit_x * BARRIER_SOURCE_W)
  local sy = VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_H * board_y / (map.unit_y * BARRIER_SOURCE_H)
  local px = (target_x - map.origin_x) / map.unit_x - sx * BARRIER_SOURCE_X
  local py = (target_y - map.origin_y) / map.unit_y - sy * BARRIER_SOURCE_Y
  return px, py, sx, sy
end

function Barrier.Place(i, width)
  local map = VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING[i + 1]
  local place = barrier_hud.place[i + 1]
  if map and place and place.wait > 0 then
    place.wait = place.wait - 1
    return place.settled
  end
  -- a moved origin (the scoreboard sliding, a late attach) is corrected from the frame node's reading
  if map and place then
    local x, y = Barrier.Global(BARRIER_LAYER, i, barrier_hud.DRAW_NODE)
    if x ~= nil then
      local origin_x = x - map.unit_x * place.px - place.sx * map.node_x
      local origin_y = y - map.unit_y * place.py - place.sy * map.node_y
      local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
      if math.abs(error_x) <= VictoryRoadDeluxe.GoalkeeperBarrier.hud.SNAP and math.abs(error_y) <= VictoryRoadDeluxe.GoalkeeperBarrier.hud.SNAP then
        place.settled = true
      end
      if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
        map.origin_x, map.origin_y = origin_x, origin_y
      end
    end
  end
  local px, py, sx, sy
  if map then
    px, py, sx, sy = Barrier.MeasuredPos(i, width, map)
  end
  local measured = px ~= nil
  if not measured then
    px, py, sx, sy = Barrier.LayerPos(i, width)
  end
  if place == nil or math.abs(place.px - px) > 0.05 or math.abs(place.py - py) > 0.05 or math.abs(place.sx - sx) > 0.0005
      or math.abs(place.sy - sy) > 0.0005 then
    VRFW.host.menu_command(barrier_hud.SET_SCALE, BARRIER_LAYER, sx, sy, 1, i)
    VRFW.host.menu_command(barrier_hud.SET_POS, BARRIER_LAYER, px, py, 0, i)
    local settled = (place ~= nil and place.settled) or not measured
    place = {px = px, py = py, sx = sx, sy = sy, wait = VictoryRoadDeluxe.GoalkeeperBarrier.hud.SETTLE, settled = settled}
    barrier_hud.place[i + 1] = place
    if VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST[i + 1] == nil or math.abs(VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST[i + 1] - width) > 0.5 then
      VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST[i + 1] = width
      Barrier.Log("instance", i, measured and "measured" or "static", "width", string.format("%.1f", width),
        "pos scale", string.format("%.1f %.1f / %.3f %.3f", px, py, sx, sy))
    end
  elseif not measured then
    place.settled = true
  end
  return place.settled
end

function Barrier.Fill(i)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_FILL, false, i)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_LABEL, false, i)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_TRAIL, false, i)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_FRAME, true, i)
  if VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] and not barrier_hud.fill_logged[i + 1] then
    barrier_hud.fill_logged[i + 1] = true
    Barrier.Log("instance", i, "frame quad drawn after the show")
  end
end

-- Logs a change of the sprite.
function Barrier.Sprite(i, width)
  local steps = VictoryRoadDeluxe.GoalkeeperBarrier.hud.STEPS
  local full = VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_WIDTH * VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHARE[i + 1] / 100
  -- Picks the step at or below the barrier.
  local step = math.min(steps, math.floor(width / full * steps + 1e-6))
  if step < 1 then
    return false
  end
  local sprite = VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITES[i][step]
  if VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITE[i + 1] ~= sprite then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITE[i + 1] = sprite
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, BARRIER_LAYER, BARRIER_ATLAS, sprite, BARRIER_TEXTURE_SLOT, 0, i)
  end
  return true
end

function Barrier.HideOne(i)
  if VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] then
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] = false
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BARRIER_LAYER, i, false)
  end
end

function Barrier.Step()
  if VRFW.host.layers.open(BARRIER_KEEPER_BARS, 0) ~= true then
    Barrier.HideOne(0)
    Barrier.HideOne(1)
    return
  end
  local widths = {}
  for side = 1, 2 do
    local percent = Barrier.Value(side)
    -- one line per change of what a side draws (no answer / barrier 0 / a segment)
    local state = percent == nil and "no answer" or (percent * VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_WIDTH / 100 < 0.5 and "barrier 0: hidden" or "segment")
    if barrier_hud.state[side] ~= state then
      barrier_hud.state[side] = state
      Barrier.Log("instance", side - 1, state, percent and string.format("%.1f %%", percent) or "")
    end
    if percent ~= nil then
      local width = VictoryRoadDeluxe.GoalkeeperBarrier.hud.BAR_WIDTH * percent / 100
      if width >= 0.5 then
        widths[side] = width
      end
    end
  end
  if widths[1] == nil and widths[2] == nil then
    Barrier.HideOne(0)
    Barrier.HideOne(1)
    return
  end
  if VRFW.host.layers.open(BARRIER_LAYER) ~= true then
    barrier_ready = {false, false, init = false}
    barrier_hud.probe, barrier_hud.place, barrier_hud.tries = {nil, nil}, {nil, nil}, {0, 0}
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.MAPPING = {nil, nil}
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN = {false, false}
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITE = {nil, nil}
    VRFW.host.menu_command(@crc:CMND_OPEN_LAYER_ARRAY@, BARRIER_LAYER)
    return
  end
  if VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, BARRIER_LAYER) == true then
    return
  end
  -- Opens the layer with both instances visible as the retail gauge.
  if not barrier_ready.init then
    barrier_ready.init = true
    for i = 0, 1 do
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BARRIER_LAYER, i, false)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_FILL, false, i)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_LABEL, false, i)
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, BARRIER_LAYER, BARRIER_MESH_TRAIL, false, i)
    end
    VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN = {false, false}
    Barrier.Log("layer open: instances hidden")
  end
  for i = 0, 1 do
    local width = widths[i + 1]
    if width == nil then
      Barrier.HideOne(i)
    else
      if not barrier_ready[i + 1] then
        barrier_ready[i + 1] = true
        VictoryRoadDeluxe.GoalkeeperBarrier.hud.LAST[i + 1] = nil
        VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] = false
        VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BARRIER_LAYER, i, false)    -- hidden until placed
        Barrier.Fill(i)
        VictoryRoadDeluxe.GoalkeeperBarrier.hud.SPRITE[i + 1] = nil
      end
      if not Barrier.Sprite(i, width) then
        Barrier.HideOne(i)
      elseif Barrier.Probe(i) and Barrier.Place(i, VictoryRoadDeluxe.GoalkeeperBarrier.hud.QUAD_W) then
        if not VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] then
          VictoryRoadDeluxe.GoalkeeperBarrier.hud.SHOWN[i + 1] = true
          barrier_hud.fill[i + 1] = 0
          VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, BARRIER_LAYER, i, true)
          local x, y = Barrier.Global(BARRIER_LAYER, i, barrier_hud.DRAW_NODE)
          Barrier.Log("shown", i, "frame node at", string.format("%.1f %.1f", x or 0, y or 0))
        end
        -- Showing an instance replays the gauge's open animation, which may show its other meshes again.
        local frames = barrier_hud.fill[i + 1]
        barrier_hud.fill[i + 1] = frames + 1
        if frames < VictoryRoadDeluxe.GoalkeeperBarrier.hud.FILL_FRAMES or frames % VictoryRoadDeluxe.GoalkeeperBarrier.hud.FILL_EVERY == 0 then
          Barrier.Fill(i)
        end
      end
    end
  end
end

-- Runs every frame of the match HUD.
@HUD_FRAME@
VRFW.hud_frame.on(function() Barrier.Step() end)
-- ===== EVT VictoryRoadDeluxe keeper barrier hud END =====
