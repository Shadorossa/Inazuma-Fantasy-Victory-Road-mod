-- Advanced: VRFW hud:quad
-- Places one quad of a layer a mod adds to a match HUD menu (soccer_constant_menu, soccer_battle_constant_menu) at a
-- point given in the scoreboard's layout units (docs/framework/hud-quad.md). The layer's local units are measured, not
-- assumed: two probe moves give how a local step moves the quad on screen; each placement then corrects itself until
-- the quad stands where it was asked. Engine calls only inside the functions (nothing at chunk load).
if VRFW.hud_quad == nil then
  local Quad = {}
  VRFW.hud_quad = Quad
  --- Advanced: Layout units between the scoreboard's keeper bar locators _pos_hp01 (own) and _pos_hp02 (rival).
  Quad.LOCATOR_SPAN = 670
  --- Advanced: The frame quad _hp_base01 of the game's stamina gauge (btl06_13_stamina_gauge), the usual source of an added sprite layer: x, y, w, h in the layer's local units at scale 1.
  Quad.STAMINA_FRAME = {x = 94, y = -816, w = 476, h = 44}
  -- Probe and placement tuning (the probe move and its wait are VRFW.unit_probe's): the tries while an open animation
  -- still moves the quad, the relative x / y unit difference accepted as uniform, frames between two corrections, the
  -- error (global units) under which a placement counts as settled, and the frames before a failed measure starts over.
  Quad.PROBE_TRIES = 6
  Quad.UNIT_TOLERANCE = 0.02
  Quad.SETTLE = 1
  Quad.SNAP = 2
  Quad.RETRY = 30

  --- Advanced: The global position of node `node` of instance `instance` of `layer`; nil when the game gives none.
  function Quad.global(layer, instance, node)
    local x, y = VRFW.host.menu_command(VRFW.commands.GET_MESH_GLOBAL_POSITION, layer, instance, node)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x, y
  end

  --- Advanced: The scoreboard's keeper bar locators: own x, own y, rival x, rival y, and the global units of one layout unit across; nil while the scoreboard is closed.
  function Quad.scoreboard()
    local ids = VRFW.name_ids
    local layer = ids.soccer00_01_kp_scoreboard_kp
    if VRFW.host.layers.open(layer, 0) ~= true then -- the kept answer (VRFW.host.layers)
      return nil
    end
    local own_x, own_y = Quad.global(layer, 0, ids._pos_hp01)
    local rival_x, rival_y = Quad.global(layer, 0, ids._pos_hp02)
    if own_x == nil or rival_x == nil then
      return nil
    end
    local board = (rival_x - own_x) / Quad.LOCATOR_SPAN
    if math.abs(board) < 0.05 then
      return nil
    end
    return own_x, own_y, rival_x, rival_y, board
  end

  local Placer = {}
  Placer.__index = Placer

  --- Advanced: A placer of instance `instance` of `layer` whose node `node` draws a quad `source` ({x, y, w, h}, local units at scale 1).
  function Quad.new(layer, instance, node, source)
    return setmetatable({layer = layer, instance = instance, node = node, source = source}, Placer)
  end

  --- Advanced: Forgets the measurement and the placement (the layer closed or opened again).
  function Placer:reset()
    self.mapping, self.probing, self.placed, self.tries, self.units, self.retry_wait = nil, nil, nil, nil, nil, nil
  end

  --- Advanced: Measures the layer's local units one step per call; true once measured, false before. A measure that fails (at a kick-off the HUD has no positions yet) starts over after RETRY frames.
  function Placer:probe()
    if self.mapping then
      return true
    end
    if self.mapping == false then
      self.retry_wait = (self.retry_wait or Quad.RETRY) - 1
      if self.retry_wait <= 0 then
        self:reset()
      end
      return false
    end
    local menu = VRFW.host.menu_command
    if self.probing == nil then
      menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, self.layer, 1, 1, 1, self.instance)
      self.probing = VRFW.unit_probe.new({
        place = function(x, y) menu(VRFW.commands.SET_LAYER_LOCAL_POS, self.layer, x, y, 0, self.instance) end,
        read = function() return Quad.global(self.layer, self.instance, self.node) end,
      })
      self.units, self.scale_wait = nil, nil
    end
    if self.units == nil then
      local units = self.probing:step()
      if units == nil then
        return false
      end
      if units == false then
        self.mapping = false
        return false
      end
      -- An open animation still moving the quad shows as x and y units that differ: measure again.
      self.tries = (self.tries or 0) + 1
      local unit_x, unit_y = units.unit_x, units.unit_y
      if math.abs(unit_x - unit_y) > Quad.UNIT_TOLERANCE * math.max(math.abs(unit_x), math.abs(unit_y))
          and self.tries < Quad.PROBE_TRIES then
        self.probing = nil
        return false
      end
      -- the probe put the origin back: at scale 2 the node moves by its own local offset once more
      self.units, self.scale_wait = units, VRFW.unit_probe.WAIT
      menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, self.layer, 2, 2, 1, self.instance)
      return false
    end
    if self.scale_wait > 0 then
      self.scale_wait = self.scale_wait - 1
      return false
    end
    local x, y = Quad.global(self.layer, self.instance, self.node)
    if x == nil then
      self.mapping = false
      return false
    end
    local u = self.units
    local node_x, node_y = x - u.x0, y - u.y0
    self.mapping = {unit_x = u.unit_x, unit_y = u.unit_y, node_x = node_x, node_y = node_y,
      origin_x = u.x0 - node_x, origin_y = u.y0 - node_y}
    return true
  end

  --- Internal: Reads where the last placement put the quad and moves the measured origin by the error; marks the placement settled once within SNAP.
  function Placer:correct(placed)
    local map = self.mapping
    local x, y = Quad.global(self.layer, self.instance, self.node)
    if x == nil then
      return
    end
    local origin_x = x - map.unit_x * placed.px - placed.sx * map.node_x
    local origin_y = y - map.unit_y * placed.py - placed.sy * map.node_y
    local error_x, error_y = origin_x - map.origin_x, origin_y - map.origin_y
    if math.abs(error_x) <= Quad.SNAP and math.abs(error_y) <= Quad.SNAP then
      placed.settled = true
    end
    if math.abs(error_x) > 0.5 or math.abs(error_y) > 0.5 then
      map.origin_x, map.origin_y = origin_x, origin_y
    end
  end

  --- Advanced: Places the quad with its top-left corner `left` layout units right of and `top` above the global point (anchor_x, anchor_y), `width` x `height` layout units, `board` = global units per layout unit across; true once it stands there. `moving` = a quad placed anew every frame (a sparkle): no correction read, it counts as standing there at once. Call probe() first.
  function Placer:place(anchor_x, anchor_y, board, left, top, width, height, moving)
    local map = self.mapping
    if not map then
      return false
    end
    local menu = VRFW.host.menu_command
    local src = self.source
    local placed = self.placed
    -- a moving quad is placed anew each frame: no correction read
    if placed and not moving then
      if placed.wait > 0 then
        placed.wait = placed.wait - 1
      else
        self:correct(placed)
      end
    end
    local board_y = board * map.unit_y / map.unit_x
    local target_x, target_y = anchor_x + left * board, anchor_y + top * board_y
    local sx = width * board / (map.unit_x * src.w)
    local sy = height * board_y / (map.unit_y * src.h)
    local px = (target_x - map.origin_x) / map.unit_x - sx * src.x
    local py = (target_y - map.origin_y) / map.unit_y - sy * src.y
    if placed == nil or math.abs(placed.px - px) > 0.05 or math.abs(placed.py - py) > 0.05
        or math.abs(placed.sx - sx) > 0.0005 or math.abs(placed.sy - sy) > 0.0005 then
      menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, self.layer, sx, sy, 1, self.instance)
      menu(VRFW.commands.SET_LAYER_LOCAL_POS, self.layer, px, py, 0, self.instance)
      self.placed = {px = px, py = py, sx = sx, sy = sy, wait = moving and 0 or Quad.SETTLE,
        settled = moving == true or (placed ~= nil and placed.settled)}
      return self.placed.settled
    end
    return placed.settled
  end
end
