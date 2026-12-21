-- Victory Road Deluxe points HUD: the PE bar and the PEG or SP bar under the controlled player's face bubble.
local pack, unpack = table.pack, table.unpack
-- An include patch runs at the including menu's INCLUDE call, before that menu's patch files: VRFW.host and
-- VRFW.commands do not exist yet there, so the wraps are queued (library/vrfw_early_wrap.lua) and the command ids are
-- read at call time.
--@lib vrfw_block_helpers.lua#HiddenLayer,FollowCarrier
@EARLY_WRAP@
local Cmd = setmetatable({}, {
  __index = function(_, name)
    return VRFW.commands[name]
  end,
})

-- The hash of a name, computed once per name.
local Id = setmetatable({}, {
  __index = function(ids, name)
    local id = VRFW.crc32(name)
    rawset(ids, name, id)
    return id
  end,
})

-- The names this HUD draws with: its layers and sprites (Features/MatchResources/Menus/points_hud.toml, Features/MatchResources/Images/victoryroaddeluxe_points_hud) and retail ones.
-- `atlas`: the HUD's atlas for every language (fills, gloss, sprint); each look's tag names its own atlas (`tag_atlas`).
local Names = {
  atlas = "#/menu/02_btl/victoryroaddeluxe_points_hud/victoryroaddeluxe_points_hud.g4tx",
  balloon = "soccer02_22_chara_face_balloon",
  dash_ring = "soccer00_13_dash_recast_meter",
  gloss = "victoryroaddeluxe_points_gloss_%02d",
  rate_bar = "hp_bar",
  rate_trail = "hp_bar_red",
  mesh_text = "_gtxt_stamina01",
  mesh_empty = "_hp_empty01",
  mesh_fill = "_hp_bar02",
  mesh_frame = "_hp_base01",
  slot_fill = "hp_bar02",
  slot_frame = "hp_base01",
  log_tag = "victoryroaddeluxe_points_hud",
}

-- The retail gauge frame, the thin bar, the bubble and duel layouts and the bars' looks: ../../points_hud_geometry.toml.
local Frame = @FRAME@
Frame.left = Frame.centre_x - Frame.width / 2
Frame.top = Frame.centre_y + Frame.height / 2
local Thin = @THIN@
local Layout = @BUBBLE@
local Duel = @DUEL@
local Looks = @LOOKS@
local SprintSprites = { fresh = "victoryroaddeluxe_points_pe_sprint_fill01", winded = "victoryroaddeluxe_points_pe_sprint_winded01" }

-- Creates the drawing state of one bar from its layer names. The layer ids (bar.fill, bar.shine, bar.tag, bar.sprint) are
-- hashed at their first use: this file loads at the include call, before the menu library defines VRFW.crc32.
local function new_bar(layers)
  local bar = {
    shown = {}, ready = {}, placed = {}, fill_look = nil, tag_look = nil, rate = nil, shine_rate = nil, shine_sprite = nil,
    shine_time = 0, sprint_sprite = nil,
  }
  return setmetatable(bar, {
    __index = function(_, key)
      local name = layers[key]
      if name == nil then return nil end
      local id = Id[name]
      rawset(bar, key, id)
      return id
    end,
  })
end

local Bars = {
  pe = new_bar({ fill = "victoryroaddeluxe_points_pe_bar", shine = "victoryroaddeluxe_points_pe_shine",
    tag = "victoryroaddeluxe_points_pe_label", sprint = "victoryroaddeluxe_points_pe_sprint" }),
  spirit = new_bar({ fill = "victoryroaddeluxe_points_spirit_bar", shine = "victoryroaddeluxe_points_spirit_shine",
    tag = "victoryroaddeluxe_points_spirit_label" }),
  duel_user = new_bar({ fill = "victoryroaddeluxe_points_duel_user_bar", tag = "victoryroaddeluxe_points_duel_user_label" }),
  duel_rival = new_bar({ fill = "victoryroaddeluxe_points_duel_rival_bar", tag = "victoryroaddeluxe_points_duel_rival_label" }),
}

