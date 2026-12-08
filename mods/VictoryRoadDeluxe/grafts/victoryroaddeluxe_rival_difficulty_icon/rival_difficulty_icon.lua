-- ===== EVT VictoryRoadDeluxe rival difficulty icon BEGIN =====
-- Legendary AI: the rival difficulty icon centred above the dash of the scoreboard, one sprite per level named by the
-- level's value name. Layer: mods/VictoryRoadDeluxe/Features/MatchAi/rival_difficulty_icon.toml (a copy of the retail
-- gauge btl06_13, only its frame quad shown); sprites: Features/MatchAi/Images. Placed from the dash's global position
-- through the VRFW hud:quad kit (the layer's local units are measured, docs/framework/hud-quad.md). Event-driven: it
-- asks the game again only when a layer of the menu changed (VRFW.host.layers.version), then follows the scoreboard
-- for follow_frames frames (its slide); between changes a frame costs no engine call. The gauge's other quads are kept off
-- screen by the frame-only layout (VRFW hud_frame_layout.toml), never hidden at run time.
@HUD_QUAD@

local RivalDifficultyIcon = {}

-- The mod that owns the row and the configuration.
local MOD = "VictoryRoadDeluxe"

-- The names this icon draws with: its layer, the gauge's frame quad and texture slot, the option row and the configuration section
-- (options.toml [config.rival_difficulty_icon]).
local Names = {
  layer = "victoryroaddeluxe_rival_difficulty_icon",
  draw_node = "_hp_base01",
  slot_frame = "hp_base01",
  option = MOD .. ".rival_difficulty",
  config_mod = MOD,
  config_section = "rival_difficulty_icon.",
  log_tag = "victoryroaddeluxe_rival_difficulty_icon",
}

-- What the layer shows now: the sprite's value name, whether the instance is set up and shown, its placer, the layer
-- version the last update saw, the frames left to follow the scoreboard; the value name last asked and the menu presence
-- key it was asked under (the row changes only in menus: asked again only after a menu opened or closed somewhere, not
-- every HUD frame).
local Drawn = { value_name = nil, ready = false, shown = false, placer = nil, version = nil, follow = 0,
  asked_name = nil, asked_under = nil }
local log = nil

local function Log(key, ...)
  log = log or VRFW.logger.new(Names.log_tag)
  log.once(key, ...)
end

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
      Log("config_" .. key, "options.toml [config.rival_difficulty_icon] " .. key .. " is missing")
      return nil
    end
    rawset(values, key, value)
    return value
  end,
})

-- The level's value name while the icon applies (offline, the row acting in this match: the row's value name answers
-- nothing at «Original» or while the row, its own live switch, does not act), else nil.
function RivalDifficultyIcon.ValueName()
  local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
  local key = presence ~= nil and presence.version() or nil
  if key ~= nil and key == Drawn.asked_under then
    return Drawn.asked_name
  end
  local name = nil
  if not VRFW.online_play() then
    local value = VRFW.host.command(@crc:CMND_VRFW_OPTION_VALUE_NAME@, Names.option)
    name = type(value) == "string" and value or nil
  end
  Drawn.asked_under, Drawn.asked_name = key, name
  return name
end

-- The scoreboard layer open and shown in this match (the 11-a-side or the battle one), else nil.
function RivalDifficultyIcon.Scoreboard()
  for _, key in ipairs({ "scoreboard_layer", "battle_scoreboard_layer" }) do
    local name = Config[key]
    if name ~= nil then
      local layer = Id[name]
      if VRFW.host.layers.open(layer, 0) and VRFW.host.layers.shown(layer, 0) then
        return layer
      end
    end
  end
  return nil
end

-- Shows the frame quad (the one that draws the sprite).
function RivalDifficultyIcon.ShowFrame(layer)
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, Id[Names.draw_node], true, 0)
end

function RivalDifficultyIcon.Hide(layer)
  if Drawn.shown then
    Drawn.shown = false
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
  end
end

