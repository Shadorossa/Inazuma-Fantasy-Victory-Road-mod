-- BasicQOL dock panel (soccer_team_dock_menu): the «Plantilla de equipo» re-laid out. The left panel holds the
-- formation box and the team settings; the crest, team name, kit and player plate share one header bar (or the kit
-- sits under the panel when the screen has no header); the attack / defense block sits under the goalkeeper; a mod's
-- dock button and the team editor's icons are placed under the synergy buttons; the pad moves over the new layout.
@DOCK_LAYOUT@
local Panel = BasicQOL.dock_panel
local L = Panel.layout

-- Mods add a button to the dock with BasicQOL.add_dock_button(spec) (docs/mods/basicqol.md, «Dock button»):
-- spec.id ("<Mod>.<name>"), spec.layer (the button's layer), optional spec.help (menu_text id of its guide line),
-- spec.column ("panel" = under the panel), spec.mesh ({node, x, y}: its reference mesh), spec.center ({x, y}),
-- spec.extra (layers drawn on it), spec.step(placed) (its own Step), spec.twin (a panel layer whose object the button
-- copies, FORMACIÓN or CONF. DE EQUIPO: the button takes its node places and sits right above it instead of under the
-- synergy buttons; its scale mesh is the twin's box). The dock has two places for a button: above CONF. DE EQUIPO (its
-- twin) and everything else; the first open layer of the list is shown in each.
BasicQOL.dock_buttons = BasicQOL.dock_buttons or {}

--- Adds or replaces (same id) a dock button; answers true, or false when the spec is not valid.
function BasicQOL.add_dock_button(spec)
  if type(spec) ~= "table" or type(spec.id) ~= "string" or type(spec.layer) ~= "number" then
    return false
  end
  for i, e in ipairs(BasicQOL.dock_buttons) do
    if e.id == spec.id then
      BasicQOL.dock_buttons[i] = spec
      return true
    end
  end
  BasicQOL.dock_buttons[#BasicQOL.dock_buttons + 1] = spec
  return true
end

-- The hosted screen this panel hooks.
Panel.STEM = "soccer_team_dock_menu"
-- Layers of the dock.
Panel.TACTICS = @crc:team00_11_p1_tactics_focus@
Panel.FORMATION = @crc:team00_12_formation_style@
Panel.KIT = @crc:team00_13_uniform_icon@
Panel.TEAM_SETTINGS = @crc:team00_14_build_type_icon@
Panel.BUILD_BALLOON = @crc:team00_15_build_type_balloon@
Panel.DOCK_NUMBER = @crc:team01_05_team_dock_no@
Panel.BAR = @crc:team01_04_team_name_bar@
Panel.TEAM_NAME = @crc:team01_04_p1_team_name_frame@
Panel.PLAYER_PLATE = @crc:team01_04_p2_deck_name_frame@
Panel.LIST = @crc:team01_02_list_item@
Panel.CARDS = @crc:team00_01_chara_card_for_soccer@
Panel.COACH = @crc:team00_01_chara_card_for_leader@
Panel.SYNERGY_UPPER = @crc:team00_17_synergy_attachment_button_flag@
Panel.SYNERGY_LOWER = @crc:team00_17_synergy_attachment_button_pillar@
Panel.ICON = @crc:vrfw_team_icon@
-- The node places a twin dock button (spec.twin) copies from its panel layer.
Panel.TWIN_NODES = {[Panel.FORMATION] = L.FORMATION_BOX, [Panel.TEAM_SETTINGS] = L.TEAM_SETTINGS}
-- The places a dock button can take, by the pad element each one is: above CONF. DE EQUIPO, and any other place.
Panel.BUTTON_PLACES = {"button", "button_settings"}
Panel.FRAMES = {@crc:soccer11_02_formation_frame@, @crc:mainmenu04_10_formation_base@}
Panel.GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@
-- The Victory Road screen opens the dock with its own header: the dock keeps the panel layout there.
Panel.VICTORY_ROAD_MENU = @crc:victory_road_top_menu@
-- Layers of the team's identity a team page can lock (VRFW.team_editor.foreign().lock_identity).
Panel.LOCKED_LAYERS = {[@crc:team01_04_team_name_bar@] = true, [@crc:team01_04_p1_team_name_frame@] = true,
  [@crc:team00_13_uniform_icon@] = true, [@crc:home_stadium_dock_button@] = true,
  [@crc:team_ball_dock_button@] = true}
-- The layers the pointer zones switch or measure: only their callbacks lay the zones again. Other layers of the dock open
-- every frame (the team parameter guide closes and opens each frame with no setup: owner log 2026-12-05, ~40,000 opens
-- in 10 minutes), and each open laid every zone again (IS_OPEN_LAYER, IS_MENU_LAYER_ACTIVE, GET_MESH_GLOBAL_POSITION,
-- POINTER_POSITION: about 700,000 commands in that log).
Panel.ZONE_LAYERS = {[Panel.BAR] = true, [Panel.TEAM_NAME] = true, [Panel.KIT] = true, [Panel.FORMATION] = true,
  [Panel.TEAM_SETTINGS] = true}
for layer in pairs(Panel.LOCKED_LAYERS) do
  Panel.ZONE_LAYERS[layer] = true
end
-- Nodes.
Panel.GUIDE_TEXT = @crc:_text_guide01@
Panel.BUILD_TEXT = @crc:_text_build01@
Panel.CURSOR = @crc:cursor@
Panel.BASE = @crc:_pos_base01@
Panel.KIT_LOCATOR = @crc:_atc_uniform01@
Panel.KIT_SHADOW = @crc:_icon_uniform_dmy02@
Panel.FREE_TEXT = @crc:_pos_atc_free01@
Panel.TEAM_NAME_BASE = @crc:_base_team01@
Panel.PLAYER_PLATE_BASE = @crc:_base_deck01@
-- Animations.
Panel.ANIME_ACTIVE, Panel.ANIME_FOCUS, Panel.ANIME_BUTTON = @crc:Active@, @crc:Focus@, @crc:button@
Panel.SOUND_MOVE = @crc:sy0005@
-- The kit's draw priority in the header bar.
Panel.KIT_PRIORITY = 460
-- Steps a lost focus mark keeps being cleared (the engine redraws it for a few frames: frames, not time). How long a
-- placed button / icon row must stay still before placing stops, and the most a placer may take to reach its places or
-- keep finding nothing to measure before it stops until its next arming, are real seconds ([config.dock_panel]
-- still_seconds, settle_seconds): menus run at any frame rate.
Panel.GHOST_STEPS = 3
-- The smallest measured scale that is believed (global units per layer unit).
Panel.MIN_SCALE = 0.05
-- The search cones of the card finder (retail 37), wider for what has no card straight ahead.
Panel.CARD_CONES = {37, 60, 80}
Panel.LIST_CONE = 5
-- The most team icons (vrfw_team_icon instances).
Panel.ICON_MAX = 3
-- Retail menu commands and arguments whose names are not known: named here by what they do.
Panel.CARD_CURSOR = 945715707        -- the cards' cursor locator
Panel.CARD_GUIDE_TEXT = 104932408    -- menu_text: the retail guide line while a card is focused
Panel.LEVEL_ATLAS = VRFW.crc32(VRFW.atlases.CARD_BASES)       -- the header's team level sprite atlas
Panel.LEVEL_ATLAS_RETAIL = 3197067911
Panel.LIST_RIGHT = 2682339866        -- OnChangeFocus argument of the list's right row
Panel.CARD_DIRECTIONS = {[3483715641] = 1, [49409691] = 2, [1684642248] = 3, [1644353666] = 4}   -- the cards' rows

-- Pad directions as the retail numbers them, and the CMD_FUNCTION rows that carry them.
Panel.DIRECTIONS = {"up", "down", "left", "right"}
Panel.DIRECTION_FUNCTIONS = {
  [@crc:basicqol_dock_pad_up@] = 1, [@crc:basicqol_dock_pad_down@] = 2,
  [@crc:basicqol_dock_pad_left@] = 3, [@crc:basicqol_dock_pad_right@] = 4,
  [@crc:basicqol_dock_button_up@] = 1, [@crc:basicqol_dock_button_down@] = 2,
  [@crc:basicqol_dock_button_left@] = 3, [@crc:basicqol_dock_button_right@] = 4,
  [@crc:vrfw_team_icon_up@] = 1, [@crc:vrfw_team_icon_down@] = 2,
  [@crc:vrfw_team_icon_left@] = 3, [@crc:vrfw_team_icon_right@] = 4,
}

-- Run-time state of this dock.
Panel.mode = nil                 -- "header" or "panel", decided once the plates are known
Panel.mode_due = false           -- the mode is looked for only after the bar, the kit or a team plate opened
Panel.bar_opened = false         -- the team name bar ended opening (OnOpenEndLayer): a plate missing then stays missing
Panel.kit_locators = {}          -- frame -> {x, y}: the kit's frame locator as placed last
Panel.kit_box = nil              -- the kit's drawn box (global): {x, y, half width, half height}
Panel.team_name_right = nil      -- the drawn team name plate's right edge (global)
Panel.attack_defense = {x = 0, y = 0, scale = 1, wait = 0, live = 1, still = 0} -- placing runs while live (armed again by
-- the events that move the field)
-- The dock button of each place, as placed so far.
Panel.buttons = {}
for _, place in ipairs(Panel.BUTTON_PLACES) do
  Panel.buttons[place] = {layer = nil, x = 0, y = 0, wait = 0, placed = false, extra = {}, live = 0, still = 0}
end
Panel.icons = nil
-- The tactic rows' placing: per slot the local offset sent, the retail places measured once per arming.
Panel.tactics = {offsets = {}, retail = nil, wait = 0, live = 0, still = 0}
Panel.busy, Panel.echo, Panel.going = false, false, false
Panel.focus_at = nil
Panel.shift = nil
Panel.ghost = nil
Panel.zone_off = {}
Panel.box_off = {}
Panel.kit = {live = 1, still = 0} -- the header kit's centring runs while live (armed again by the events that move it)
Panel.zones_news = nil           -- the input news (VRFW.input_news) the pointer zones were last laid at
Panel.zones_due = true           -- a zone layer's callback or a mode change since: the zones are laid again
Panel.zoning = false             -- this panel switches a zone now (its own write is no retail refresh)
Panel.steps = 0                  -- the dock's Steps so far (the frame clock of the kept measures)
Panel.layout_step = 0            -- the Step of this panel's last position write (a layer or node moved)
-- The layer states and drawn boxes the pointer zones read, kept while the menu's layers (VRFW.host.layers.version) and
-- this panel's layout are unchanged: measured once, not on every frame with input news (owner census 2026-12-03:
-- IS_MENU_LAYER_ACTIVE and GET_MESH_GLOBAL_POSITION ~170-190 a second from the zones, 340:322 / 340:327).
Panel.kept = {version = nil, since = 0, live = {}, boxes = {}}
-- Steps between a position write and the first read of the screen position it gives (the read lags the write).
Panel.MEASURE_LAG_STEPS = 2

local function log(...)
  Panel.logger = Panel.logger or VRFW.logger.new("BasicQOL dock panel:")
  Panel.logger(...)
end

-- options.toml [config.dock_panel] `key`, real seconds (an error names a missing key); read once.
Panel.seconds_of = {}
function Panel.seconds(key)
  local v = Panel.seconds_of[key]
  if v == nil then
    v = VRFW.host.config("BasicQOL", "dock_panel." .. key, "number")
    Panel.seconds_of[key] = v
  end
  return v
end

-- A started real-time wait of [config.dock_panel] `key` seconds.
local function wait_of(key)
  local w = VRFW.key_repeat.wait_seconds(Panel.seconds(key))
  w:start()
  return w
end

-- A Step a placer measured no move: true once it has stayed still [config.dock_panel] still_seconds (state.still = 0
-- after any move or arming starts it again).
local function still_long_enough(state)
  if state.still == 0 then
    state.still = wait_of("still_seconds")
  end
  return state.still:over()
end

-- Engine calls go through the guarded VRFW.host calls: nil when the call failed.
local menu_command = VRFW.host.menu_command
local menu_query = VRFW.host.menu_command
local engine_query = VRFW.host.command

local function call_global(name, ...)
  local fn = rawget(_ENV, name)
  if type(fn) == "function" then
    return pcall(fn, ...)
  end
  return false
end

-- VRFW.host.layers asks once per frame entry, and again when a layer may have changed (13 callers a frame).
local function is_open(layer, index)
  return VRFW.host.layers.open(layer, index or 0)
end

-- The kept measures (Panel.kept) when they can be kept now: the layer answers are kept (a version), and no layout
-- change of the last MEASURE_LAG_STEPS Steps can still move what a measure reads; nil when every read asks.
local function kept_measures()
  local version = VRFW.host.layers.version()
  if version == nil then
    return nil
  end
  local kept = Panel.kept
  if kept.version ~= version then
    kept.version, kept.since, kept.live, kept.boxes = version, Panel.steps, {}, {}
  end
  if Panel.steps - math.max(kept.since, Panel.layout_step) < Panel.MEASURE_LAG_STEPS then
    return nil
  end
  return kept
end

-- The layer's group is not suspended (CMND_IS_MENU_LAYER_ACTIVE), kept with the layer answers.
local function layer_active(layer)
  local kept = kept_measures()
  local active = kept ~= nil and kept.live[layer] or nil
  if active == nil then
    active = menu_query(@crc:CMND_IS_MENU_LAYER_ACTIVE@, layer) ~= false
    if kept ~= nil then
      kept.live[layer] = active
    end
  end
  return active
end

-- Open, and its layer group not suspended (a child menu or a dock move owns the zones then).
local function is_live(layer)
  return is_open(layer, 0) and layer_active(layer)
end

-- A node's global position; nil when it cannot be measured.
local function global_position(layer, index, node)
  local x, y = menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, layer, index, node)
  if type(x) == "number" and type(y) == "number" then
    return x, y
  end
  return nil