-- The controlled player's face bubble as the retail update of this frame left it.
local Bubble = { handle = 0, shown = false, x = nil, y = nil, scale = 1, on_screen = false, player_x = nil, player_y = nil }
local Parts = { stamina = false } -- the PE part on, from the points script's parts feed
-- The graft log, made at the first failure because a logger is made only from a callback.
local log = nil

-- The layer units of one layout unit on each axis (LAYOUT_TO_LAYER_OFFSET is a fixed scale per menu), asked once.
local LayerUnit = { x = nil, y = nil }

-- Converts a layout offset to a layer position offset like the retail face bubble update does.
local function to_position(dx, dy)
  if LayerUnit.x == nil then
    local _, x, y = VRFW.host.menu_command(VRFW.commands.LAYOUT_TO_LAYER_OFFSET, 1, 1)
    if type(x) ~= "number" or type(y) ~= "number" then
      return dx, dy
    end
    LayerUnit.x, LayerUnit.y = x, y
  end
  return dx * LayerUnit.x, dy * LayerUnit.y
end

-- Returns whether a layer is suspended.
local function is_suspended(layer)
  return VRFW.host.menu_command(VRFW.commands.LAYER_SUSPENDED, layer) == true
end

-- Binds a rate setting of a layer so the HUD can set its value.
local function bind_rate(layer, rate)
  VRFW.host.menu_command(VRFW.commands.GROUP_RESET, layer, Id[rate], 0)
end

-- Sets the value of a bound rate setting of a layer.
local function set_rate(layer, rate, value)
  VRFW.host.menu_command(VRFW.commands.GROUP_RATE, layer, Id[rate], 0, value, 0, true)
end

-- Draws a sprite of a mod atlas on the mesh texture slot of a layer.
local function swap_sprite(layer, atlas, sprite, slot)
  VRFW.host.menu_command(VRFW.commands.SET_SPRITE, layer, Id[atlas], Id[sprite], Id[slot], 0, 0)
end

-- Hides one mesh of a layer.
local function hide_mesh(layer, mesh)
  VRFW.host.menu_command(Cmd.SET_MESH_VISIBLE, layer, Id[mesh], false, 0)
end

-- Places and scales a layer of a bar; a layer already at that place and scale gets no command.
local function place(bar, layer, x, y, scale_x, scale_y)
  local at = bar.placed[layer]
  if at ~= nil and at[1] == x and at[2] == y and at[3] == scale_x and at[4] == scale_y then
    return
  end
  bar.placed[layer] = { x, y, scale_x, scale_y }
  VRFW.host.menu_command(Cmd.SET_LAYER_LOCAL_SCALE, layer, scale_x, scale_y, 1, 0)
  VRFW.host.menu_command(Cmd.SET_LAYER_LOCAL_POS, layer, x, y, 0, 0)
end

-- Shows a layer, resumed first when it was suspended.
local function show_layer(bar, layer)
  if bar.shown[layer] then
    return
  end
  bar.shown[layer] = true
  if is_suspended(layer) then
    VRFW.host.menu_command(Cmd.RESUME_LAYER, layer)
  end
  VRFW.host.menu_command(Cmd.SET_LAYER_VISIBLE, layer, 0, true)
end

-- Hides a layer and suspends it so it costs nothing while hidden.
local function hide_layer(bar, layer)
  if not bar.shown[layer] then
    return
  end
  bar.shown[layer] = false
  VRFW.host.menu_command(Cmd.SET_LAYER_VISIBLE, layer, 0, false)
  if not is_suspended(layer) then
    VRFW.host.menu_command(Cmd.SUSPEND_LAYER, layer)
  end
end

-- Opens a layer once and returns whether it is loaded; `setup` runs once after each open.
local function layer_ready(bar, layer, setup)
  if VRFW.host.layers.open(layer) ~= true then
    bar.ready[layer], bar.shown[layer], bar.placed[layer] = false, false, nil
    VRFW.host.menu_command(Cmd.OPEN_LAYER, layer)
    return false
  end
  if VRFW.host.menu_command(Cmd.IS_LOADING_LAYER, layer) == true then
    return false
  end
  if not bar.ready[layer] then
    bar.ready[layer] = true
    setup(bar, layer)
  end
  return true
