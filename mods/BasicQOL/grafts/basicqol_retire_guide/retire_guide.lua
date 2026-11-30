-- BasicQOL retire guide: the pause retire prompt hangs at the bottom right; the end-of-match prompt is raised to the
-- restart button height. Tunables: options.toml [config.retire_guide].
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
BasicQOL.retire_guide = BasicQOL.retire_guide or {}
local RG = BasicQOL.retire_guide
RG.MOD = "BasicQOL"
-- Layout units from the bottom centre locator (the guide's origin is its left end) to the right screen edge.
RG.HALF_WIDTH = 960
-- The end-of-match guide: its node's height in its layer and the soccer01_33 plate height, in layout units.
RG.GUIDE_NODE_Y = 92
RG.GUIDE_PLATE_HEIGHT = 52
RG.RETIRE_LAYER = @crc:soccer01_33_game_retire_guide@
RG.AFK_LAYER = @crc:soccer01_33_game_afk_kick_guide@
RG.GAME_END_LAYER = @crc:soccer01_33_gameend_guide@

-- A tunable of options.toml [config.retire_guide]; nil (logged once) when missing.
function RG.config(key)
  RG.values = RG.values or {}
  if RG.values[key] == nil then
    local v = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, RG.MOD, "retire_guide." .. key)
    if type(v) ~= "number" then
      if not RG.warned then
        RG.warned = true
        RG.logger = RG.logger or VRFW.logger.new("BasicQOL retire guide:")
        RG.logger("options.toml [config.retire_guide]", key, "missing: the retail place")
      end
      return nil
    end
    RG.values[key] = v
  end
  return RG.values[key]
end

local function is_open(layer)
  local open = VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, layer, 0)
  return open == true
end

-- The retire prompt's right end sits right_gap layout units left of the right screen edge.
local function place_retire()
  local gap, dy = RG.config("right_gap"), RG.config("retire_dy")
  if gap == nil or dy == nil or not is_open(RG.RETIRE_LAYER) or is_open(RG.AFK_LAYER) then
    return
  end
  local width = VRFW.host.menu_command(VRFW.commands.LAYER_WIDTH, RG.RETIRE_LAYER, 0, true, true)
  if type(width) ~= "number" or width <= 0 then
    return
  end
  local x = math.floor(RG.HALF_WIDTH - gap - width + 0.5)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, RG.RETIRE_LAYER, x, dy, 0, 0)
end

-- The end-of-match prompt's plate centre sits game_end_centre_y layout units above the screen bottom.
local function place_game_end()
  local centre = RG.config("game_end_centre_y")
  if centre == nil or not is_open(RG.GAME_END_LAYER) then
    return
  end
  local dy = math.floor(centre + RG.GUIDE_PLATE_HEIGHT / 2 - RG.GUIDE_NODE_Y + 0.5)
  local x, y = VRFW.host.menu_command(@crc:CMND_GET_LAYER_LOCAL_POS@, RG.GAME_END_LAYER, 0)
  if type(x) ~= "number" or (type(y) == "number" and math.abs(y - dy) < 0.5) then
    return
  end
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, RG.GAME_END_LAYER, x, dy, 0, 0)
end

VRFW.host.wrap_once("UpdateRetireButtonGuide", "BasicQOL.retire_guide", function(orig, ...)
  local r = table.pack(orig(...))
  place_retire()
  return table.unpack(r, 1, r.n)
end)

VRFW.host.wrap_once("UpdateGameEndButtonGuide", "BasicQOL.retire_guide", function(orig, ...)
  local r = table.pack(orig(...))
  place_game_end()
  return table.unpack(r, 1, r.n)
end)