end

-- True when every measured scale is large enough to divide by.
local function scales_ok(...)
  for i = 1, select("#", ...) do
    if math.abs((select(i, ...))) < Panel.MIN_SCALE then
      return false
    end
  end
  return true
end

local function set_guide_text(text)
  menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, Panel.GUIDE_LINE, Panel.GUIDE_TEXT, text, 0)
end

local function show_help(text_id)
  if type(text_id) == "number" then
    local text = VRFW.host.text(text_id)
    if text ~= "" then
      set_guide_text(text)
    end
  end
end

local function play_anime(layer, index, anime, mode)
  menu_command(@crc:CMND_PLAY_ANIME_TYPE@, layer, index, anime, mode, Panel.ANIME_BUTTON)
end

local function set_layer_visible(layer, index, visible)
  menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, index, visible)
end

-- A layer or node of the menu moved: the kept drawn boxes are measured again once the move shows.
local function layout_moved()
  Panel.layout_step = Panel.steps
end

local function set_layer_position(layer, index, x, y)
  layout_moved()
  menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x, y, 0, index)
end

local function set_zone(layer, index, on)
  Panel.zoning = true
  pcall(menu_command, @crc:CMND_SET_MENU_COLLISION_HIT_ALL@, layer, index, on)
  Panel.zoning = false
end

-- A retail refresh switches the zones on again: a zone this panel keeps off goes off again right after it (until
-- 2026-11-29 every zone was re-sent every 30 Steps).
VRFW.host.hook_command(@crc:CMND_SET_MENU_COLLISION_HIT_ALL@, function(nxt, id, layer, index, on, ...)
  local r = table.pack(nxt(id, layer, index, on, ...))
  if not Panel.zoning and on == true and (index == nil or index == 0)
      and (Panel.zone_off[layer] == true or Panel.box_off[layer] == true) then
    set_zone(layer, 0, false)
  end
  return table.unpack(r, 1, r.n)
end, "BasicQOL.dock_panel", {menu = true})

-- True when the pointer zones must be laid again: input news (the pointer moved, a key, a menu change) or a layer
-- callback since the last time; a quiet frame asks nothing.
local function zones_due()
  local lib = VRFW.input_news
  local news = lib ~= nil and lib.version() or nil
  if news ~= nil and news == Panel.zones_news and not Panel.zones_due then
    return false
  end
  Panel.zones_news, Panel.zones_due = news, false
  return true
end

local function is_focus_active(layer)
  return menu_query(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, layer) == true
end

local function focused_index(layer)
  local index = menu_query(VRFW.commands.FOCUS_INDEX, layer)
  return type(index) == "number" and index or 0
end

local function instance_count(layer)
  local count = menu_query(@crc:CMND_GET_CREATE_LAYER_NUM@, layer)
  return type(count) == "number" and count or 1
end

-- The dock opener's team editor spec (VRFW.team_editor.foreign()); nil when none.
local function foreign_spec()
  local editor = VRFW.team_editor
  if type(editor) == "table" and type(editor.foreign) == "function" then
    return editor.foreign()
  end
  return nil
end

-- True when the dock's opener locks the team's identity (a team page).
function Panel.locked()
  if Panel.lock == nil then
    local spec = foreign_spec()
    Panel.lock = type(spec) == "table" and spec.tab == true and spec.lock_identity == true
  end
  return Panel.lock
end

------------------------------------------------------------------ layout

local function place_nodes(layer, index, rows)
  layout_moved()
  for _, row in ipairs(rows) do
    menu_command(VRFW.commands.NODE_POSITION, layer, index, row[1], 0, row[2])
    menu_command(VRFW.commands.NODE_POSITION, layer, index, row[1], 1, row[3])
    if row[4] ~= nil then
      menu_command(VRFW.commands.NODE_SIZE, layer, index, row[1], row[4], row[5])
    end
  end
end

local function hide_team_settings_text()
  menu_command(@crc:CMND_SET_MENU_TEXT_VISIBLE@, Panel.TEAM_SETTINGS, Panel.BUILD_TEXT, false, 0)
  menu_command(VRFW.commands.NODE_VISIBLE, Panel.TEAM_SETTINGS, Panel.BUILD_TEXT, false, 0)
end

-- A pitch frame's locator rows; with the icon column the boxes at the panel's bottom hang higher.
local function frame_rows(frame)
  if not Panel.read_icons().column then
    return L.FRAME[frame]
  end
  local rows = {}
  for i, row in ipairs(L.FRAME[frame]) do
    local raised = row[1] ~= Panel.KIT_LOCATOR and L.TEAM_ICON_COLUMN.rise or 0
    rows[i] = {row[1], row[2], row[3] + raised}
  end
  return rows
end

-- The kit's frame locator as placed last (starts at its layout place).
local function kit_locator(frame)
  if Panel.kit_locators[frame] == nil then
    for _, row in ipairs(L.FRAME[frame]) do
      if row[1] == Panel.KIT_LOCATOR then
        Panel.kit_locators[frame] = {row[2], row[3]}
      end
    end
  end
  return Panel.kit_locators[frame]
end

local function set_kit_locator(frame, at)
  layout_moved()
  menu_command(VRFW.commands.NODE_POSITION, frame, 0, Panel.KIT_LOCATOR, 0, at[1])
  menu_command(VRFW.commands.NODE_POSITION, frame, 0, Panel.KIT_LOCATOR, 1, at[2])
end

-- Panel mode: the kit under the panel, aside when the team icons replace the list.
local function kit_under_panel(frame)
  local at = L.KIT_UNDER_PANEL[frame]
  if at == nil then
    return nil
  end
  local icons = Panel.read_icons()
  if icons.count > 0 and icons.hide_list then
    return {at[1] + L.KIT_ASIDE_DX, at[2]}
  end
  return at
end

local function kit_place(frame)
  if Panel.mode == "header" then
    return kit_locator(frame)
  end
  return kit_under_panel(frame)
end

local function apply_header(layer, mode)
  local header = mode == "header"
  if layer == Panel.KIT then
    if header then
      place_nodes(layer, 0, L.KIT_ICON)
      menu_command(@crc:CMND_SET_DRAW_PRIORITY@, layer, 0, Panel.KIT_PRIORITY)
    else
      place_nodes(layer, 0, L.KIT_RETAIL)
    end
    for _, node in ipairs(L.KIT_HIDDEN_NODES) do
      menu_command(VRFW.commands.NODE_VISIBLE, layer, node, not header, 0)
    end
    menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, Panel.KIT_SHADOW, not header, 0)
  elseif layer == Panel.BAR then
    local H = L.HEADER
    if header then
      place_nodes(layer, 0, L.HEADER_BAR)
      menu_command(VRFW.commands.SET_SPRITE, layer, Panel.LEVEL_ATLAS, H.level_sprite, H.level_slot, 0, 0)
      menu_command(@crc:CMND_SET_PRIM_COLOR@, layer, 0, H.level_mesh, H.level_rgb[1], H.level_rgb[2], H.level_rgb[3])
      menu_command(@crc:CMND_SET_PRIM_ALPHA@, layer, 0, H.level_mesh, 1)
    else
      place_nodes(layer, 0, L.HEADER_BAR_RETAIL)
      menu_command(VRFW.commands.SET_SPRITE, layer, Panel.LEVEL_ATLAS_RETAIL, H.level_slot, H.level_slot, 0, 0)
      -- The retail label carries its own blue.
      menu_command(@crc:CMND_SET_PRIM_COLOR@, layer, 0, H.level_mesh, 1, 1, 1)
    end
  elseif layer == Panel.TEAM_NAME then
    place_nodes(layer, 0, header and L.TEAM_NAME or L.TEAM_NAME_RETAIL)
  end
end

local function send_attack_defense()
  local state = Panel.attack_defense
  menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, L.ATTACK_DEFENSE.layer, state.scale, state.scale, 1, 0)
  set_layer_position(L.ATTACK_DEFENSE.layer, 0, state.x, state.y)
  Panel.keys_dirty = true
end

-- Whether a layer instance moves the goalkeeper the attack / defense block hangs from: a pitch frame, or the keeper's
-- card on a frame that has no keeper locator.
local function moves_attack_defense(layer, index)
  for _, spec in ipairs(L.ATTACK_DEFENSE.frames) do
    if layer == spec.frame then
      return true
    end
    for _, card in ipairs(spec.keeper_cards or {}) do
      if layer == card and (index or 0) == spec.keeper_index then
        return true
      end
    end
  end
  return false
end

-- The first open pitch frame's spec (ATTACK_DEFENSE.frames); nil when no pitch is drawn.
local function attack_defense_frame()
  for _, spec in ipairs(L.ATTACK_DEFENSE.frames) do
    if is_open(spec.frame, 0) then
      return spec
    end
  end
  return nil
end

