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
-- The rows are written at once; the framework rebuilds the camera with them at once, or at the first match tick that
-- finds the game's camera manager (docs/framework/camera.md).

-- The logger is made at the first line, when the menu's log library is surely up.
function side.log(...)
  side.logger = side.logger or VRFW.logger.new("BasicQOL camera:")
  side.logger(...)
end

-- Gives the camera back to the game when this mod held it (an online match, or the row on Original).
function side.release(why)
  if VRFW.host.command(@crc:CMND_VRFW_CAMERA_RELEASE@, side.OWNER) == 0 then
    side.log("match start,", why, ": side camera released")
  end
end

function side.start()
  if VRFW.online_play() then
    side.release("online")
    return
  end
  if VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, side.OPTION) ~= side.SIDE then
    side.release("Original")
    return
  end
  local code, rebuilt = VRFW.host.command(@crc:CMND_VRFW_CAMERA_REQUEST@, side.OWNER, side.PRESET, side.PRIORITY)
  side.log("match start, Side: request", side.PRESET, "code", tostring(code),
    rebuilt == true and "(applied)" or "(applied by the framework once the camera manager exists)")
end

--@lib vrfw_block_helpers.lua#WrapAfter
WrapAfter("BasicQOL.camera_side.start", "OnInit", side.start)
