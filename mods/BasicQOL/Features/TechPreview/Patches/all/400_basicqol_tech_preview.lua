-- lua_patch.scope: menus (publishes its carrier as globals at load)

BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.tp_carrier = type(BasicQOL.tp_carrier) == "table" and BasicQOL.tp_carrier or {}

-- Menu commands of a layer's character model (set the character, play a motion, ask whether it is built) and the
-- standing motion (立ち1L) the performer waits in; a table, not main-chunk locals (every menu script holds this file).
BasicQOL.tp_carrier.CARRIER = { SET_CHARA = VRFW.commands.SET_MODEL_CHARA, MOTION = VRFW.commands.MODEL_PLAY_MOTION,
  READY = VRFW.commands.MODEL_COMPLETE,
  STANDING = VRFW.crc32("立ち1L") }   -- a motion clip of the game data

-- the cross-call "BasicQOL.tp_carrier.carrier" of the preview: set / poll / end a cast model on instance `inst` of
-- `layer`. set: x = the model (chara model id), `open` 1 = the layer instance is opened first (an added layer no group
-- opens), `key` gets 2 at once when the layer has no such instance (its add_layer count), `kit` = the team kit it wears
-- as "<uniform> <shirt number> <look flags>" (the uniform as unsigned decimal, often from 2^31 up; tonumber gives it
-- back exactly; "" = none: a ball or keshin keeps its own look); poll: x = the parameter
-- key that gets 1 (built) or 2 (gave up); `row` = the row of the model table the character is drawn with (the match ball
-- of the team in use), 0 = his own; end: `open` 1 = the model is cleared and the instance closed again.
-- The kit is one argument: the game's cross-menu call drops a call with more than 8 arguments after menu and name
-- (nie.exe v7.3.1 handler 0xCA2BD0), and a set with the kit as three arguments had 9 (owner test train56: no model
-- built, an empty preview). `row` is the eighth: nothing more fits.
function BasicQOL.tp_carrier.carrier(op, layer, x, inst, open, key, kit, row)
  local T = BasicQOL.tp_carrier
  if type(layer) ~= "number" then return false end
  inst = type(inst) == "number" and inst or 0
  T.polls = T.polls or {}
  local slot = tostring(layer) .. ":" .. tostring(inst)
  if op == "set" then
    local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, layer)
    if type(n) ~= "number" or inst >= n then
      if type(key) == "number" then VRFW.param.set(key, 2) end
      return true
    end
    if open == 1 then VRFW.host.menu_command(VRFW.commands.OPEN_LAYER, layer, inst) end
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    if type(row) == "number" and row ~= 0 then
      -- before the character, as the game's model script reads it; the layer keeps it until the end clears it
      VRFW.host.menu_command(VRFW.commands.MODEL_SET, layer, inst, row)
      T.rows = T.rows or {}
      T.rows[slot] = true
    end
    VRFW.host.menu_command(T.CARRIER.SET_CHARA, layer, inst, x)
    local uniform, number, flags = tostring(kit or ""):match("^(%d+) (%d+) (%d+)$")
    uniform, number, flags = tonumber(uniform), tonumber(number), tonumber(flags)
    if uniform ~= nil and uniform ~= 0 then
      -- the team's kit, as the team dock's model view sets it (SetScnCharaUserBelongTeamKit)
      VRFW.host.menu_command(VRFW.commands.MODEL_KIT, layer, inst, uniform, number or 0, flags or 0, 0)
      VRFW.host.menu_command(VRFW.commands.MODEL_BELONG_KIT, layer, inst, true)
    end
    VRFW.host.menu_command(T.CARRIER.MOTION, layer, inst, T.CARRIER.STANDING, 0, 0)
    VRFW.host.menu_command(VRFW.commands.CHARA_MODEL_CHANGE, layer, inst, 0, 9)
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    T.polls[slot] = 0
    return true
  elseif op == "poll" then
    T.polls[slot] = (T.polls[slot] or 0) + 1
    local n = T.polls[slot]
    local ready = VRFW.host.menu_command(T.CARRIER.READY, layer, inst, 0)
    -- ready from the 4th ask on: the first frames after CHARA_MODEL_CHANGE still answer for the model before (an engine
    -- lag in frames, not time). No give-up here: the card's wait ([config.tech_preview] model_wait_seconds) gives up,
    -- logged.
    local v = (ready == true and n > 3) and 1 or 0
    if v ~= 0 and type(x) == "number" then
      VRFW.param.set(x, v)
    end
    return true
  elseif op == "end" then
    if T.rows ~= nil and T.rows[slot] then
      VRFW.host.menu_command(VRFW.commands.MODEL_SET, layer, inst, 0)
      T.rows[slot] = nil
    end
    VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, inst, false)
    if open == 1 then
      VRFW.host.menu_command(T.CARRIER.SET_CHARA, layer, inst, 0, 0)
      VRFW.host.menu_command(VRFW.commands.CLOSE_LAYER, layer, inst)
    end
    T.polls[slot] = nil
    return true
  end
  return false
end

-- cross-calls reach a function by its global name
rawset(_ENV, "BasicQOL.tp_carrier.carrier", BasicQOL.tp_carrier.carrier)
