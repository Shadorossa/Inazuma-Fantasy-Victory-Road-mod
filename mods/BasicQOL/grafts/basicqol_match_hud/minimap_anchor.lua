@CONFIG@
-- BasicQOL match HUD, minimap anchor (soccer_menu, soccer_battle_menu): the minimap of the constant menu sits right
-- under the rival's TENSION bar and kizuna % plate (top right), wherever they are drawn (a mod may move the plate, as
-- Victory Road Deluxe does under the bar). It measures, in menu space (y up), the right end of the TENSION bar base and
-- the lowest bottom of the bar and the plate, and sends them to the constant menu (minimap.lua) as the menu event
-- [anchor].event when they change: when the bar or the plate is set up, opened or done opening, right after a write of
-- their place or scale (another graft moving the plate), and when the constant menu asks ([anchor].event .. ":ask",
-- sent once it listens). Until 2026-11-29 it measured every PostStep (IS_OPEN_LAYER and 4 joints) and resent every
-- 60 frames. Joint names and layout facts: minimap_layout.toml [anchor].
local MinimapAnchor = {
  NAMES = @ANCHOR@,
  sent_right = nil, sent_bottom = nil, listening = false,
}

local function menu(...)
  return VRFW.host.menu_command(...)
end

local function joint(layer, name)
  local x, y = menu(VRFW.commands.GET_MESH_GLOBAL_POSITION, layer, 0, name)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

-- The TENSION bar base's right end and bottom: its joint is the quad's top-left corner, and the layer's drawn scale is
-- the measured distance from _pos_tension01 over the layout offset. nil while the bar is not drawn or measured.
local function tension_bar()
  local names = MinimapAnchor.NAMES
  if menu(VRFW.commands.IS_OPEN_LAYER, names.tension_layer) ~= true then
    return nil
  end
  local ox, oy = joint(names.tension_layer, names.tension_origin)
  local bx, by = joint(names.tension_layer, names.tension_bar)
  if ox == nil or bx == nil then
    return nil
  end
  local sx, sy = (bx - ox) / names.tension_bar_dx, (by - oy) / names.tension_bar_dy
  return bx + names.tension_bar_w * sx, by - names.tension_bar_h * sy
end

-- The kizuna plate's bottom (as far under the plate's centre line as its top is above it); nil while not drawn.
local function plate_bottom()
  local names = MinimapAnchor.NAMES
  if menu(VRFW.commands.IS_OPEN_LAYER, names.kizuna_layer) ~= true then
    return nil
  end
  local _, top = joint(names.kizuna_layer, names.kizuna_top)
  local _, centre = joint(names.kizuna_layer, names.kizuna_centre)
  if top == nil or centre == nil then
    return nil
  end
  return 2 * centre - top
end

local function measure()
  local right, bottom = tension_bar()
  if right == nil then
    return nil
  end
  local plate = plate_bottom()
  if plate ~= nil and plate < bottom then
    bottom = plate
  end
  return right, bottom
end

-- Measures and sends the anchor when it changed (`force`: also when it did not, for a menu that asked).
local function send(force)
  local right, bottom = measure()
  if right == nil then
    return
  end
  local snap = BasicQOL.hud_layout.MINIMAP_SNAP
  local changed = MinimapAnchor.sent_right == nil or math.abs(right - MinimapAnchor.sent_right) > snap
    or math.abs(bottom - MinimapAnchor.sent_bottom) > snap
  if not changed and not force then
    return
  end
  MinimapAnchor.sent_right, MinimapAnchor.sent_bottom = right, bottom
  VRFW.menu_event.emit(MinimapAnchor.NAMES.event, right, bottom)
end

local function guarded(force)
  local ok, err = pcall(send, force)
  if not ok and not MinimapAnchor.failed then
    MinimapAnchor.failed = true
    VRFW.logger.new("BasicQOL minimap anchor:")("error", tostring(err))
  end
end

-- The constant menu's ask: subscribed from the first layer callback (never at load).
local function listen()
  if MinimapAnchor.listening then
    return
  end
  MinimapAnchor.listening = true
  local owner = "BasicQOL.minimap_anchor@" .. tostring(MinimapAnchor):gsub("^table: ", "")
  VRFW.menu_event.on(MinimapAnchor.NAMES.event .. ":ask", 0, owner, function() guarded(true) end)
end

local function measured(layer)
  local names = MinimapAnchor.NAMES
  return layer == names.tension_layer or layer == names.kizuna_layer
end

for _, point in ipairs({ "OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer" }) do
  VRFW.host.wrap_once(point, "BasicQOL.minimap_anchor", function(previous, layer, ...)
    local result = table.pack(previous(layer, ...))
    listen()
    if measured(layer) then
      guarded(false)
    end
    return table.unpack(result, 1, result.n)
  end)
end

-- A write of the bar's or the plate's place or scale (a mod moving the plate): measured again right after it.
VRFW.host.hook_command({ VRFW.commands.SET_LAYER_LOCAL_POS, VRFW.commands.SET_LAYER_LOCAL_SCALE }, function(nxt, id, layer, ...)
  if not measured(layer) then
    return nxt(id, layer, ...)
  end
  local r = table.pack(nxt(id, layer, ...))
  guarded(false)
  return table.unpack(r, 1, r.n)
end, "BasicQOL.minimap_anchor", { menu = true })
