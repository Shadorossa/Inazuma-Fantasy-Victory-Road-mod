-- BasicQOL pre-match fly-through: while the team editor is open before the kick-off, the camera cuts through the
-- stadium shots, each `prematch_flythrough.shot_seconds` long (options.toml); the chase camera comes back at the close.
-- Never online or for an observer.
BasicQOL = BasicQOL or {}
BasicQOL.flythrough = BasicQOL.flythrough or {}
local fly = BasicQOL.flythrough
fly.MOD = "BasicQOL"
-- Stadium shots: high side stand, low behind the goal, aerial over the far goal, corner closing in on the centre circle.
fly.SHOTS = {@crc:evt_cam_fly_01@, @crc:evt_cam_fly_02@, @crc:evt_cam_fly_03@, @crc:evt_cam_fly_04@}
-- Camera types of CMND_CHANGE_SOCCER_CAMERA_TYPE: the game's chase camera, an event camera shot.
fly.CHASE_CAMERA = 0
fly.EVENT_CAMERA = 21
-- Unnamed game command: frame seconds of the menu timers.
fly.FRAME_SECONDS = 1549797111
fly.running = false
fly.shot = 0
fly.time = 0
fly.camera_set = false

function fly.log(...)
  fly.logger = fly.logger or VRFW.logger.new("BasicQOL fly-through:")
  fly.logger(...)
end

function fly.start()
  if VRFW.online_play() then
    return
  end
  fly.shot_seconds = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, fly.MOD, "prematch_flythrough.shot_seconds")
  if type(fly.shot_seconds) ~= "number" or fly.shot_seconds <= 0 then
    fly.log("options.toml [config.prematch_flythrough] shot_seconds missing: no fly-through")
    return
  end
  fly.running = true
  fly.shot = 0
  -- The first PostStep cuts to shot 1 at once.
  fly.time = fly.shot_seconds
  fly.log("start:", #fly.SHOTS, "shots of", fly.shot_seconds, "s")
end

function fly.next()
  fly.shot = fly.shot % #fly.SHOTS + 1
  fly.time = 0
  funcLuaCommand(@crc:CMND_CHANGE_SOCCER_CAMERA_TYPE@, fly.EVENT_CAMERA, 0, 0, 0, fly.SHOTS[fly.shot])
  fly.camera_set = true
end

function fly.tick()
  if not fly.running then
    return
  end
  fly.time = fly.time + (funcLuaCommand(fly.FRAME_SECONDS) or 0)
  if fly.time >= fly.shot_seconds then
    fly.next()
  end
end

function fly.stop(why)
  if not fly.running then
    return
  end
  fly.running = false
  if fly.camera_set then
    fly.camera_set = false
    funcLuaCommand(@crc:CMND_CHANGE_SOCCER_CAMERA_TYPE@, fly.CHASE_CAMERA, 0, 0, 0)
    funcLuaCommand(@crc:CMND_CAMERA_RESET@, true)
  end
  fly.log("stop:", why)
end

VRFW.host.wrap_once("SetupOpenFromBeforeSoccerStart", "BasicQOL.flythrough", function(orig, ...)
  local r = table.pack(orig(...))
  fly.start()
  return table.unpack(r, 1, r.n)
end)

VRFW.host.wrap_once("CloseFormationMenu", "BasicQOL.flythrough", function(orig, ...)
  -- The game's close returns early when the flow cannot take it yet: keep flying then.
  local live = fly.running and IsEnableProcStateEvent()
  local r = table.pack(orig(...))
  -- A close that turned into the rival's read-only view keeps flying (graft basicqol_prematch_lineups).
  local rival_view = BasicQOL.prematch ~= nil and BasicQOL.prematch.rival_view()
  if live and not rival_view then
    fly.stop("close")
  end
  return table.unpack(r, 1, r.n)
end)

-- frame-calls: while the fly-through runs, the shot timer reads the frame seconds each PostStep (no engine timer
-- callback); the camera is changed only when a shot ends.
VRFW.host.wrap_once("PostStep", "BasicQOL.prematch_flythrough", function(prev_post_step)
  prev_post_step()
  fly.tick()
end)
