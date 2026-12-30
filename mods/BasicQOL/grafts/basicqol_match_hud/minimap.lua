@CONFIG@
-- BasicQOL match HUD, minimap (soccer_constant_menu, soccer_battle_constant_menu): the pitch minimap, vertical as the
-- game draws it (the own team attacks upward) or turned horizontal (goals left and right) by the option row
-- minimap_orientation, placed right under the rival's TENSION bar and kizuna % plate, whose bottom and right end the
-- match HUD menu sends as a menu event (minimap_anchor.lua). The whole layer turns, so the game's player dots turn with
-- the pitch and keep their places on it (the game flips them at half time in both orientations). Until an anchor
-- arrives the minimap stays as the game draws it.
-- Placement is measured, not assumed: the map's centre is its turn joint and its drawn half size the distance to the
-- pitch quad's corner joint, both read after the turn (so either orientation is placed by its own drawn size); one probe
-- move gives how a local step of the layer moves the centre on screen, then each Step corrects the layer until the
-- centre is on the target (at most hud_layout.minimap_moves_max corrections per anchor). Values: options.toml [config.hud_layout] minimap_*.
-- The probe starts only from a still map: right after the layer opens, its joints still read the place it had before
-- the game laid it out (2026-12-09: the first read gave (1920, 128), the next one (1806, -362), so the probe took that
-- jump for its own step, measured a unit of (-11.4, -49) instead of about (1, 1), and every correction pushed the map
-- further down and right, off the screen). A correction that leaves the map further from its target than before
-- proves the unit wrong: it is dropped and measured again from a still map.
-- Layer, mesh and event names: minimap_layout.toml [minimap] and [anchor]; this menu: [constant_menu].
local Minimap = {
  NAMES = @MINIMAP@,
  EVENT = @EVENT@,
  BOX_EVENT = @BOX_EVENT@,
  MENU = @MENU@,
  OWNER = "basicqol_minimap",
  subscribed = false,
  anchor = nil,    -- { right, bottom }: the TENSION bar's right end and the lowest bottom of the bar and the plate (y up)
  open = false,
  turned = false,
  -- The map needs measuring: set by a new anchor and by the layer's set-up / open, cleared once it settled (or ran
  -- out of moves) or closed after it was open, so a settled map costs no command per Step.
  due = false,
  opened = false,
  unit = nil,      -- { x, y }: global units per local unit of the layer, from the probe
  probe = nil,
  still = nil,     -- { x, y }: the last map centre read while waiting for the map to stand still before the probe
  last_error = nil, -- the distance to the target before the last correction
  moves = 0,
  box = nil,       -- { left, right, bottom, unit }: the settled map on screen, sent as BOX_EVENT (hud_stacks.lua)
  shown = false,   -- the game draws the map now (it hides it in a duel, a cut-in...), sent with the box
  failed = false,
  logger = nil,
}

local function log(...)
  Minimap.logger = Minimap.logger or VRFW.logger.new("BasicQOL minimap:")
  Minimap.logger(...)
end

local function menu(...)
  return VRFW.host.menu_command(...)
end

-- The anchor event of the match HUD menu: the rival's TENSION bar right end and the lowest bottom of the bar and the
-- kizuna plate, menu space (y up).
local function on_anchor(right, bottom)
  if type(right) ~= "number" or type(bottom) ~= "number" then
    return
  end
  local a = Minimap.anchor
  if a == nil or a.right ~= right or a.bottom ~= bottom then
    Minimap.anchor = { right = right, bottom = bottom }
    Minimap.moves, Minimap.last_error = 0, nil
    Minimap.due, Minimap.opened = true, false
  end
end

-- True when the orientation row is Horizontal (the layer is turned); Vertical keeps the game's own map.
local function horizontal()
  return VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, Minimap.NAMES.orientation_option) == Minimap.NAMES.horizontal
end

local function joint(name)
  local x, y = menu(VRFW.commands.GET_MESH_GLOBAL_POSITION, Minimap.NAMES.layer, 0, name)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- The drawn map's centre and half width / height: the pitch quad is centred on the turn joint, so its corner joint
-- lies one half size away on each axis, whichever way the game and this graft have turned it.
local function map_box()
  local cx, cy = joint(Minimap.NAMES.centre)
  local kx, ky = joint(Minimap.NAMES.corner)
  if cx == nil or kx == nil then
    return nil
  end
  return cx, cy, math.abs(kx - cx), math.abs(ky - cy)
