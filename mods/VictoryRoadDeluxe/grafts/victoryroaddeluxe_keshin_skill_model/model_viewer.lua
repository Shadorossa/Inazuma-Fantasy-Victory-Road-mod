-- ability_list_menu: the model viewer of the «Habilidades» aura tabs ([viewer]; owner 2026-12-06: «Si le das a R3 en
-- keshin o tótem te debe abrir una vista donde solo se vea el modelo 3D (y el banner top), y en él puedas rotar el
-- modelo como quieras, al darle a B vuelva hacia atrás y el modelo vuelva a su posición de origen»).
-- R3 (keyboard P) reaches OnFunction through the list's input rows (Keshin/Menus/model_viewer.toml). On a tab whose
-- model shows (keshin_skill_model.lua: the focused model placed) it opens: the list block and the move card go off the
-- screen (aura_list_layout set_away, skill_card set_away: every card layer hangs on the cards' anchor), the screen's
-- menus are suspended (their input rows, B included, wait), the bottom guide shows only the viewer's keys; the header
-- stays. While it is open each Step reads the sticks, LT / RT, the mouse and B and turns, tilts and sizes the model.
-- B closes it: the model's turn, tilt and size back, the menus resumed, the list, the card and the retail guide back.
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
    BACK = { @crc:CMD_BACK@, @crc:CMD_CANCEL@ },
    LT = { @crc:CMD_FUNCL2_ON@, @crc:CMD_FUNCL2@ },
    RT = { @crc:CMD_FUNCR2_ON@, @crc:CMD_FUNCR2@ },
    MOUSE_LEFT = @crc:CMD_VRFW_MOUSE_LEFT@,
    WHEEL_UP = @crc:CMD_VRFW_WHEEL_UP@, WHEEL_DOWN = @crc:CMD_VRFW_WHEEL_DOWN@,
  }
  local SUSPEND = {}
  for i, name in ipairs(G.suspend) do
    SUSPEND[i] = VRFW.crc32(name)
  end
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

  --- The open view: { layer, handle, scale = the model's placed size, yaw, pitch, zoom, menus = suspended, drag,
  --- back = true while B is still held from the press that opened nothing } or nil (closed).
  V.open = nil

  local function any_down(commands)
    for _, command in ipairs(commands) do
      if VRFW.input_news.down(command) then
        return true
      end
    end
    return false
  end

  local function apply(v)
    VRFW.host.menu_command(MV.ROT, v.layer, 0, v.pitch, v.yaw, 0)
    local s = v.scale * v.zoom
    funcLuaCommand(C.SCALE, v.handle, s, s, s)
  end

  local function guide(entries)
    local ok, parent = pcall(function() return MENU_DEF.GetParentMenuID() end)
    if ok and type(parent) == "number" and parent ~= 0 then
      VRFW.footer_prompts.set("ability_list_menu", parent, entries, { guide = C.GUIDE, declared = false })
    end
  end

  -- Opens the view on the focused model when it is placed; answers why not.
  local function open()
    if not VRFW.focus.acts(G.action) then
      return "the focused thing is not a model"
    end
    local focused = VictoryRoadDeluxe.keshin_skill_model.focused
    if V.open ~= nil or focused == nil or not focused.placed or focused.slot == nil then
      return "no placed model"
    end
    local layer = focused.slot.layer
    local handle = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, layer, 0, 0)
    if type(handle) ~= "number" or handle == 0 or type(focused.slot.scale) ~= "number" then
      return "no model handle"
    end
    local v = { layer = layer, handle = handle, scale = focused.slot.scale, yaw = 0, pitch = 0, zoom = 1, menus = {},
      back = true }
    for _, menu in ipairs(SUSPEND) do
      if VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU, menu) == true then
        VRFW.host.menu_command(VRFW.commands.MENU_SUSPEND, menu)
        v.menus[#v.menus + 1] = menu
      end
    end
    VictoryRoadDeluxe.aura_list_layout.set_away(G.away)
    VictoryRoadDeluxe.skill_card.set_away(G.away)
    local t, keys = G.texts, VRFW.menu_keys
    guide({ { text = VRFW.crc32(t.back), icon = keys.GLYPH_BACK }, { text = VRFW.crc32(t.turn), icon = C.TURN_GLYPH },
      { text = VRFW.crc32(t.zoom_out), icon = keys.GLYPH_FUNCL2 }, { text = VRFW.crc32(t.zoom_in), icon = keys.GLYPH_FUNCR2 } })
    V.open = v
    log("open", string.format("%08X", VRFW.ids.unsigned(layer)), "scale", v.scale, "menus", #v.menus)
  end

  --- Closes the view: the model's turn, tilt and size back, the menus resumed, the list, the card and the guide back.
  function V.close()
    local v = V.open
    if v == nil then
      return
    end
    V.open = nil
    v.yaw, v.pitch, v.zoom = 0, 0, 1
    pcall(apply, v)
    for i = #v.menus, 1, -1 do
      VRFW.host.menu_command(VRFW.commands.MENU_RESUME, v.menus[i])
    end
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

  -- One frame of the open view: B closes it, the sticks, LT / RT, the mouse drag and the wheel move the model.
  local function step(v)
    if not v.stepped then
      v.stepped = true
      log("TEMP first step with the menus suspended")             -- proves Step runs while suspended
    end
    local back = any_down(C.BACK)
    if v.back then
      v.back = back                                       -- the press still held from before the view opened
    elseif back then
      return V.close()
    end
    local turn = 0
    for _, index in ipairs(G.sticks.yaw) do
      turn = turn + tilt(index)
    end
    local yaw = v.yaw + G.yaw_speed * math.max(-1, math.min(1, turn))
    local pitch = v.pitch + G.pitch_speed * tilt(G.sticks.pitch)
    local zoom = v.zoom
    if any_down(C.LT) then
      zoom = zoom * (1 - G.zoom.rate)
    elseif any_down(C.RT) then
      zoom = zoom * (1 + G.zoom.rate)
    end
    if VRFW.input_news.down(C.WHEEL_UP) then
      zoom = zoom * G.zoom.wheel
    elseif VRFW.input_news.down(C.WHEEL_DOWN) then
      zoom = zoom / G.zoom.wheel
    end
    v.pointer = v.pointer or VRFW.pointer.new()
    local x, y = v.pointer.position()
    if VRFW.input_news.down(C.MOUSE_LEFT) and type(x) == "number" then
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

  VRFW.host.wrap("OnFunction", function(game_function)
    return function(id, ...)
      if id == C.FUNCTION then
        local why = open()
        if why ~= nil then
          log("not opened:", why)
        end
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
