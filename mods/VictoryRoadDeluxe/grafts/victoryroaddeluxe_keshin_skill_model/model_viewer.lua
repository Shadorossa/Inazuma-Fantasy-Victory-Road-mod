-- ability_list_menu: the model viewer of the «Habilidades» aura tabs ([viewer]; owner 2026-12-06: «Si le das a R3 en
-- keshin o tótem te debe abrir una vista donde solo se vea el modelo 3D (y el banner top), y en él puedas rotar el
-- modelo como quieras, al darle a B vuelva hacia atrás y el modelo vuelva a su posición de origen»).
-- R3 (keyboard P) reaches OnFunction through the list's input rows (Keshin/Menus/model_viewer.toml). On a tab whose
-- model shows (keshin_skill_model.lua: the focused model placed) it opens: the list block and the move card go off the
-- screen (aura_list_layout set_away, skill_card set_away: every card layer hangs on the cards' anchor), the screen's
-- input is off (its input rows, B included, wait; the menu itself runs on, so the list keeps its tab and row), the
-- bottom guide shows only the viewer's keys; the header stays. While it is open each Step reads the sticks, LT / RT,
-- the arrows, the mouse and B from the devices and turns, tilts and sizes the model. B closes it once the key is up:
-- the model's turn, tilt and size back, the screen's input on, the list, the card and the retail guide back.
-- Event-driven: nothing runs per frame while it is closed. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.model_viewer = VictoryRoadDeluxe.model_viewer or {}
do
  local V = VictoryRoadDeluxe.model_viewer
  local G = @VIEWER@
  -- the retail model view's turn command (MV.ROT: layer, instance, x, y, z degrees)
  --@lib vrfw_model_view.lua#ModelView
  local C = {
    FUNCTION = VRFW.crc32(G["function"]),
    GUIDE = VRFW.crc32(G.guide),
    TURN_GLYPH = VRFW.crc32(G.turn_glyph),
    SCALE = @crc:CMND_SET_SCALE_OBJECT@,                  -- (model handle, x, y, z)
    ANALOG = @crc:CMND_GET_ANALOG_VALUE@,                 -- (index) -> -1..1
    MENU = VRFW.crc32(G.menu),
    MOUSE_LEFT = 0x01,                                    -- Windows virtual key (VRFW_INPUT_KEY)
    WHEEL_UP = @crc:CMD_VRFW_WHEEL_UP@, WHEEL_DOWN = @crc:CMD_VRFW_WHEEL_DOWN@,
  }
  local CONTROLS = { VRFW.name_ids.MENU_CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS,
    VRFW.name_ids.MENU_CTRL_SEPARATE_CROSS_KEY }
  local LOG_LINES = 20
  local logs, logger = 0, nil

  local function log(...)
    if logs >= LOG_LINES then
      return
    end
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe model_viewer")
    logger(...)
  end

  --- The open view: { layer, handle, scale = the model's placed size, yaw, pitch, zoom, keys = the device key
  --- reader, drag, held = true while B is down since before the view opened, closing = B pressed, not up yet } or nil
  --- (closed).
  V.open = nil

  -- Whether menu input `command` is on, asked from the game itself: VRFW.input_news.down is on hold while the view is open.
  local function asked(command)
    for _, controls in ipairs(CONTROLS) do
      if VRFW.host.command(VRFW.commands.CHECK_INPUT_CMD, controls, command) == true then
        return true
      end
    end
    return false
  end

  local function is_open()
    return V.open ~= nil
  end

  local function apply(v)
    VRFW.host.menu_command(MV.ROT, v.layer, 0, v.pitch, v.yaw, 0)
    local s = v.scale * v.zoom
    funcLuaCommand(C.SCALE, v.handle, s, s, s)
  end

  local function guide(entries)
    local ok, parent = pcall(function() return MENU_DEF.GetParentMenuID() end)
    if ok and type(parent) == "number" and parent ~= 0 then
      VRFW.footer_prompts.set(G.menu, parent, entries, { guide = C.GUIDE, declared = false })
    end
  end

  -- Opens the view on the focused model when it is placed; answers why not.
  local function open()
    local focused = VictoryRoadDeluxe.keshin_skill_model.focused
    if V.open ~= nil or focused == nil or not focused.placed or focused.slot == nil then
      return "no placed model"
    end
    local layer = focused.slot.layer
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, layer, 0, 0)
    if type(handle) ~= "number" or handle == 0 or type(focused.slot.scale) ~= "number" then
      return "no model handle"
    end
    local v = { layer = layer, handle = handle, scale = focused.slot.scale, yaw = 0, pitch = 0, zoom = 1, held = true,
      keys = VRFW.grid.keys({ pad = true }) }
    V.open = v
    VRFW.menu_input.set(C.MENU, false)
    VRFW.input_news.hold(is_open)                         -- the screen's other key readers wait too
    VictoryRoadDeluxe.aura_list_layout.set_away(G.away)
    VictoryRoadDeluxe.skill_card.set_away(G.away)
    local t, keys = G.texts, VRFW.menu_keys
    guide({ { text = VRFW.crc32(t.back), icon = keys.GLYPH_BACK }, { text = VRFW.crc32(t.turn), icon = C.TURN_GLYPH },
      { text = VRFW.crc32(t.zoom_out), icon = keys.GLYPH_FUNCL2 }, { text = VRFW.crc32(t.zoom_in), icon = keys.GLYPH_FUNCR2 } })
    log("open", string.format("%08X", VRFW.ids.unsigned(layer)), "scale", v.scale)
  end

  --- Closes the view: the model's turn, tilt and size back, the screen's input on, the list, the card and the guide back.
  function V.close()
    local v = V.open
    if v == nil then
      return
    end
    V.open = nil
    v.yaw, v.pitch, v.zoom = 0, 0, 1
    pcall(apply, v)
    VRFW.menu_input.set(C.MENU, true)
    VictoryRoadDeluxe.aura_list_layout.set_away(0)
    VictoryRoadDeluxe.skill_card.set_away(0)
    if type(UpdateButtonGuide) == "function" then
      pcall(UpdateButtonGuide)
    end
    log("closed")
  end

  -- A stick value past the dead zone, rescaled to 0..1 and squared, with its sign; 0 inside it.
  local function tilt(index)
    local ok, value = pcall(funcLuaCommand, C.ANALOG, index)
    if not ok or type(value) ~= "number" or math.abs(value) <= G.dead then
      return 0
    end
    local t = (math.abs(value) - G.dead) / (1 - G.dead)
    return (value > 0 and 1 or -1) * t * t
  end

  -- -1, 0 or 1: which of the device keys `less` and `more` is down.
  local function pushed(keys, less, more)
    return (keys:down(more) and 1 or 0) - (keys:down(less) and 1 or 0)
  end

  -- One frame of the open view: B closes it once it is up again (the list's own back row must not take that press), the
  -- sticks, the arrows, LT / RT, the mouse drag and the wheel move the model.
  local function step(v)
    v.keys:tick()
    local back = v.keys:down("back")
    if v.held then
      v.held = back
    elseif back then
      v.closing = true
    elseif v.closing then
      return V.close()
    end
    local turn = pushed(v.keys, "left", "right")
    for _, index in ipairs(G.sticks.yaw) do
      turn = turn + tilt(index)
    end
    local yaw = v.yaw + G.yaw_speed * math.max(-1, math.min(1, turn))
    local pitch = v.pitch + G.pitch_speed * math.max(-1, math.min(1, tilt(G.sticks.pitch) + pushed(v.keys, "down", "up")))
    local zoom = v.zoom
    if v.keys:down("l2") then
      zoom = zoom * (1 - G.zoom.rate)
    elseif v.keys:down("r2") then
      zoom = zoom * (1 + G.zoom.rate)
    end
    if asked(C.WHEEL_UP) then
      zoom = zoom * G.zoom.wheel
    elseif asked(C.WHEEL_DOWN) then
      zoom = zoom / G.zoom.wheel
    end
    v.pointer = v.pointer or VRFW.pointer.new()
    local x, y = v.pointer.position()
    if VRFW.host.command(VRFW.commands.VRFW_INPUT_KEY, C.MOUSE_LEFT) == true and type(x) == "number" then
      if v.drag ~= nil then
        yaw = yaw + G.drag * (x - v.drag[1])
        pitch = pitch + G.drag * (y - v.drag[2])
      end
      v.drag = { x, y }
    else
      v.drag = nil
    end
    pitch = math.max(G.pitch[1], math.min(G.pitch[2], pitch))
    zoom = math.max(G.zoom.min, math.min(G.zoom.max, zoom))
    if yaw ~= v.yaw or pitch ~= v.pitch or zoom ~= v.zoom then
      v.yaw, v.pitch, v.zoom = yaw % 360, pitch, zoom
      apply(v)
    end
  end

  -- The press opens the view when a model is focused; the technique preview shares the button and hands it over
  -- (VRFW.focus.press).
  VRFW.focus.take(G.action, function()
    local ok, why = pcall(open)
    if not ok then
      V.close()                                           -- never leaves the screen without its input
    end
    if why ~= nil then
      log("not opened:", tostring(why))
    end
  end)

  VRFW.host.wrap("OnFunction", function(game_function)
    return function(id, ...)
      if id == C.FUNCTION then
        VRFW.focus.press(G.action)
        return
      end
      if game_function ~= nil then
        return game_function(id, ...)
      end
    end
  end)

  -- frame-calls: only while the view is open
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if V.open ~= nil then
        local ok, err = pcall(step, V.open)
        if not ok then
          log("step failed:", tostring(err))
          V.close()
        end
      end
      if game_step ~= nil then
        return game_step(...)
      end
    end
  end)

  -- «Girar» with the action's key (pad RS / keyboard P) in the screen's button guide while the focused row shows a
  -- model, so the viewer is found (owner 2026-12-07); the screen sets the guide after each card fill
  if VRFW.footer_prompts ~= nil then
    local stem = VRFW.host.stem()
    VRFW.footer_prompts.add({
      name = G.action,
      menu = stem,
      text = VRFW.crc32(G.texts.turn),
      icon = VRFW.crc32(G.glyph),
      command = VRFW.crc32(G.command),
      order = G.order,
      when = function()
        return V.open == nil and VRFW.focus.acts(G.action)
      end,
    })
    VRFW.footer_prompts.attach(stem, "UpdateButtonGuide")
  end

  -- a new opening forgets the view (the menus' input waits while it is open: no focus move, no Back)
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      V.open = nil
      return game_init(...)
    end
  end)
end
