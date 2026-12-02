-- lua_patch.scope: lazy

-- VRFW.layer_pulse: a layer instance of this menu whose size pulses, written by the loader on every main frame with no
-- Lua call (docs/framework/layer-pulse.md). A menu declares the pulse once (and again when its size or base changes)
-- and stops it when the layer stops pulsing; the loader ends it by itself when the menu closes.
if VRFW.layer_pulse == nil then
  local N = {}
  local PULSE, STOP = VRFW.commands.VRFW_LAYER_PULSE, VRFW.commands.VRFW_LAYER_PULSE_STOP

  --- VRFW.layer_pulse.start(id, layer, instance, p): instance `instance` of layer `layer` (name hash) pulses: its scale is width * k, height * k with k = base + amplitude * curve; p = {width, height, base = 1, amplitude, period (frames), curve = "sine" | "rise" | "triangle" | "once", phase = 0 (frames)}. A second start of the same id changes the pulse (the wave goes on when only the size or the base changed). Returns true when the loader keeps it. Call only from OnInit, Step or another callback.
  function N.start(id, layer, instance, p)
    if PULSE == nil or type(id) ~= "string" or type(p) ~= "table" then
      return false
    end
    local ok, kept = pcall(funcLuaCommand, PULSE, id, layer, instance or 0, p.width or 1, p.height or 1, p.base or 1,
      p.amplitude or 0, p.period or 0, p.curve or "sine", p.phase or 0)
    return ok and kept == true
  end

  --- VRFW.layer_pulse.stop(id): the pulse ends; the layer keeps the size written last (the caller sets its own). Returns the pulses removed. Call only from OnInit, Step or another callback.
  function N.stop(id)
    if STOP == nil then
      return 0
    end
    local ok, n = pcall(funcLuaCommand, STOP, id)
    return ok and tonumber(n) or 0
  end

  --- Layer pulses: VRFW.layer_pulse.start and VRFW.layer_pulse.stop. Safe at load.
  VRFW.layer_pulse = N
end
