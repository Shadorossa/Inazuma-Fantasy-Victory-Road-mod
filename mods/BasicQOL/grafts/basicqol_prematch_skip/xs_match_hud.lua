@STATE@
-- The match HUD opens while layer 0 is still black (the lineups' close): the kick-off state fades the pitch in later,
-- as in retail, so the HUD never fades anything (xs_lineup.lua).
local S = BasicQOL.prematch_skip
VRFW.host.wrap_once("OnInit", "BasicQOL.prematch_skip", function(prev_init, ...)
  S.trail("match HUD OnInit", true)
  S.disarm("match HUD")
  local result = table.pack(prev_init(...))
  S.trail("match HUD OnInit done")
  return table.unpack(result, 1, result.n)
end)
-- After a direct jump: the HUD's first frame, before and after the game's own Step (later frames go straight on).
local first_step = true
VRFW.host.wrap_once("Step", "BasicQOL.prematch_skip", function(prev_step, ...)
  if not first_step then
    return prev_step(...)
  end
  first_step = false
  S.trail("match HUD first Step")
  local result = table.pack(prev_step(...))
  S.trail("match HUD first Step done")
  return table.unpack(result, 1, result.n)
end)
