-- Menu pointer probe (debug switch pointer_probe, docs/framework/debug-flags.md): while the move list is open, one line
-- each time its pointer state changes (CMND_VRFW_MENU_POINTER_STATE: whether the menu takes the mouse, the layers that
-- keep it off, the layer under the pointer). Off: one switch read per opening.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.pointer_probe == nil then
  local P = {
    STEM = "ability_list_menu",
    OWNER = "VRFW.pointer_probe",
    SWITCH = "pointer_probe",
    STATE = VRFW.crc32("CMND_VRFW_MENU_POINTER_STATE"),
    LINES = 400,          -- lines a session at most
    lines = 0,
  }
  --- Internal: The move list's pointer probe (debug switch pointer_probe).
  VRFW.pointer_probe = P

  local MENU = VRFW.crc32(P.STEM)

  VRFW.host.on(P.STEM, "OnInit", { id = P.OWNER .. ".start", phase = "before", fn = function()
    P.on, P.last = VRFW.host.command(VRFW.commands.VRFW_DEBUG_SWITCH, P.SWITCH) == true, nil
    P.log = P.on and VRFW.logger.new(P.OWNER) or nil
  end })

  VRFW.host.on(P.STEM, "Step", { id = P.OWNER .. ".step", phase = "after", create = true, fn = function()
    if not P.on or P.lines >= P.LINES then
      return
    end
    local ok, state = pcall(VRFW.host.real_command, P.STATE, MENU)
    state = ok and tostring(state) or "failed: " .. tostring(state)
    if state ~= P.last then
      P.last, P.lines = state, P.lines + 1
      P.log(state)
    end
  end })
end
