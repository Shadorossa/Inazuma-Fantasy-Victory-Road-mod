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
  -- The HUD only announces the kick-off; career.lua follows the match itself on frame:tick in its own VM.
end
