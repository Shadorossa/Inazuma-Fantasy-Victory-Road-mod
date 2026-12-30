-- BasicQOL match camera: at the match start the option row asks the framework for the preset of its value, or releases
-- it. A match several people play on this PC (local multiplayer) never has the game's own camera.
BasicQOL = BasicQOL or {}
BasicQOL.camera_side = BasicQOL.camera_side or {}
local side = BasicQOL.camera_side
side.MOD = "BasicQOL"
side.OPTION = side.MOD .. ".camera"
-- The camera service knows each request by its owner: the mod.
side.OWNER = side.MOD
side.PRIORITY = 0
-- The menu feed of the people of a local multiplayer match (docs/framework/local-multiplayer.md): empty without one.
side.PEOPLE_FEED = "VRFW.local_people"
-- True once this match asked for a camera.
side.asked = false
-- The option value of the game's own camera; the others count into options.toml [config.match_camera] presets.
side.ORIGINAL = 0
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
    side.log("match start,", why, ": camera released")
  end
end

-- Asks the framework for the preset of option value `value`, once per match.
function side.request(why, value)
  if side.asked then
    return
  end
  local presets = { VRFW.host.config(side.MOD, "match_camera.presets", "string") }
  local name = presets[value]
  if name == nil then
    side.release("no camera for value " .. tostring(value))
    return
  end
  side.asked = true
  local preset = side.MOD .. "." .. name
  local code, rebuilt = VRFW.host.command(@crc:CMND_VRFW_CAMERA_REQUEST@, side.OWNER, preset, side.PRIORITY)
  side.log(why, ": request", preset, "code", tostring(code),
    rebuilt == true and "(applied)" or "(applied by the framework once the camera manager exists)")
end

-- The feed's delivery: numbers = people play on this PC; the camera then stays for the whole match.
function side.people(person)
  if person ~= nil then
    side.request("local multiplayer", VRFW.host.config(side.MOD, "match_camera.local_multiplayer", "number"))
  end
end

function side.start()
  side.asked = false
  if VRFW.online_play() then
    side.release("online")
    return
  end
  local value = VRFW.host.command(@crc:CMND_VRFW_OPTION_GET@, side.OPTION) or side.ORIGINAL
  if value == side.ORIGINAL then
    side.release("Original")
    if not VRFW.menu_event.listen(side.PEOPLE_FEED, side.OWNER .. ".camera_side", side.people) then
      side.log("no menu feed reaches this menu: the game's camera for a local multiplayer match")
    end
    return
  end
  side.request("match start", value)
end

--@lib vrfw_block_helpers.lua#WrapAfter
WrapAfter("BasicQOL.camera_side.start", "OnInit", side.start)
