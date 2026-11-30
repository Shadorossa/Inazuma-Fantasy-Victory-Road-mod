-- BasicQOL red cards (soccer_constant_menu, soccer_battle_constant_menu): one red card icon per player of a side sent
-- off, beside that side's plate on the scoreboard. The count of each side is the native table BasicQOL.RedCards
-- (key 0 = own, 1 = rival), written by Match/Gameplay/Scripts/red_cards.lua when the game shows a red card; this block only draws it.
-- Each icon is one instance of the layer basicqol_red_card (a copy of the stamina gauge whose frame quad draws the
-- game's icon_card_r01), the first half of the instances for the own side, the second half for the rival.
-- Placement: from the keeper bar locators (VRFW hud:quad), outward or inward of what stands beside the plate: the reach
-- a gauge declares in */Hud.ScoreboardEdge, else options.toml [config.red_cards] plate_*.
@HUD_QUAD@

-- one local for the whole block (the chunk's local budget is shared)
local red_cards = {
  LAYER = @crc:basicqol_red_card@,
  COUNT_TABLE = "BasicQOL/BasicQOL.RedCards",
  EDGE_TABLE = "*/Hud.ScoreboardEdge",
  -- the game's red card icon (soccer_formation_menu_inc: the sent-off player's card) and its atlas
  ATLAS_PATH = VRFW.atlases.CARD_BASES,
  ATLAS = VRFW.crc32(VRFW.atlases.CARD_BASES),
  TEXTURE_PAINT = "BasicQOL.red_cards.atlas",
  SPRITE = 1800009755,                -- icon_card_r01
  -- the stamina gauge copy: the frame quad that draws the sprite, its texture slot, the meshes kept hidden
  DRAW_NODE = @crc:_hp_base01@,
  TEXTURE_SLOT = @crc:hp_base01@,
  HIDDEN_MESHES = {@crc:_hp_bar02@, @crc:_gtxt_stamina01@, @crc:_hp_empty01@},
  -- frames after a show in which the hidden meshes are hidden again every frame, then every FILL_EVERY frames (the
  -- gauge's own animation shows them again, as the Furor gauges found)
  FILL_FRAMES = 10,
  FILL_EVERY = 30,
  config = nil,                       -- options.toml [config.red_cards], read at the first frame
  per_side = nil,                     -- instances per side (half the layer's instances)
  icons = nil,                        -- per instance: {placer, ready, shown, frames}
  set_up = 0,                         -- instances set up since the layer opened
  texture_asked = false,              -- True once the icon's atlas was requested.
  why = nil,
}

local RedCards = {}                   -- this block's functions

function RedCards.Log(...)
  red_cards.logger = red_cards.logger or VRFW.logger.new("BasicQOL red cards:", VRFW.logger.FEW_LINES)
  red_cards.logger(...)
end

-- the step's state, one line per change
function RedCards.Why(why)
  if red_cards.why ~= why then
    red_cards.why = why
    RedCards.Log("step", why)
  end
end

-- options.toml [config.red_cards], read once
function RedCards.Config()
  if red_cards.config == nil then
    local function get(key, default)
      local value = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, "BasicQOL", "red_cards." .. key)
      if type(value) ~= type(default) then
        RedCards.Log("options.toml [config.red_cards]", key, "missing:", default, "is used")
        return default
      end
      return value
    end
    red_cards.config = {
      width = get("card_width", 0), height = get("card_height", 0), gap = get("gap", 0), margin = get("margin", 0),
      outward = {[0] = get("own_side", "outer") ~= "inner", [1] = get("rival_side", "outer") ~= "inner"},
      max_icons = get("max_icons", 0),
      plate = {outer = get("plate_outer_reach", 0), inner = get("plate_inner_reach", 0), middle = get("plate_middle", 0)},
    }
  end
  return red_cards.config
end

-- The red cards side `side` got in the running match (0 when the table has none).
function RedCards.Count(side)
  local n = VRFW.host.command(@crc:CMND_VRFW_NATIVE_TABLE_GET@, red_cards.COUNT_TABLE, side)
  if type(n) ~= "number" or n < 0 then
    return 0
  end
  return math.min(math.floor(n), RedCards.Config().max_icons, red_cards.per_side or 0)
end

-- A side's edge: outward reach, middle height, inward reach (layout units from its locator).
function RedCards.Edge(side)
  local plate = RedCards.Config().plate
  local function field(f, default)
    local v = VRFW.host.command(@crc:CMND_VRFW_NATIVE_TABLE_GET@, red_cards.EDGE_TABLE, side, f)
    return type(v) == "number" and v or default
  end
  return field(0, plate.outer), field(1, plate.middle), field(2, plate.inner)
end

-- The left edge (layout units right of the side's locator) of the side's k-th icon, k = 1 next to the gauge or plate.
function RedCards.Left(side, k, outer_reach, inner_reach)
  local c = RedCards.Config()
  local run = (k - 1) * (c.width + c.gap)
  -- own side: outward = left (negative x); rival side: outward = right
  local outward_sign = side == 0 and -1 or 1
  if c.outward[side] then
    if outward_sign < 0 then
      return -(outer_reach + c.margin + run + c.width)
    end
    return outer_reach + c.margin + run
  end
  if outward_sign < 0 then
    return inner_reach + c.margin + run
  end
  return -(inner_reach + c.margin + run + c.width)
end

function RedCards.HideMeshes(instance)
  for _, mesh in ipairs(red_cards.HIDDEN_MESHES) do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, red_cards.LAYER, mesh, false, instance)
  end
  VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, red_cards.LAYER, red_cards.DRAW_NODE, true, instance)
end

function RedCards.Hide(icon, instance)
  if icon.shown then
    icon.shown = false
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, red_cards.LAYER, instance, false)
  end
