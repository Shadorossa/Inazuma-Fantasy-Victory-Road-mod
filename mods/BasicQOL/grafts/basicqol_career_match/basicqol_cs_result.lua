-- The result menu's InitResultParam closes the match for the career stats (3 = full time, 2 = half time).
VRFW.host.wrap("InitResultParam", function(previous)
  return function(a1, ...)
    local r = previous(a1, ...)
    VRFW.host.command(@crc:CMND_BASICQOL_CAREER_MATCH@, a1 and 3 or 2)
    return r
  end
end, { id = "BasicQOL.career_match_result" })
