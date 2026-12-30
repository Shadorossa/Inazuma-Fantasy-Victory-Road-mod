-- The team orders wheel (docs/framework/team-orders.md): drawn only when the feed, the place of the retail super-tactics
-- widget or a set-up layer changes it.
-- (a function of its own: the match HUD script is at Lua's limit of 200 locals)
;(function()
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.team_orders_hud = type(VictoryRoadDeluxe.team_orders_hud) == "table" and VictoryRoadDeluxe.team_orders_hud or {}
local Hud = VictoryRoadDeluxe.team_orders_hud
@TACTICS_HUD@
local OWNER = "VictoryRoadDeluxe.team_orders_hud"
local FEED = "VRFW.team_orders.VictoryRoadDeluxe.team_orders"
local ATLAS_PATH = "#/menu/02_btl/team_orders/team_orders.g4tx"
local ATLAS = VRFW.crc32(ATLAS_PATH)
local WHEEL, PLATE = @crc:vrd_team_orders_wheel@, @crc:vrd_team_orders_plate@
-- The wheel's picture by the open group's direction (0 = folded).
local WHEEL_SPRITE = {[0] = @crc:team_orders_folded@, @crc:team_orders_open_up@, @crc:team_orders_open_down@, @crc:team_orders_open_left@, @crc:team_orders_open_right@}
local CHECK, MOST_SECONDS = @crc:team_orders_check@, 99
local DIGITS = {[0] = @crc:team_orders_digit_0@, @crc:team_orders_digit_1@, @crc:team_orders_digit_2@, @crc:team_orders_digit_3@, @crc:team_orders_digit_4@, @crc:team_orders_digit_5@, @crc:team_orders_digit_6@, @crc:team_orders_digit_7@, @crc:team_orders_digit_8@, @crc:team_orders_digit_9@}
-- The plate's quads of a number of two digits; a number of one digit is the plate's icon.
local TENS = {mesh = @crc:_icon_tens01@, slot = @crc:icon_tens01@}
local UNITS = {mesh = @crc:_icon_units01@, slot = @crc:icon_units01@}
local ACTIVE_ANIME_TRACK = @crc:sp@
-- Plate instances: the orders up, down, left and right (the feed's order), then the notice.
local PLATE_ATTACH = {@crc:vrd_team_orders_plate01@, @crc:vrd_team_orders_plate02@, @crc:vrd_team_orders_plate03@, @crc:vrd_team_orders_plate04@, @crc:vrd_team_orders_plate05@}
local NOTICE = 4
-- The feed (docs/framework/team-orders.md §3): the open group, three numbers per order, the notice.
local ORDER_NUMBERS, NOTICE_AT = 3, 50
local ACTIVE, WAITS, NO_ORDER = 1, 2, 6
-- Why an order was refused, as the notice says it (a waiting one shows its name and its seconds).
local WHY = {[3] = @crc:team_orders_why_offside_rule@, [4] = @crc:team_orders_why_rival_ball@, [5] = @crc:team_orders_why_own_ball@}
local PLACE_KEYS = {"folded_x", "folded_x_beside", "open_x", "centre_y", "centre_y_panels", "plate_scale", "side_x", "up_y", "notice_y"}

Hud.feed = Hud.feed or {}

local function log(...)
  Hud.logger = Hud.logger or VRFW.logger.new("VictoryRoadDeluxe team orders hud")
  Hud.logger(...)
end

-- The wheel's places ([config.team_orders.wheel]), read once; nil (logged once by the reader) = no wheel.
local function place()
  if Hud.place == nil then
    Hud.place = {}
    for _, key in ipairs(PLACE_KEYS) do
      Hud.place[key] = VRFW.host.config_or_warn("VictoryRoadDeluxe", "team_orders.wheel." .. key, "number")
      if Hud.place[key] == nil then
        Hud.place = false
        break
      end
    end
  end
  return Hud.place or nil
end

function Hud.redraw()
  Hud.due = true
end

function Hud.heard(...)
  Hud.feed, Hud.due = {...}, true
end

function Hud.init()
  VRFW.tactics_hud.reset()
  Hud.ready, Hud.attached, Hud.beside, Hud.due = {}, false, false, false
  Hud.wheel, Hud.plates = nil, {}
end

function Hud.setup_layer(layer, inst)
  if layer ~= WHEEL and layer ~= PLATE then
    return
  end
  local menu = VRFW.host.menu_command
  if layer == WHEEL then
    menu(@crc:CMND_PLAY_ANIME_TYPE@, WHEEL, inst, @crc:active@, 0, ACTIVE_ANIME_TRACK)
    Hud.wheel, Hud.ready.wheel = nil, true
  else
    Hud.plates[inst], Hud.ready[inst] = nil, true
  end
  menu(@crc:CMND_SET_LAYER_VISIBLE@, layer, inst, false)
  Hud.attached, Hud.due = false, true
end

local function all_ready()
  for inst = 0, NOTICE do
    if not Hud.ready[inst] then
      return false
    end
  end
  return Hud.ready.wheel == true
end

-- Hangs the plates on the wheel's centre, each at its direction.
local function attach(at)
  local menu = VRFW.host.menu_command
  local spots = {[0] = {0, at.up_y}, {0, -at.up_y}, {-at.side_x, 0}, {at.side_x, 0}, {0, at.notice_y}}
  for inst = 0, NOTICE do
    menu(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, WHEEL, 0, PLATE_ATTACH[inst + 1], true)
    menu(@crc:CMND_SET_LAYER_LOCAL_SCALE@, PLATE, at.plate_scale, at.plate_scale, 1, inst)
    menu(@crc:CMND_SET_LAYER_LOCAL_POS@, PLATE, spots[inst][1], spots[inst][2], 0, inst)
  end
  Hud.attached = true
end

-- Draws the wheel open on direction `dir` (0 = folded), nil = hidden; only a change reaches the game.
local function draw_wheel(at, dir)
  local menu = VRFW.host.menu_command
  local x = dir ~= nil and (dir > 0 and at.open_x or Hud.beside and at.folded_x_beside or at.folded_x) or nil
  local y = Hud.panels and at.centre_y_panels or at.centre_y
  local seen = dir ~= nil and dir .. " " .. x .. " " .. y or nil
  if seen == Hud.wheel then
    return
  end
  local appear = Hud.wheel == nil
  Hud.wheel = seen
  if seen == nil then
    menu(@crc:CMND_SET_LAYER_VISIBLE@, WHEEL, 0, false)
    return
  end
  VRFW.tactics_hud.place(WHEEL, x, y, 1)
  menu(VRFW.commands.SET_SPRITE, WHEEL, ATLAS, WHEEL_SPRITE[dir], @crc:icon_tactics_g_dmy01@, 0, 0)
  if appear then
    menu(@crc:CMND_SET_MESH_VISIBLE@, WHEEL, @crc:_icon_tactics_g_dmy01@, true, 0)
    menu(@crc:CMND_PLAY_ANIME_TYPE@, WHEEL, 0, @crc:Open@, 0)
    -- the widget's button glyph
    menu(@crc:CMND_SET_MENU_TEXT_VISIBLE@, WHEEL, @crc:_text_btn01@, false, 0)
    menu(@crc:CMND_SET_LAYER_VISIBLE@, WHEEL, 0, true)
  end
end

-- Draws plate `inst` with text row `text` in order state `state` (docs/framework/team-orders.md §3); text nil = hidden.
local function draw_plate(inst, text, state, seconds)
  local seen = text ~= nil and table.concat({text, state, seconds}, " ") or nil
  if seen == Hud.plates[inst] then
    return
  end
  local appear = Hud.plates[inst] == nil
  Hud.plates[inst] = seen
  if seen == nil then
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, PLATE, inst, false)
    return
  end
  local menu, sprite = VRFW.host.menu_command, nil
  local number = state == WAITS and math.min(seconds, MOST_SECONDS) or 0
  local tens, units = math.floor(number / 10), number % 10
  if state == ACTIVE then
    sprite = CHECK
  elseif number > 0 and tens == 0 then
    sprite = DIGITS[units]
  end
  -- both quads always hold a picture: the opening animation shows them, and the game closes on an empty one
  menu(VRFW.commands.SET_SPRITE, PLATE, ATLAS, DIGITS[tens], TENS.slot, 0, inst)
  menu(VRFW.commands.SET_SPRITE, PLATE, ATLAS, DIGITS[units], UNITS.slot, 0, inst)
  VRFW.tactics_hud.plate(PLATE, inst, {name = VRFW.host.text(text), usable = state <= ACTIVE, appear = appear, atlas = ATLAS, sprite = sprite})
  menu(@crc:CMND_SET_MESH_VISIBLE@, PLATE, TENS.mesh, tens > 0, inst)
  menu(@crc:CMND_SET_MESH_VISIBLE@, PLATE, UNITS.mesh, tens > 0, inst)
end

-- The state, seconds and name row of the order at `button` of the group at `group`.
local function order_at(group, button)
  local at = 1 + ((group - 1) * 4 + button - 1) * ORDER_NUMBERS
  return Hud.feed[at + 1], Hud.feed[at + 2], Hud.feed[at + 3]
end

function Hud.draw()
  local at = place()
  if at == nil or not all_ready() then
    return
  end
  local dir = Hud.feed[1]
  if dir ~= nil and dir < 0 then
    dir = nil
  end
  -- the picture is asked for the first time the wheel shows; its arrival draws again
  if dir ~= nil and not VRFW.paint.texture_in(ATLAS_PATH) and not VRFW.paint.texture(ATLAS_PATH, OWNER, Hud.redraw) then
    return
  end
  if not Hud.attached then
    attach(at)
  end
  draw_wheel(at, dir)
  -- the open wheel's left plate covers the retail widget
  VRFW.tactics_hud.yield(OWNER, dir ~= nil and dir > 0)
  for button = 1, 4 do
    local state, seconds, text
    if dir ~= nil and dir > 0 then
      state, seconds, text = order_at(dir, button)
    end
    draw_plate(button - 1, state ~= NO_ORDER and text or nil, state, seconds)
  end
  local group, button, state = Hud.feed[NOTICE_AT], Hud.feed[NOTICE_AT + 1], Hud.feed[NOTICE_AT + 2]
  if dir ~= 0 or group == nil or group == 0 then
    draw_plate(NOTICE, nil)
  else
    local _, seconds, text = order_at(group, button)
    draw_plate(NOTICE, WHY[state] or text, state, seconds)
  end
end

-- The feed is asked for once, in the menu's first frame; a refusal is logged (no wheel).
function Hud.step()
  if not Hud.listened then
    Hud.listened = true
    if not VRFW.menu_event.listen(FEED, OWNER, Hud.heard) then
      log("no menu feed reaches this menu: no wheel")
    end
    -- the panels of a local multiplayer match take the corner under the wheel
    VRFW.menu_event.listen("VRFW.local_panels", OWNER .. ".panels", function(...)
      Hud.panels, Hud.due = select("#", ...) > 0, true
    end)
  end
  if Hud.due then
    Hud.due = false
    local ok, err = pcall(Hud.draw)
    if not ok and Hud.failed ~= err then
      Hud.failed = err
      log("draw error", tostring(err))
    end
  end
end

-- The retail super-tactics widget came or went: the folded wheel stands beside it, or takes its own place.
function Hud.tactics(shown)
  if Hud.beside ~= shown then
    Hud.beside, Hud.due = shown, true
  end
end

Hud.init()

VRFW.host.wrap_once("OnInit", OWNER, function(previous, ...)
  local r = table.pack(previous(...))
  Hud.init()
  return table.unpack(r, 1, r.n)
end)
VRFW.host.wrap_once("OnSetupLayer", OWNER, function(previous, layer, inst, ...)
  local r = table.pack(previous(layer, inst, ...))
  Hud.setup_layer(layer, inst)
  return table.unpack(r, 1, r.n)
end)
-- frame-calls: none in a quiet frame (a flag read); the draw runs after a feed delivery or a set-up layer
VRFW.host.wrap_parts("PostStep", OWNER, {
  after = function()
    Hud.step()
  end,
})
-- The game fills the widget's four tactics (the sixth argument true = the closed tactics menu, the widget shown) or empties it.
VRFW.host.wrap_once("SetupTacticsCmdInfo", OWNER, function(previous, slot, tactic, name, icon, state, widget, ...)
  local r = table.pack(previous(slot, tactic, name, icon, state, widget, ...))
  if widget == true and (tactic or 0) ~= 0 then
    Hud.tactics(true)
  end
  return table.unpack(r, 1, r.n)
end)
VRFW.host.wrap_once("ResetTacticsCmdInfo", OWNER, function(previous, ...)
  local r = table.pack(previous(...))
  Hud.tactics(false)
  return table.unpack(r, 1, r.n)
end)
end)()
