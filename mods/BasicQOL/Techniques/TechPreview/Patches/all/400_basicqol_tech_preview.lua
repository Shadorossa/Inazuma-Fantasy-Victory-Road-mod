-- lua_patch.scope: every (publishes its carrier as globals at load)

BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.tp_carrier = type(BasicQOL.tp_carrier) == "table" and BasicQOL.tp_carrier or {}

-- Menu commands of a layer's character model (set the character, play a motion, ask whether it is built) and the
-- standing motion (立ち1L) the performer waits in; a table, not main-chunk locals (every menu script holds this file).
BasicQOL.tp_carrier.CARRIER = { SET_CHARA = VRFW.commands.SET_MODEL_CHARA, MOTION = 180466856,
  READY = VRFW.commands.MODEL_COMPLETE, STANDING = 2263925137 }

-- the cross-call "BasicQOL.tp_carrier.carrier" of the preview: set / poll / end the performer model on `layer`
function BasicQOL.tp_carrier.carrier(op, layer, x)
  local T = BasicQOL.tp_carrier
  if type(layer) ~= "number" then return false end
  if op == "set" then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
    VRFW.host.menu_command(T.CARRIER.SET_CHARA, layer, 0, x)
    VRFW.host.menu_command(T.CARRIER.MOTION, layer, 0, T.CARRIER.STANDING, 0, 0)
    VRFW.host.menu_command(VRFW.commands.CHARA_MODEL_CHANGE, layer, 0, 0, 9)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
    T.polls = 0
    return true
  elseif op == "poll" then
    T.polls = (T.polls or 0) + 1
    local ready = VRFW.host.menu_command(T.CARRIER.READY, layer, 0, 0)
    local v = (ready == true and T.polls > 3) and 1 or (T.polls > 600 and 2 or 0)
    if v ~= 0 and type(x) == "number" then
      VRFW.param.set(x, v)
    end
    return true
  elseif op == "end" then
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
    T.polls = 0
    return true
  end
  return false
end

-- the cross-call "BasicQOL.tp_carrier.bars": hides the listed bar layers (hide 1) or shows them again
function BasicQOL.tp_carrier.bars(hide, list)
  local T = BasicQOL.tp_carrier
  if hide == 1 or hide == true then
    T.hidden_bars = T.hidden_bars or {}
    for s in tostring(list or ""):gmatch("[^,]+") do
      local l = tonumber(s)
      if l ~= nil then
        local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, l)
        if type(n) == "number" and n > 0 then
          local vis = VRFW.host.menu_command(VRFW.commands.IS_LAYER_VISIBLE, l, 0)
          if vis == true then
            VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, l, 0, false)
            T.hidden_bars[#T.hidden_bars + 1] = l
          end
        end
      end
    end
  else
    local b = T.hidden_bars or {}
    T.hidden_bars = nil
    for i = #b, 1, -1 do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, b[i], 0, true)
    end
  end
  return true
end

-- cross-calls reach a function by its global name
rawset(_ENV, "BasicQOL.tp_carrier.carrier", BasicQOL.tp_carrier.carrier)
rawset(_ENV, "BasicQOL.tp_carrier.bars", BasicQOL.tp_carrier.bars)
