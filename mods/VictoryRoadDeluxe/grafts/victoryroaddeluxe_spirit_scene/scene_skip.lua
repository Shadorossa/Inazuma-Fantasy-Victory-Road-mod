-- A (or the event skip hold) skips the miximax scene while the skill board plays it.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.miximax_scene_skip == nil then
  VictoryRoadDeluxe.miximax_scene_skip = {
    STATE = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_STATE@,   -- () -> pending, base handle, seconds
    INPUT = @crc:CMND_CHECK_INPUT_CMD@,                         -- (group, command) -> pressed
    EVENT_SKIP = @crc:CMND_EVENT_SKIP@,
    GROUPS = {@crc:EVENT_CTRL_VISUAL@, @crc:EVENT_CTRL_TALK@},
    KEYS = {@crc:CMD_ENTER@, @crc:CMD_EVENT_SKIP_HOLD@},
    done = false,
  }
  local Skip = VictoryRoadDeluxe.miximax_scene_skip
  local logger = nil

  local function pressed()
    for _, group in ipairs(Skip.GROUPS) do
      for _, key in ipairs(Skip.KEYS) do
        local ok, on = VRFW.host.try_command(Skip.INPUT, group, key)
        if ok and on == true then
          return true
        end
      end
    end
    return false
  end

  -- frame-calls: loop left: asks the scene state (one VRFW command) each frame until a scene is skipped once; the keys are read only while a scene plays (no engine input event yet)
  VRFW.host.wrap_once("Step", "VictoryRoadDeluxe.miximax_scene_skip", function(previous, ...)
    if not Skip.done then
      local ok, pending = VRFW.host.try_command(Skip.STATE)
      if ok and pending == true and pressed() then
        Skip.done = true
        local ok_skip, r = VRFW.host.try_menu_command(Skip.EVENT_SKIP)
        logger = logger or VRFW.logger.new("VictoryRoadDeluxe")
        logger("miximax scene", "A pressed: skip", tostring(ok_skip), tostring(r))
      end
    end
    return previous(...)
  end)
end
