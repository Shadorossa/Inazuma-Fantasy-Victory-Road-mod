-- BasicQOL kick-off button: the kick-off / restart button is smaller, and «(Y) Formación» stays centred right above it
-- (options.toml [config.kickoff_button]). The button's plate itself (its slimmer shape, place and size in the layout)
-- and its missing glow (glow joints of no size) are ../../pause_prompts.toml: BUTTON_TOUCH_DX and BUTTON_WIDTH below are its _touch_btn01 translate x and
-- scale x, so a change there changes them here too.
BasicQOL = BasicQOL or {}
if BasicQOL.kickoff_button == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local K = {
    BUTTON = crc32("soccer00_27_restart_button"),
    FORMATION = crc32("soccer01_33_formation_button_guide"),
    BUTTON_POS = crc32("_pos_btn01"),
    -- The button plate's top-left corner, BUTTON_TOUCH_DX layout px left of _pos_btn01 (pause_prompts.toml).
    BUTTON_TOUCH = crc32("_touch_btn01"),
    BUTTON_TOUCH_DX = -220,
    -- The plate's centre height in the layout (_pos_btn01 y), kept when the button is scaled.
    BUTTON_CENTRE_Y = 150,
    BUTTON_WIDTH = 388,                -- the plate's layout width (pause_prompts.toml _touch_btn01 scale x)
    -- The formation plate's top-left corner and its text, FORMATION_TEXT_DX layout px right of it.
    FORMATION_BASE = crc32("_pos_base01"),
    FORMATION_TEXT = crc32("_text_guide01"),
    FORMATION_TEXT_DX = 56,
    FORMATION_HEIGHT = 52,
    -- A measured scale outside these bounds is a layer still opening: the plate waits for the next frame.
    SCALE_MIN = 0.05,
    SCALE_MAX = 5,
    -- The plate is placed in a few frames after both layers ended opening (one scale, then the moves that close the
    -- error); it is given up, logged, after this many measured frames.
    PLACE_FRAMES_MAX = 30,
    -- The formation plate moves only when it is this many screen units away, or scales when its scale is this far off.
    PLACE_TOLERANCE = 0.75,
    SCALE_TOLERANCE = 0.03,
    config = nil,
    button = nil, closing = false, due = false, frames = 0, opened = {},
    formation = nil, formation_scale = 1, formation_x = 0, formation_y = 0,
  }
  BasicQOL.kickoff_button = K
  local log = VRFW.logger.new("BasicQOL kickoff_button")

  -- options.toml [config.kickoff_button] (read once; an error names a missing value).
  local function read_config()
    if K.config == nil then
      local get = function(key) return VRFW.host.config("BasicQOL", "kickoff_button." .. key, "number") end
      K.config = { scale = get("scale"), gap = get("formation_gap"), formation_scale = get("formation_scale") }
    end
    return K.config
  end

  -- The global position of `node` of `layer` instance `idx`, or nil.
  local function node_at(layer, idx, node)
    local x, y = VRFW.host.menu_command(C.GET_MESH_GLOBAL_POSITION, layer, idx, node)
    if type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  -- Scales the formation plate to its size, then centres it above the button with the configured gap.
  local function place(cfg)
    if K.formation == nil or K.button == nil or K.closing
        or VRFW.host.menu_command(C.IS_OPEN_LAYER, K.FORMATION, K.formation) ~= true then
      K.due = false                      -- closing or closed: nothing to place until both open again
      return
    end
    local px, py = node_at(K.BUTTON, K.button, K.BUTTON_POS)
    local tx, ty = node_at(K.BUTTON, K.button, K.BUTTON_TOUCH)
    local fx0, fy0 = node_at(K.FORMATION, K.formation, K.FORMATION_BASE)
    local fx1 = node_at(K.FORMATION, K.formation, K.FORMATION_TEXT)
    if px == nil or tx == nil or fx0 == nil or fx1 == nil then
      return
    end
    local kr = (tx - px) / K.BUTTON_TOUCH_DX
    local kf = (fx1 - fx0) / K.FORMATION_TEXT_DX
    if kr < K.SCALE_MIN or kr > K.SCALE_MAX or kf < K.SCALE_MIN or kf > K.SCALE_MAX then
      return
    end
    if math.abs(kf - cfg.formation_scale) > K.SCALE_TOLERANCE then
      K.formation_scale = K.formation_scale * cfg.formation_scale / kf
      VRFW.host.menu_command(C.SET_LAYER_LOCAL_SCALE, K.FORMATION, K.formation_scale, K.formation_scale, 1, K.formation)
      return
    end
    -- The screen y direction of "up".
    local dir = (ty >= py) and 1 or -1
    local target_x = tx
    local width = VRFW.host.menu_command(C.LAYER_WIDTH, K.FORMATION, K.formation, true, true)
    if type(width) == "number" and width > 0 then
      target_x = tx + (K.BUTTON_WIDTH * kr - width * kf) / 2
    end
    local ex = target_x - fx0
    local ey = ty + dir * (cfg.gap + K.FORMATION_HEIGHT * kf) - fy0
    if math.abs(ex) < K.PLACE_TOLERANCE and math.abs(ey) < K.PLACE_TOLERANCE then
      K.due = false                      -- in place: measured again only after the button or the plate opens again
      return
    end
    K.formation_x = K.formation_x + ex / kf
    K.formation_y = K.formation_y + ey * dir / kf
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, K.FORMATION, K.formation_x, K.formation_y, 0, K.formation)
  end

  -- Scales the button around its bottom centre.
  local function setup_button(idx, cfg)
    K.button, K.closing = idx, false
    local s = cfg.scale
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_SCALE, K.BUTTON, s, s, 1, idx)
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, K.BUTTON, 0, math.floor(K.BUTTON_CENTRE_Y * (1 - s) + 0.5), 0, idx)
  end

  VRFW.host.wrap("OnSetupLayer", function(original)
    return function(a1, a2, ...)
      local r = table.pack(original(a1, a2, ...))
      local cfg = read_config()
      if cfg ~= nil and a1 == K.BUTTON then
        setup_button(a2 or 0, cfg)
        K.opened[K.BUTTON], K.due = false, false
      elseif cfg ~= nil and a1 == K.FORMATION then
        K.formation, K.formation_scale, K.formation_x, K.formation_y = a2 or 0, 1, 0, 0
        K.opened[K.FORMATION], K.due = false, false
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.kickoff_button.OnSetupLayer" })

  -- A layer's open animation ends where the layout puts it: once both have ended opening the plate is measured.
  local function after_open_end(layer, ...)
    if layer == K.BUTTON or layer == K.FORMATION then
      K.opened[layer] = true
      if K.opened[K.BUTTON] and K.opened[K.FORMATION] then
        K.due, K.frames = true, 0
      end
    end
    return ...
  end
  VRFW.host.wrap_once("OnOpenEndLayer", "BasicQOL.kickoff_button", function(original, layer, ...)
    return after_open_end(layer, original(layer, ...))
  end, { create = true })

  -- The formation plate is measured (4 node reads) in the few frames after both layers ended opening, until it stands
  -- in place; a plate that never does is given up and logged. Every other Step asks the game nothing.
  local function after_step(...)
    if K.due and K.button ~= nil then
      K.frames = K.frames + 1
      if K.frames > K.PLACE_FRAMES_MAX then
        K.due = false
        log("formation plate not placed within", K.PLACE_FRAMES_MAX, "frames after the button opened: left where it is")
      else
        place(read_config())
      end
    end
    return ...
  end
  VRFW.host.wrap("Step", function(original)
    return function(...)
      return after_step(original(...))
    end
  end, { id = "BasicQOL.kickoff_button.Step" })

  VRFW.host.wrap("DecideRestartButton", function(original)
    return function(...)
      K.closing = true
      return original(...)
    end
  end, { id = "BasicQOL.kickoff_button.DecideRestartButton" })
end