end

-- Sets up a fill layer: both rates bound, the retail text and empty meshes hidden.
local function setup_fill(bar, layer)
  bar.fill_look, bar.rate = nil, nil
  bind_rate(layer, Names.rate_bar)
  bind_rate(layer, Names.rate_trail)
  hide_mesh(layer, Names.mesh_text)
  hide_mesh(layer, Names.mesh_empty)
end

-- Sets up a tag or sprint layer: only its frame mesh stays, which shows the swapped sprite.
local function setup_frame_only(bar, layer)
  if layer == bar.tag then
    bar.tag_look = nil
  else
    bar.sprint_sprite = nil
  end
  hide_mesh(layer, Names.mesh_text)
  hide_mesh(layer, Names.mesh_empty)
  hide_mesh(layer, Names.mesh_fill)
end

-- Sets up a gloss layer: only its fill mesh stays, with no red trail under it.
local function setup_shine(bar, layer)
  bar.shine_sprite, bar.shine_rate = nil, nil
  bind_rate(layer, Names.rate_bar)
  bind_rate(layer, Names.rate_trail)
  set_rate(layer, Names.rate_trail, 0)
  hide_mesh(layer, Names.mesh_frame)
  hide_mesh(layer, Names.mesh_text)
  hide_mesh(layer, Names.mesh_empty)
  VRFW.host.menu_command(Cmd.SET_PRIM_ALPHA, layer, 0, Id[Names.mesh_fill], Layout.shine_alpha)
end

-- Returns a pool's fill share from 0 to 1.
local function share(current, max)
  local value = current / max
  if value ~= value or value < 0 then
    return 0
  end
  return math.min(value, 1)
end

-- Returns the gloss sprite (0-based) at frame `time` of a sweep over a fill of `rate`, or nil past the sweep.
local function gloss_frame(time, rate)
  if time >= Layout.shine_frames or rate < Layout.shine_min then
    return nil
  end
  local span = Layout.gloss_end - Layout.gloss_start
  local centre = Layout.gloss_start + (rate + Layout.gloss_end - 1 - Layout.gloss_start) * time / math.max(1, Layout.shine_frames - 1)
  local frame = math.floor((centre - Layout.gloss_start) / span * (Layout.gloss_frames - 1) + 0.5)
  return math.max(0, math.min(Layout.gloss_frames - 1, frame))
end

-- Draws the tag `gap` left of a bar whose fill layer is at (x, y) with scale (scale_x, scale_y), as tall as the bar's
-- visible rows and centred on them.
local function draw_tag(bar, look, x, y, scale_x, scale_y, gap)
  if not layer_ready(bar, bar.tag, setup_frame_only) then
    return
  end
  if bar.tag_look ~= look then
    bar.tag_look = look
    swap_sprite(bar.tag, look.tag_atlas, look.tag, Names.slot_frame)
  end
  local height = Frame.visible_height * scale_y
  local width = look.tag_aspect * height
  local tag_x, tag_y = width / Frame.width, height / Frame.height
  local dx, dy = to_position(Frame.left * scale_x - gap - width / 2 - Frame.centre_x * tag_x,
    Frame.visible_centre_y * scale_y - Frame.centre_y * tag_y)
  place(bar, bar.tag, x + dx, y + dy, tag_x, tag_y)
  show_layer(bar, bar.tag)
end

