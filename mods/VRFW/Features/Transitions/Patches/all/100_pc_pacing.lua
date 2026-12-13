-- lua_patch.scope: wraps WaitForSeconds RunCoroutineWaitMinDisplayTime

-- Advanced: the menu side of PC pacing (Features/Transitions/Scripts/pc_pacing.lua, docs/framework/pc-pacing.md).
-- Where a menu script defines them, the retail globals WaitForSeconds(seconds, ...) (result, reward and game-over
-- presentation waits) and RunCoroutineWaitMinDisplayTime(duration) (a loading window's minimum display time) are wrapped
-- through VRFW.host.wrap: each call asks CMND_VRFW_PC_PACING for the scales in force and passes the scaled duration on.
-- Load only wraps; the command runs inside the menu's own coroutines, never at load.
do
  local PACING = VRFW.crc32("CMND_VRFW_PC_PACING")   -- () -> wait scale, minimum display scale
  local WAIT, MIN_DISPLAY = 1, 2                     -- positions of the two scales in the command's answer

  -- The scale at `position` in force now, or nil when the framework gives none (the game's duration stays).
  local function scale(position)
    local value = tonumber(table.pack(VRFW.host.command(PACING))[position])
    if value == nil or value ~= value or value < 0 then return nil end
    return value
  end

  -- A wrapper maker: the game function gets its first argument (a duration) times the scale at `position`.
  local function scaled_duration(position)
    return function(game_function)
      return function(duration, ...)
        local factor = type(duration) == "number" and scale(position) or nil
        if factor ~= nil then duration = duration * factor end
        return game_function(duration, ...)
      end
    end
  end

  VRFW.host.wrap("WaitForSeconds", scaled_duration(WAIT), { id = "VRFW.pc_pacing.wait" })
  VRFW.host.wrap("RunCoroutineWaitMinDisplayTime", scaled_duration(MIN_DISPLAY), { id = "VRFW.pc_pacing.min_display" })
end
