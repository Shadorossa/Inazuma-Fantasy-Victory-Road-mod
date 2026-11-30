-- BasicQOL side camera: the option row asks the framework for the side preset at the match start, or releases it.
BasicQOL = BasicQOL or {}
BasicQOL.camera_side = BasicQOL.camera_side or {}
local side = BasicQOL.camera_side
side.MOD = "BasicQOL"
side.OPTION = side.MOD .. ".camera"
-- The camera service knows each request by its owner: the mod.
side.OWNER = side.MOD
side.PRESET = side.MOD .. ".side"
side.PRIORITY = 0
-- The option value that picks the side camera.
side.SIDE = 1
-- The rows are written at once; the camera is rebuilt with them once the game's camera manager exists, tried every
-- `camera.retry_frames` frames, `camera.retry_limit` times (options.toml [config.camera]).
side.pending = false
side.tries = 0
side.frames = 0

-- The logger is made at the first line, when the menu's log library is surely up.
function side.log(...)
  side.logger = side.logger or VRFW.logger.new("BasicQOL camera:")
  side.logger(...)
end

function side.applied()
  side.pending = false
  side.log("side camera applied after", side.tries, "tries")
end

-- Gives the camera back to the game when this mod held it (an online match, or the row on Original).
function side.release(why)
  if VRFW.host.command(@crc:CMND_VRFW_CAMERA_RELEASE@, side.OWNER) == 0 then
    side.log("match start,", why, ": side camera released")
  end
end

function side.start()
  side.pending = false
  if VRFW.online_play() then
    side.release("online")
    return
  end
  if VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, side.OPTION) ~= side.SIDE then
    side.release("Original")
    return
  end
  local code, rebuilt = VRFW.host.command(@crc:CMND_VRFW_CAMERA_REQUEST@, side.OWNER, side.PRESET, side.PRIORITY)
  side.log("match start, Side: request", side.PRESET, "code", tostring(code))
  if code ~= 0 then
    return
  end
  side.tries = 0
  side.frames = 0
  side.retry_frames = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, side.MOD, "camera.retry_frames")
  side.retry_limit = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, side.MOD, "camera.retry_limit")
  if type(side.retry_frames) ~= "number" or type(side.retry_limit) ~= "number" then
    side.log("options.toml [config.camera] retry_frames / retry_limit missing: the rows wait for the next camera build")
    return
  end
  if rebuilt == true then
    side.applied()
  else
    side.pending = true
  end
end

function side.step()
  if not side.pending then
    return
  end
  side.frames = side.frames + 1
  if side.frames < side.retry_frames then
    return
  end
  side.frames = 0
  side.tries = side.tries + 1
  if VRFW.host.command(@crc:CMND_VRFW_CAMERA_APPLY@) == true then
    side.applied()
  elseif side.tries >= side.retry_limit then
    side.pending = false
    side.log("no soccer camera manager after", side.tries, "tries; the rows stay written for its next build")
  end
end

--@lib vrfw_block_helpers.lua#Wrap,WrapAfter
WrapAfter("BasicQOL.camera_side.start", "OnInit", side.start)
-- frame-calls: tries the camera apply only while a side request is pending, once every camera.retry_frames frames and
-- at most camera.retry_limit times; idle frames call nothing
WrapAfter("BasicQOL.camera_side.step", "Step", side.step)
