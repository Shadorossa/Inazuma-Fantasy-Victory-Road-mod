--- Internal: table of the go-ahead guide hooks.
VRFW.go_ahead_guide = VRFW.go_ahead_guide or {}
do
  local C = {
    GUIDE_STATE = VRFW.commands.VRFW_RULE_GO_AHEAD_GUIDE,  -- CMND_VRFW_RULE_GO_AHEAD_GUIDE () -> sprite, grey, bar share (-1 none), bar usable
    LOG = VRFW.commands.VRFW_LOG,         -- CMND_VRFW_LOG
    CONFIG = VRFW.commands.VRFW_CONFIG_GET,
    TRACE = VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE,
    SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,
    POS = VRFW.commands.SET_LAYER_LOCAL_POS,
    LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    SPRITE = VRFW.commands.SET_SPRITE,
    NODE_SIZE = VRFW.commands.NODE_SIZE,
    PRIM_COLOR = VRFW.commands.SET_PRIM_COLOR,  -- (layer, instance, mesh, r, g, b) 0..1
    PRIM_ALPHA = VRFW.commands.SET_PRIM_ALPHA,  -- (layer, instance, mesh, alpha) 0..1
  }
  local GUIDE = VRFW.name_ids.soccer08_17_go_ahead_guide
  local RETAIL_SPRITE = VRFW.menu_keys.GO_AHEAD_GUIDE_SPRITE
  local state = { shown = 0, active = false, logged = {} }

  -- The use bar (Features/MatchPresentation/Menus/go_ahead_bar.toml): two copies of the game's stamina gauge on VRFW's
  -- frame-only layout, hung on the guide's gauge locator, the frame and the fill. The gauge's layout (btl06_13): its frame
  -- quad _hp_base01 at (94, -816), 476 x 44 (y up), whose sprite is solid at x 2..458, y 2..30; its fill rect (6, 4) from
  -- the frame's corner, 448 x 24, whose sprite is solid on rows 2..22.
  local BAR = {
    FRAME = VRFW.name_ids.vrfw_go_ahead_bar,
    FILL = VRFW.name_ids.vrfw_go_ahead_bar_fill,
    GAUGE = { x = 94, y = -816, w = 476, h = 44 },
    SOLID = { x = 2, y = 2, w = 456, h = 28 },
    FILL_RECT = { x = 6, y = 4, w = 448, h = 24 },
    ATLAS = VRFW.crc32("#/menu/02_btl/btl06/btl06_13/<LG>/btl06_13.g4tx"),
    SLOT = VRFW.name_ids.hp_base01,
    SPRITE_USABLE = VRFW.name_ids.hp_bar02,
    SPRITE_LOCKED = VRFW.name_ids.hp_bar_red01,
    -- bar_style "line": the frame quad draws the gauge atlas's plain white square, tinted to line_track_rgb at
    -- line_track_alpha, on the empty part only (right of the fill, never under or over it); no frame border
    SPRITE_TRACK = VRFW.name_ids.mask0_tx,
    MESH = VRFW.name_ids._hp_base01,
    PLATE_MESH = VRFW.name_ids._btn_action_base01,
  }
  -- what the bar shows now: shown, the fill's step, usable; placed = the frame stands where the plate is now
  local bar = { shown = false, step = nil, usable = nil, placed = false, painting = false, config = nil, styled = false }
  -- the plate as scripts drew it: its quad size (nil = plate_size) and the sprite in its plate slot (nil = the retail one)
  local plate = { width = nil, height = nil, sprite = nil }

  local function Menu(...)
    return VRFW.host.menu_command(...)
  end

  local function Setting(key)
    return VRFW.host.command(C.CONFIG, "VRFW", "go_ahead_guide." .. key)
  end

  -- options.toml [config.go_ahead_guide], read once: the bar's numbers, the plate quad's size and the visible box of
  -- each listed plate sprite by its crc ({left, top, right, bottom, width, height} in the sprite's pixels)
  local function Config()
    if bar.config == nil then
      local c = { sprites = {} }
      for _, key in ipairs({ "bar_gap", "bar_height", "bar_steps" }) do
        local v = Setting(key)
        c[key] = type(v) == "number" and v or 0
      end
      c.bar_steps = math.max(1, math.floor(c.bar_steps))
      local style = Setting("bar_style")
      c.line = style == "line"
      if style ~= "line" and style ~= "gauge" then
        VRFW.host.command(C.LOG, "VRFW go_ahead_guide", "bar_style is not \"gauge\" or \"line\": gauge")
      end
      if c.line then
        local r, g, b = Setting("line_track_rgb")
        c.track_rgb = { type(r) == "number" and r or 0, type(g) == "number" and g or 0, type(b) == "number" and b or 0 }
        local a = Setting("line_track_alpha")
        c.track_alpha = type(a) == "number" and math.max(0, math.min(1, a)) or 0
      end
      local w, h = Setting("plate_size")
      c.plate_width, c.plate_height = type(w) == "number" and w or 0, type(h) == "number" and h or 0
      local x, y = Setting("plate_corner")
      c.corner_x, c.corner_y = type(x) == "number" and x or 0, type(y) == "number" and y or 0
      local slot = Setting("plate_slot")
      c.plate_slot = type(slot) == "string" and VRFW.crc32(slot) or nil
      for _, name in ipairs({ Setting("plate_sprite_names") }) do
        if type(name) == "string" then
          local box = { Setting("plate_sprites." .. name) }
          if #box == 6 and box[5] > 0 and box[6] > 0 then
            c.sprites[VRFW.crc32(name)] = box
          else
            VRFW.host.command(C.LOG, "VRFW go_ahead_guide", "plate_sprites." .. name .. " is not 6 numbers")
          end
        end
      end
      bar.config = c
    end
    return bar.config
  end

  -- the plate's visible box in its quad's pixels (top-left corner = 0, 0, down): left, right, bottom
  local function PlateBox()
    local c = Config()
    local w, h = plate.width or c.plate_width, plate.height or c.plate_height
    local box = plate.sprite and c.sprites[plate.sprite]
    if box == nil then
      return 0, w, h
    end
    return box[1] / box[5] * w, box[3] / box[5] * w, box[4] / box[6] * h
  end

  -- puts layer's frame quad on the box (left, top, width, height) of the plate quad's pixels (y up); the layer hangs on
  -- the bar's joint, plate_corner away from the plate quad's top-left corner
  local function Place(layer, left, top, width, height)
    local g, c = BAR.GAUGE, Config()
    local sx, sy = width / g.w, height / g.h
    Menu(C.SCALE, layer, sx, sy, 1, 0)
    Menu(C.POS, layer, c.corner_x + left - g.x * sx, c.corner_y + top - g.y * sy, 0, 0)
  end

  -- the frame's quad box whose solid part is the bar's box (the plate's visible width, bar_gap under it), and the scale
  -- of one gauge pixel; a line is the bar's box itself (a negative bar_gap puts it inside the plate's bottom edge)
  local function FrameBox()
    local c = Config()
    local left, right, bottom = PlateBox()
    if c.line then
      return left, -(bottom + c.bar_gap), right - left, c.bar_height, 1, 1
    end
    local s = BAR.SOLID
    local sx, sy = (right - left) / s.w, c.bar_height / s.h
    local top = -(bottom + c.bar_gap)
    return left - s.x * sx, top + s.y * sy, BAR.GAUGE.w * sx, BAR.GAUGE.h * sy, sx, sy
  end

  -- the plate changed: the bar is placed again at its next draw
  local function Replace()
    bar.placed, bar.step = false, nil
  end

  -- the plate's look as any script sets it (a sprite in its plate slot, its quad's size): kept, the bar re-placed; the
  -- measure happens when the command is sent, never every frame
  if not VRFW.go_ahead_guide.plate_hooked then
    VRFW.go_ahead_guide.plate_hooked = true
    VRFW.host.hook_command({ C.SPRITE, C.NODE_SIZE }, function(nxt, id, layer, ...)
      local r = table.pack(nxt(id, layer, ...))
      if layer == GUIDE then
        if id == C.SPRITE then
          local _, sprite, slot = ...
          if slot == Config().plate_slot and sprite ~= plate.sprite then
            plate.sprite = sprite
            Replace()
          end
        else
          local _, node, w, h = ...
          if node == BAR.PLATE_MESH and type(w) == "number" and type(h) == "number" then
            plate.width, plate.height = w, h
            Replace()
          end
        end
      end
      return table.unpack(r, 1, r.n)
    end, "VRFW.go_ahead_bar", { menu = true })
  end

  -- at each setup of a bar layer: hung on the guide's locator, hidden (its layout shows only its frame quad)
  local function SetupLayer(layer)
    Menu(C.TRACE, GUIDE, 0, layer, true)
    Menu(C.LAYER_VISIBLE, layer, 0, false)
    bar.shown, bar.step, bar.usable, bar.placed, bar.styled = false, nil, nil, false, false
  end

  -- a line's empty part: the frame quad's sprite swapped to the plain square and tinted, once per setup
  local function StyleTrack()
    local c = Config()
    if bar.styled or not c.line then
      return
    end
    Menu(C.SPRITE, BAR.FRAME, BAR.ATLAS, BAR.SPRITE_TRACK, BAR.SLOT, 0, 0)
    Menu(C.PRIM_COLOR, BAR.FRAME, 0, BAR.MESH, c.track_rgb[1], c.track_rgb[2], c.track_rgb[3])
    Menu(C.PRIM_ALPHA, BAR.FRAME, 0, BAR.MESH, c.track_alpha)
    bar.styled = true
  end

  local function Paints()
    if bar.painting or VRFW.paint == nil then
      return
    end
    bar.painting = true
    for _, layer in ipairs({ BAR.FRAME, BAR.FILL }) do
      VRFW.paint.on(layer, 0, "VRFW.go_ahead_bar", SetupLayer)
    end
  end

  local function HideBar()
    if bar.shown then
      Menu(C.LAYER_VISIBLE, BAR.FRAME, 0, false)
      Menu(C.LAYER_VISIBLE, BAR.FILL, 0, false)
      bar.shown = false
    end
  end

  -- the bar at `share` (0..1) of a full meter, red while the meter cannot be used; menu commands only on a change
  local function ShowBar(share, usable)
    Paints()
    if not (VRFW.paint.ready(BAR.FRAME, 0) and VRFW.paint.ready(BAR.FILL, 0)) then
      if not state.logged.waiting then
        state.logged.waiting = true
        VRFW.host.command(C.LOG, "VRFW go_ahead_guide bar", "its layers are not set up in this menu yet")
      end
      return
    end
    local steps = Config().bar_steps
    local step = math.floor(math.max(0, math.min(1, share)) * steps + 0.5)
    if bar.shown and bar.step == step and bar.usable == usable then
      return
    end
    local line = Config().line
    local left, top, width, height, sx, sy = FrameBox()
    StyleTrack()
    if not state.logged.bar then
      state.logged.bar = true
      VRFW.host.command(C.LOG, "VRFW go_ahead_guide bar", string.format("placed at %.1f, %.1f, %.1f x %.1f (plate pixels)", left, top, width, height))
    end
    if step < steps and not state.logged.drain then
      state.logged.drain = true
      VRFW.host.command(C.LOG, "VRFW go_ahead_guide bar", string.format("below full: step %d of %d", step, steps))
    end
    if bar.usable ~= usable then
      Menu(C.SPRITE, BAR.FILL, BAR.ATLAS, usable and BAR.SPRITE_USABLE or BAR.SPRITE_LOCKED, BAR.SLOT, 0, 0)
    end
    if line then
      -- The line's two parts side by side, the empty part right of the fill: both layers hang on the guide's locator
      -- and draw in the guide's order, so two quads over each other cover each other in no fixed order (2026-12-07: the
      -- full-width empty part covered the fill and the bar never moved).
      local filled = width * step / steps
      if step > 0 then
        Place(BAR.FILL, left, top, filled, height)
      end
      if step < steps then
        Place(BAR.FRAME, left + filled, top, width - filled, height)
      end
      if not bar.shown or (bar.step == steps) ~= (step == steps) then
        Menu(C.LAYER_VISIBLE, BAR.FRAME, 0, step < steps)
      end
    else
      if not bar.placed then
        Place(BAR.FRAME, left, top, width, height)
        bar.placed = true
      end
      if step > 0 then
        local f = BAR.FILL_RECT
        Place(BAR.FILL, left + f.x * sx, top - f.y * sy, f.w * sx * step / steps, f.h * sy)
      end
      if not bar.shown then
        Menu(C.LAYER_VISIBLE, BAR.FRAME, 0, true)
      end
    end
    Menu(C.LAYER_VISIBLE, BAR.FILL, 0, step > 0)
    bar.shown, bar.step, bar.usable = true, step, usable
  end

  -- the state VRFW.hud.go_ahead_guide set: the sprite (0 = the game's guide), whether it is drawn grey, and its use bar
  -- (share 0..1, -1 = none; usable)
  local function guide_state()
    local sprite, gray, share, usable = VRFW.host.command(C.GUIDE_STATE)
    if type(sprite) ~= "number" then
      return 0, false, -1, false
    end
    return sprite, gray == true, type(share) == "number" and share or -1, usable == true
  end

  -- put `sprite` (0 = the retail one) on the guide's word mesh, once per change
  local function show(sprite)
    if sprite == state.shown or type(SwapTextureAttachButtonGuide) ~= "function" then
      return
    end
    state.shown = sprite
    pcall(SwapTextureAttachButtonGuide, GUIDE, 0, sprite ~= 0 and sprite or RETAIL_SPRITE)
    if not state.logged[sprite] then
      state.logged[sprite] = true
      VRFW.host.command(C.LOG, "VRFW go_ahead_guide sprite", string.format("%.0f", sprite))
    end
  end

  -- The guide's status as the game sets it every frame (VRFW.attach_guide, docs/framework/attach-guide.md): active while
  -- the sprite flag is set and the game would hide the guide in play; then it shows greyed as the flag says, with its bar.
  VRFW.attach_guide.override(GUIDE, 0, "VRFW.go_ahead_guide", function(visible, gray, area)
    local sprite, sprite_gray, share, usable = guide_state()
    state.active = sprite ~= 0 and not visible and gray == true
    if state.active and share >= 0 then
      ShowBar(share, usable)
    else
      HideBar()
    end
    if state.active then
      show(sprite)
      return true, sprite_gray, area
    end
    if visible then
      show(0)
    end
    return visible, gray, area
  end)

  local gauge = UpdateGoAheadRecastGauge
  if type(gauge) == "function" and VRFW.go_ahead_guide.gauge ~= gauge then
    --- Internal: wrapped gauge function (visible, rate); hides the gauge while the guide is active.
    VRFW.go_ahead_guide.gauge = function(visible, rate)
      if state.active then
        return gauge(false, 0)
      end
      return gauge(visible, rate)
    end
    UpdateGoAheadRecastGauge = VRFW.go_ahead_guide.gauge
  end

  local texture = UpdateTextureAttachButtonGuide
  if type(texture) == "function" and VRFW.go_ahead_guide.texture ~= texture then
    --- Internal: wrapped texture function (layer, ...); adjusts the guide layer's texture.
    VRFW.go_ahead_guide.texture = function(layer, ...)
      local r = table.pack(texture(layer, ...))
      if layer == GUIDE then
        state.shown = 0
      end
      return table.unpack(r, 1, r.n)
    end
    UpdateTextureAttachButtonGuide = VRFW.go_ahead_guide.texture
  end
end
