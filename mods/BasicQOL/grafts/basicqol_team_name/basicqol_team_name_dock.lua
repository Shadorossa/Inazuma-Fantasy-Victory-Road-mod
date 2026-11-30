-- BasicQOL longer team dock names: the name keyboard takes the configured length instead of the game's 12 (a hook on the
-- keyboard command while the name frame opens it), and a name wider than the room is drawn in the next fit style.

BasicQOL = BasicQOL or {}
BasicQOL.team_name = BasicQOL.team_name or {}
local TN = BasicQOL.team_name

TN.STEM = "soccer_team_dock_menu"
TN.NAME_FRAME = @crc:team01_04_p1_team_name_frame@
TN.NAME_TEXT = @crc:_text_team01@
TN.KEYBOARD_OPEN = 962493425      -- the game's keyboard (keyboard_input_menu)
TN.KEYBOARD_TITLE = 1956827977
TN.LENGTH_ARG = 6                 -- the keyboard call's argument that holds the length
TN.TEXT_SIZE = @crc:CMND_GET_MENU_TEXT_RECT_SIZE@
TN.TEXT_STYLE = 2333948100        -- (layer, idx, node, style): sets a text font style
TN.SETTINGS = @crc:CMND_BASICQOL_TEAM_NAME_SETTINGS@
TN.RETAIL_LENGTH = 12
TN.INSTANCE_COUNT = 1175615627 -- (layer) -> the instances the layer has

function TN.log(...)
  TN.logger = TN.logger or VRFW.logger.new("BasicQOL team name")
  TN.logger(...)
end

-- Reads the settings once per menu VM.
function TN.settings()
  if TN.loaded then
    return
  end
  TN.loaded = true
  TN.length, TN.room, TN.baseStyle, TN.fitStyles = TN.RETAIL_LENGTH, nil, 0, {}
  local length, room, base, list = VRFW.host.command(TN.SETTINGS)
  if type(length) ~= "number" then
    TN.log("no settings (BasicQOL's script did not answer): the game's length")
    return
  end
  TN.length = math.max(1, math.min(31, math.floor(length)))
  TN.room = type(room) == "number" and room or nil
  TN.baseStyle = type(base) == "number" and base or 0
  if type(list) == "string" then
    for key in string.gmatch(list, "%d+") do
      TN.fitStyles[#TN.fitStyles + 1] = tonumber(key)
    end
  end
  TN.log("length", TN.length, "room", TN.room, "fit styles", #TN.fitStyles)
end

-- Hooks the keyboard command: while armed, the team name keyboard opens with the configured length.
function TN.installFilter()
  if TN.hooked then
    return
  end
  TN.hooked = true
  VRFW.host.hook_command(TN.KEYBOARD_OPEN, function(nxt, ...)
    local args = table.pack(...)
    if TN.armed and args[4] == TN.KEYBOARD_TITLE and type(args[TN.LENGTH_ARG]) == "number" then
      TN.armed = false
      TN.log("keyboard length", args[TN.LENGTH_ARG], "->", TN.length)
      args[TN.LENGTH_ARG] = TN.length
    end
    return nxt(table.unpack(args, 1, args.n))
  end, "BasicQOL.team_name")
end

-- Returns the name's width in the node's current style.
local function width()
  local w = VRFW.host.menu_command(TN.TEXT_SIZE, TN.NAME_FRAME, 0, TN.NAME_TEXT)
  if type(w) == "number" and w > 0 then
    return w
  end
  return nil
end

-- the dock's own style first, then each fit style until the name fits the room (the last one stays)
function TN.fit()
  TN.settings()
  if TN.baseStyle == 0 or #TN.fitStyles == 0 then
    return
  end
  local room = TN.room
  if room == nil or room <= 0 then
    return
  end
  local open = VRFW.host.menu_command(TN.INSTANCE_COUNT, TN.NAME_FRAME)
  if type(open) ~= "number" or open < 1 then
    return
  end
  VRFW.host.menu_command(TN.TEXT_STYLE, TN.NAME_FRAME, 0, TN.NAME_TEXT, TN.baseStyle)
  local w = width()
  if w == nil or w <= room then
    return
  end
  local first = w
  for i, style in ipairs(TN.fitStyles) do
    VRFW.host.menu_command(TN.TEXT_STYLE, TN.NAME_FRAME, 0, TN.NAME_TEXT, style)
    w = width()
    if w == nil or w <= room or i == #TN.fitStyles then
      TN.log("name width", first, "room", room, "-> fit style", i, "width", w)
      return
    end
  end
end

local host = VRFW.host
if type(host) == "table" and type(host.on) == "function" then
  host.on(TN.STEM, "OnEnter", {id = "BasicQOL.team_name.length", phase = "around", fn = function(nxt, a1, ...)
    if a1 ~= TN.NAME_FRAME then
      return nxt(a1, ...)
    end
    TN.settings()
    TN.installFilter()
    TN.armed = TN.length ~= TN.RETAIL_LENGTH
    local r = table.pack(nxt(a1, ...))
    TN.armed = false
    pcall(TN.fit)
    return table.unpack(r, 1, r.n)
  end})
  host.on(TN.STEM, "SetupTeamDockTeamName", {id = "BasicQOL.team_name.fit", phase = "after", fn = function()
    TN.fit()
  end})
end