end

local function local_position()
  local x, y, z = menu(VRFW.commands.GET_LAYER_LOCAL_POS, Minimap.NAMES.layer, 0)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y, type(z) == "number" and z or 0
end

-- True once the map centre read the same on two Steps in a row (the game has laid the layer out and nothing moves it).
local function standing_still(gx, gy)
  local s, snap = Minimap.still, BasicQOL.hud_layout.MINIMAP_SNAP
  Minimap.still = { x = gx, y = gy }
  return s ~= nil and math.abs(gx - s.x) <= snap and math.abs(gy - s.y) <= snap
end

-- One probe move from a still map, measured on the next Step: true once the unit is known.
local function probe(gx, gy)
  if Minimap.probe == nil and not standing_still(gx, gy) then
    return false
  end
  local lx, ly, lz = local_position()
  if lx == nil then
    return false
  end
  local step = BasicQOL.hud_layout.MINIMAP_PROBE_STEP
  if step <= 0 then
    Minimap.failed = true
    log("hud_layout.minimap_probe_step must be above 0 - the minimap stays")
    return false
  end
  local p = Minimap.probe
  if p == nil then
    Minimap.probe = { gx = gx, gy = gy }
    menu(VRFW.commands.SET_LAYER_LOCAL_POS, Minimap.NAMES.layer, lx + step, ly + step, lz, 0)
    return false
  end
  local ux, uy = (gx - p.gx) / step, (gy - p.gy) / step
  if math.abs(ux) < 0.01 or math.abs(uy) < 0.01 then
    Minimap.failed = true
    log("probe: the map does not follow its layer", ux, uy, "- the minimap stays")
    return false
  end
  Minimap.unit = { x = ux, y = uy }
  Minimap.probe, Minimap.still, Minimap.last_error = nil, nil, nil
  log("probe unit", ux, uy)
  return true
end

-- Sends where the settled map stands (menu space, y up), the menu units of one layout unit (its short side is 192) and
-- whether the game draws the map now.
local function send_box()
  local b = Minimap.box
  if b ~= nil then
    VRFW.menu_event.emit(Minimap.BOX_EVENT, b.left, b.right, b.bottom, b.unit, Minimap.shown)
  end
end

-- After the game opened, closed, showed or hid its map: what stands on the map's place follows it.
local function follow_map(open)
  local shown = open and menu(VRFW.commands.IS_LAYER_VISIBLE, Minimap.NAMES.layer, 0) == true
  if shown ~= Minimap.shown then
    Minimap.shown = shown
    send_box()
  end
end

-- The map centre's global target (y up): its right edge minimap_bar_right_dx from the TENSION bar's right end, its top
-- minimap_gap under the lowest bottom of the bar and the plate, so it never covers either.
local function target(half_w, half_h)
  local L, a = BasicQOL.hud_layout, Minimap.anchor
  return a.right + L.MINIMAP_BAR_RIGHT_DX - half_w, a.bottom - L.MINIMAP_GAP - half_h
end