-- The paint at each setup of the layer's instance (its setup puts the layout's defaults back, shown): hidden, frame quad
-- on, a new placer; the sprite is set again at the next update.
function RivalDifficultyIcon.SetUp(layer, instance)
  if layer ~= Id[Names.layer] or instance ~= 0 then
    return
  end
  Drawn.value_name, Drawn.shown, Drawn.ready, Drawn.version = nil, false, true, nil
  Drawn.placer = VRFW.hud_quad.new(layer, 0, Id[Names.draw_node], VRFW.hud_quad.STAMINA_FRAME)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, false)
  RivalDifficultyIcon.ShowFrame(layer)
end

-- Opens the layer when it is closed; true once its instance is set up and loaded.
function RivalDifficultyIcon.LayerReady(layer)
  if VRFW.host.layers.open(layer, 0) ~= true then
    Drawn.ready, Drawn.shown, Drawn.placer = false, false, nil
    VRFW.host.menu_command(@crc:CMND_OPEN_LAYER@, layer)
    return false
  end
  return Drawn.ready and VRFW.host.menu_command(@crc:CMND_IS_LOADING_LAYER@, layer) ~= true
end

-- Places the icon centred above the dash; true once it stands there.
function RivalDifficultyIcon.Place(scoreboard)
  local _, _, _, _, board = VRFW.hud_quad.scoreboard()
  local anchor_x, anchor_y = nil, nil
  if board ~= nil and Config.anchor_node ~= nil then
    anchor_x, anchor_y = VRFW.hud_quad.global(scoreboard, 0, Id[Config.anchor_node])
  end
  local size, width, gap = Config.size, Config.anchor_width, Config.dash_gap
  if anchor_x == nil or size == nil or width == nil or gap == nil then
    return false
  end
  if not Drawn.placer:probe() then
    return false
  end
  return Drawn.placer:place(anchor_x, anchor_y, board, (width - size) / 2, gap + size, size, size)
end

-- One update after a layer change: the icon of the level in force placed above the dash, or nothing.
function RivalDifficultyIcon.Update(layer)
  local value_name = RivalDifficultyIcon.ValueName()
  local scoreboard = value_name ~= nil and RivalDifficultyIcon.Scoreboard() or nil
  if scoreboard == nil then
    if VRFW.host.layers.open(layer, 0) == true then
      RivalDifficultyIcon.Hide(layer)
    end
    Drawn.follow = 0
    return
  end
  if not RivalDifficultyIcon.LayerReady(layer) then
    Drawn.follow = math.max(Drawn.follow, 1)
    return
  end
  if Drawn.value_name ~= value_name and Config.atlas ~= nil and Config.sprite_prefix ~= nil then
    Drawn.value_name = value_name
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, Id[Config.atlas], Id[Config.sprite_prefix .. value_name],
      Id[Names.slot_frame], 0, 0)
  end
  if not RivalDifficultyIcon.Place(scoreboard) then
    Drawn.follow = math.max(Drawn.follow, 1)
    return
  end
  if not Drawn.shown then
    Drawn.shown = true
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, 0, true)
  end
end

-- One HUD frame: an update when a layer of the menu changed or while following the scoreboard, else nothing.
function RivalDifficultyIcon.Step()
  local layer = Id[Names.layer]
  local version = VRFW.host.layers.version()
  if version == nil or version ~= Drawn.version then
    Drawn.version = version
    Drawn.follow = Config.follow_frames or 0
  end
  if Drawn.follow > 0 then
    Drawn.follow = Drawn.follow - 1
    RivalDifficultyIcon.Update(layer)
    Drawn.version = VRFW.host.layers.version()
  end
end

-- The layer's instance is painted at each setup (VRFW.paint.every, registered now or once the host settles).
@PAINT_EVERY@
paint_every_when_loaded("VictoryRoadDeluxe.rival_difficulty_icon", RivalDifficultyIcon.SetUp)

-- Runs every frame of the match HUD; a failure is logged once and the match goes on.
@HUD_FRAME@
VRFW.hud_frame.on(function()
  local ok, problem = pcall(RivalDifficultyIcon.Step)
  if not ok then
    Log("step_failed", "step failed: " .. tostring(problem))
  end
end)
-- ===== EVT VictoryRoadDeluxe rival difficulty icon END =====
