-- BasicQOL technique cut-in skip: event_menu's Step asks CMND_BASICQOL_CUTIN_SKIP on a fresh press of
-- CMD_BASICQOL_CUTIN_SKIP; never in an online or observed match or while paused (the pause is asked only on a fresh
-- press; the key's state is kept through the pause, so the press that closes it is no fresh press after it). A press the script accepts (CHECK answers the fade-out seconds) fades the screen to black with the
-- game's own fade (CMND_FADE); once it is black the script ends the cut-in (END: 2 = ask again next Step), then each
-- Step asks BACK until the match camera is drawn again (it answers the fade-in seconds) and the screen fades back in.
-- In the frames the input changed (VRFW.input_news) it sends CMND_BASICQOL_CUTIN_SKIP_NOTE for the script's press
-- check.
BasicQOL = BasicQOL or {}
BasicQOL.cutin_skip = BasicQOL.cutin_skip or {}
local cutin = BasicQOL.cutin_skip
cutin.MOD = "BasicQOL"
cutin.KEY = @crc:CMD_BASICQOL_CUTIN_SKIP@
-- The controllers the key is asked on, each as its own control list (VRFW.input_news.down): the three event
-- controllers, and the two menu controls (a match cut-in turns no event controller on; a menu control is on then).
cutin.CONTROLLERS = {{@crc:EVENT_CTRL_VISUAL@}, {@crc:EVENT_CTRL_TALK@}, {@crc:EVENT_CTRL_RPG_FUNC@},
  {@crc:MENU_CTRL@}, {@crc:MENU_CTRL_WITH_ANALOG_MOVE_FOCUS@}}
cutin.SKIP = @crc:CMND_BASICQOL_CUTIN_SKIP@
cutin.NOTE = @crc:CMND_BASICQOL_CUTIN_SKIP_NOTE@
cutin.ASK_AGAIN = 2
-- The questions of CMND_BASICQOL_CUTIN_SKIP.
cutin.CHECK, cutin.END, cutin.BACK = 0, 1, 2
-- The skip under way: nil, "out" (fading to black), "black" (the cut-in ended, waiting for the match camera).
cutin.phase = nil
-- Unnamed game command: is the game paused.
cutin.PAUSED = @crc:CMND_IS_GAME_PAUSE@
cutin.news = nil
-- The skip key was down at the last Step (a press counts once, when it goes down).
cutin.down = false

function cutin.log(...)
  cutin.logger = cutin.logger or VRFW.logger.new("BasicQOL cut-in skip:")
  cutin.logger(...)
end

-- The index in CONTROLLERS of the controller answering the skip key, 0 when none does.
function cutin.pressed()
  for index, controls in ipairs(cutin.CONTROLLERS) do
    if VRFW.input_news.down(cutin.KEY, controls) then
      return index
    end
  end
  return 0
end

-- Sends the press check its note when a key changed since the last one (keys_version: a pointer move alone is no news) (no call in a quiet frame).
function cutin.note(controller)
  local news = VRFW.input_news.keys_version()
  if news == cutin.news then
    return
  end
  cutin.news = news
  VRFW.host.command(cutin.NOTE, controller)
end

-- A fresh press: the script says whether the cut-in can end; if so the screen starts going black.
function cutin.press()
  local seconds = tonumber(VRFW.host.command(cutin.SKIP, cutin.CHECK)) or 0
  if seconds <= 0 then
    return
  end
  funcLuaCommand(VRFW.commands.FADE, 1, seconds)
  if funcLuaCommand(VRFW.commands.BRIGHT_IS_FADE) ~= true then
    cutin.log("the fade to black did not start: the cut-in plays on")
    return
  end
  cutin.phase = "out"
end

-- Each Step of a skip under way.
function cutin.go_on()
  if cutin.phase == "out" then
    if funcLuaCommand(VRFW.commands.BRIGHT_IS_FADE) == true then
      return
    end
    local answer = VRFW.host.command(cutin.SKIP, cutin.END)
    if answer ~= cutin.ASK_AGAIN then
      cutin.phase = "black"
    end
    return
  end
  local seconds = tonumber(VRFW.host.command(cutin.SKIP, cutin.BACK)) or 0
  if seconds <= 0 then
    return
  end
  funcLuaCommand(VRFW.commands.FADE, 0, seconds)
  cutin.phase = nil
end

function cutin.step()
  if cutin.phase ~= nil then
    if funcLuaCommand(cutin.PAUSED) ~= true then
      cutin.go_on()
    end
    return
  end
  local controller = cutin.pressed()
  cutin.note(controller)
  local fresh = controller ~= 0 and not cutin.down
  cutin.down = controller ~= 0
  if fresh and not VRFW.online_play() and funcLuaCommand(cutin.PAUSED) ~= true then
    cutin.press()
  end
end

-- frame-calls: none in a quiet frame. The skip key on five controllers is asked of the game only on input news
-- (VRFW.input_news), the pause and the skip itself only on a fresh press, the press check's note only in the frames
-- VRFW.input_news reports a change. Only while a skip is under way (about half a second) each Step asks the pause,
-- the fade state or the script (END, then BACK).
VRFW.host.wrap_once("Step", "BasicQOL.cutin_skip", function(prev_step)
  local r = prev_step()
  local ok, err = pcall(cutin.step)
  if not ok then
    cutin.log("step error", tostring(err))
    if cutin.phase ~= nil then
      -- never leave the screen black: the fade back in at once
      cutin.phase = nil
      pcall(funcLuaCommand, VRFW.commands.FADE, 0, 0)
    end
  end
  return r
end)
