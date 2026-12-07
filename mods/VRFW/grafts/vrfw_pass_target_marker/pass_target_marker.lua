-- VRFW pass target marker (soccer_constant_menu, soccer_battle_constant_menu): while a mechanism marks a teammate as
-- the pass target, the one row of the layer vrfw_pass_target_marker_text shows the marker text above his head, where
-- the match camera shows him. The place comes from CMND_VRFW_PASS_TARGET_MARKER(height_m) (x right, y up, in units of
-- half the screen's height), asked only while the menu feed VRFW.pass_target_marker names a marked player (he moves
-- every frame); the look and the HUD scale from options.toml [config.pass_target_marker].

-- one local for the whole block (the chunk's local budget is shared)
local pass_target_marker = {
  LAYER = @crc:vrfw_pass_target_marker_text@,
  -- the cmn03_01 back button's text box: its text node and the plates kept hidden
  TEXT_NODE = @crc:_text_cmd_back01@,
  HIDDEN_MESHES = {@crc:_cmd_back_base01@, @crc:_cmd_back_base01_add@},
  config = nil,                       -- options.toml [config.pass_target_marker], read at the first frame
  ready = false,                      -- the layer exists and its plates are hidden
  shown = false,
  why = nil,
  FEED = "VRFW.feed:VRFW.pass_target_marker",
  listened = false,                   -- the feed subscription was asked (once per VM)
  deaf = false,                       -- no feed reaches this VM: every frame asks, as without the feed
  marked = false,                     -- the feed names a marked player
}

local PassTargetMarker = {}           -- this block's functions

function PassTargetMarker.Log(...)
  pass_target_marker.logger = pass_target_marker.logger or VRFW.logger.new("VRFW pass target marker:", VRFW.logger.FEW_LINES)
  pass_target_marker.logger(...)
end

-- the step's state, one line per change
function PassTargetMarker.Why(why)
  if pass_target_marker.why ~= why then
    pass_target_marker.why = why
    PassTargetMarker.Log("step", why)
  end
end

-- options.toml [config.pass_target_marker], read once
function PassTargetMarker.Config()
  if pass_target_marker.config == nil then
    local function get(key, default)
      local value = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, "VRFW", "pass_target_marker." .. key)
      if type(value) ~= type(default) then
        PassTargetMarker.Log("options.toml [config.pass_target_marker]", key, "missing:", default, "is used")
        return default
      end
      return value
    end
    pass_target_marker.config = {
      text = get("text", "v"), colour = get("colour", 0xFFFFFF), scale = get("scale", 1),
      height_m = get("height_m", 2), half_height = get("half_height", 540), offset_y = get("offset_y", 0),
    }
  end
  return pass_target_marker.config
end

-- The layer's row, made ready once it exists (its plates hidden); false before.
function PassTargetMarker.Ready()
  if not pass_target_marker.ready then
    local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, pass_target_marker.LAYER)
    if type(n) ~= "number" or n < 1 then
      return false
    end
    local L, c = pass_target_marker.LAYER, PassTargetMarker.Config()
    for _, mesh in ipairs(pass_target_marker.HIDDEN_MESHES) do
      VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, L, mesh, false, 0)
    end
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, L, pass_target_marker.TEXT_NODE, c.text, 0)
    VRFW.host.menu_command(VRFW.commands.TEXT_COLOUR, L, 0, pass_target_marker.TEXT_NODE, true, VRFW.text_colour(c.colour))
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L, c.scale, c.scale, 1, 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, L, 0, false)
    pass_target_marker.ready = true
    PassTargetMarker.Log("marker layer open")
  end
  return true
end

function PassTargetMarker.Show(visible)
  if pass_target_marker.shown ~= visible then
    pass_target_marker.shown = visible
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, pass_target_marker.LAYER, 0, visible)
  end
end

-- The feed's delivery: the marked player's handle, or nothing.
function PassTargetMarker.Feed(hdl)
  pass_target_marker.marked = type(hdl) == "number" and hdl ~= 0
end

-- Subscribes this VM to the feed once; a VM no feed reaches asks every frame.
function PassTargetMarker.Listen()
  local h = pass_target_marker
  h.listened = true
  local events = VRFW.menu_event
  local owner = "VRFW.pass_target_marker@" .. tostring(h):gsub("^table: ", "")
  local ok, why = false, nil
  if events ~= nil then
    ok, why = events.on(h.FEED, 0, owner, PassTargetMarker.Feed)
  end
  if not ok and why ~= (events ~= nil and events.LATER or nil) then
    h.deaf = true
    PassTargetMarker.Log("no menu feed reaches this menu: the marker asks every frame")
  end
end

-- One HUD frame: the marker follows the marked player, or hides; with no marked player (the feed) nothing is asked.
function PassTargetMarker.Step()
  local h = pass_target_marker
  if not h.listened then
    PassTargetMarker.Listen()
  end
  if not PassTargetMarker.Ready() then
    PassTargetMarker.Why("marker layer not created")
    return
  end
  if not (h.marked or h.deaf) then
    PassTargetMarker.Show(false)
    PassTargetMarker.Why("no marked player")
    return
  end
  local c = PassTargetMarker.Config()
  local ok, x, y = VRFW.host.command(@crc:CMND_VRFW_PASS_TARGET_MARKER@, c.height_m)
  if ok == true and type(x) == "number" and type(y) == "number" then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, pass_target_marker.LAYER,
      x * c.half_height, y * c.half_height + c.offset_y, 0, 0)
    PassTargetMarker.Show(true)
    PassTargetMarker.Why("marking")
  else
    PassTargetMarker.Show(false)
    PassTargetMarker.Why("no marked player")
  end
end

-- Runs every frame of the match HUD.
@HUD_FRAME@
-- frame-calls: asks the marker's place only while the feed VRFW.pass_target_marker names a marked player (he moves every frame)
VRFW.hud_frame.on(function() PassTargetMarker.Step() end)
