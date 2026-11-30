-- BasicQOL technique cut-in skip: event_menu's Step asks CMND_BASICQOL_CUTIN_SKIP on a fresh press of
-- CMD_BASICQOL_CUTIN_SKIP; never in an online or observed match, while paused, or just after the pause closes (its
-- confirm press). The script answers 2 when the cut-in must be asked again next Step. In the frames the input changed
-- (VRFW.input_news) it sends CMND_BASICQOL_CUTIN_SKIP_NOTE for the script's press check.
BasicQOL = BasicQOL or {}
BasicQOL.cutin_skip = BasicQOL.cutin_skip or {}
local cutin = BasicQOL.cutin_skip
cutin.MOD = "BasicQOL"
cutin.INPUT = @crc:CMND_CHECK_INPUT_CMD@
cutin.KEY = @crc:CMD_BASICQOL_CUTIN_SKIP@
cutin.CONTROLLERS = {@crc:EVENT_CTRL_VISUAL@, @crc:EVENT_CTRL_TALK@, @crc:EVENT_CTRL_RPG_FUNC@}
cutin.SKIP = @crc:CMND_BASICQOL_CUTIN_SKIP@
cutin.NOTE = @crc:CMND_BASICQOL_CUTIN_SKIP_NOTE@
cutin.ASK_AGAIN = 2
-- Unnamed game commands: is the game paused; frame seconds.
cutin.PAUSED = 3618071757
cutin.FRAME_SECONDS = 2839043456
-- Seconds after the pause closes before a press counts (its confirm press is not a skip).
cutin.AFTER_PAUSE_SECONDS = 0.25
cutin.quiet = 0
cutin.ask_again = false
cutin.news = nil

function cutin.log(...)
  cutin.logger = cutin.logger or VRFW.logger.new("BasicQOL cut-in skip:")
  cutin.logger(...)
end

-- The index in CONTROLLERS of the event controller answering the skip key, 0 when none does.
function cutin.pressed()
  for index, controller in ipairs(cutin.CONTROLLERS) do
    local on = VRFW.host.command(cutin.INPUT, controller, cutin.KEY)
    if on == true then
      return index
    end
  end
  return 0
end

-- Sends the press check its note when the input changed since the last one (no call in a quiet frame).
function cutin.note(controller)
  local news = VRFW.input_news.version()
  if news == cutin.news then
    return
  end
  cutin.news = news
  VRFW.host.command(cutin.NOTE, controller)
end

function cutin.step()
  if funcLuaCommand(cutin.PAUSED) == true then
    cutin.quiet = cutin.AFTER_PAUSE_SECONDS
    cutin.ask_again = false
    return
  end
  if cutin.quiet > 0 then
    cutin.quiet = cutin.quiet - (funcLuaCommand(cutin.FRAME_SECONDS) or 0)
    return
  end
  local controller = cutin.pressed()
  cutin.note(controller)
  if not (cutin.ask_again or controller ~= 0) or VRFW.online_play() then
    cutin.ask_again = false
    return
  end
  local answer = VRFW.host.command(cutin.SKIP)
  cutin.ask_again = answer == cutin.ASK_AGAIN
end

-- frame-calls: polls the skip key on three event controllers each Step, after the pause read: no engine input
-- event yet (native input event follow-up); the skip itself is asked only on a press, the press check's note only in
-- the frames VRFW.input_news reports a change.
VRFW.host.wrap_once("Step", "BasicQOL.cutin_skip", function(prev_step)
  local r = prev_step()
  local ok, err = pcall(cutin.step)
  if not ok then
    cutin.log("step error", tostring(err))
  end
  return r
end)