-- The goalkeeper point of a frame spec (global): its keeper locator, else the bottom centre of the keeper's card as
-- drawn (origin at the card's centre, touch box top as far above it as its bottom is below); nil when not drawn.
local function goalkeeper_point(spec)
  if spec.goalkeeper ~= nil then
    return global_position(spec.frame, 0, spec.goalkeeper)
  end
  for _, card in ipairs(spec.keeper_cards) do
    if is_open(card, spec.keeper_index) then
      local x, y = global_position(card, spec.keeper_index, Panel.BASE)
      local _, top = global_position(card, spec.keeper_index, spec.keeper_top)
      if x ~= nil and top ~= nil then
        return x, 2 * y - top
      end
    end
  end
  return nil
end

-- The dock button spec of `layer`; nil when the layer is no dock button.
local function button_spec(layer)
  for _, spec in ipairs(BasicQOL.dock_buttons) do
    if type(spec) == "table" and spec.layer == layer then
      return spec
    end
  end
  return nil
end

-- The place (Panel.BUTTON_PLACES) a dock button spec takes.
local function button_place(spec)
  return spec.twin == Panel.TEAM_SETTINGS and "button_settings" or "button"
end

local function apply_layer(layer, index)
  index = index or 0
  local twin = button_spec(layer)
  if twin ~= nil then
    -- A dock button is a layer the retail dock does not know, so its setup never turns the button's cursor locator off
    -- as it does for its own layers: left on, it holds the menu cursor and the pointer never follows the cards.
    menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, index, Panel.CURSOR, false)
  end
  if twin ~= nil and twin.twin ~= nil and Panel.TWIN_NODES[twin.twin] ~= nil then
    place_nodes(layer, 0, Panel.TWIN_NODES[twin.twin])
  end
  if Panel.ZONE_LAYERS[layer] then
    Panel.zones_due = true
  end
  if layer == L.ATTACK_DEFENSE.layer or moves_attack_defense(layer, index)
    or (layer == Panel.FORMATION and Panel.read_icons().column) then
    Panel.attack_defense.live, Panel.attack_defense.still = 1, 0
  end
  if layer == Panel.KIT or layer == Panel.BAR or layer == Panel.TEAM_NAME or layer == Panel.PLAYER_PLATE then
    Panel.kit.live, Panel.kit.still = 1, 0
  end
  if L.FRAME[layer] ~= nil then
    if index == 0 then
      place_nodes(layer, 0, frame_rows(layer))
      local at = kit_place(layer)
      if at ~= nil then
        set_kit_locator(layer, at)
      end
    end
  elseif layer == L.TACTIC_ROWS.base or layer == L.TACTIC_ROWS.plate or layer == L.TACTIC_ROWS.focus then
    Panel.arm_tactics(layer == L.TACTIC_ROWS.base)
  elseif layer == Panel.FORMATION then
    place_nodes(layer, 0, L.FORMATION_BOX)
  elseif layer == Panel.TEAM_SETTINGS then
    place_nodes(layer, 0, L.TEAM_SETTINGS)
    local icon = L.TEAM_SETTINGS.icon
    VRFW.archetype.move_icons(layer, icon[2], icon[3], icon[4])
    hide_team_settings_text()
  elseif layer == Panel.KIT or layer == Panel.BAR or layer == Panel.TEAM_NAME then
    if Panel.mode ~= nil then
      apply_header(layer, Panel.mode)
    end
  elseif layer == L.ATTACK_DEFENSE.layer then
    local state = Panel.attack_defense
    if state.x ~= 0 or state.y ~= 0 or state.scale ~= 1 then
      send_attack_defense()
    end
  elseif layer == Panel.DOCK_NUMBER then
    place_nodes(layer, 0, L.DOCK_NUMBER)
  end
end

local function set_mode(mode, why)
  Panel.mode = mode
  Panel.zones_due = true
  Panel.kit.live, Panel.kit.still = 1, 0
  Panel.attack_defense.live, Panel.attack_defense.still = 1, 0
  log("layout", mode, "(" .. why .. ")")
  for _, layer in ipairs({Panel.BAR, Panel.TEAM_NAME, Panel.KIT}) do
    if is_open(layer, 0) then
      apply_header(layer, mode)
    end
  end
  for _, frame in ipairs(Panel.FRAMES) do
    local at = is_open(frame, 0) and kit_place(frame) or nil
    if at ~= nil then
      set_kit_locator(frame, at)
    end
  end
end

-- A plate is there once its layer is open and not hidden.
local function plate_shown(layer)
  return is_open(layer, 0) and menu_query(@crc:CMND_IS_LAYER_VISIBLE@, layer, 0) ~= false
end

-- A Step a live placer found nothing to measure: once it found nothing for [config.dock_panel] settle_seconds in a row
-- it stops until its next arming (a layer that never draws must not be asked for every Step), logged.
local function missed(state)
  if state.misses == nil or state.misses == 0 then
    state.misses = wait_of("settle_seconds")
  end
  if state.misses:over() then
    state.live, state.misses = 0, 0
    log("a placer found nothing to measure for", Panel.seconds("settle_seconds"), "s: stopped until its next arming")
  end
end

-- Header mode when the screen shows both team plates; panel mode on the Victory Road screen, when the opener hides the
-- team name bar, or when a plate is still missing once the bar ended opening. Asked only after an open callback of the
-- bar, the kit or a plate, or the bar's open end: no game call on the Steps between.
local function decide_mode()
  if Panel.mode ~= nil or not Panel.mode_due then
    return
  end
  if not is_open(Panel.BAR, 0) or not is_open(Panel.KIT, 0) then
    Panel.mode_due = false
    return
  end
  if rawget(_ENV, "g_parentMenuId") == Panel.VICTORY_ROAD_MENU then
    set_mode("panel", "opened from the Victory Road")
    return
  end
  local spec = foreign_spec()
  if type(spec) == "table" and spec.header == false then
    set_mode("panel", "the team editor's host hides the team name bar")
    return
  end
  if plate_shown(Panel.TEAM_NAME) and plate_shown(Panel.PLAYER_PLATE) then
    set_mode("header", "both team plates shown")
    return
  end
  if Panel.bar_opened then
    set_mode("panel", "a team plate is missing once the team name bar ended opening")
    return
  end
  Panel.mode_due = false
end

-- Header mode: the kit centred between the team name and the player plate as drawn (the plates' sizes vary); also keeps
-- the kit's drawn box and the team name's right edge for the pointer zones.
local function fix_kit_position()
  if Panel.kit.live <= 0 or Panel.mode ~= "header" then
    return
  end
  if not is_open(Panel.BAR, 0) or not is_open(Panel.KIT, 0) then
    Panel.kit.live = 0
    return
  end
  local H = L.HEADER
  local bar_x, bar_y = global_position(Panel.BAR, 0, Panel.BASE)
  local crest_x, crest_y = global_position(Panel.BAR, 0, H.crest)
  local kit_x, kit_y = global_position(Panel.KIT, 0, Panel.BASE)
  local icon_x, icon_y = global_position(Panel.KIT, 0, L.KIT_ICON[1][1])
  if bar_x == nil or crest_x == nil or kit_x == nil or icon_x == nil then
    missed(Panel.kit)
    return
  end
  local bar_kx, bar_ky = (crest_x - bar_x) / H.crest_corner[1], (crest_y - bar_y) / H.crest_corner[2]
  local kit_kx, kit_ky = (icon_x - kit_x) / L.KIT_ICON[1][2], (icon_y - kit_y) / L.KIT_ICON[1][3]
  if not scales_ok(bar_kx, bar_ky, kit_kx, kit_ky) then
    missed(Panel.kit)
    return
  end
  Panel.kit.misses = 0
  local focus = L.KIT_ICON[3]
  Panel.kit_box = {kit_x + H.kit_own_x * kit_kx, kit_y + H.kit_own_y * kit_ky, focus[4] / 2 * math.abs(kit_kx),
    focus[5] / 2 * math.abs(kit_ky)}
  local centre = H.kit_x
  local name_x = global_position(Panel.TEAM_NAME, 0, Panel.TEAM_NAME_BASE)
  local plate_x = global_position(Panel.PLAYER_PLATE, 0, Panel.PLAYER_PLATE_BASE)
  Panel.team_name_right = name_x ~= nil and name_x + L.TEAM_NAME[1][4] * bar_kx or nil
  if name_x ~= nil and plate_x ~= nil then
    local left, right = (name_x - bar_x) / bar_kx + L.TEAM_NAME[1][4], (plate_x - bar_x) / bar_kx
    if right > left and right - left < L.KIT_GAP_MAX then
      centre = (left + right) / 2
    end
  end
  local target_x = bar_x + centre * bar_kx - H.kit_own_x * kit_kx
  local target_y = bar_y + H.kit_y * bar_ky - H.kit_own_y * kit_ky
  local dx, dy = (target_x - kit_x) / kit_kx, (target_y - kit_y) / kit_ky
  if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
    -- centred: once still for still_seconds the joints are not read again until an event moves the plates
    if still_long_enough(Panel.kit) then
      Panel.kit.live = 0
    end
    return
  end
  Panel.kit.still = 0
  for _, frame in ipairs(Panel.FRAMES) do
    local at = is_open(frame, 0) and kit_locator(frame) or nil
    if at ~= nil then
      at[1], at[2] = at[1] + dx, at[2] + dy
      set_kit_locator(frame, at)
    end
  end
end

-- The drawn box of a layout block (global): {left, right, bottom, top}; nil when it cannot be measured.
local function measure_box(layer, rows)
  local base, free = rows[1], nil
  for _, row in ipairs(rows) do
    if row[1] == Panel.FREE_TEXT then
      free = row
    end
  end
  if free == nil or free[2] == base[2] or free[3] == base[3] or not is_open(layer, 0) then
    return nil
  end
  local base_x, base_y = global_position(layer, 0, base[1])
  local free_x, free_y = global_position(layer, 0, free[1])
  if base_x == nil or free_x == nil then
    return nil
  end
  local kx, ky = (free_x - base_x) / (free[2] - base[2]), (free_y - base_y) / (free[3] - base[3])
  if not scales_ok(kx, ky) then
    return nil
  end
  local x1, y1 = base_x + base[4] * kx, base_y - base[5] * ky
  return {math.min(base_x, x1), math.max(base_x, x1), math.min(base_y, y1), math.max(base_y, y1)}
end

-- The attack / defense block under the goalkeeper (under the FORMACIÓN box with the icon column), at the field's scale: one correction, then 2 Steps to let the global
-- positions follow. Once in place for still_seconds the joints are not read again until an event moves the field
-- (until 2026-12-03 six node positions were read every Step of the dock).
local function place_attack_defense()
  local A, state = L.ATTACK_DEFENSE, Panel.attack_defense
  if state.live <= 0 then
    return
  end
  if not is_open(A.layer, 0) then
    state.live = 0
    return
  end
  local spec = attack_defense_frame()
  if spec == nil then
    if state.x ~= 0 or state.y ~= 0 or state.scale ~= 1 then
      state.x, state.y, state.scale = 0, 0, 1
      send_attack_defense()
      Panel.draw_keys()
    end
    state.live = 0
    return
  end
  if state.wait > 0 then
    state.wait = state.wait - 1
    return
  end
  local frame_x, frame_y = global_position(spec.frame, 0, Panel.BASE)
  local field_x, field_y = global_position(spec.frame, 0, spec.field)
  local keeper_x, keeper_y = goalkeeper_point(spec)
  local block_x = global_position(A.layer, 0, Panel.BASE)
  local scale_x, scale_y = global_position(A.layer, 0, A.scale_node)
  local _, number_y = global_position(A.layer, 0, A.number)
  local column = Panel.read_icons().column
  local box = column and measure_box(Panel.FORMATION, L.FORMATION_BOX) or nil
  if (column and box == nil) or frame_x == nil or field_x == nil or keeper_x == nil or block_x == nil or scale_x == nil or number_y == nil then
    missed(state)
    return
  end
  state.misses = 0
  local field_kx, field_ky = (field_x - frame_x) / spec.field_x, (field_y - frame_y) / spec.field_y
  local block_kx, block_ky = (scale_x - block_x) / A.dx / state.scale, (number_y - scale_y) / A.dy / state.scale
  if not scales_ok(field_kx, field_ky, block_kx, block_ky) then
    missed(state)
    return
  end
  local scale = A.scale * field_ky / block_ky
  if scale < A.scale_min or scale > A.scale_max then
    scale = A.scale
  end
  local target_x, target_y = keeper_x + spec.target_x * field_kx, keeper_y + spec.target_y * field_ky
  if box ~= nil then
    target_x, target_y = (box[1] + box[2]) / 2, box[3] + L.TEAM_ICON_COLUMN.attack_defense_dy * field_ky
  end
  local dx, dy = (target_x - scale_x) / block_kx, (target_y - scale_y) / block_ky
  if math.abs(scale - state.scale) < 0.005 and math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
    if Panel.keys_dirty then
      Panel.draw_keys()
    end
    if still_long_enough(state) then
      state.live = 0
    end
    return
  end
  state.still = 0
  if math.abs(scale - state.scale) >= 0.005 then
    state.scale = scale
  else
    state.x, state.y = state.x + dx, state.y + dy
  end
  send_attack_defense()
  state.wait = 2
end

-- A layer instance's screen position; nil when it is not drawn.
local function layer_position(layer, index)
  local x, y = menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, layer, index)
  if type(x) == "number" and type(y) == "number" then
    return x, y
  end
  return nil
