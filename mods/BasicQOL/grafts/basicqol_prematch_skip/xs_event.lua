@STATE@
-- event_menu: X held in an armed pre-match event fades to black, ends the event (direct jump, else the game's skip
-- under the cover) and every later pre-match event the same way, up to the kick-off.
local S = BasicQOL.prematch_skip
local xs = {
  GUIDE = @crc:basicqol_xskip_guide@,
  -- The hold ring of the guide (its MenuRateSetting).
  BAR = @crc:bar@,
  TEXT_GUIDE = @crc:_text_guide01@,
  TEXT_BUTTON = @crc:_text_btn01@,
  -- The X glyph text of the button guide.
  GLYPH = 1097287577,
  LABEL = "BasicQOL.prematch_skip",
  HOLD_SECONDS = @crc:CMND_BASICQOL_XSKIP_HOLD@,
  KEY = @crc:CMD_BASICQOL_XSKIP_HOLD@,
  CONTROLLERS = {@crc:EVENT_CTRL_VISUAL@, @crc:EVENT_CTRL_TALK@},
  -- Unnamed game commands: can the running event be skipped now; the event skip's sound;
  -- a layer's animation of a name; close the guide.
  CAN_SKIP = 2768643059,
  SKIP_SOUND = VRFW.commands.EVENT_SKIP_SOUND,
  ANIME_OF = VRFW.commands.ANIME_INDEX,
  RATE_RESET = VRFW.commands.GROUP_RESET,
  RATE_SET = VRFW.commands.GROUP_RATE,
  GUIDE_CLOSE = 3842369982,
  OPEN = @crc:Open@,
  DEFAULT = @crc:Default@,
  hold = 0,
  hold_seconds = nil,
  open = false,
  shown = 0,
  busy = false,
  busy_for = 0,
  cover_for = nil,
  stuck_for = 0,
  jump_tries = nil,
  cover_path = false,
}

local function hold_seconds()
  if xs.hold_seconds == nil then
    local v = VRFW.host.command(xs.HOLD_SECONDS)
    if type(v) ~= "number" then
      -- the script names the missing or wrong setting in loader.log; the skip stays off, never instant
      S.log("no hold time from CMND_BASICQOL_XSKIP_HOLD (" .. tostring(v) .. "): the pre-match skip is off")
      v = 0
    end
    xs.hold_seconds = v
  end
  return xs.hold_seconds
end

local function can_skip()
  local v = VRFW.host.menu_command(xs.CAN_SKIP)
  return v == true
end


local function open_anime()
  return funcLuaMenuCommand(xs.ANIME_OF, xs.GUIDE, xs.OPEN)
end

local function bar(rate)
  VRFW.host.menu_command(xs.RATE_SET, xs.GUIDE, xs.BAR, 0, rate, 0)
end

-- The guide opens and closes with event_menu's group (hidden at its setup); showing it plays its open animation again.
-- Only after ResetSkippedState's guide close is the instance opened again here: a member of the screen's group, so
-- the screen's close still reaches it.
local function guide_open()
  VRFW.paint.show(xs.GUIDE, 0, true)
  if not funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, xs.GUIDE, 0) then
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, xs.GUIDE, 0)
  elseif funcLuaMenuCommand(@crc:CMND_IS_END_ANIME@, xs.GUIDE, open_anime(), xs.DEFAULT, 1, 0) then
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME@, xs.GUIDE, open_anime(), xs.DEFAULT)
  end
  xs.open = true
  xs.shown = S.config("guide_seconds")
end

local function guide_close()
  if xs.open then
    xs.open = false
    VRFW.host.menu_command(@crc:CMND_END_ANIME@, xs.GUIDE, open_anime(), xs.DEFAULT)
  end
end

local function ready()
  return S.get(S.ARMED) == 1 and S.get(S.GO) ~= 1 and hold_seconds() > 0 and can_skip()
end

local function event_ended()
  xs.busy = true
  xs.busy_for = 0
  xs.hold = 0
  bar(0)
  guide_close()
end

-- The game's own skip (as its skip button runs it).
local function retail_skip(src)
  local skipped = VRFW.host.menu_command(@crc:CMND_EVENT_SKIP@)
  if skipped then
    VRFW.host.command(xs.SKIP_SOUND)
  end
  event_ended()
  S.log("event skipped", src, tostring(skipped))
end


local function jumped(src)
  xs.jump_tries = nil
  event_ended()
  S.log(src, ": direct jump to the kick-off (event ended under the black cover)")
end

-- X held: keep the cover black (layer 1) once its fade out is over; lift it when the event stays not skippable.
local function hold_cover(dt, skippable)
  if S.get(S.COVER) ~= 1 then
    return
  end
  local cover_out = S.config("cover_out_seconds")
  if xs.cover_for == nil then
    xs.cover_for = cover_out
  end
  if xs.cover_for < cover_out then
    xs.cover_for = xs.cover_for + dt
  else
    S.cover(0)
    S.hold()
  end
  if skippable or xs.busy then
    xs.stuck_for = 0
    return
  end
  xs.stuck_for = xs.stuck_for + dt
  if xs.stuck_for >= S.config("stuck_seconds") then
    S.uncover(S.config("cover_in_seconds"), "event not skippable")
  end