local function step()
  if not Minimap.subscribed then
    -- Subscribed from a callback (never at load); asked again each Step until the framework takes it.
    Minimap.subscribed = VRFW.menu_event.on(Minimap.EVENT, Minimap.MENU, Minimap.OWNER, on_anchor)
    if Minimap.subscribed then
      VRFW.menu_event.emit(Minimap.EVENT .. ":ask")   -- the match HUD menu answers with its anchor
      VRFW.menu_event.on(Minimap.BOX_EVENT .. ":ask", Minimap.MENU, Minimap.OWNER .. "_box", send_box)
    end
  end
  if Minimap.failed or Minimap.anchor == nil or not Minimap.due then
    return
  end
  local open = menu(VRFW.commands.IS_OPEN_LAYER, Minimap.NAMES.layer) == true
    and menu(VRFW.commands.IS_LOADING_LAYER, Minimap.NAMES.layer) ~= true
  if not open then
    -- A reopened layer starts from the game's own transform.
    Minimap.open, Minimap.turned, Minimap.moves = false, false, 0
    Minimap.still, Minimap.last_error = nil, nil
    Minimap.due = not Minimap.opened   -- closed after it was open: measured again at its next set-up / open
    return
  end
  Minimap.open, Minimap.opened = true, true
  if not Minimap.turned then
    -- The orientation row is read once per set-up / open of the layer, so a change shows from the next match.
    Minimap.turned = true
    if horizontal() then
      menu(VRFW.commands.LAYER_ROTATE, Minimap.NAMES.layer, 0, 0, math.rad(BasicQOL.hud_layout.MINIMAP_TURN_DEG), 0)
      return
    end
  end
  local gx, gy, half_w, half_h = map_box()
  if gx == nil then
    return
  end
  if Minimap.unit == nil and not probe(gx, gy) then
    return
  end
  local tx, ty = target(half_w, half_h)
  local ex, ey = tx - gx, ty - gy
  local snap = BasicQOL.hud_layout.MINIMAP_SNAP
  if (math.abs(ex) <= snap and math.abs(ey) <= snap) or Minimap.moves >= BasicQOL.hud_layout.MINIMAP_MOVES_MAX then
    Minimap.due = false
    Minimap.box = { left = gx - half_w, right = gx + half_w, bottom = gy - half_h, unit = math.min(half_w, half_h) * 2 / Minimap.NAMES.short_side }
    send_box()
    -- One line per settled anchor, so a log shows where the map really ended and which anchor it was placed under.
    if Minimap.moves > 0 and not Minimap.settled_logged then
      Minimap.settled_logged = true
      local a = Minimap.anchor
      log("settled", "map centre", gx, gy, "half size", half_w, half_h, "target", tx, ty, "anchor", a.right, a.bottom)
    end
    return
  end
  Minimap.settled_logged = false
  local error = math.max(math.abs(ex), math.abs(ey))
  if Minimap.last_error ~= nil and error > Minimap.last_error then
    log("the last correction moved the map away from its target", "map", gx, gy, "target", tx, ty,
      "- the unit", Minimap.unit.x, Minimap.unit.y, "is measured again")
    Minimap.unit, Minimap.last_error = nil, nil
    return
  end
  Minimap.last_error = error
  local lx, ly, lz = local_position()
  if lx == nil then
    return
  end
  Minimap.moves = Minimap.moves + 1
  local unit = Minimap.unit
  menu(VRFW.commands.SET_LAYER_LOCAL_POS, Minimap.NAMES.layer, lx + ex / unit.x, ly + ey / unit.y, lz, 0)
  log("move", Minimap.moves, "map", gx, gy, "target", tx, ty)
end

-- A set-up or opened map layer starts from the game's own transform: its orientation read, turned and placed again.
for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer" }) do
  VRFW.host.wrap_once(point, "BasicQOL.minimap", function(previous, layer, ...)
    local result = table.pack(previous(layer, ...))
    if layer == Minimap.NAMES.layer then
      Minimap.open, Minimap.turned, Minimap.moves = false, false, 0
      Minimap.still, Minimap.last_error = nil, nil
      Minimap.due, Minimap.opened = true, false
    end
    return table.unpack(result, 1, result.n)
  end)
end

-- The game asks each frame whether its map is open and shows or hides it (UpdateMinimap); the first answer reaches
-- UpdateOpenCloseMinimap, so the map's state costs one more question a frame, and none while the map is closed.
do
  local is_open = false
  local opens, why_opens = VRFW.host.wrap_once("UpdateOpenCloseMinimap", "BasicQOL.minimap", function(previous, open, ...)
    is_open = open == true
    return previous(open, ...)
  end)
  -- frame-calls: CMND_IS_LAYER_VISIBLE of the open map: the game hides it with no event
  local shows, why_shows = VRFW.host.wrap_once("UpdateMinimap", "BasicQOL.minimap", function(previous, ...)
    previous(...)
    follow_map(is_open)
  end)
  if not (opens and shows) then
    log("the map's state is not followed: no stacked effects under it", tostring(why_opens or why_shows))
  end
end

-- frame-calls: measures the map only while Minimap.due (a new anchor or the layer set up / opened, until it settled
-- or closed); the wait for the opened layer reads CMND_IS_OPEN_LAYER each Step until the engine opens it.
VRFW.host.wrap_parts("Step", "BasicQOL.minimap", {
  after = step,
  on_error = function(err)
    if not Minimap.failed then
      Minimap.failed = true
      log("step error", tostring(err))
    end
  end,
})