-- Draws the gloss sweep over a bar while `glossy` holds.
local function draw_shine(bar, rate, x, y, scale_x, scale_y, glossy)
  if not glossy then
    bar.shine_time = 0
    hide_layer(bar, bar.shine)
    return
  end
  if not layer_ready(bar, bar.shine, setup_shine) then
    return
  end
  local frame = gloss_frame(bar.shine_time % (Layout.shine_frames + Layout.shine_pause), rate)
  bar.shine_time = bar.shine_time + 1
  if frame == nil then
    hide_layer(bar, bar.shine)
    return
  end
  if bar.shine_sprite ~= frame then
    bar.shine_sprite = frame
    swap_sprite(bar.shine, Names.atlas, string.format(Names.gloss, frame), Names.slot_fill)
  end
  if bar.shine_rate == nil or math.abs(bar.shine_rate - rate) > Layout.rate_step then
    bar.shine_rate = rate
    set_rate(bar.shine, Names.rate_bar, rate)
  end
  place(bar, bar.shine, x, y, scale_x, scale_y)
  show_layer(bar, bar.shine)
end

-- Draws a bar of `look` filled to `rate` with its fill layer at (x, y) and scale (scale_x, scale_y), its tag `tag_gap`
-- left of it (nil = no tag); `trail` (default `rate`) is the fill of the red part behind it.
local function draw_bar(bar, look, rate, x, y, scale_x, scale_y, tag_gap, glossy, trail)
  trail = trail or rate
  if not layer_ready(bar, bar.fill, setup_fill) then
    return
  end
  if look.fill ~= nil and bar.fill_look ~= look then
    bar.fill_look = look
    swap_sprite(bar.fill, Names.atlas, look.fill, Names.slot_fill)
  end
  place(bar, bar.fill, x, y, scale_x, scale_y)
  if bar.rate == nil or math.abs(bar.rate - rate) > Layout.rate_step or math.abs(bar.trail - trail) > Layout.rate_step then
    bar.rate, bar.trail = rate, trail
    set_rate(bar.fill, Names.rate_bar, rate)
    set_rate(bar.fill, Names.rate_trail, trail)
  end
  show_layer(bar, bar.fill)
  if tag_gap ~= nil then
    draw_tag(bar, look, x, y, scale_x, scale_y, tag_gap)
  else
    hide_layer(bar, bar.tag)
  end
  draw_shine(bar, rate, x, y, scale_x, scale_y, glossy)
end

-- Draws the sprint segment in front of the PE fill: `sprint` is its share of the fill, nil hides it.
local function draw_sprint(bar, sprint, winded, x, y, scale_x, scale_y)
  if sprint == nil or sprint < Layout.sprint_min then
    hide_layer(bar, bar.sprint)
    return
  end
  if not layer_ready(bar, bar.sprint, setup_frame_only) then
    return
  end
  local sprite = winded and SprintSprites.winded or SprintSprites.fresh
  if bar.sprint_sprite ~= sprite then
    bar.sprint_sprite = sprite
    swap_sprite(bar.sprint, Names.atlas, sprite, Names.slot_frame)
  end
  local segment_x = Frame.fill_width * sprint * scale_x / Frame.width
  local segment_y = Frame.fill_height * scale_y / Frame.height
  local dx, dy = to_position(Frame.fill_x * scale_x - Frame.left * segment_x, Frame.fill_y * scale_y - Frame.top * segment_y)
  place(bar, bar.sprint, x + dx, y + dy, segment_x, segment_y)
  show_layer(bar, bar.sprint)
end

-- Hides every layer of a bar.
local function hide_bar(bar)
  bar.shine_time = 0
  hide_layer(bar, bar.shine)
  hide_layer(bar, bar.tag)
  hide_layer(bar, bar.fill)
  if bar.sprint ~= nil then
    hide_layer(bar, bar.sprint)
  end
end

-- The width of the resource icon column left of the bubble bars: the widest look's tag at the thin bar's visible height.
local icon_column = nil
local function tag_column()
  if icon_column == nil then
    local height = Frame.visible_height * Thin.height / Frame.height
    icon_column = 0
    for _, look in pairs(Looks) do
      icon_column = math.max(icon_column, look.tag_aspect * height)
    end
  end
  return icon_column
end