end

function RedCards.HideAll()
  if red_cards.icons == nil then
    return
  end
  for instance, icon in pairs(red_cards.icons) do
    RedCards.Hide(icon, instance)
  end
end

-- Forgets the instances (the layer closed): measured and set up again when it opens.
function RedCards.Forget()
  red_cards.icons, red_cards.per_side, red_cards.set_up = nil, nil, 0
end

-- Measures the layer at its first instance's setup: half its instances per side.
function RedCards.Measure()
  local total = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, red_cards.LAYER)
  if type(total) ~= "number" or total < 2 then
    RedCards.Why("icon layer has no instances")
    return false
  end
  red_cards.per_side = math.floor(total / 2)
  red_cards.icons, red_cards.set_up = {}, 0
  RedCards.Log("icon layer open:", red_cards.per_side, "icons per side")
  return true
end

-- The paint of an icon instance at its setup: a new placer, the instance hidden with its gauge meshes.
function RedCards.SetUp(layer, instance)
  if layer ~= red_cards.LAYER or (red_cards.icons == nil and not RedCards.Measure()) then
    return
  end
  if instance >= red_cards.per_side * 2 then
    return
  end
  if red_cards.icons[instance] == nil then
    red_cards.set_up = red_cards.set_up + 1
  end
  red_cards.icons[instance] = {placer = VRFW.hud_quad.new(red_cards.LAYER, instance, red_cards.DRAW_NODE,
    VRFW.hud_quad.STAMINA_FRAME)}
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, red_cards.LAYER, instance, false)
  RedCards.HideMeshes(instance)
end

-- Opens the layer when it is closed; true once every icon instance is set up.
function RedCards.LayerReady()
  local menu = VRFW.host.menu_command
  if menu(@crc:CMND_IS_OPEN_LAYER@, red_cards.LAYER) ~= true then
    RedCards.Forget()
    menu(@crc:CMND_OPEN_LAYER_ARRAY@, red_cards.LAYER)
    RedCards.Why("opening the icon layer")
    return false
  end
  if red_cards.icons == nil or red_cards.set_up < red_cards.per_side * 2 then
    RedCards.Why("icon layer setting up")
    return false
  end
  return true
end

-- True once the icon's atlas is in; the first call asks for it.
function RedCards.TextureReady()
  if not red_cards.texture_asked then
    red_cards.texture_asked = true
    VRFW.paint.texture(red_cards.ATLAS_PATH, red_cards.TEXTURE_PAINT, function()
      RedCards.Log("icon atlas in")
    end)
  end
  return VRFW.paint.texture_in(red_cards.ATLAS_PATH)
end

-- Draws instance `instance` as an icon at (left, top) from the locator (anchor_x, anchor_y).
function RedCards.Draw(icon, instance, anchor_x, anchor_y, board, left, top)
  local c = RedCards.Config()
  if not icon.ready then
    icon.ready = true
    VRFW.host.menu_command(VRFW.commands.SET_SPRITE, red_cards.LAYER, red_cards.ATLAS, red_cards.SPRITE,
      red_cards.TEXTURE_SLOT, 0, instance)
  end
  if not icon.placer:probe() then
    return
  end
  if not icon.placer:place(anchor_x, anchor_y, board, left, top, c.width, c.height) then
    return
  end
  if not icon.shown then
    icon.shown, icon.frames = true, 0
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, red_cards.LAYER, instance, true)
  end
  icon.frames = icon.frames + 1
  if icon.frames <= red_cards.FILL_FRAMES or icon.frames % red_cards.FILL_EVERY == 0 then
    RedCards.HideMeshes(instance)
  end
end

function RedCards.Step()
  local own_x, own_y, rival_x, rival_y, board = VRFW.hud_quad.scoreboard()
  if own_x == nil then
    RedCards.Why("scoreboard closed")
    RedCards.HideAll()
    return
  end
  -- the counts are read before the layer opens: a match without red cards never opens it
  local wanted = VRFW.host.command(@crc:CMND_VRFW_NATIVE_TABLE_GET@, red_cards.COUNT_TABLE, 0)
  local wanted_rival = VRFW.host.command(@crc:CMND_VRFW_NATIVE_TABLE_GET@, red_cards.COUNT_TABLE, 1)
  if (type(wanted) ~= "number" or wanted <= 0) and (type(wanted_rival) ~= "number" or wanted_rival <= 0) then
    RedCards.Why("no red cards")
    RedCards.HideAll()
    return
  end
  if not RedCards.LayerReady() or not RedCards.TextureReady() then
    RedCards.HideAll()
    return
  end
  RedCards.Why("drawing")
  local c = RedCards.Config()
  local anchors = {[0] = {own_x, own_y}, [1] = {rival_x, rival_y}}
  for side = 0, 1 do
    local count = RedCards.Count(side)
    local outer_reach, middle, inner_reach = RedCards.Edge(side)
    local top = middle + c.height / 2
    for k = 1, red_cards.per_side do
      local instance = side * red_cards.per_side + k - 1
      local icon = red_cards.icons[instance]
      if k <= count then
        RedCards.Draw(icon, instance, anchors[side][1], anchors[side][2], board,
          RedCards.Left(side, k, outer_reach, inner_reach), top)
      else
        RedCards.Hide(icon, instance)
      end
    end
  end
end

-- Every icon instance is painted at its setup (VRFW.paint.every, registered now or once the host settles, since this
-- block can load before the paint library).
@PAINT_EVERY@
paint_every_when_loaded("BasicQOL.red_cards.icon", RedCards.SetUp)

-- Runs every frame of the match HUD.
@HUD_FRAME@
VRFW.hud_frame.on(function() RedCards.Step() end)
