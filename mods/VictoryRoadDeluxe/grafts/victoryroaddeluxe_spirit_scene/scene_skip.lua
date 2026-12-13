-- A (or the event skip hold) skips the miximax scene while the skill board plays it.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.miximax_scene_skip == nil then
  VictoryRoadDeluxe.miximax_scene_skip = {
    STATE = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_SCENE_STATE@,   -- () -> pending, base handle, seconds
    EVENT_SKIP = @crc:CMND_EVENT_SKIP@,
    GROUPS = {@crc:EVENT_CTRL_VISUAL@, @crc:EVENT_CTRL_TALK@},
    KEYS = {@crc:CMD_ENTER@, @crc:CMD_EVENT_SKIP_HOLD@},
    done = false,
  }
  local Skip = VictoryRoadDeluxe.miximax_scene_skip
  local logger = nil

  -- True while a skip key is on in an event control group (asked only in a frame with input news).
  local function pressed()
    for _, key in ipairs(Skip.KEYS) do
      if VRFW.input_news.down(key, Skip.GROUPS) then
        return true
      end
    end
    return false
  end

  -- frame-calls: loop left: asks the scene state (one VRFW command) each frame; the keys are read only while a scene
  -- plays and only in a frame with input news. `done` holds one skip per scene: it is cleared once no scene is pending,
  -- so the next scene of the session can be skipped too (the menu VM, and this table, outlive one scene).
  VRFW.host.wrap_once("Step", "VictoryRoadDeluxe.miximax_scene_skip", function(previous, ...)
    local ok, pending = VRFW.host.try_command(Skip.STATE)
    if not (ok and pending == true) then
      Skip.done = false
    elseif not Skip.done and pressed() then
      Skip.done = true
      local ok_skip, r = VRFW.host.try_menu_command(Skip.EVENT_SKIP)
      logger = logger or VRFW.logger.new("VictoryRoadDeluxe")
      logger("miximax scene", "A pressed: skip", tostring(ok_skip), tostring(r))
    end
    return previous(...)
  end)
end