-- Returns the fill layer position and scale of the thin bar in stack slot `slot` (0 = right under the bubble): the
-- block of icon column, tag gap and bar frame is centred under the bubble.
local function bar_position(slot)
  local scale_x, scale_y = Thin.width / Frame.width, Thin.height / Frame.height
  local below = Layout.face_radius * Bubble.scale + Layout.gap + Thin.height / 2
  local dx, dy = to_position((tag_column() + Layout.tag_gap) / 2, -below - slot * Thin.stack_pitch)
  local centre_x, centre_y = to_position(Frame.centre_x * scale_x, Frame.centre_y * scale_y)
  return Bubble.x + dx - centre_x, Bubble.y + dy - centre_y, scale_x, scale_y
end

-- The scripts' menu feeds (docs/framework/menu-event.md «Menu feeds»): the PE bars of the pitch players
-- (stamina_points.lua, in the steps this bar is drawn in) and the pools that run (spirit_pools.lua). The bars are drawn
-- from the last delivery; nothing is asked each frame.
local Fed = { listened = false, stamina = {}, pools = {}, duel = {} }
local FEED_STAMINA, FEED_POOLS = "VictoryRoadDeluxe.points_stamina_bars", "VictoryRoadDeluxe.points_pools"
-- The HUD parts the points script runs this match (Scripts/spirit_pools.lua PARTS_FEED): PEG, SP, PE on (1 / 0),
-- then layers.
local FEED_PARTS = "VictoryRoadDeluxe.points_hud_parts"
-- The facing bars of an aura duel (Rust, aura_duel.rs BARS_FEED): user fill, user trail, rival fill, rival trail.
local FEED_DUEL = "VRFW.aura_duel.bars"

local function heard_stamina(...)
  local stamina, list = {}, { ... }
  for i = 1, #list - 4, 5 do
    stamina[list[i]] = { share = list[i + 1], multiplier = list[i + 2], sprint = list[i + 3], winded = list[i + 4] == 1 }
  end
  Fed.stamina = stamina
end

local function heard_parts(_, _, stamina)
  Parts.stamina = stamina == 1
end

local function heard_duel(...)
  Fed.duel = { ... }
end

local function heard_pools(...)
  local pools, list = {}, { ... }
  for i = 1, #list - 2, 3 do pools[list[i]] = { share = list[i + 1], totem = list[i + 2] == 1 } end
  Fed.pools = pools
end

-- Subscribes this VM to the feeds once (a refusal is logged: no feed, no bars; no parts feed, no PE part).
local function listen()
  Fed.listened = true
  local feeds = { { FEED_STAMINA, ".stamina", heard_stamina }, { FEED_POOLS, ".pools", heard_pools }, { FEED_DUEL, ".duel", heard_duel },
    { FEED_PARTS, ".parts", heard_parts } }
  for _, f in ipairs(feeds) do
    if not VRFW.menu_event.listen(f[1], Names.log_tag .. f[2], f[3]) then
      log = log or VRFW.logger.new(Names.log_tag)
      log.once("no_feed" .. f[2], "no menu feed reaches this menu: no " .. f[2]:sub(2) .. " bar")
    end
  end
end

-- Returns whether the PE part is on, from the parts feed (false until its delivery of the match).
local function stamina_part_on()
  if not Fed.listened then
    listen()
  end
  return Parts.stamina
end

-- Returns the PE fill share, whether it shines, the sprint share (nil = none) and whether the player is winded.
local function stamina_of(handle)
  local s = Fed.stamina[handle]
  if s == nil then
    return nil
  end
  local sprint = s.sprint >= 0 and math.min(s.sprint, 1) or nil
  return s.share, s.multiplier > Layout.shine_multiplier, sprint, s.winded
end

-- Returns the fill share and look of the keshin, armour or totem the player has out, or nil when none is out.
local function spirit_of(handle)
  local p = Fed.pools[handle]
  if p == nil then
    return nil
  end
  return p.share, p.totem and Looks.sp or Looks.peg
end

-- The face bubble as the game opens and closes it (FollowCarrier, made at the first draw: this file loads at the include
-- call, before VRFW.host): the match HUD's hide for a cut-in or a scene closes it, and the bars stay away until the game
-- opens it again.
local balloon_carrier = nil

