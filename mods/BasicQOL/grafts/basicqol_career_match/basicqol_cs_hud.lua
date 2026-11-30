do
  BasicQOL = BasicQOL or {}
  BasicQOL.career_match_hud = BasicQOL.career_match_hud or {}
  local M = BasicQOL.career_match_hud
  M.CMD = @crc:CMND_BASICQOL_CAREER_MATCH@
  VRFW.host.wrap_once("OnInit", "BasicQOL.career_match", function(orig, ...)
    local r = orig(...)
    local v = VRFW.host.command(M.CMD, 1)
    M.ON = type(v) == "number"
    return r
  end)
  -- frame-calls: feeds the career tracker once per match frame (CMND_BASICQOL_CAREER_MATCH): goals and the ball
  -- owner for assists are read from the match each frame, the engine sends no event for them.
  VRFW.host.wrap_once("Step", "BasicQOL.career_match", function(orig, ...)
    local r = orig(...)
    if M.ON then
      local v = VRFW.host.command(M.CMD, 0)
      if v == nil or type(v) ~= "number" then
        M.ON = false
      end
    end
    return r
  end)
end