end

local function send_tactic_offset(slot, x, y)
  local T = L.TACTIC_ROWS
  Panel.tactics.offsets[slot] = {x, y}
  set_layer_position(T.plate, slot, x, y)
  if is_open(T.focus, slot) then
    set_layer_position(T.focus, slot, x, y)
  end
end

-- Placing the tactic rows starts again (a tactics layer set up or opened). A slot's retail place is measured only while
-- it carries no offset; the opening of the tactics block measures every slot again.
function Panel.arm_tactics(fresh)
  local state = Panel.tactics
  if fresh then
    state.offsets, state.retail = {}, {}
  end
  state.retail = state.retail or {}
  for slot, offset in pairs(state.offsets) do
    send_tactic_offset(slot, offset[1], offset[2])
  end
  state.live, state.still, state.settle, state.wait = 1, 0, wait_of("settle_seconds"), 2
end

-- The slots' places, slot 1 on top: from the measured retail places relative to the tactics block (screen units, y up).
local function tactic_targets(retail)
  local top
  for _, place in pairs(retail) do
    top = (top == nil or place[2] > top) and place[2] or top
  end
  if retail[0] == nil or retail[1] == nil or retail[2] == nil then
    return nil
  end
  return top, retail[1][1], math.abs(retail[0][2] - retail[2][2]) / 2
end

-- Moves the tactic rows to their places: a few Steps after an arming, until every row stays put (or gives up after
-- [config.dock_panel] settle_seconds with one log line).
local function place_tactics()
  local T, state = L.TACTIC_ROWS, Panel.tactics
  if state.live <= 0 then
    return
  end
  if state.wait > 0 then
    state.wait = state.wait - 1
    return
  end
  local base_x, base_y = layer_position(T.base, 0)
  if base_x == nil then
    missed(state)
    return
  end
  for slot = 0, instance_count(T.plate) - 1 do
    local offset = state.offsets[slot]
    if state.retail[slot] == nil and (offset == nil or (offset[1] == 0 and offset[2] == 0)) and is_open(T.plate, slot) then
      local x, y = layer_position(T.plate, slot)
      if x ~= nil then
        state.retail[slot] = {x - base_x, y - base_y}
      end
    end
  end
  local top, column, pitch = tactic_targets(state.retail)
  if top == nil or not scales_ok(pitch) then
    missed(state)
    return
  end
  state.misses = 0
  local k = pitch / T.local_pitch
  local moved = false
  for slot in pairs(state.retail) do
    local x, y = layer_position(T.plate, slot)
    if x ~= nil then
      local dx = (base_x + column - x) / k
      local dy = (base_y + top - slot * pitch - y) / k
      if math.abs(dx) >= 0.5 or math.abs(dy) >= 0.5 then
        local offset = state.offsets[slot] or {0, 0}
        send_tactic_offset(slot, offset[1] + dx, offset[2] + dy)
        moved = true
      end
    end
  end
  if moved then
    state.still, state.wait = 0, 2
    if state.settle:over() then
      state.live = 0
      log("tactic rows: not settled within", Panel.seconds("settle_seconds"), "s")
    end
    return
  end
  if still_long_enough(state) then
    state.live = 0
  end
end

local function is_team_settings_shown()
  if not is_open(Panel.TEAM_SETTINGS, 0) then
    return false
  end
  local ok, visible = call_global("IsVisibleTeamBuildTypeIcon", Panel.TEAM_SETTINGS)
  return not (ok and visible == false)
end

------------------------------------------------------------------ focus

-- Sets the focus to (layer, index) as the retail dock does; OnChangeFocus runs once.
local function set_focus(layer, index)
  Panel.busy, Panel.echo = true, false
  menu_command(VRFW.commands.FOCUS_SET, layer, index, true)
  if focused_index(layer) ~= index then
    menu_command(VRFW.commands.FOCUS_MOVE, layer, index)
  end
  Panel.busy = false
  if not Panel.echo then
    call_global("OnChangeFocus", layer, index)
  end
end

local function play_focus_out(layer, index)
  play_anime(layer, index, Panel.ANIME_ACTIVE, 2)
  play_anime(layer, index, Panel.ANIME_FOCUS, 2)
end

local function unfocus(layer, index)
  Panel.busy = true
  menu_command(VRFW.commands.FOCUS_SET, layer, index, false)
  Panel.busy = false
  play_focus_out(layer, index)
end

-- The engine keeps the focus mark of the layer it left for a few Steps: it is cleared again (the ghost).
local function leave(from, from_index, to)
  if from ~= to then
    unfocus(from, from_index)
    Panel.ghost = {layer = from, index = from_index, steps = Panel.GHOST_STEPS}
  end
end

local function clear_ghost()
  local ghost = Panel.ghost
  if ghost == nil then
    return
  end
  ghost.steps = ghost.steps - 1
  if is_focus_active(ghost.layer) or ghost.steps <= 0 then
    Panel.ghost = nil
  end
  if not is_focus_active(ghost.layer) then
    unfocus(ghost.layer, ghost.index)
  end
end

local function point_cursor(layer, index)
  menu_command(@crc:CMND_SET_CURSOR_LOCATOR@, layer, Panel.CURSOR, index, instance_count(layer))
end

-- (from, from_index) -> (to, to_index) like a retail focus shift row.
local function move_focus(from, from_index, to, to_index)
  Panel.going = true
  call_global("OnFocusLayerShift", from, from_index, to, to_index)
  Panel.going = false
  Panel.focus_at = to
  menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, from, false)
  menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, to, true)
  point_cursor(to, to_index)
  set_focus(to, to_index)
  leave(from, from_index, to)
end

-- One instance of the tactics row to another, as the engine's own step inside a layer.
local function step_tactics(from_index, to_index)
  play_focus_out(Panel.TACTICS, from_index)
  point_cursor(Panel.TACTICS, to_index)
  set_focus(Panel.TACTICS, to_index)
end

-- The card in direction `direction` of (layer, index); nil when none in the cone.
local function card_from(direction, layer, index, cone)
  local ok, card = call_global("CalcMoveFocusLayerIdx", layer, index, direction, cone or Panel.CARD_CONES[1], 0,
    Panel.BASE, Panel.CARDS, nil, Panel.BASE)
  if not ok or card == nil or card == -1 then
    return nil
  end
  return card
end

-- (from, from_index) -> card `card` of `to` (the cards or the coach), as the retail OnFocusLayerShift does.
local function move_to_card(from, from_index, card, to)
  to = to or Panel.CARDS
  for i = 0, instance_count(from) - 1 do
    menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, from, i, Panel.CURSOR, false)
  end
  menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, to, card, Panel.CARD_CURSOR, true)
  Panel.focus_at = to
  menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, from, false)
  menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, to, true)
  point_cursor(to, card)
  call_global("SetIsTeamDockTop", false)
  local from_card = from == Panel.CARDS or from == Panel.COACH
  call_global("UpdateChangeFocusLayer", to, from_card and from_index or card, card, from_card and from or to)
  call_global("SetSelectCharaIdx", card)
  show_help(Panel.CARD_GUIDE_TEXT)
  set_layer_visible(Panel.BUILD_BALLOON, 0, false)
  leave(from, from_index, to)
end

-- Down from the formation box: the card below, else the box keeps the focus.
local function formation_down(at, at_index)
  local card = card_from(2, Panel.FORMATION, 0)
  if card ~= nil then
    move_to_card(at, at_index, card)
    if at ~= Panel.FORMATION then
      unfocus(Panel.FORMATION, 0)
    end
  elseif at ~= Panel.FORMATION then
    move_focus(at, at_index, Panel.FORMATION, 0)
  end
end

-- Right from the team settings: the pitch, else the team settings keep the focus.
local function team_settings_to_pitch(at, at_index)
  local card = card_from(4, Panel.TEAM_SETTINGS, 0)
  if card ~= nil then
    move_to_card(at, at_index, card)
    if at ~= Panel.TEAM_SETTINGS then
      unfocus(Panel.TEAM_SETTINGS, 0)
    end
  elseif at ~= Panel.TEAM_SETTINGS then
    move_focus(at, at_index, Panel.TEAM_SETTINGS, 0)
  end
end

------------------------------------------------------------------ dock button

-- The lower synergy button's global position and the global units per field unit (y, signed).
local function synergy_reference()
  local _, upper_y = global_position(Panel.SYNERGY_UPPER, 0, Panel.BASE)
  local lower_x, lower_y = global_position(Panel.SYNERGY_LOWER, 0, Panel.BASE)
  if upper_y == nil or lower_x == nil then
    return nil
  end
  local k = (lower_y - upper_y) / L.DOCK_BUTTON.step
  if not scales_ok(k) then
    return nil
  end
  return lower_x, lower_y, k
end

-- The shown dock button of `place`: its layer and spec.
function Panel.button_layer(place)
  for _, spec in ipairs(BasicQOL.dock_buttons) do
    if type(spec) == "table" and type(spec.layer) == "number" and button_place(spec) == place and is_open(spec.layer, 0) then
      return spec.layer, spec
    end
  end
  return nil
end

-- The place and the spec of the shown dock button `layer`; nil when the layer is none.
function Panel.button_at(layer)
  local spec = button_spec(layer)
  local place = spec ~= nil and button_place(spec) or nil
  if place == nil or Panel.button_layer(place) ~= layer then
    return nil
  end
  return place, spec
end

local function move_to_button(from, from_index, layer)
  local place, spec = Panel.button_at(layer)
  if place == nil or not Panel.buttons[place].placed or (Panel.locked() and Panel.LOCKED_LAYERS[layer]) then
    return false
  end
  move_focus(from, from_index, layer, 0)
  show_help(spec.help)
  return true
end

-- Steps a layer towards (target_x, target_y) global; answers true when it is there.
local function step_layer_to(layer, index, state, target_x, target_y, kx, ky)
  local x, y = global_position(layer, index, Panel.BASE)
  if x == nil then
    return false
  end
  local dx, dy = (target_x - x) / kx, (target_y - y) / ky
  if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
    return true
  end
  state.x, state.y, state.wait = state.x + dx, state.y + dy, 2
  set_layer_position(layer, index, state.x, state.y)
  return false
end

-- The spec's extra layers follow the placed button; each is hidden until it is on it.
local function place_button_extras(state, button_x, button_y, kx, ky)
  local spec = state.spec
  for _, layer in ipairs(type(spec.extra) == "table" and spec.extra or {}) do
    if type(layer) == "number" and global_position(layer, 0, Panel.BASE) ~= nil then
      local extra = state.extra[layer]
      if extra == nil then
        extra = {x = 0, y = 0, wait = 0, placed = false}
        state.extra[layer] = extra
        set_layer_visible(layer, 0, false)
      end
      if extra.wait > 0 then
        extra.wait = extra.wait - 1
      elseif step_layer_to(layer, 0, extra, button_x, button_y, kx, ky) and not extra.placed then
        extra.placed = true
        set_layer_visible(layer, 0, true)
      end
    end
  end
end

-- Placing restarts on the events that move the field.
function Panel.arm_placing()
  Panel.zones_due = true
  Panel.kit.live, Panel.kit.still = 1, 0
  Panel.attack_defense.live, Panel.attack_defense.still = 1, 0
  for _, state in pairs(Panel.buttons) do
    state.live, state.still = 1, 0
    for _, extra in pairs(state.extra) do
      extra.wait = 0
    end
  end
  local icons = Panel.icons
  if icons ~= nil then
    icons.live, icons.still = 1, 0
    for _, s in pairs(icons.slots) do
      s.wait = 0
    end
  end