end

local function keep_black()
  if S.get(S.COVER) == 1 then
    S.cover(0)
    S.hold()
  end
end

-- The fade to black first, then the direct jump (else the game's skip under the cover).
local function jump_under_cover(dt, skippable)
  hold_cover(dt, skippable)
  if S.get(S.COVER) == 1 and xs.cover_for < S.config("cover_out_seconds") then
    return
  end
  if not skippable then
    return
  end
  local src = "X held (" .. (xs.jump_tries or 0) .. ")"
  if S.jump(src) then
    jumped(src)
    return
  end
  xs.jump_tries = (xs.jump_tries or 0) + 1
  if xs.jump_tries >= S.config("jump_tries") then
    xs.cover_path = true
    S.log("direct jump not answered: cover path")
    retail_skip("X held (no direct jump)")
  end
end

-- A later pre-match event after X was held.
local function step_after_go(dt, skippable)
  guide_close()
  if S.get(S.JUMP) == 1 then
    keep_black()
    if xs.busy then
      xs.busy = skippable
    elseif skippable then
      if S.jump("next pre-match event") then
        jumped("next pre-match event")
      else
        retail_skip("next pre-match event (no jump)")
      end
    end
    return
  end
  if not xs.cover_path then
    jump_under_cover(dt, skippable)
    return
  end
  hold_cover(dt, skippable)
  if xs.busy then
    xs.busy_for = xs.busy_for + dt
    if not skippable or xs.busy_for >= S.config("busy_seconds") then
      xs.busy = false
    end
  elseif skippable then
    retail_skip("next pre-match event")
  end
end

local function reset_hold()
  if xs.hold > 0 then
    bar(0)
  end
  xs.hold = 0
end

local function step()
  if S.get(S.ARMED) ~= 1 then
    guide_close()
    xs.hold = 0
    return
  end
  local dt = funcLuaCommand(VRFW.commands.EVENT_FRAME_SECONDS) or 0
  local skippable = can_skip()
  if S.get(S.GO) == 1 then
    step_after_go(dt, skippable)
    return
  end
  local seconds = hold_seconds()
  if seconds <= 0 or not skippable then
    reset_hold()
    guide_close()
    return
  end
  if VRFW.input_news.down(xs.KEY, xs.CONTROLLERS) then
    -- The game's own guide too (through the wrapper below, the X guide).
    OpenButtonGuideUI()
    guide_open()
    xs.hold = xs.hold + dt
    bar(math.min(1, xs.hold / seconds))
    if xs.hold >= seconds then
      S.set(S.GO, 1)
      S.set(S.COVER, 1)
      S.cover(S.config("cover_out_seconds"))
      xs.cover_for = 0
      xs.stuck_for = 0
      xs.jump_tries = nil
      reset_hold()
      guide_close()
      S.log("X held", seconds, "s: fade to black, then the direct jump")
    end
    return
  end
  reset_hold()
  if xs.open then
    xs.shown = xs.shown - dt
    if xs.shown <= 0 then
      guide_close()
    end
  end
end

VRFW.paint.hidden({xs.GUIDE})

VRFW.host.wrap_once("OnSetupLayer", "BasicQOL.prematch_skip", function(prev_setup, layer, index)
  if layer ~= xs.GUIDE then
    return prev_setup(layer, index)
  end
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, xs.TEXT_GUIDE, VRFW.host.text(xs.LABEL), index)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, layer, xs.TEXT_BUTTON, VRFW.host.text(xs.GLYPH), index)
  funcLuaMenuCommand(xs.RATE_RESET, layer, xs.BAR, 0, index)
  funcLuaMenuCommand(xs.RATE_SET, layer, xs.BAR, 0, 0, index)
end)

VRFW.host.wrap_once("OpenButtonGuideUI", "BasicQOL.prematch_skip", function(prev_open_guide, ...)
  local r = prev_open_guide(...)
  local ok, is_ready = pcall(ready)
  if not ok then
    S.log("guide check error", tostring(is_ready))
  elseif is_ready then
    local opened, err = pcall(guide_open)
    if not opened then
      S.log("guide open error", tostring(err))
    end
  end
  return r
end)

VRFW.host.wrap_once("ResetSkippedState", "BasicQOL.prematch_skip", function(prev_reset, ...)
  xs.busy = false
  xs.hold = 0
  VRFW.host.menu_command(xs.GUIDE_CLOSE, xs.GUIDE)
  bar(0)
  xs.open = false
  return prev_reset(...)
end)

-- frame-calls: unarmed (every event that is no pre-match one) it reads the kept armed flag and calls nothing, the
-- flag coming with the menu event BasicQOL.prematch_skip.state; armed (a pre-match event plays) it asks the event's
-- frame time and skippable state each frame for the hold ring, and the skip key only on input news (VRFW.input_news).
VRFW.host.wrap_once("Step", "BasicQOL.prematch_skip", function(prev_step)
  local r = prev_step()
  local ok, err = pcall(step)
  if not ok then
    S.log("step error", tostring(err))
  end
  return r
end)
