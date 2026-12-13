-- Victory Road Deluxe points HUD (soccer_menu, soccer_battle_menu): on each side whose hyper gauge the points HUD hides
-- (the PEG, SP and PE parts all on), the kizuna % plate moves up right under the TENSION bar, its right end on the
-- bar's slant. After a layer change of the menu (VRFW.host.layers.version) it follows the HUD for follow_frames frames
-- (its slide): it reads the global positions of the meshes _tension_bar_base01 and _kizuna_base01 and moves the kizuna
-- layer so the plate's top meets the bar's bottom; between changes a frame costs no engine call. With the hyper gauge on
-- screen nothing moves.
-- Tunables: mods/VictoryRoadDeluxe/options.toml [config.hud_hidden_layers]; names: kizuna_under_tension.toml.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

-- Mesh and layer names: kizuna_under_tension.toml.
local KizunaUnderTension = {
  MESHES = @MESHES@,
  SIDES = @SIDES@,
  moves = {},      -- corrections made per kizuna layer in this menu
  version = nil,   -- VRFW.host.layers.version() the last follow started at
  follow = 0,      -- frames left to follow the HUD after a layer change
  config = nil,
  logger = nil,
}

local log = VRFW.logger.new("VictoryRoadDeluxe kizuna under tension:")

-- The tunables, read once; nil while any is missing (the plate stays where the game put it).
local function read_tunables()
  if KizunaUnderTension.config ~= nil then
    return KizunaUnderTension.config or nil
  end
  local values = {}
  for _, key in ipairs({ "tension_bar_height", "kizuna_slant_dx", "kizuna_moves_max", "kizuna_snap", "follow_frames" }) do
    local value = VRFW.host.config_or_warn("VictoryRoadDeluxe", "hud_hidden_layers." .. key, "number")
    if value == nil then
      log("options.toml [config.hud_hidden_layers]", key, "missing: the kizuna plates stay")
      KizunaUnderTension.config = false
      return nil
    end
    values[key] = value
  end
  KizunaUnderTension.config = values
  return values
end

local function menu(...)
  return VRFW.host.menu_command(...)
end

-- Moves one side's kizuna layer so its plate sits right under the TENSION bar, right ends on one slant.
local function move_side(side, c)
  local moves = KizunaUnderTension.moves[side.kizuna] or 0
  if moves >= c.kizuna_moves_max or VRFW.host.layers.open(side.tension) ~= true
      or VRFW.host.layers.open(side.kizuna) ~= true then
    return
  end
  local tx, ty = menu(VRFW.commands.GET_MESH_GLOBAL_POSITION, side.tension, 0, KizunaUnderTension.MESHES.tension_bar)
  local kx, ky = menu(VRFW.commands.GET_MESH_GLOBAL_POSITION, side.kizuna, 0, KizunaUnderTension.MESHES.kizuna_plate)
  if type(tx) ~= "number" or type(ty) ~= "number" or type(kx) ~= "number" or type(ky) ~= "number" then
    return
  end
  -- The plate is below the bar, so the distance between their tops does not depend on the axis direction.
  local up = math.abs(ty - ky) - c.tension_bar_height
  local dx = tx + c.kizuna_slant_dx - kx
  if math.abs(up) <= c.kizuna_snap and math.abs(dx) <= c.kizuna_snap then
    return
  end
  local lx, ly, lz = menu(VRFW.commands.GET_LAYER_LOCAL_POS, side.kizuna, 0)
  if type(lx) ~= "number" or type(ly) ~= "number" then
    return
  end
  moves = moves + 1
  KizunaUnderTension.moves[side.kizuna] = moves
  menu(VRFW.commands.SET_LAYER_LOCAL_POS, side.kizuna, lx + dx, ly + up, type(lz) == "number" and lz or 0, 0)
  log("layer", side.kizuna, "move", moves, "tension", tx, ty, "kizuna", kx, ky, "dx", dx, "up", up)
end

local function step()
  local hidden = VictoryRoadDeluxe.points_hud_hidden
  if hidden == nil or not hidden.ask() then
    return
  end
  local c = read_tunables()
  if c == nil then
    return
  end
  local version = VRFW.host.layers.version()
  if version == nil or version ~= KizunaUnderTension.version then
    KizunaUnderTension.version = version
    KizunaUnderTension.follow = c.follow_frames
  end
  if KizunaUnderTension.follow <= 0 then
    return
  end
  KizunaUnderTension.follow = KizunaUnderTension.follow - 1
  for _, side in ipairs(KizunaUnderTension.SIDES) do
    if hidden.set[side.hyper] then
      move_side(side, c)
    end
  end
end

-- frame-calls: measures the TENSION bar and the kizuna plate only for follow_frames frames after a layer change (the HUD's slide); idle frames call nothing
VRFW.host.wrap_once("PostStep", "VictoryRoadDeluxe.kizuna_under_tension", function(previous, ...)
  local result = table.pack(previous(...))
  local ok, err = pcall(step)
  if not ok and not KizunaUnderTension.failed then
    KizunaUnderTension.failed = true
    log("step error", tostring(err))
  end
  return table.unpack(result, 1, result.n)
end)
