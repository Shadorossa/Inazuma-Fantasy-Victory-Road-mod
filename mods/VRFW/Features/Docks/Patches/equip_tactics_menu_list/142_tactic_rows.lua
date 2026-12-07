-- lua_patch.scope: used
-- The tactic picker of the team dock (docs/framework/fourth-tactic.md): the retail list keeps the slots of the team in a
-- three-entry local (`t`, read by SetStartMenu, the «already equipped» check and the swap of a tactic between slots).
-- While the dock edits more rows (CMND_VRFW_DOCK_TACTIC_ROWS, the fourth tactic slot on) that local gets one entry per
-- editable row before SetStartMenu fills it, so a tactic in the fourth slot is seen and swapped like the others.
if VRFW.host ~= nil and VRFW.host.script() ~= nil then
  local STEM = VRFW.host.script()
  local ROWS = VRFW.commands.VRFW_DOCK_TACTIC_ROWS          -- () -> rows shown, rows that can be edited, retail rows
  local SLOTS_LOCAL = "t"                                   -- the picker's per-slot tactic list (1-based)

  VRFW.host.on(STEM, "SetStartMenu", { id = "VRFW.dock_tactic_rows", phase = "before", fn = function()
    local _, editable = VRFW.host.command(ROWS)
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local slots = host ~= nil and host.L ~= nil and host.L[SLOTS_LOCAL] or nil
    if type(editable) ~= "number" or type(slots) ~= "table" then
      return
    end
    for i = #slots + 1, editable do
      slots[i] = 0
    end
  end })
end
