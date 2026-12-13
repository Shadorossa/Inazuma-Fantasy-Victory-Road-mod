-- vrfw: read_order = "Football", budget = 5000000

local info = VRFW.logger("no_move_cooldown")
local logged = false

VRFW.on("hook:VictoryRoadDeluxe.StartSlotRecast", function(ev)
  if ev.args[3] >= 0 or (tonumber(VRFW.option("move_cooldown")) or 1) ~= 0 then return nil end
  if not logged then
    logged = true
    info("a move's full recast was skipped (option move_cooldown off)")
  end
  return { skip = true }
end)