-- Returns whether the controlled player's face bubble is on screen this frame.
local function bubble_visible()
  local balloon = Id[Names.balloon]
  balloon_carrier = balloon_carrier or FollowCarrier(Names.log_tag, balloon)
  return Bubble.shown and Bubble.x ~= nil and Bubble.handle ~= 0 and balloon_carrier.up(0)
    and VRFW.host.layers.open(balloon) == true
    and VRFW.host.menu_command(Cmd.IS_LAYER_VISIBLE, balloon, 0) == true
end

-- Returns the fill layer position and scale of a facing duel bar whose centre is `offset_x` from the screen centre.
local function duel_bar_position(offset_x)
  local scale_x, scale_y = Duel.bar_width / Frame.width, Duel.bar_height / Frame.height
  local dx, dy = to_position(offset_x, Duel.y)
  local centre_x, centre_y = to_position(Frame.centre_x * scale_x, Frame.centre_y * scale_y)
  return dx - centre_x, dy - centre_y, scale_x, scale_y
end

-- Returns the facing PEG bars of an aura duel: (user fill, user trail, rival fill, rival trail), or nil when none is up.
local function duel_pools()
  local user, user_trail, rival, rival_trail = Fed.duel[1], Fed.duel[2], Fed.duel[3], Fed.duel[4]
  if type(user) ~= "number" or type(rival) ~= "number" then
    return nil
  end
  return share(user, 1), share(user_trail or user, 1), share(rival, 1), share(rival_trail or rival, 1)
end

-- Draws the two facing PEG bars while an aura duel is played (left: the user's side, right: the rival's), like
-- Chrono Stone's keshin duel bar: the red part is what the duel took.
local function draw_duel()
  local user, user_trail, rival, rival_trail = duel_pools()
  if user == nil then
    hide_bar(Bars.duel_user)
    hide_bar(Bars.duel_rival)
    return
  end
  local half = (Duel.gap + Duel.bar_width) / 2
  local x, y, scale_x, scale_y = duel_bar_position(-half)
  draw_bar(Bars.duel_user, Looks.peg, user, x, y, scale_x, scale_y, Duel.tag_gap, false, user_trail)
  x, y, scale_x, scale_y = duel_bar_position(half)
  draw_bar(Bars.duel_rival, Looks.peg, rival, x, y, scale_x, scale_y, Duel.tag_gap, false, rival_trail)
end

-- Draws the bars of the pools the controlled player has in use, thin as the aura buff row's, stacked under his face
-- bubble, each with its resource icon (PE, PEG or SP tag) on its left; only the PE bar sweeps its gloss, while its drain
-- multiplier is up.
local function draw()
  if not Fed.listened then
    listen()
  end
  draw_duel()
  local stamina_rate, stamina_glossy, sprint, winded, spirit_rate, spirit_look
  if bubble_visible() then
    stamina_rate, stamina_glossy, sprint, winded = stamina_of(Bubble.handle)
    spirit_rate, spirit_look = spirit_of(Bubble.handle)
  end
  local slot = 0
  if stamina_rate ~= nil then
    local x, y, scale_x, scale_y = bar_position(slot)
    draw_bar(Bars.pe, Looks.pe, stamina_rate, x, y, scale_x, scale_y, Layout.tag_gap, stamina_glossy)
    draw_sprint(Bars.pe, sprint, winded, x, y, scale_x, scale_y)
    slot = slot + 1
  else
    hide_bar(Bars.pe)
  end
  if spirit_rate ~= nil then
    local x, y, scale_x, scale_y = bar_position(slot)
    draw_bar(Bars.spirit, spirit_look, spirit_rate, x, y, scale_x, scale_y, Layout.tag_gap, false)
  else
    hide_bar(Bars.spirit)
  end
end

-- Returns the bubble centre moved toward the player by the length its scaled pointer lost.
local function face_position(x, y)
  local dx, dy = x - Bubble.player_x, y - Bubble.player_y
  local distance = math.sqrt(dx * dx + dy * dy)
  local lost = to_position(Layout.face_tail * (1 - Bubble.scale), 0)
  if distance <= 0 or lost <= 0 or lost >= distance then
    return x, y
  end
  local kept = (distance - lost) / distance
  return Bubble.player_x + dx * kept, Bubble.player_y + dy * kept
