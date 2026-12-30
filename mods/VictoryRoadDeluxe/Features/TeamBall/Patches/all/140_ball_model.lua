-- lua_patch.scope: lazy

-- A ball in 3D on a model layer of a menu (docs/framework/ball.md «A ball in 3D in a menu»): the screen «Change ball» and
-- the item shops. The menu's graft includes the libraries CharaModel, ModelView and Turntable. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

--- A ball view on model layer `spec.layer` (already open): `place` = { x, y, w } its centre and its width (px of a
--- 1920 x 1080 menu), `wait` = the frames ask() lets pass before it builds, `log`, `keys` = false when L2 / R2 do not turn
--- it, `changed(on)` = called when the ball comes to show and when it does not come. The view's numbers are
--- [config.team_ball.view].
function VictoryRoadDeluxe.ball_model(spec)
  local CHARA = VRFW.crc32("b000001")   -- the character the game plays a ball with outside a match
  local SCALE, POSITION = VRFW.crc32("CMND_SET_SCALE_OBJECT"), VRFW.crc32("CMND_SET_CHARA_MODEL_POS")
  local function view(name)
    return VRFW.host.config("VictoryRoadDeluxe", "team_ball.view." .. name, "number")
  end
  local eye, metre, radius = view("eye_height"), view("px_per_metre"), view("ball_radius")
  local centre_x, centre_y = view("centre_x"), view("centre_y")
  local model = VRFW.chara_model.new(spec.layer, { log = spec.log })
  local turn = VRFW.model_turntable.new(spec.layer, 0, { speed = view("turn_speed"), spin = view("spin"),
    left = spec.keys, right = spec.keys })
  local B = { on = false }
  local ball, due, asked = nil, nil, false

  local function build()
    if VRFW.host.command(VRFW.commands.VRFW_BALL_PREVIEW, ball.key) ~= true then
      spec.log("no 3D view of", ball.key)
      return
    end
    asked = true
    model.show_chara(CHARA, nil, nil, nil, nil, true, nil, ball.model)
  end

  -- Sizes and places the built model; false when it has no handle.
  local function place()
    local handle = VRFW.host.menu_command(VRFW.commands.MODEL_HANDLE, spec.layer, 0, 0)
    if type(handle) ~= "number" or handle == 0 then
      return false
    end
    local at = spec.place
    local scale = at.w / (2 * radius * metre)
    VRFW.host.command(SCALE, handle, scale, scale, scale)
    VRFW.host.menu_command(POSITION, spec.layer, 0, (at.x - centre_x) / metre, eye - (at.y - centre_y) / metre, 0, 0)
    turn.reset()
    return true
  end

  --- Asks for `wanted` = { key, model } of CMND_VRFW_BALL_LIST ("" and 0 = the game's ball), built once the focus rested
  --- on it; the ball shown so far goes.
  function B.ask(wanted)
    ball, due, asked, B.on = wanted, spec.wait, false, false
    model.conceal()
  end

  --- Hides the ball and drops what was asked.
  function B.hide()
    ball, due, asked, B.on = nil, nil, false, false
    model.conceal()
  end

  --- Hides the ball and frees its slot.
  function B.release()
    B.hide()
    model.release()
  end

  --- True once the slot is free.
  function B.released()
    return model.released()
  end

  --- True while step() has something to do.
  function B.busy()
    return due ~= nil or asked or B.on or not model.idle()
  end

  --- One frame: the wait, the build and the turn.
  function B.step()
    if due ~= nil then
      due = due - 1
      if due <= 0 then
        due = nil
        build()
      end
    end
    if not model.idle() then
      model.step()
    end
    if B.on then
      turn.step()
    elseif asked and model.ready then
      asked = false
      if model.ok() and place() then
        model.reveal()
        B.on = true
      else
        spec.log("the 3D ball does not show: its flat picture stays")
      end
      spec.changed(B.on)
    end
  end

  return B
end
