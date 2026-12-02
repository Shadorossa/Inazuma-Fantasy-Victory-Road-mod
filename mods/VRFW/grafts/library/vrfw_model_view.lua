--@section ModelView --- Advanced: Menu model view camera and pose helpers.
local MV = {}
MV.CAM, MV.CAM_OFS, MV.CAM_GET = 1752770328, 284729675, 1877348924   -- shared menu model camera offset (set / get)
-- The offset's sign per axis against the world move of the eye (x, y, z): retail __UpdateMenuCharaCamera
-- (visual_check_inc) steps x and z by minus the camera-to-model direction and y by plus it.
MV.OFFSET_AXES = {-1, 1, -1}
MV.ROT = 2463117189                    -- (layer, idx, rx, ry, rz): the retail view's turn after a build
MV.MOTION, MV.STAND = 180466856, 2263925137
MV.POSE_UPD, MV.POSE_ARG = @crc:CMND_UPDATE_CHARA_MODEL_POSE@, 3459069566                     -- CMND_UPDATE_CHARA_MODEL_POSE (dock pose)
MV.EXIST_MENU = @crc:CMND_IS_EXIST_MENU@              -- (menu crc)
MV.RETAIL = {cam = {0, 0, 0}, rot_y = -7.5}

--- The current menu when the rules hide the model view in it; nil otherwise.
function MV.hidden(rules)
  local t = type(rules) == "table" and rules.hide_in_menus or nil
  if type(t) ~= "table" then
    return nil
  end
  for _, menu in ipairs(t) do
    if VRFW.menu.presence.ask(MV.EXIST_MENU, menu) then     -- kept until a menu opens or closes
      return menu
    end
  end
  return nil
end

--- The current menu when the rules offer the model view in it; nil otherwise.
function MV.offer(rules)
  local t = type(rules) == "table" and rules.view_in_menus or nil
  if type(t) ~= "table" then
    return nil
  end
  local key = rules.view_key
  if key ~= nil and not VRFW.param.has(key) then
    return nil
  end
  for _, menu in ipairs(t) do
    if VRFW.menu.presence.ask(MV.EXIST_MENU, menu) then     -- kept until a menu opens or closes
      return menu
    end
  end
  return nil
end

-- Asks that menu to open the retail view, which runs its own visual check mode.
MV.CROSS_CALL = 830228314              -- (menu crc, global function name, ...) in that menu's VM
--- Calls the view function of `rules` in `menu` over a cross-menu call; answers that call's result.
function MV.open_view(rules, menu)
  local fn = type(rules) == "table" and rules.view_func or "EVT_FVD_Open"
  return VRFW.host.command(MV.CROSS_CALL, menu, fn)
end

--- Moves the view camera to the retail offset; answers has, x, y, z of the camera before the move.
function MV.camera()
  local has, x, y, z = VRFW.host.command(MV.CAM_GET, MV.CAM)
  local c = MV.RETAIL.cam
  VRFW.host.command(MV.CAM_OFS, MV.CAM, c[1], c[2], c[3])
  return has, x, y, z
end

-- Runs after a build and again once the model is loaded.
--- Frames the model of (layer, idx): camera, rotation and stand motion; runs after a build and again once the model is loaded.
function MV.frame(layer, idx)
  MV.camera()
  VRFW.host.menu_command(MV.ROT, layer, idx or 0, 0, MV.RETAIL.rot_y, 0)
  VRFW.host.menu_command(MV.MOTION, layer, idx or 0, MV.STAND, 0, 0, 0, 0, 0)
  VRFW.host.menu_command(MV.POSE_UPD, layer, idx or 0, MV.POSE_ARG)
end

--@section Turntable --- Advanced: Turns a menu model layer around its vertical axis with the right stick or while two keys are held (needs ModelView and the menu kit's Keys).
--- Advanced: Namespace: the model turntable of a menu layer; holds new().
VRFW.model_turntable = VRFW.model_turntable or {}
--- Advanced: Creates the turntable of the models of (layer, idx) (opts: speed = degrees per frame, start = the front yaw,
--- left / right = the keys held to turn, default L2 / R2; stick = the analog axis that turns them, default 2 = the right
--- stick's x, false = none; dead = the stick's dead zone, default 0.2; slots = the model slots turned, each on its own,
--- default the layer's model as a whole); answers a table with step() (one frame) and reset() (the front).
VRFW.model_turntable.new = VRFW.model_turntable.new or function(layer, idx, opts)
  opts = opts or {}
  local T = {yaw = opts.start or 0}
  local speed = opts.speed or 3
  local left, right = opts.left or VRFW.keys.L2, opts.right or VRFW.keys.R2
  local stick, dead = opts.stick == nil and 2 or opts.stick, opts.dead or 0.2
  local function Apply()
    if opts.slots == nil then
      VRFW.host.menu_command(MV.ROT, layer, idx or 0, 0, T.yaw, 0)
      return
    end
    for _, slot in ipairs(opts.slots) do   -- (layer, idx, rx, ry, rz, slot), as the retail VS menu turns one slot
      VRFW.host.menu_command(MV.ROT, layer, idx or 0, 0, T.yaw, 0, slot)
    end
  end
  --- One frame: turns while a key is held.
  function T.step()
    local d = 0
    if VRFW.keys.held(left) then
      d = d - speed
    end
    if VRFW.keys.held(right) then
      d = d + speed
    end
    -- the stick past its dead zone, squared (a gentle start), as the retail model views read it
    local x = stick and VRFW.host.command(1440697067 --[[CMND_GET_ANALOG_VALUE]], stick) or nil
    if type(x) == "number" and math.abs(x) > dead then
      local t = (math.abs(x) - dead) / (1 - dead)
      d = d + speed * t * t * (x > 0 and 1 or -1)
    end
    if d ~= 0 then
      T.yaw = (T.yaw + d) % 360
      Apply()
    end
  end
  --- Back to the front.
  function T.reset()
    T.yaw = opts.start or 0
    Apply()
  end
  return T
end