end

-- Records the bubble position the retail update sets, moved for the smaller bubble while the PE part is on.
local function watch_position(next_command, command, layer, x, y, ...)
  if layer == Id[Names.balloon] and type(x) == "number" and type(y) == "number" then
    if Bubble.on_screen and Bubble.scale ~= 1 then
      x, y = face_position(x, y)
    end
    Bubble.x, Bubble.y = x, y
  end
  return next_command(command, layer, x, y, ...)
end

-- Records whether the retail update shows the bubble.
local function watch_visible(next_command, command, layer, instance, visible, ...)
  if layer == Id[Names.balloon] then
    Bubble.shown = visible == true
  end
  return next_command(command, layer, instance, visible, ...)
end

-- The retail commands the bubble watch listens to, keyed by command id: built at the first call, since VRFW.commands
-- does not exist yet while the include runs.
local bubble_watch
local function bubble_watch_table()
  bubble_watch = bubble_watch or { menu = { [Cmd.SET_LAYER_LOCAL_POS] = watch_position, [Cmd.SET_LAYER_VISIBLE] = watch_visible } }
  return bubble_watch
end

local function control_icon_step(retail_control_icon, handle, on_screen, player_x, player_y)
  Bubble.handle = type(handle) == "number" and handle or 0
  Bubble.shown, Bubble.x, Bubble.y = false, nil, nil
  Bubble.scale = stamina_part_on() and Layout.face_scale or 1
  Bubble.on_screen = on_screen ~= nil and on_screen ~= false and type(player_x) == "number" and type(player_y) == "number"
  Bubble.player_x, Bubble.player_y = player_x, player_y
  local result = pack(VRFW.host.with_commands(bubble_watch_table(), retail_control_icon, handle, on_screen, player_x, player_y))
  if Bubble.shown and Bubble.scale ~= 1 then
    VRFW.host.menu_command(Cmd.SET_LAYER_LOCAL_SCALE, Id[Names.balloon], Bubble.scale, Bubble.scale, 1, 0)
  end
  return unpack(result, 1, result.n)
end

-- The team dash ring is replaced by the PE bar while the PE part is on: kept hidden by the framework's KeepLayerHidden
-- (every show request, open and set-up of the ring), made at the first update and hidden once then.
local dash_ring_keeper = nil
local function dash_meter_step(retail_dash_meter, ...)
  if not stamina_part_on() then
    return retail_dash_meter(...)
  end
  if dash_ring_keeper == nil then
    dash_ring_keeper = KeepLayerHidden(Names.log_tag .. ".dash_ring", Id[Names.dash_ring], { when = stamina_part_on })
    dash_ring_keeper()
  end
end

-- Draws the bars every frame after the retail step; a failure is logged once and the match goes on.
local function post_step(retail_post_step, ...)
  local result = pack(retail_post_step(...))
  local ok, problem = pcall(draw)
  if not ok then
    log = log or VRFW.logger.new(Names.log_tag)
    log.once("draw_failed", "draw failed: " .. tostring(problem))
  end
  return unpack(result, 1, result.n)
end

-- The three retail functions the bars hang on, wrapped once for this graft.
wrap_when_hosted("UpdateScreenOutCtrlCharaIcon", function(retail)
  return function(...)
    return control_icon_step(retail, ...)
  end
end, { id = Names.log_tag .. ".UpdateScreenOutCtrlCharaIcon" })
wrap_when_hosted("UpdateDashRecastMeter", function(retail)
  return function(...)
    return dash_meter_step(retail, ...)
  end
end, { id = Names.log_tag .. ".UpdateDashRecastMeter" })
wrap_when_hosted("PostStep", function(retail)
  return function(...)
    return post_step(retail, ...)
  end
end, { id = Names.log_tag .. ".PostStep" })
