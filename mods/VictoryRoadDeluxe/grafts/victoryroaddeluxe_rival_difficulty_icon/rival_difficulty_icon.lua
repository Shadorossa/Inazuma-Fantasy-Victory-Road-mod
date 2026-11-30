-- ===== EVT VictoryRoadDeluxe rival difficulty icon BEGIN =====
-- Legendary AI: the rival difficulty icon above the dash of the scoreboard, one sprite per level named by the level's
-- value name. Layer: mods/VictoryRoadDeluxe/Match/Ai/rival_difficulty_icon.toml (a copy of the retail
-- gauge btl06_13 anchored at the screen centre, only its frame quad shown); sprites: Match/Ai/Images.
local RivalDifficultyIcon = {}

-- The mod that owns the row and the configuration.
local MOD = "VictoryRoadDeluxe"

-- The names this icon draws with: its layer, the retail gauge's meshes, the scoreboard it follows, the option row and
-- the configuration section (options.toml [config.rival_difficulty_icon]).
local Names = {
  layer = "victoryroaddeluxe_rival_difficulty_icon",
  scoreboard = "soccer00_01_scoreboard",
  slot_frame = "hp_base01",
  hidden_meshes = { "_gtxt_stamina01", "_hp_empty01", "_hp_bar02" },
  option = MOD .. ".rival_difficulty",
  config_mod = MOD,
  config_section = "rival_difficulty_icon.",
  log_tag = "victoryroaddeluxe_rival_difficulty_icon",
}

-- The retail gauge frame _hp_base01 in layout units: its centre and size (the quad that shows the sprite).
local Frame = { centre_x = 332, centre_y = -838, width = 476, height = 44 }

-- The unnamed retail menu commands this icon uses.
local SWAP_MESH_TEXTURE = VRFW.commands.SET_SPRITE  -- (layer, atlas, sprite, texture slot, 0, instance)
local LAYOUT_TO_POSITION = 1192474820        -- (dx, dy) -> ok, x, y: a layout offset as a layer position offset

-- What the layer shows now: the sprite's value name, whether it is ready (set up after its open) and shown.
local Drawn = { value_name = nil, ready = false, shown = false }
local log = nil

-- The hash of a name, computed once per name (VRFW.crc32 exists only once the menu library has loaded).
local Id = setmetatable({}, {
  __index = function(ids, name)
    local id = VRFW.crc32(name)
    rawset(ids, name, id)
    return id
  end,
})

-- The configuration values, read at their first use; a missing key is logged once and reads nil.
local Config = setmetatable({}, {
  __index = function(values, key)
    local value = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, Names.config_mod, Names.config_section .. key)
    if value == false or value == nil then
      log = log or VRFW.logger.new(Names.log_tag)
      log.once("config_" .. key, "options.toml [config.rival_difficulty_icon] " .. key .. " is missing")
      return nil
    end
    rawset(values, key, value)
    return value
  end,
})

-- The level's value name while the icon applies (offline, Legendary AI acting in this match: the row's value name
-- answers nothing while its switch legendary_ai does not act), else nil.
function RivalDifficultyIcon.ValueName()
  if VRFW.online_play() then
    return nil
  end
  local name = VRFW.host.command(@crc:CMND_VRFW_OPTION_VALUE_NAME@, Names.option)
  return type(name) == "string" and name or nil
end

-- Whether the scoreboard is on screen; a menu without that layer counts as shown.
function RivalDifficultyIcon.ScoreboardShown()
  local scoreboard = Id[Names.scoreboard]
  if VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, scoreboard) ~= true then
    return VRFW.host.menu_command(@crc:CMND_IS_EXIST_LAYER@, scoreboard) ~= true
  end
  return VRFW.host.menu_command(@crc:CMND_IS_LAYER_VISIBLE@, scoreboard, 0) ~= false
end

-- Opens the layer once and returns whether it is loaded; a new open draws everything again.
function RivalDifficultyIcon.LayerReady(layer)
  if VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, layer) ~= true then
    Drawn.value_name, Drawn.ready, Drawn.shown = nil, false, false
    VRFW.host.menu_command(@crc:CMND_OPEN_LAYER@, layer)
    return false
  end
  if VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, layer) == true then
    return false
  end
  if not Drawn.ready then
    Drawn.ready = true
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
  end
  return true
end

-- Converts a layout offset to a layer position offset like the retail HUD updates do.
function RivalDifficultyIcon.ToPosition(dx, dy)
  local _, x, y = VRFW.host.menu_command(LAYOUT_TO_POSITION, dx, dy)
  if type(x) == "number" and type(y) == "number" then
    return x, y
  end
  return dx, dy
end

-- Places the frame quad as a square of the configured size, centred at the configured offset from the screen centre.
function RivalDifficultyIcon.Place(layer)
  local size = Config.size or 0
  local scale_x, scale_y = size / Frame.width, size / Frame.height
  local x, y = RivalDifficultyIcon.ToPosition(Config.offset_x or 0, Config.offset_y or 0)
  local centre_x, centre_y = RivalDifficultyIcon.ToPosition(Frame.centre_x * scale_x, Frame.centre_y * scale_y)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, scale_x, scale_y, 1, 0)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x - centre_x, y - centre_y, 0, 0)
end

-- Hides the retail gauge's text, empty and fill meshes (showing the layer replays its open animation, which shows them).
function RivalDifficultyIcon.FrameOnly(layer)
  for _, mesh in ipairs(Names.hidden_meshes) do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, Id[mesh], false, 0)
  end
end

function RivalDifficultyIcon.Hide(layer)
  if Drawn.shown then
    Drawn.shown = false
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
  end
end

-- One HUD frame: the icon of the level in force, or nothing.
function RivalDifficultyIcon.Step()
  local layer = Id[Names.layer]
  local value_name = RivalDifficultyIcon.ValueName()
  if value_name == nil or not RivalDifficultyIcon.ScoreboardShown() then
    if VRFW.host.menu_command(@crc:CMND_IS_OPEN_LAYER@, layer) == true then
      RivalDifficultyIcon.Hide(layer)
    end
    return
  end
  if not RivalDifficultyIcon.LayerReady(layer) then
    return
  end
  if Drawn.value_name ~= value_name and Config.atlas ~= nil and Config.sprite_prefix ~= nil then
    Drawn.value_name = value_name
    VRFW.host.menu_command(SWAP_MESH_TEXTURE, layer, Id[Config.atlas], Id[Config.sprite_prefix .. value_name], Id[Names.slot_frame], 0, 0)
  end
  RivalDifficultyIcon.Place(layer)
  RivalDifficultyIcon.FrameOnly(layer)
  if not Drawn.shown then
    Drawn.shown = true
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, true)
  end
end

-- Runs every frame of the match HUD; a failure is logged once and the match goes on.
@HUD_FRAME@
VRFW.hud_frame.on(function()
  local ok, problem = pcall(RivalDifficultyIcon.Step)
  if not ok then
    log = log or VRFW.logger.new(Names.log_tag)
    log.once("step_failed", "step failed: " .. tostring(problem))
  end
end)
-- ===== EVT VictoryRoadDeluxe rival difficulty icon END =====