end

-- A layer's global units per layout unit, measured on its mesh `mesh` ({node, x, y} from the layer's base); nil when
-- it cannot be measured.
local function layer_scale(layer, mesh)
  local x, y = global_position(layer, 0, Panel.BASE)
  local mesh_x, mesh_y = global_position(layer, 0, mesh.node)
  if x == nil or mesh_x == nil then
    return nil
  end
  local kx, ky = (mesh_x - x) / mesh.x, (mesh_y - y) / mesh.y
  if not scales_ok(kx, ky) then
    return nil
  end
  return kx, ky
end

-- A button's place under the synergy buttons (spec.column, spec.center).
local function synergy_target(spec, kx, ky)
  local ref_x, ref_y, k = synergy_reference()
  if ref_x == nil then
    return nil
  end
  local B = L.DOCK_BUTTON
  local centre = type(spec.center) == "table" and spec.center or {x = 0, y = 0}
  local column = spec.column == "panel" and B.panel_dx or B.dx
  return ref_x + column * math.abs(k) - centre.x * kx, ref_y + B.dy * k - centre.y * ky
end

-- A box row as a scale mesh ({node, x, y} from its layer's base).
local function box_mesh(rows)
  return {node = rows[1][1], x = rows[1][2], y = rows[1][3]}
end

-- A twin button's place: right above its panel layer (spec.twin), at that layer's scale (the button's scale is matched
-- first, then its base goes DOCK_BUTTON.twin_dy layout units above the twin's base).
local function twin_target(state, layer, spec, kx)
  local rows = Panel.TWIN_NODES[spec.twin]
  local twin_x, twin_y = global_position(spec.twin, 0, Panel.BASE)
  local twin_kx, twin_ky = layer_scale(spec.twin, box_mesh(rows))
  if twin_x == nil or twin_kx == nil then
    return nil
  end
  if math.abs(twin_kx / kx - 1) > L.DOCK_BUTTON.twin_scale_slack then
    state.layer_scale = (state.layer_scale or 1) * twin_kx / kx
    menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, state.layer_scale, state.layer_scale, 1, 0)
    state.wait, state.still = 2, 0
    return nil
  end
  return twin_x, twin_y + L.DOCK_BUTTON.twin_dy * twin_ky
end

-- Places the shown dock button of `place` while it is live (armed by its layer's open and by the events that move the field);
-- no game call between armings (owner log 2026-12-06: the shown-layer lookup ran every Step of the idle dock).
local function place_button(place)
  local state = Panel.buttons[place]
  local spec = state.spec
  if spec ~= nil and type(spec.step) == "function" then
    local ok, err = pcall(spec.step, state.placed)
    if not ok and not state.step_failed then
      state.step_failed = true
      log("dock button", spec.id, "step failed:", tostring(err))
    end
  end
  if state.live <= 0 then
    return
  end
  if state.wait > 0 then
    state.wait = state.wait - 1
    return
  end
  local layer
  layer, spec = Panel.button_layer(place)
  if layer == nil then
    state.live, state.spec = 0, nil
    return
  end
  if state.layer ~= layer then
    state = {layer = layer, spec = spec, x = 0, y = 0, wait = 0, placed = false, extra = {}, live = 1, still = 0}
    Panel.buttons[place] = state
    set_layer_visible(layer, 0, false)
  end
  state.spec = spec
  if state.placed and state.scale ~= nil then
    local x, y = global_position(layer, 0, Panel.BASE)
    if x ~= nil then
      place_button_extras(state, x, y, state.scale[1], state.scale[2])
    end
  end
  local B = L.DOCK_BUTTON
  local mesh = type(spec.mesh) == "table" and spec.mesh or {node = B.mesh, x = B.mesh_x, y = B.mesh_y}
  if spec.twin ~= nil and Panel.TWIN_NODES[spec.twin] ~= nil then
    mesh = box_mesh(Panel.TWIN_NODES[spec.twin])
  end
  local kx, ky = layer_scale(layer, mesh)
  if kx == nil then
    missed(state)
    return
  end
  state.scale = {kx, ky}
  local target_x, target_y
  if spec.twin ~= nil and Panel.TWIN_NODES[spec.twin] ~= nil then
    target_x, target_y = twin_target(state, layer, spec, kx)
  else
    target_x, target_y = synergy_target(spec, kx, ky)
  end
  if target_x == nil then
    if state.wait == 0 then
      missed(state)
    end
    return
  end
  state.misses = 0
  if not step_layer_to(layer, 0, state, target_x, target_y, kx, ky) then
    state.still = 0
    return
  end
  if not state.placed then
    state.placed = true
    set_layer_visible(layer, 0, true)
  end
  if still_long_enough(state) then
    state.live = 0
  end
end

------------------------------------------------------------------ team icons

-- The team editor's icons (VRFW.team_editor spec.icons) and whether they replace the list (spec.hide_list).
function Panel.read_icons()
  if Panel.icons == nil then
    local spec = foreign_spec()
    local count = type(spec) == "table" and type(spec.icons) == "table" and #spec.icons or 0
    Panel.icons = {count = math.min(count, Panel.ICON_MAX), hide_list = type(spec) == "table" and spec.hide_list == true,
      column = count > 0 and spec.icons_column == true, live = 1, still = 0, placed = false, slots = {}, frame = nil}
  end
  return Panel.icons
end

-- The pitch frame whose joints the icons hang from; nil = none (the icon layers move themselves).
local function icon_frame()
  local icons = Panel.read_icons()
  if icons.frame == nil then
    icons.frame = false
    for _, frame in ipairs(Panel.FRAMES) do
      if global_position(frame, 0, L.TEAM_ICON_JOINTS[1][1]) ~= nil then
        icons.frame = frame
        break
      end
    end
  end
  return icons.frame or nil
end

local function icons_shown()
  local icons = Panel.read_icons()
  return icons.count > 0 and icons.placed
end

local function icon_help(index)
  local editor = VRFW.team_editor
  if type(editor) == "table" and type(editor.icon_help) == "function" then
    local ok, text = pcall(editor.icon_help, index)
    if ok and type(text) == "string" then
      set_guide_text(text)
    end
  end
end

local function to_icon(from, from_index, index)
  local icons = Panel.read_icons()
  if not icons_shown() then
    return false
  end
  index = math.max(0, math.min(index or 0, icons.count - 1))
  if from == Panel.ICON and from_index ~= index then
    unfocus(Panel.ICON, from_index)
  end
  move_focus(from, from_index, Panel.ICON, index)
  icon_help(index)
  return true
end

-- The focus landed on the hidden list: the first icon takes it, else it goes back where it came from.
local function off_list(at, at_index, from, from_index)
  if to_icon(at, at_index, 0) then
    return
  end
  if from ~= nil and from ~= at then
    move_focus(at, at_index, from, from_index or 0)
  end
end

local function place_icon(icons, index, ref_x, ref_y, k)
  local I = icons.column and L.TEAM_ICON_COLUMN or L.TEAM_ICONS
  local slot = icons.slots[index]
  if slot == nil then
    if not is_open(Panel.ICON, index) then
      return false
    end
    local joint = L.TEAM_ICON_JOINTS[index + 1]
    slot = {x = joint[2], y = joint[3], joint = icon_frame() and joint[1] or nil, wait = 1, placed = false}
    icons.slots[index] = slot
    set_layer_visible(Panel.ICON, index, false)
    menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, Panel.ICON, I.scale, I.scale, 1, index)
  end
  if slot.wait > 0 then
    slot.wait = slot.wait - 1
    return false
  end
  local B = L.DOCK_BUTTON
  local x, y = global_position(Panel.ICON, index, Panel.BASE)
  local mesh_x, mesh_y = global_position(Panel.ICON, index, B.mesh)
  if x == nil or mesh_x == nil then
    return false
  end
  local kx, ky = (mesh_x - x) / B.mesh_x, (mesh_y - y) / B.mesh_y
  if not scales_ok(kx, ky) then
    return false
  end
  local along = (index - (icons.count - 1) / 2) * I.step
  local target_x = ref_x + (I.panel_dx + (icons.column and 0 or along)) * math.abs(k)
  local target_y = ref_y + (I.dy - (icons.column and along or 0)) * k
  local dx, dy = (target_x - x) / kx * I.scale, (target_y - y) / ky * I.scale
  if math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
    if not slot.placed then
      slot.placed = true
      set_layer_visible(Panel.ICON, index, true)
    end
    return true
  end
  slot.wait = 2
  if slot.joint ~= nil then
    slot.x, slot.y = slot.x + (target_x - x) / math.abs(k), slot.y + (target_y - y) / k
    menu_command(VRFW.commands.NODE_POSITION, icon_frame(), 0, slot.joint, 0, slot.x)
    menu_command(VRFW.commands.NODE_POSITION, icon_frame(), 0, slot.joint, 1, slot.y)
  else
    slot.x, slot.y = slot.x + dx, slot.y + dy
    set_layer_position(Panel.ICON, index, slot.x, slot.y)
  end
  return false
end

local function place_icons()
  local icons = Panel.read_icons()
  if icons.count == 0 or icons.live <= 0 then
    return
  end
  local ref_x, ref_y, k = synergy_reference()
  if ref_x == nil then
    missed(icons)
    return
  end
  icons.misses = 0
  local all = true
  for i = 0, icons.count - 1 do
    all = place_icon(icons, i, ref_x, ref_y, k) and all
  end
  if not all then
    icons.still = 0
    return
  end
  if still_long_enough(icons) then
    icons.live = 0
  end
  if not icons.placed then
    icons.placed = true
    if icons.hide_list and is_focus_active(Panel.LIST) then
      to_icon(Panel.LIST, focused_index(Panel.LIST), 0)
    end
  end
end

------------------------------------------------------------------ pointer zones

local function switch_zone(layer, off)
  if (Panel.zone_off[layer] == true) == off then
    return
  end
  Panel.zone_off[layer] = off
  set_zone(layer, 0, not off)
end

-- The header's pointer zones follow what is drawn: the crest, the narrower team name and the kit in the bar.
local function header_zones()
  if not Panel.zones_now then
    return
  end
  if Panel.locked() then
    for layer in pairs(Panel.LOCKED_LAYERS) do
      if is_live(layer) then
        switch_zone(layer, true)
      end
    end
    return
  end
  local header = Panel.mode == "header"
  if is_live(Panel.BAR) then
    switch_zone(Panel.BAR, not header)
  end
  if not header then
    return
  end
  local x, y = VRFW.screen_space.pointer()
  if x == nil then
    return
  end
  local box = Panel.kit_box
  local on_kit = box ~= nil and math.abs(x - box[1]) <= box[3] and math.abs(-y - box[2]) <= box[4]
  if is_live(Panel.TEAM_NAME) then
    local right_of_name = Panel.team_name_right ~= nil and x > Panel.team_name_right
    switch_zone(Panel.TEAM_NAME, on_kit or right_of_name)
  end
  if box ~= nil and is_live(Panel.KIT) then
    switch_zone(Panel.KIT, not on_kit)
  end
end

-- measure_box, kept while the layers and the layout stay (a box not measurable yet is asked again).
local function drawn_box(layer, rows)
  local kept = kept_measures()
  local box = kept ~= nil and kept.boxes[layer] or nil
  if box == nil then
    box = measure_box(layer, rows)
    if kept ~= nil and box ~= nil then
      kept.boxes[layer] = box
    end
  end
  return box
end

-- Whether the pointer is on the drawn box of each of `boxes` ({layer, node rows}): layer -> on; nil when one cannot be
-- measured.
local function pointer_on(boxes)
  local x, y = VRFW.screen_space.pointer()
  if x == nil then
    return nil
  end
  local on = {}
  for _, entry in ipairs(boxes) do
    local box = drawn_box(entry[1], entry[2])
    if box == nil then
      return nil
    end
    on[entry[1]] = x >= box[1] and x <= box[2] and -y >= box[3] and -y <= box[4]
  end
  return on
end

Panel.BOTTOM_BOXES = {{Panel.FORMATION, L.FORMATION_BOX}, {Panel.TEAM_SETTINGS, L.TEAM_SETTINGS}}

-- The two dock buttons side by side, as boxes; nil unless both are placed.
local function button_boxes()
  local boxes = {}
  for i, place in ipairs(Panel.BUTTON_PLACES) do
    local layer, spec = Panel.button_layer(place)
    local rows = spec ~= nil and Panel.TWIN_NODES[spec.twin] or nil
    if rows == nil or not Panel.buttons[place].placed then
      return nil
    end
    boxes[i] = {layer, rows}
  end
  return boxes
end

-- Turns the zone of each of `boxes` on only under its drawn box (`shared` false: every zone on again).
local function guard_boxes(boxes, shared)
  local on = shared and pointer_on(boxes) or nil
  for _, entry in ipairs(boxes) do
    local layer = entry[1]
    local now, was = on ~= nil and not on[layer], Panel.box_off[layer] == true
    -- A zone this guard did not switch off is never touched.
    if now or was then
      Panel.box_off[layer] = now
      set_zone(layer, 0, not now)
    end
  end
end

-- The retail hit zones of two boxes side by side overlap after the re-layout: FORMACIÓN and CONF. DE EQUIPO, and the two
-- dock buttons that copy them. A locked button's zone stays off (header_zones).
local function box_guard()
  if not Panel.zones_now or not layer_active(Panel.FORMATION) then
    return
  end
  guard_boxes(Panel.BOTTOM_BOXES, is_team_settings_shown())
  local buttons = not Panel.locked() and button_boxes() or nil
  if buttons ~= nil then
    guard_boxes(buttons, true)
  end
end

local function pointer_on_box(layer)
  local on = pointer_on(Panel.BOTTOM_BOXES)
  return on ~= nil and on[layer]
end

------------------------------------------------------------------ pad

-- Where each element's pad direction goes: the first target there is (or the nearest, for the cards).
Panel.PAD_MAP = {
  list = {right = {"crest_from_cell", "coach", "tactic_top", "card"}},
  -- the icons as a column (spec.icons_column)
  icon_column = {right = {"tactic_beside_icon", "card"}, up = {"icon_before", "coach"},
    down = {"icon_after", "button", "formation"}},
  coach = {left = {"column_top", "list"}, right = {"flag", "pillar", "card"}, up = {"crest", "name"},
    down = {"tactic_top", "icon_first", "button", "formation"}},
  flag = {left = {"coach", "list"}, right = {"card"}, up = {"name", "crest"},
    down = {"pillar", "tactic_top", "icon_first", "button", "formation"}},
  pillar = {left = {"coach", "list"}, right = {"card"}, up = {"flag", "name", "crest"},
    down = {"tactic_top", "icon_first", "button", "formation"}},
  tactic = {left = {"icon_beside_tactic", "list"}, right = {"card"}, up = {"tactic_above", "coach", "flag"},
    down = {"tactic_below", "icon_first", "button", "formation"}},
  icon = {left = {"icon_before", "list"}, right = {"icon_after", "card"}, up = {"tactic_bottom", "coach"},
    down = {"button", "formation"}},
  button = {left = {"column_bottom", "list"}, right = {"button_settings", "card"},
    up = {"icon_first", "tactic_bottom", "coach"}, down = {"formation"}},
  -- the dock button above the team settings
  button_settings = {left = {"button", "column_bottom", "list"}, right = {"card"},
    up = {"icon_last", "tactic_bottom", "coach"}, down = {"team_settings", "formation"}},
  formation = {left = {"column_bottom", "list"}, right = {"team_settings", "card"},
    up = {"button", "icon_first", "tactic_bottom", "coach"}, down = {"kit_panel", "card"}},
  team_settings = {left = {"formation"}, right = {"card"},
    up = {"button_settings", "button", "icon_last", "tactic_bottom", "coach"}, down = {"kit_panel"}},
  kit_panel = {left = {"team_settings", "formation"}, right = {"card"}, up = {"formation"}},
  crest = {left = {"list"}, right = {"name"}, down = {"coach", "tactic_top", "formation"}},
  name = {left = {"crest", "list"}, right = {"kit", "player_plate"}, down = {"card", "flag", "coach"}},
  kit = {left = {"name", "crest"}, right = {"player_plate"}, down = {"card", "flag", "coach"}},
  player_plate = {left = {"kit", "name"}, down = {"card"}},
  card = {
    left = {nearest = "y", among = {"flag", "pillar", "coach", "tactic_top", "tactic_second", "tactic_third", "tactic_bottom",
      "icon_first", "icon_last", "button", "button_settings", "team_settings", "formation", "kit_panel"}},
    up = {nearest = "x", among = {"crest", "name", "kit", "player_plate"}},
  },
}
-- The layers that are one pad element.
Panel.PAD_ELEMENTS = {[Panel.TACTICS] = "tactic", [Panel.FORMATION] = "formation", [Panel.TEAM_SETTINGS] = "team_settings",
  [Panel.BAR] = "crest", [Panel.TEAM_NAME] = "name", [Panel.PLAYER_PLATE] = "player_plate",
  [Panel.SYNERGY_UPPER] = "flag", [Panel.SYNERGY_LOWER] = "pillar", [Panel.ICON] = "icon", [Panel.LIST] = "list",
  [Panel.COACH] = "coach", [Panel.CARDS] = "card"}

local function pad_element(layer)
  if layer == Panel.KIT then
    return Panel.mode == "header" and "kit" or "kit_panel"
  end
  local place = Panel.button_at(layer)
  if place ~= nil then
    return place
  end
  if layer == Panel.ICON and Panel.read_icons().column then
    return "icon_column"
  end
  return Panel.PAD_ELEMENTS[layer]
end

local function pad_shown(layer, index)
  if not is_open(layer, index) or menu_query(@crc:CMND_IS_LAYER_VISIBLE@, layer, index) == false then
    return false
  end
  return not (Panel.locked() and Panel.LOCKED_LAYERS[layer])
end

-- The layer drawn for a card instance: the blank card's when the card is empty.
local function drawn_card_layer(layer, index)
  if layer ~= Panel.CARDS and layer ~= Panel.COACH then
    return layer
  end
  local blank = rawget(_ENV, "GetBlankCardName")
  if pad_shown(layer, index) or type(blank) ~= "function" then
    return layer
  end
  return blank(layer)
end

-- The list row beside row `row` in `direction`; nil when none.
local function list_row_beside(row, direction)
  local ok, other = call_global("CalcMoveFocusLayerIdx", Panel.LIST, row, direction, Panel.LIST_CONE,
    instance_count(Panel.LIST), Panel.BASE)
  if ok and type(other) == "number" and other ~= -1 then
    return other
  end
  return nil
end

local function pad_one(layer, index)
  if pad_shown(layer, index) then
    return layer, index
  end
  return nil
end

-- The shown tactic rows in screen order, top first (read on a pad step only): their focus instances.
local function tactic_rows()
  local rows = {}
  for index = 0, instance_count(Panel.TACTICS) - 1 do
    if pad_shown(Panel.TACTICS, index) then
      local _, y = layer_position(Panel.TACTICS, index)
      if y ~= nil then
        rows[#rows + 1] = {index = index, y = y}
      end
    end
  end
  table.sort(rows, function(a, b) return a.y > b.y end)
  return rows
end

-- The tactic row at screen place `place` (1 = top, negative = from the bottom); nil when there is none.
local function pad_tactic(place)
  local rows = tactic_rows()
  local row = rows[place > 0 and place or #rows + 1 + place]
  if row == nil then
    return nil
  end
  return Panel.TACTICS, row.index
end

-- The tactic row `step` places below (1) or above (-1) the row of focus instance `index`.
local function pad_tactic_beside(index, step)
  local rows = tactic_rows()
  for place, row in ipairs(rows) do
    if row.index == index then
      local other = rows[place + step]
      return other and Panel.TACTICS or nil, other and other.index or nil
    end
  end
  return nil
end

local function pad_icon(index)
  if not icons_shown() or index < 0 or index >= Panel.read_icons().count then
    return nil
  end
  return Panel.ICON, index
end

-- The icon at `index` when the icons are a row under the panel (`column` false) or a column at its left (true).
local function pad_icon_of(column, index)
  if Panel.read_icons().column ~= column then
    return nil
  end
  return pad_icon(index)
end

-- The place on screen (1 = top) of the tactic row of focus instance `index`; nil when it is not shown.
local function tactic_place(index)
  for place, row in ipairs(tactic_rows()) do
    if row.index == index then
      return place
    end
  end
  return nil
end

-- The placed dock button of `place`; nil when there is none.
local function pad_button(place)
  local layer = Panel.button_layer(place)
  if layer ~= nil and Panel.buttons[place].placed then
    return pad_one(layer, 0)
  end
  return nil
end

-- Target name -> function(from layer, from index, direction) answering the target's layer and index.
Panel.PAD_TARGETS = {
  list = function(from)
    if Panel.read_icons().hide_list then
      return nil
    end
    if from == Panel.BAR then
      for i = instance_count(Panel.LIST) - 1, 0, -1 do
        if pad_shown(Panel.LIST, i) and list_row_beside(i, 3) ~= nil then
          return Panel.LIST, i
        end
      end
    end
    return pad_one(Panel.LIST, Panel.list_row or focused_index(Panel.LIST))
  end,
  crest_from_cell = function(from, from_index)
    if from == Panel.LIST and list_row_beside(from_index, 3) ~= nil then
      return pad_one(Panel.BAR, 0)
    end
    return nil
  end,
  coach = function()
    local drawn = drawn_card_layer(Panel.COACH, 0)
    if drawn ~= 0 and pad_shown(drawn, 0) then
      return Panel.COACH, 0
    end
    return nil
  end,
  flag = function() return pad_one(Panel.SYNERGY_UPPER, 0) end,
  pillar = function() return pad_one(Panel.SYNERGY_LOWER, 0) end,
  tactic_top = function() return pad_tactic(1) end,
  tactic_second = function() return pad_tactic(2) end,
  tactic_third = function() return pad_tactic(3) end,
  tactic_bottom = function() return pad_tactic(-1) end,
  tactic_above = function(_, from_index) return pad_tactic_beside(from_index, -1) end,
  tactic_below = function(_, from_index) return pad_tactic_beside(from_index, 1) end,
  button = function() return pad_button("button") end,
  button_settings = function() return pad_button("button_settings") end,
  icon_first = function() return pad_icon_of(false, 0) end,
  icon_last = function() return pad_icon_of(false, Panel.read_icons().count - 1) end,
  column_top = function() return pad_icon_of(true, 0) end,
  column_bottom = function() return pad_icon_of(true, Panel.read_icons().count - 1) end,
  icon_beside_tactic = function(_, from_index)
    return pad_icon_of(true, math.min(tactic_place(from_index) or 1, Panel.read_icons().count) - 1)
  end,
  tactic_beside_icon = function(_, from_index)
    local layer, index = pad_tactic(from_index + 1)
    if layer == nil then
      return pad_tactic(-1)
    end
    return layer, index
  end,
  icon_before = function(_, from_index) return pad_icon(from_index - 1) end,
  icon_after = function(_, from_index) return pad_icon(from_index + 1) end,
  formation = function() return pad_one(Panel.FORMATION, 0) end,
  team_settings = function()
    if is_team_settings_shown() then
      return pad_one(Panel.TEAM_SETTINGS, 0)
    end
    return nil
  end,
  kit = function()
    if Panel.mode == "header" then
      return pad_one(Panel.KIT, 0)
    end
    return nil
  end,
  kit_panel = function()
    if Panel.mode ~= "header" then
      return pad_one(Panel.KIT, 0)
    end
    return nil
  end,
  crest = function() return pad_one(Panel.BAR, 0) end,
  name = function() return pad_one(Panel.TEAM_NAME, 0) end,
  player_plate = function() return pad_one(Panel.PLAYER_PLATE, 0) end,
  card = function(from, from_index, direction)
    for _, cone in ipairs(Panel.CARD_CONES) do
      local card = card_from(direction, from, from_index, cone)
      if card ~= nil then
        return Panel.CARDS, card
      end
    end
    return nil
  end,
}

-- The target of `spec.among` nearest to the card (by x, or by y and then leftwards).
local function pad_nearest(from, from_index, spec)
  local card_x, card_y = global_position(drawn_card_layer(from, from_index), from_index, Panel.BASE)
  if card_x == nil then
    return nil
  end
  local best_layer, best_index, best_score = nil, nil, nil
  for _, name in ipairs(spec.among) do
    local layer, index = Panel.PAD_TARGETS[name](from, from_index)
    local x, y = nil, nil
    if layer ~= nil then
      x, y = global_position(drawn_card_layer(layer, index), index, Panel.BASE)
    end
    if x ~= nil then
      local score
      if spec.nearest == "x" then
        score = math.abs(x - card_x)
      elseif x < card_x then
        score = math.abs(y - card_y) + (card_x - x) / 4
      end
      if score ~= nil and (best_score == nil or score < best_score) then
        best_layer, best_index, best_score = layer, index, score
      end
    end
  end
  return best_layer, best_index
end

local function pad_move(from, from_index, to, to_index)
  if to == Panel.CARDS or to == Panel.COACH then
    move_to_card(from, from_index, to_index, to)
  elseif to == Panel.TACTICS and from == Panel.TACTICS then
    step_tactics(from_index, to_index)
  elseif to == Panel.ICON then
    to_icon(from, from_index, to_index)
  elseif Panel.button_at(to) ~= nil then
    move_to_button(from, from_index, to)
  else
    move_focus(from, from_index, to, to_index)
    if to == Panel.LIST then
      play_anime(to, to_index, Panel.ANIME_FOCUS, 0)
    end
  end
end

-- One pad step from (layer, index) in `direction`; answers true when the focus moved.
local function pad(layer, index, direction)
  local element = pad_element(layer)
  local entry = element and Panel.PAD_MAP[element]
  local targets = entry and entry[Panel.DIRECTIONS[direction]]
  if targets == nil then
    return false
  end
  local to, to_index
  if targets.nearest ~= nil then
    to, to_index = pad_nearest(layer, index, targets)
  else
    for _, name in ipairs(targets) do
      to, to_index = Panel.PAD_TARGETS[name](layer, index, direction)
      if to ~= nil then
        break
      end
    end
  end
  if to == nil then
    return false
  end
  pad_move(layer, index, to, to_index)
  engine_query(@crc:CMND_SND_PLAY_SE@, Panel.SOUND_MOVE)
  return true
end

-- True when the card has a card to go to in that direction (the retail step then runs).
local function card_ahead(index, direction)
  local ok, near = call_global("CalcMoveFocusLayerIdx", Panel.CARDS, index, direction, Panel.CARD_CONES[1],
    instance_count(Panel.CARDS), Panel.BASE, nil, nil, Panel.BASE)
  if not ok or near == -1 then
    return not ok
  end
  local ok_circle, hit = call_global("CalcMoveFocusLayerByCircleCollision", Panel.CARDS, index, direction, nil,
    Panel.BASE, Panel.COACH)
  return not ok_circle or hit ~= -1
end

-- The retail direction rows that reach OnChangeFocus: a card with nothing ahead, the coach, the list's right row.
local function pad_from_change(layer, argument)
  local direction
  if layer == Panel.COACH or layer == Panel.CARDS then
    direction = Panel.CARD_DIRECTIONS[argument]
  elseif layer == Panel.LIST and argument == Panel.LIST_RIGHT then
    direction = 4
  end
  if direction == nil or not is_focus_active(layer) then
    return false
  end
  local index = focused_index(layer)
  if layer == Panel.LIST and list_row_beside(index, 4) ~= nil then
    return false
  end
  if layer == Panel.CARDS then
    local ok, swapping = call_global("IsChangeMemberMode")
    if (ok and swapping == true) or card_ahead(index, direction) then
      return false
    end
  end
  pad(layer, index, direction)
  return true
end

-- A direction row of CMD_FUNCTION (dock_pad_rows.toml, a mod's dock button, the team icons).
local function pad_from_row(direction)
  for _, place in ipairs(Panel.BUTTON_PLACES) do
    local button = Panel.button_layer(place)
    if button ~= nil and is_focus_active(button) then
      pad(button, 0, direction)
      return
    end
  end
  if is_focus_active(Panel.KIT) then
    pad(Panel.KIT, 0, direction)
    return
  end
  for layer in pairs(Panel.PAD_ELEMENTS) do
    if layer ~= Panel.LIST and layer ~= Panel.CARDS and layer ~= Panel.COACH and is_focus_active(layer) then
      pad(layer, focused_index(layer), direction)
      return
    end
  end
end

-- Pointer group switches this layout re-routes (the retail rows follow the retail places).
local function redirect_shift(shift)
  local from, from_index, to, to_index = shift.from, shift.from_index, shift.to, shift.to_index
  if not is_focus_active(to) then
    return
  end
  if to == Panel.LIST and Panel.read_icons().hide_list then
    off_list(to, to_index, from, from_index)
    return
  end
  local header = Panel.mode == "header"
  if header and from == Panel.TEAM_NAME and to == Panel.PLAYER_PLATE and is_open(Panel.KIT, 0) then
    move_focus(to, to_index, Panel.KIT, 0)
  elseif header and from == Panel.PLAYER_PLATE and to == Panel.TEAM_NAME and is_open(Panel.KIT, 0) then
    move_focus(to, to_index, Panel.KIT, 0)
  elseif header and from == Panel.KIT and to == Panel.FORMATION then
    move_focus(to, to_index, Panel.KIT, 0)
  elseif header and from == Panel.KIT and to == Panel.TEAM_SETTINGS and is_open(Panel.TEAM_NAME, 0) then
    move_focus(to, to_index, Panel.TEAM_NAME, 0)
  elseif from == Panel.FORMATION and to == Panel.TEAM_SETTINGS then
    if header then
      formation_down(to, to_index)
    elseif is_open(Panel.KIT, 0) then
      move_focus(to, to_index, Panel.KIT, 0)
    end
  elseif from == Panel.TEAM_SETTINGS and to == Panel.FORMATION and is_open(Panel.TACTICS, 0) then
    move_focus(to, to_index, Panel.TACTICS, 0)
  elseif from == Panel.TEAM_SETTINGS and to == Panel.KIT then
    team_settings_to_pitch(to, to_index)
  end
end

-- The focus may not land on a locked identity item (a key, the pointer or a redirect): it goes back.
local function lock_guard(from, from_index)
  local at = Panel.focus_at
  if not Panel.locked() or at == nil or not Panel.LOCKED_LAYERS[at] or Panel.LOCKED_LAYERS[from] then
    return
  end
  Panel.shift = nil
  move_focus(at, 0, from, from_index or 0)
end

-- A layer that shows a cursor but must not show it as focused (a dock button or an icon just opened).
local function clear_focus_mark(layer, index)
  if Panel.focus_at == layer then
    return
  end
  menu_command(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, layer, false)
  play_anime(layer, index, Panel.ANIME_FOCUS, 2)
  menu_command(@crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@, layer, index, Panel.CURSOR, false)
  menu_command(VRFW.commands.FOCUS_SET, layer, index, false)
end

------------------------------------------------------------------ squad keys

-- The tick of the active team beside the Z glyph; the V key and "Main" under it while the shown team is not the active
-- one; the squad list strip (N key, caption, squad numbers). Drawn on events only: a layer opening, a team switch, the
-- active team changing, and the attack / defense block settling. All places: Layout.SQUAD_KEYS.

-- The retail locals n4 (team set of the active team) and n5 (the shown one); nil when they cannot be read.
function Panel.shown_active()
  local active, shown = VRFW.host.local_value(Panel.STEM, "n4"), VRFW.host.local_value(Panel.STEM, "n5")
  if type(active) == "number" and type(shown) == "number" then
    return active, shown
  end
  return nil
end

-- The Z glyph's centre on screen; nil while the dock number layer cannot be measured.
function Panel.z_glyph()
  local x, y = global_position(Panel.DOCK_NUMBER, 0, L.SQUAD_KEYS.anchor_node)
  if x ~= nil then
    return x, y
  end
  local base_x, base_y = global_position(Panel.DOCK_NUMBER, 0, Panel.BASE)
  if base_x == nil then
    return nil
  end
  for _, row in ipairs(L.DOCK_NUMBER) do
    if row[1] == L.SQUAD_KEYS.anchor_node then
      return base_x + row[2], base_y + row[3]
    end
  end
  return nil
end

-- Moves the root of `layer` so that its base sits at (x, y); a layer without a base is put at (x, y) itself.
function Panel.base_to(layer, x, y)
  local root_x, root_y = menu_query(VRFW.commands.GET_LAYER_LOCAL_POS, layer, 0)
  local base_x, base_y = global_position(layer, 0, Panel.BASE)
  if type(root_x) ~= "number" or type(root_y) ~= "number" or base_x == nil then
    set_layer_position(layer, 0, x, y)
    return
  end
  set_layer_position(layer, 0, root_x + x - base_x, root_y + y - base_y)
end

-- True when every instance of the prompt layer is open (the dock opens them with its layer group).
function Panel.keys_open()
  local K = L.SQUAD_KEYS.prompt
  for index = 0, K.instances - 1 do
    if not is_open(K.layer, index) then
      return false
    end
  end
  return true
end

-- The captions of the squad keys, read once when the dock opens (OnInit).
Panel.key_texts = Panel.key_texts or {}

function Panel.read_key_texts()
  Panel.key_texts.squads = VRFW.host.text("basicqol_dock_squads")
  Panel.key_texts.main = VRFW.host.text("basicqol_dock_main")
end

-- The dock opens and closes the prompt instances with its layer group; each is hidden at its setup until the keys draw
-- it (an instance opened by hand held the closing dock for ever). The drawing runs at their OnOpenLayer.
VRFW.paint.hidden({ L.SQUAD_KEYS.prompt.layer })

-- Draws `text` on prompt instance `index` with its glyph centre at (x, y), without the guide plate (right-anchored).
local function draw_prompt(index, text, x, y, scale)
  local K = L.SQUAD_KEYS.prompt
  set_layer_visible(K.layer, index, true)
  menu_command(VRFW.commands.SET_MESH_VISIBLE, K.layer, K.plate, false, index)
  menu_command(VRFW.commands.SET_MENU_TEXT_STRING, K.layer, K.button_node, "", index)
  menu_command(VRFW.commands.SET_MENU_TEXT_STRING, K.layer, K.text_node, text, index)
  menu_command(VRFW.commands.UPDATE_TEXT_PLATE, K.layer, index, K.text_node)
  menu_command(VRFW.commands.SET_DRAW_PRIORITY, K.layer, index, K.priority, true)
  menu_command(VRFW.commands.SET_LAYER_LOCAL_SCALE, K.layer, scale, scale, 1, index)
  menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, K.layer, x + K.text_cx * scale, y, 0, index)
end

-- The width of `text` in `node` of a layer instance at scale 1, measured by the game; nil without an answer.
-- (VRFW.text_fold is a lazy library: read in the call, never at load.)
local function text_width(layer, index, node, text)
  return VRFW.text_fold.measure(layer, index, node, text)
end

-- The defense number's digit count, kept from the game's own team power setup (SetupTeamPower).
Panel.defense_digits = Panel.defense_digits or 1

function Panel.read_team_power(team_set)
  local ok, _, defense = engine_query(VRFW.commands.GET_TEAM_SET_INFO, team_set, 0, L.ATTACK_DEFENSE.power_field)
  if ok and type(defense) == "number" then
    Panel.defense_digits = #tostring(math.max(0, math.floor(defense)))
  end
  Panel.draw_keys()
end

-- The attack / defense block's right edge on screen: the farthest right end of its divider line, defense caption box
-- and defense number (SQUAD_KEYS.list); nil while the block is not drawn.
local function block_right_edge()
  local H, A = L.SQUAD_KEYS.list, L.ATTACK_DEFENSE
  local block_x = global_position(A.layer, 0, Panel.BASE)
  local scale_x = global_position(A.layer, 0, A.scale_node)
  local number_x = global_position(A.layer, 0, H.number.node)
  if block_x == nil or scale_x == nil or number_x == nil then
    return nil
  end
  local block_scale = (scale_x - block_x) / A.dx
  local edge = number_x + Panel.defense_digits * H.number.digit_w * block_scale
  for _, part in ipairs(H.edges) do
    local x = global_position(A.layer, 0, part.node)
    if x == nil then
      return nil
    end
    edge = math.max(edge, x + part.width * block_scale)
  end
  return edge
end

-- The squad list hint right of the attack / defense block: the N key and «Plantillas N» (N = the templates that hold a
-- team, in the gold of the defense caption); hidden while the templates or the block cannot be read on this dock.
local function draw_list_hint(slots)
  local H, A, K = L.SQUAD_KEYS.list, L.ATTACK_DEFENSE, L.SQUAD_KEYS.prompt
  local templates = BasicQOL.team_templates
  local shown, saved
  if type(templates) == "table" and type(templates.status) == "function" then
    shown, saved = templates.status()
  end
  local edge = type(shown) == "number" and type(saved) == "number" and block_right_edge() or nil
  local _, y = global_position(A.layer, 0, A.scale_node)
  if edge == nil or y == nil then
    set_layer_visible(K.layer, slots.list, false)
    return
  end
  local number = H.number_open .. tostring(saved) .. H.number_close
  local caption = VRFW.text_fold.fill_template(Panel.key_texts.squads or "", number)
  local text = L.SQUAD_KEYS.glyph.list .. H.space .. caption
  local text_w = text_width(K.layer, slots.list, K.text_node, text)
  if text_w == nil then
    set_layer_visible(K.layer, slots.list, false)
    return
  end
  -- right-anchored: the glyph centre that puts the text's left edge gap px right of the block
  local glyph_x = edge + H.gap + (text_w - K.glyph_w / 2) * H.scale
  draw_prompt(slots.list, text, glyph_x, y + H.dy, H.scale)
end

-- Draws the header keys for the shown team: the tick when it is the active one, else the V key with its caption.
function Panel.draw_keys()
  Panel.keys_dirty = false
  -- debug level only: why the keys were not drawn (owner run 2026-12-04: six undrawn key plates on the dock)
  Panel.debug_log = Panel.debug_log or VRFW.logger.new("BasicQOL dock panel:")
  if foreign_spec() ~= nil or not is_open(Panel.DOCK_NUMBER, 0) or not Panel.keys_open() then
    Panel.debug_log.debug("keys not drawn: foreign", tostring(foreign_spec() ~= nil), "dock number open",
      tostring(is_open(Panel.DOCK_NUMBER, 0)), "keys open", tostring(Panel.keys_open()))
    return
  end
  local active, shown = Panel.shown_active()
  local zx, zy = Panel.z_glyph()
  if active == nil or zx == nil then
    Panel.debug_log.debug("keys not drawn: active team", tostring(active), "Z glyph", tostring(zx))
    return
  end
  Panel.debug_log.debug("keys drawn: active", tostring(active), "shown", tostring(shown), "Z glyph", tostring(zx), tostring(zy))
  local K, slots = L.SQUAD_KEYS, L.SQUAD_KEYS.slot
  local is_active = active == shown
  if is_open(K.mark.layer, 0) then
    Panel.base_to(K.mark.layer, zx + K.mark.dx, zy + K.mark.dy)
    set_layer_visible(K.mark.layer, 0, is_active)
  end
  if is_active then
    set_layer_visible(K.prompt.layer, slots.main_key, false)
    set_layer_visible(K.prompt.layer, slots.main_text, false)
  else
    draw_prompt(slots.main_key, K.glyph.main, zx + K.main.dx, zy + K.main.dy, K.main.scale)
    draw_prompt(slots.main_text, Panel.key_texts.main or "", zx + K.main.text_dx, zy + K.main.text_dy,
      K.main.text_scale)
  end
  draw_list_hint(slots)
end

------------------------------------------------------------------ menu callbacks

local function on_open_layer(layer, index)
  apply_layer(layer, index)
  if layer == Panel.DOCK_NUMBER or layer == L.SQUAD_KEYS.mark.layer or layer == L.SQUAD_KEYS.prompt.layer then
    Panel.draw_keys()
  end
  index = index or 0
  -- By its spec, not Panel.button_at(): a layer answers IS_OPEN_LAYER false inside its own OnOpenLayer, so the
  -- open test missed the opening button and its copied box kept the object's focused look (owner 2026-12-06).
  if button_spec(layer) ~= nil then
    clear_focus_mark(layer, index)
  end
  if layer == Panel.ICON then
    clear_focus_mark(layer, index)
    local icons = Panel.read_icons()
    local slot = icons.slots[index]
    if index >= icons.count or slot == nil or not slot.placed then
      set_layer_visible(layer, index, false)
    end
    if index >= icons.count then
      set_zone(layer, index, false)
    end
  end
  if layer == Panel.BAR or layer == Panel.KIT or layer == Panel.TEAM_NAME or layer == Panel.PLAYER_PLATE then
    Panel.mode_due = true
  end
  if button_spec(layer) ~= nil or layer == Panel.ICON or layer == Panel.FRAMES[1] or layer == Panel.FRAMES[2]
    or layer == Panel.SYNERGY_LOWER then
    Panel.arm_placing()
  end
end

local function on_change_focus(previous, layer, argument, ...)
  if layer == Panel.ICON and not Panel.busy then
    local results = table.pack(previous(layer, argument, ...))
    icon_help(focused_index(Panel.ICON))
    return table.unpack(results, 1, results.n)
  end
  if Panel.busy then
    Panel.echo = true
  elseif pad_from_change(layer, argument) then
    return
  end
  local results = table.pack(previous(layer, argument, ...))
  if layer == Panel.LIST and is_focus_active(Panel.LIST) then
    Panel.list_row = focused_index(Panel.LIST)
  end
  return table.unpack(results, 1, results.n)
end

local function on_function(previous, key, ...)
  local direction = Panel.DIRECTION_FUNCTIONS[key]
  if direction ~= nil then
    pad_from_row(direction)
    return
  end
  local results = table.pack(previous(key, ...))
  -- Back from a card gives the retail focus to the list (BackToTeamDockListItem): the icons take it when it is hidden.
  if Panel.read_icons().hide_list and is_focus_active(Panel.LIST) then
    off_list(Panel.LIST, focused_index(Panel.LIST))
  end
  return table.unpack(results, 1, results.n)
end

local function on_focus_layer_shift(from, from_index, to, to_index)
  Panel.focus_at = to
  if Panel.going then
    return
  end
  local place, spec = Panel.button_at(to)
  if place ~= nil then
    Panel.shift = nil
    show_help(spec.help)
  elseif to == Panel.ICON then
    Panel.shift = nil
    icon_help(to_index)
  elseif (from == Panel.FORMATION or from == Panel.TEAM_SETTINGS) and (to == Panel.FORMATION or to == Panel.TEAM_SETTINGS)
    and pointer_on_box(to) then
    Panel.shift = nil
  else
    Panel.shift = {from = from, from_index = from_index, to = to, to_index = to_index}
  end
  lock_guard(from, from_index)
end

local function on_step()
  Panel.steps = Panel.steps + 1
  if Panel.busy then
    return
  end
  decide_mode()
  if Panel.shift ~= nil then
    local shift = Panel.shift
    Panel.shift = nil
    redirect_shift(shift)
    lock_guard(shift.from, shift.from_index)
  end
  fix_kit_position()
  Panel.zones_now = zones_due()
  box_guard()
  header_zones()
  place_attack_defense()
  place_tactics()
  for _, place in ipairs(Panel.BUTTON_PLACES) do
    place_button(place)
  end
  place_icons()
  clear_ghost()
end


-- Runs fn with the point's arguments after the retail function.
local function after(point, fn)
  VRFW.host.on(Panel.STEM, point, {id = "BasicQOL.dock_panel_" .. point, phase = "after", fn = function(_, ...)
    fn(...)
  end})
end

after("OnSetupLayer", apply_layer)
after("OnOpenLayer", on_open_layer)
-- The team name bar ended opening: the mode is decided then, with or without both plates.
after("OnOpenEndLayer", function(layer)
  if layer == Panel.BAR then
    Panel.bar_opened, Panel.mode_due = true, true
  end
end)
-- The team switch and the dock coming back from a child menu move the field.
after("UpdateTeamDockNo", function(...)
  Panel.arm_placing(...)
  Panel.draw_keys()
end)
-- Retail draws the active team's background (and its tick) when a team becomes active or another one is shown.
after("SetActiveDockBackground", Panel.draw_keys)
-- Retail writes the team power numbers (SetupTeamPower(team set)): the squad list hint sits right of the defense number.
after("SetupTeamPower", Panel.read_team_power)
after("OnInit", Panel.read_key_texts)
after("ResumeTeamDock", Panel.arm_placing)
-- Retail shows the team settings' name again on every refresh.
after("UpdateTeamBuildTypeInfo", function(_, _, layer)
  if layer == nil or layer == Panel.TEAM_SETTINGS then
    hide_team_settings_text()
  end
end)
-- Retail shows both kit sprites again on every refresh.
after("SetupUniformIcom", function(layer, index)
  if Panel.mode == "header" and (layer == nil or layer == Panel.KIT) then
    menu_command(@crc:CMND_SET_MESH_VISIBLE@, Panel.KIT, Panel.KIT_SHADOW, false, index or 0)
  end
end)
after("SetupTeamDockTeamNameBar", function()
  apply_layer(Panel.BAR, 0)
end)
after("OnFocusLayerShift", on_focus_layer_shift)
-- frame-calls: the kit centring, the button and icon placing run only until they settle (armed again by the events that
-- move them); the box guard and the pointer zones only in a frame with input news or after a layer callback
after("Step", on_step)
VRFW.host.on(Panel.STEM, "OnChangeFocus", {id = "BasicQOL.dock_panel_OnChangeFocus", phase = "around", fn = on_change_focus})
VRFW.host.on(Panel.STEM, "OnFunction", {id = "BasicQOL.dock_panel_OnFunction", phase = "around", fn = on_function})

-- The team settings (kind 12) and formation (kind 0) rows leave the dock list: the panel holds them.
VRFW.team_dock.half_rows.add({id = "BasicQOL.dock_rows", remove = {12, 0}})

-- The retail guide's entries of the keys the header draws now: Z / C (change team dock). Menu text rows of the dock's
-- guide and of the lineup screen's. «Set as active team» (V / Y) keeps its guide entry (owner 2026-11-30).
for index, text in ipairs({1605894123, 3079965689, 1696084397, 4121350871}) do
  VRFW.footer_prompts.hide({name = "BasicQOL.dock_guide_" .. index, text = text})
end
-- The L1 half of the change-dock pair has no text of its own (its label is the R1 entry's, hidden above): hidden by glyph.
VRFW.footer_prompts.hide({name = "BasicQOL.dock_guide_l1", icon = VRFW.menu_keys.GLYPH_DOCK_FUNCL1})
