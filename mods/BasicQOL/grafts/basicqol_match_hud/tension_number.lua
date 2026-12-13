-- BasicQOL match HUD, tension number (soccer_menu, soccer_battle_menu): each team's current tension points as a number
-- in the TENSION bar's colours in a translucent black slanted box left of the kizuna % plate (own team and rival). The number layer
-- of a side is a copy of its kizuna plate layer hung on the plate's _pos_offset01 (mods/BasicQOL/Features/HudLayout/
-- tension_number.toml): the engine carries it with the plate (the HUD's slide, a mod moving the plate, as Victory Road
-- Deluxe does), it opens and closes with the plate and takes every visibility write the plate gets. The points are the answer of VRFW.commands.TEAM_TENSION that the game's own tension
-- update asks every frame: the number is written only when that answer changes, no command of its own is sent per
-- frame. The number is centred in its box: its joint moves when its count of digits changes. Names, box:
-- tension_number.toml (the digits carry their colours: no tint).
local TensionNumber = @TENSION_NUMBER@

local log = VRFW.logger.new("BasicQOL tension number:")

local function menu(...)
  return VRFW.host.menu_command(...)
end

-- Runs fn once guarded; logs the first error of this graft.
local function guarded(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and not TensionNumber.failed then
    TensionNumber.failed = true
    log("error", tostring(err))
  end
end

-- The side whose kizuna plate or number layer is `layer`, and which of the two it is.
local function side_of(layer)
  for _, side in ipairs(TensionNumber.sides) do
    if layer == side.kizuna then
      return side, "kizuna"
    end
    if layer == side.number_layer then
      return side, "number"
    end
  end
  return nil
end

-- Centres a number of `count` digits in the box: they end at the joint and grow to its left.
local function centre(side, count)
  local d = TensionNumber.digits
  local x = TensionNumber.box_centre_x + (d.width + d.step * (count - 1)) / 2
  menu(VRFW.commands.NODE_POSITION, side.number_layer, 0, TensionNumber.number_joint, 0, x)
  side.digits = count
end

local function draw(side)
  if side.open and side.index ~= nil then
    local count = #tostring(math.floor(side.points or 0))
    if count ~= side.digits then
      centre(side, count)
    end
    if side.points ~= nil then
      menu(VRFW.commands.PRIM_VALUE, side.number_layer, 0, side.index, side.points)
    end
  end
end

-- Sets up a number layer the game has just opened: the box on the plate quad, only its number shown, at the origin of
-- the plate joint it hangs on (its layout starts at that joint).
local function set_up(side)
  local layer, number, box = side.number_layer, TensionNumber.number, TensionNumber.box
  side.open, side.digits = true, nil
  menu(VRFW.commands.SET_SPRITE, layer, box.atlas, box.sprite, box.slot, 0, 0)
  side.index = menu(VRFW.commands.SEARCH_PRIM_INDEX, layer, 0, number)
  menu(VRFW.commands.PRIM_VISIBLE, layer, 0, TensionNumber.max_number, false)
  menu(VRFW.commands.PRIM_VISIBLE, layer, 0, number, true)
  menu(VRFW.commands.SET_LAYER_LOCAL_POS, layer, 0, 0, 0, 0)
  draw(side)
end

-- The plate opened: its number opens too, hung on the plate (its attach row, traced by the number layer's name),
-- unless the game blinds that side.
local function plate_opened(side)
  if side.blind and IsBlind() == true then
    return
  end
  menu(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, side.kizuna, 0, side.number_layer, true)
  menu(VRFW.commands.OPEN_LAYER, side.number_layer)
end

VRFW.host.wrap_once("OnOpenLayer", "BasicQOL.tension_number", function(previous, layer, ...)
  local result = table.pack(previous(layer, ...))
  local side, part = side_of(layer)
  if side ~= nil then
    guarded(part == "kizuna" and plate_opened or set_up, side)
  end
  return table.unpack(result, 1, result.n)
end)

VRFW.host.wrap_once("OnCloseLayer", "BasicQOL.tension_number", function(previous, layer, ...)
  local result = table.pack(previous(layer, ...))
  local side, part = side_of(layer)
  if side ~= nil then
    if part == "kizuna" then
      guarded(menu, VRFW.commands.CLOSE_LAYER, side.number_layer)
    else
      side.open = false
    end
  end
  return table.unpack(result, 1, result.n)
end, { create = true })

-- The side whose retail tension update is running: its TEAM_TENSION answer is that side's points.
local asking = nil
for _, side in ipairs(TensionNumber.sides) do
  VRFW.host.wrap_once(side.update, "BasicQOL.tension_number", function(previous, ...)
    asking = side
    local result = table.pack(pcall(previous, ...))
    asking = nil
    if not result[1] then
      error(result[2], 0)
    end
    return table.unpack(result, 2, result.n)
  end)
end

VRFW.host.hook_command(VRFW.commands.TEAM_TENSION, function(nxt, id, ...)
  local r = table.pack(nxt(id, ...))
  local side = asking
  if side ~= nil and r[1] == true and type(r[2]) == "number" and r[2] ~= side.points then
    side.points = r[2]
    guarded(draw, side)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.tension_number")

-- A write of the plate's visibility (one instance or the whole layer), or its suspend or resume: the number layer gets
-- the same one (its place and scale come with the plate's joint).
VRFW.host.hook_command({ VRFW.commands.SET_LAYER_VISIBLE, VRFW.commands.LAYER_VISIBLE_ALL, VRFW.commands.SUSPEND_LAYER,
  VRFW.commands.RESUME_LAYER }, function(nxt, id, layer, ...)
  local r = table.pack(nxt(id, layer, ...))
  local side, part = side_of(layer)
  if side ~= nil and part == "kizuna" and side.open then
    guarded(menu, id, side.number_layer, ...)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.tension_number", { menu = true })
