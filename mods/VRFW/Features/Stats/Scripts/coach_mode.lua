-- vrfw: order = 140

VRFW.on("input:press:CMD_CHANGE_COACH_MODE", function(ev)
  if VRFW.state("match.coach_mode") == 0 then
    return { block = true }
  end
  return nil
end)
