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
-- spec.extra (layers drawn on it), spec.step(placed) (its own Step). The first open layer of the list is shown.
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
Panel.FRAMES = {@crc:soccer11_02_formation_frame@, @crc:mainmenu04_10_formation_base@}
Panel.GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@
-- The Victory Road screen opens the dock with its own header: the dock keeps the panel layout there.
Panel.VICTORY_ROAD_MENU = @crc:victory_road_top_menu@
-- Layers of the team's identity a team page can lock (VRFW.team_editor.foreign().lock_identity).
Panel.LOCKED_LAYERS = {[@crc:team01_04_team_name_bar@] = true, [@crc:team01_04_p1_team_name_frame@] = true,
  [@crc:team00_13_uniform_icon@] = true, [@crc:home_stadium_dock_button@] = true}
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
-- Steps a placed button / icon row must stay still before placing stops, Steps the header waits for its plates, Steps a
-- lost focus mark keeps being cleared.
Panel.STILL_STEPS = 8
Panel.PLATE_WAIT_STEPS = 120
Panel.GHOST_STEPS = 3
-- The smallest measured scale that is believed (global units per layer unit).
Panel.MIN_SCALE = 0.05
-- The search cones of the card finder (retail 37), wider for what has no card straight ahead.
Panel.CARD_CONES = {37, 60, 80}
Panel.LIST_CONE = 5
-- The most team icons (vrfw_team_icon instances).
Panel.ICON_MAX = 3
-- Retail menu commands and arguments whose names are not known: named here by what they do.
Panel.NODE_POSITION = 2575768773     -- (layer, instance, node, axis, value)
Panel.NODE_SCALE = 2885415772        -- (layer, instance, node, scale x, scale y)
Panel.NODE_VISIBLE = 2158717427      -- (layer, node, visible, instance)
Panel.SWAP_SPRITE = 558735651        -- (layer, atlas, sprite, slot, 0, instance)
Panel.FOCUS_INDEX = 2603265800       -- (layer) -> focused instance
Panel.FOCUS_SET = 3466097042         -- (layer, instance)
Panel.FOCUS_MARK = 1778826357        -- (layer, instance, on): what the retail dock sends to move its focus
Panel.CARD_CURSOR = 945715707        -- the cards' cursor locator
Panel.POINTER = 558229292            -- () -> x, y: the pointer, screen px, y down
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
Panel.plate_wait = 0
Panel.kit_locators = {}          -- frame -> {x, y}: the kit's frame locator as placed last
Panel.kit_box = nil              -- the kit's drawn box (global): {x, y, half width, half height}
Panel.team_name_right = nil      -- the drawn team name plate's right edge (global)
Panel.attack_defense = {x = 0, y = 0, scale = 1, wait = 0}
Panel.button = {layer = nil, x = 0, y = 0, wait = 0, placed = false, extra = {}, live = 0, still = 0}
Panel.icons = nil
Panel.busy, Panel.echo, Panel.going = false, false, false
Panel.focus_at = nil
Panel.shift = nil
Panel.ghost = nil
Panel.zone_off = {}
Panel.box_off = {}
Panel.kit = {live = 1, still = 0} -- the header kit's centring runs while live (armed again by the events that move it)
Panel.zones_news = nil           -- the input news (VRFW.input_news) the pointer zones were last laid at
Panel.zones_due = true           -- a layer callback or a mode change since: the zones are laid again
Panel.zoning = false             -- this panel switches a zone now (its own write is no retail refresh)

local function log(...)
  Panel.logger = Panel.logger or VRFW.logger.new("BasicQOL dock panel:")
  Panel.logger(...)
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

-- Open, and its layer group not suspended (a child menu or a dock move owns the zones then).
local function is_live(layer)
  return is_open(layer, 0) and menu_query(@crc:CMND_IS_MENU_LAYER_ACTIVE@, layer) ~= false
end

-- A node's global position; nil when it cannot be measured.
local function global_position(layer, index, node)
  local x, y = menu_command(@crc:CMND_GET_MESH_GLOBAL_POSITION@, layer, index, node)
  if type(x) == "number" and type(y) == "number" then
    return x, y
  end
  return nil
end

local function pointer_position()
  local x, y = menu_command(Panel.POINTER)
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
    local text = engine_query(@crc:CMND_TEXT_GET@, text_id)
    if type(text) == "string" then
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

local function set_layer_position(layer, index, x, y)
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
  local index = menu_query(Panel.FOCUS_INDEX, layer)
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
  for _, row in ipairs(rows) do
    menu_command(Panel.NODE_POSITION, layer, index, row[1], 0, row[2])
    menu_command(Panel.NODE_POSITION, layer, index, row[1], 1, row[3])
    if row[4] ~= nil then
      menu_command(Panel.NODE_SCALE, layer, index, row[1], row[4], row[5])
    end
  end
end

local function hide_team_settings_text()
  menu_command(@crc:CMND_SET_MENU_TEXT_VISIBLE@, Panel.TEAM_SETTINGS, Panel.BUILD_TEXT, false, 0)
  menu_command(Panel.NODE_VISIBLE, Panel.TEAM_SETTINGS, Panel.BUILD_TEXT, false, 0)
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
  menu_command(Panel.NODE_POSITION, frame, 0, Panel.KIT_LOCATOR, 0, at[1])
  menu_command(Panel.NODE_POSITION, frame, 0, Panel.KIT_LOCATOR, 1, at[2])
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
      menu_command(Panel.NODE_VISIBLE, layer, node, not header, 0)
    end
    menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, Panel.KIT_SHADOW, not header, 0)
  elseif layer == Panel.BAR then
    local H = L.HEADER
    if header then
      place_nodes(layer, 0, L.HEADER_BAR)
      menu_command(Panel.SWAP_SPRITE, layer, Panel.LEVEL_ATLAS, H.level_sprite, H.level_slot, 0, 0)
      menu_command(@crc:CMND_SET_PRIM_COLOR@, layer, 0, H.level_mesh, H.level_rgb[1], H.level_rgb[2], H.level_rgb[3])
      menu_command(@crc:CMND_SET_PRIM_ALPHA@, layer, 0, H.level_mesh, 1)
    else
      place_nodes(layer, 0, L.HEADER_BAR_RETAIL)
      menu_command(Panel.SWAP_SPRITE, layer, Panel.LEVEL_ATLAS_RETAIL, H.level_slot, H.level_slot, 0, 0)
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

local function apply_layer(layer, index)
  index = index or 0
  Panel.zones_due = true
  if layer == Panel.KIT or layer == Panel.BAR or layer == Panel.TEAM_NAME or layer == Panel.PLAYER_PLATE then
    Panel.kit.live, Panel.kit.still = 1, 0
  end
  if L.FRAME[layer] ~= nil then
    if index == 0 then
      place_nodes(layer, 0, L.FRAME[layer])
      local at = kit_place(layer)
      if at ~= nil then
        set_kit_locator(layer, at)
      end
    end
  elseif layer == Panel.FORMATION then
    place_nodes(layer, 0, L.FORMATION_BOX)
  elseif layer == Panel.TEAM_SETTINGS then
    place_nodes(layer, 0, L.TEAM_SETTINGS)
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

-- Header mode when the screen shows both team plates; panel mode on the Victory Road screen, when the opener hides the
-- team name bar, or when a plate is still missing after PLATE_WAIT_STEPS.
local function decide_mode()
  if Panel.mode ~= nil or not is_open(Panel.BAR, 0) or not is_open(Panel.KIT, 0) then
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
  Panel.plate_wait = Panel.plate_wait + 1
  if Panel.plate_wait >= Panel.PLATE_WAIT_STEPS then
    set_mode("panel", "a team plate is missing after " .. Panel.plate_wait .. " Steps")
  end
end

-- Header mode: the kit centred between the team name and the player plate as drawn (the plates' sizes vary); also keeps
-- the kit's drawn box and the team name's right edge for the pointer zones.
local function fix_kit_position()
  if Panel.kit.live <= 0 or Panel.mode ~= "header" or not is_open(Panel.BAR, 0) or not is_open(Panel.KIT, 0) then
    return
  end
  local H = L.HEADER
  local bar_x, bar_y = global_position(Panel.BAR, 0, Panel.BASE)
  local crest_x, crest_y = global_position(Panel.BAR, 0, H.crest)
  local kit_x, kit_y = global_position(Panel.KIT, 0, Panel.BASE)
  local icon_x, icon_y = global_position(Panel.KIT, 0, L.KIT_ICON[1][1])
  if bar_x == nil or crest_x == nil or kit_x == nil or icon_x == nil then
    return
  end
  local bar_kx, bar_ky = (crest_x - bar_x) / H.crest_corner[1], (crest_y - bar_y) / H.crest_corner[2]
  local kit_kx, kit_ky = (icon_x - kit_x) / L.KIT_ICON[1][2], (icon_y - kit_y) / L.KIT_ICON[1][3]
  if not scales_ok(bar_kx, bar_ky, kit_kx, kit_ky) then
    return
  end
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
    -- centred: after STILL_STEPS such Steps the joints are not read again until an event moves the plates
    Panel.kit.still = Panel.kit.still + 1
    if Panel.kit.still >= Panel.STILL_STEPS then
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

-- The attack / defense block under the goalkeeper, at the field's scale: one correction, then 2 Steps to let the global
-- positions follow.
local function place_attack_defense()
  local A, state = L.ATTACK_DEFENSE, Panel.attack_defense
  if not is_open(A.layer, 0) then
    return
  end
  if not is_open(A.frame, 0) then
    if state.x ~= 0 or state.y ~= 0 or state.scale ~= 1 then
      state.x, state.y, state.scale = 0, 0, 1
      send_attack_defense()
    end
    return
  end
  if state.wait > 0 then
    state.wait = state.wait - 1
    return
  end
  local frame_x, frame_y = global_position(A.frame, 0, Panel.BASE)
  local field_x, field_y = global_position(A.frame, 0, A.field)
  local keeper_x, keeper_y = global_position(A.frame, 0, A.goalkeeper)
  local block_x = global_position(A.layer, 0, Panel.BASE)
  local scale_x, scale_y = global_position(A.layer, 0, A.scale_node)
  local _, number_y = global_position(A.layer, 0, A.number)
  if frame_x == nil or field_x == nil or keeper_x == nil or block_x == nil or scale_x == nil or number_y == nil then
    return
  end
  local field_kx, field_ky = (field_x - frame_x) / A.field_x, (field_y - frame_y) / A.field_y
  local block_kx, block_ky = (scale_x - block_x) / A.dx / state.scale, (number_y - scale_y) / A.dy / state.scale
  if not scales_ok(field_kx, field_ky, block_kx, block_ky) then
    return
  end
  local scale = A.scale * field_ky / block_ky
  if scale < A.scale_min or scale > A.scale_max then
    scale = A.scale
  end
  local target_x, target_y = keeper_x + A.target_x * field_kx, keeper_y + A.target_y * field_ky
  local dx, dy = (target_x - scale_x) / block_kx, (target_y - scale_y) / block_ky
  if math.abs(scale - state.scale) < 0.005 and math.abs(dx) < 0.5 and math.abs(dy) < 0.5 then
    if Panel.keys_dirty then
      Panel.draw_keys()
    end
    return
  end
  if math.abs(scale - state.scale) >= 0.005 then
    state.scale = scale
  else
    state.x, state.y = state.x + dx, state.y + dy
  end
  send_attack_defense()
  state.wait = 2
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
  menu_command(Panel.FOCUS_MARK, layer, index, true)
  if focused_index(layer) ~= index then
    menu_command(Panel.FOCUS_SET, layer, index)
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
  menu_command(Panel.FOCUS_MARK, layer, index, false)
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

-- The shown dock button: its layer and spec.
function Panel.button_layer()
  for _, spec in ipairs(BasicQOL.dock_buttons) do
    if type(spec) == "table" and type(spec.layer) == "number" and is_open(spec.layer, 0) then
      return spec.layer, spec
    end
  end
  return nil
end

local function move_to_button(from, from_index)
  local layer, spec = Panel.button_layer()
  if layer == nil or not Panel.button.placed or (Panel.locked() and Panel.LOCKED_LAYERS[layer]) then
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
local function place_button_extras(spec, button_x, button_y, kx, ky)
  local state = Panel.button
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
  local state = Panel.button
  state.live, state.still = 1, 0
  for _, extra in pairs(state.extra) do
    extra.wait = 0
  end
  local icons = Panel.icons
  if icons ~= nil then
    icons.live, icons.still = 1, 0
    for _, s in pairs(icons.slots) do
      s.wait = 0
    end
  end
end

local function place_button()
  local layer, spec = Panel.button_layer()
  local state = Panel.button
  if layer == nil then
    return
  end
  if state.layer ~= layer then
    Panel.button = {layer = layer, x = 0, y = 0, wait = 0, placed = false, extra = {}, live = 1, still = 0}
    state = Panel.button
    set_layer_visible(layer, 0, false)
  end
  if type(spec.step) == "function" then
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
  if state.placed and state.scale ~= nil then
    local x, y = global_position(layer, 0, Panel.BASE)
    if x ~= nil then
      place_button_extras(spec, x, y, state.scale[1], state.scale[2])
    end
  end
  local ref_x, ref_y, k = synergy_reference()
  if ref_x == nil then
    return
  end
  local B = L.DOCK_BUTTON
  local mesh = type(spec.mesh) == "table" and spec.mesh or {node = B.mesh, x = B.mesh_x, y = B.mesh_y}
  local centre = type(spec.center) == "table" and spec.center or {x = 0, y = 0}
  local x, y = global_position(layer, 0, Panel.BASE)
  local mesh_x, mesh_y = global_position(layer, 0, mesh.node)
  if x == nil or mesh_x == nil then
    return
  end
  local kx, ky = (mesh_x - x) / mesh.x, (mesh_y - y) / mesh.y
  if not scales_ok(kx, ky) then
    return
  end
  state.scale = {kx, ky}
  local column = spec.column == "panel" and B.panel_dx or B.dx
  local target_x = ref_x + column * math.abs(k) - centre.x * kx
  local target_y = ref_y + B.dy * k - centre.y * ky
  if not step_layer_to(layer, 0, state, target_x, target_y, kx, ky) then
    state.still = 0
    return
  end
  if not state.placed then
    state.placed = true
    set_layer_visible(layer, 0, true)
  end
  state.still = state.still + 1
  if state.still >= Panel.STILL_STEPS then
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
      live = 1, still = 0, placed = false, spare_hidden = false, slots = {}, frame = nil}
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
  local I = L.TEAM_ICONS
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
  local target_x = ref_x + (I.panel_dx + (index - (icons.count - 1) / 2) * I.step) * math.abs(k)
  local target_y = ref_y + I.dy * k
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
    menu_command(Panel.NODE_POSITION, icon_frame(), 0, slot.joint, 0, slot.x)
    menu_command(Panel.NODE_POSITION, icon_frame(), 0, slot.joint, 1, slot.y)
  else
    slot.x, slot.y = slot.x + dx, slot.y + dy
    set_layer_position(Panel.ICON, index, slot.x, slot.y)
  end
  return false
end

local function place_icons()
  local icons = Panel.read_icons()
  if not icons.spare_hidden and is_open(Panel.ICON, 0) then
    icons.spare_hidden = true
    for i = icons.count, instance_count(Panel.ICON) - 1 do
      set_layer_visible(Panel.ICON, i, false)
      set_zone(Panel.ICON, i, false)
    end
  end
  if icons.count == 0 or icons.live <= 0 then
    return
  end
  local ref_x, ref_y, k = synergy_reference()
  if ref_x == nil then
    return
  end
  local all = true
  for i = 0, icons.count - 1 do
    all = place_icon(icons, i, ref_x, ref_y, k) and all
  end
  if not all then
    icons.still = 0
    return
  end
  icons.still = icons.still + 1
  if icons.still >= Panel.STILL_STEPS then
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
  local x, y = pointer_position()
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

-- The drawn box of a layout block (global): {left, right, bottom, top}; nil when it cannot be measured.
local function drawn_box(layer, rows)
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

-- Whether the pointer is on the formation box and on the team settings; nil when not measurable.
local function pointer_on_boxes()
  local x, y = pointer_position()
  if x == nil then
    return nil
  end
  local formation = drawn_box(Panel.FORMATION, L.FORMATION_BOX)
  local settings = drawn_box(Panel.TEAM_SETTINGS, L.TEAM_SETTINGS)
  if formation == nil or settings == nil then
    return nil
  end
  local function inside(box)
    return x >= box[1] and x <= box[2] and -y >= box[3] and -y <= box[4]
  end
  return inside(formation), inside(settings)
end

-- The retail hit zones of the two boxes overlap after the re-layout: each zone is on only under its drawn box.
local function box_guard()
  if not Panel.zones_now then
    return
  end
  if menu_query(@crc:CMND_IS_MENU_LAYER_ACTIVE@, Panel.FORMATION) == false then
    return
  end
  local off = {}
  if is_team_settings_shown() then
    local on_formation, on_settings = pointer_on_boxes()
    if on_formation ~= nil then
      off[Panel.FORMATION] = not on_formation
      off[Panel.TEAM_SETTINGS] = not on_settings
    end
  end
  for _, layer in ipairs({Panel.FORMATION, Panel.TEAM_SETTINGS}) do
    local now, was = off[layer] == true, Panel.box_off[layer] == true
    -- A zone this guard did not switch off is never touched.
    if now or was then
      Panel.box_off[layer] = now
      set_zone(layer, 0, not now)
    end
  end
end

local function pointer_on_box(layer)
  local on_formation, on_settings = pointer_on_boxes()
  if layer == Panel.FORMATION then
    return on_formation == true
  end
  return on_settings == true
end

------------------------------------------------------------------ pad

-- Where each element's pad direction goes: the first target there is (or the nearest, for the cards).
Panel.PAD_MAP = {
  list = {right = {"crest_from_cell", "coach", "tactic_top", "card"}},
  coach = {left = {"list"}, right = {"flag", "pillar", "card"}, up = {"crest", "name"},
    down = {"tactic_top", "icon_first", "button", "formation"}},
  flag = {left = {"coach", "list"}, right = {"card"}, up = {"name", "crest"},
    down = {"pillar", "tactic_top", "icon_first", "button", "formation"}},
  pillar = {left = {"coach", "list"}, right = {"card"}, up = {"flag", "name", "crest"},
    down = {"tactic_top", "icon_first", "button", "formation"}},
  tactic = {left = {"list"}, right = {"card"}, up = {"tactic_above", "coach", "flag"},
    down = {"tactic_below", "icon_first", "button", "formation"}},
  icon = {left = {"icon_before", "list"}, right = {"icon_after", "card"}, up = {"tactic_bottom", "coach"},
    down = {"button", "formation"}},
  button = {left = {"list"}, right = {"card"}, up = {"icon_first", "tactic_bottom", "coach"}, down = {"formation"}},
  formation = {left = {"list"}, right = {"team_settings", "card"},
    up = {"button", "icon_first", "tactic_bottom", "coach"}, down = {"kit_panel", "card"}},
  team_settings = {left = {"formation"}, right = {"card"},
    up = {"button", "icon_last", "tactic_bottom", "coach"}, down = {"kit_panel"}},
  kit_panel = {left = {"team_settings", "formation"}, right = {"card"}, up = {"formation"}},
  crest = {left = {"list"}, right = {"name"}, down = {"coach", "tactic_top", "formation"}},
  name = {left = {"crest", "list"}, right = {"kit", "player_plate"}, down = {"card", "flag", "coach"}},
  kit = {left = {"name", "crest"}, right = {"player_plate"}, down = {"card", "flag", "coach"}},
  player_plate = {left = {"kit", "name"}, down = {"card"}},
  card = {
    left = {nearest = "y", among = {"flag", "pillar", "coach", "tactic_top", "tactic_middle", "tactic_bottom",
      "icon_first", "icon_last", "button", "team_settings", "formation", "kit_panel"}},
    up = {nearest = "x", among = {"crest", "name", "kit", "player_plate"}},
  },
}
-- The layers that are one pad element.
Panel.PAD_ELEMENTS = {[Panel.TACTICS] = "tactic", [Panel.FORMATION] = "formation", [Panel.TEAM_SETTINGS] = "team_settings",
  [Panel.BAR] = "crest", [Panel.TEAM_NAME] = "name", [Panel.PLAYER_PLATE] = "player_plate",
  [Panel.SYNERGY_UPPER] = "flag", [Panel.SYNERGY_LOWER] = "pillar", [Panel.ICON] = "icon", [Panel.LIST] = "list",
  [Panel.COACH] = "coach", [Panel.CARDS] = "card"}
-- The three tactic boxes, top to bottom.
Panel.TACTIC_TOP, Panel.TACTIC_MIDDLE, Panel.TACTIC_BOTTOM = 2, 1, 0

local function pad_element(layer)
  if layer == Panel.KIT then
    return Panel.mode == "header" and "kit" or "kit_panel"
  end
  if layer == Panel.button_layer() then
    return "button"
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

local function pad_tactic(index)
  if index < Panel.TACTIC_BOTTOM or index > Panel.TACTIC_TOP then
    return nil
  end
  return pad_one(Panel.TACTICS, index)
end

local function pad_icon(index)
  if not icons_shown() or index < 0 or index >= Panel.read_icons().count then
    return nil
  end
  return Panel.ICON, index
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
  tactic_top = function() return pad_tactic(Panel.TACTIC_TOP) end,
  tactic_middle = function() return pad_tactic(Panel.TACTIC_MIDDLE) end,
  tactic_bottom = function() return pad_tactic(Panel.TACTIC_BOTTOM) end,
  tactic_above = function(_, from_index) return pad_tactic(from_index + 1) end,
  tactic_below = function(_, from_index) return pad_tactic(from_index - 1) end,
  button = function()
    local layer = Panel.button_layer()
    if layer ~= nil and Panel.button.placed then
      return pad_one(layer, 0)
    end
    return nil
  end,
  icon_first = function() return pad_icon(0) end,
  icon_last = function() return pad_icon(Panel.read_icons().count - 1) end,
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
  elseif to == Panel.button_layer() then
    move_to_button(from, from_index)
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
  local button = Panel.button_layer()
  if button ~= nil and is_focus_active(button) then
    pad(button, 0, direction)
    return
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
  menu_command(Panel.FOCUS_MARK, layer, index, false)
end

------------------------------------------------------------------ squad keys

-- The tick of the active team beside the Z glyph; the V key and "Main" under it while the shown team is not the active
-- one; the squad list strip (N key, caption, squad numbers). Drawn on events only: a layer opening, a team switch, the
-- active team changing, and the attack / defense block settling. All places: Layout.SQUAD_KEYS.

-- The retail locals n4 (team set of the active team) and n5 (the shown one); nil when they cannot be read.
function Panel.shown_active()
  local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[Panel.STEM] or nil
  local locals = host ~= nil and host.L or nil
  if locals == nil then
    return nil
  end
  local ok, active, shown = pcall(function()
    return locals.n4, locals.n5
  end)
  if ok and type(active) == "number" and type(shown) == "number" then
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

-- True when every instance of the prompt layer is open (the layer has no opening group: Panel.open_keys opens it).
function Panel.keys_open()
  local K = L.SQUAD_KEYS.prompt
  for index = 0, K.instances - 1 do
    if not is_open(K.layer, index) then
      return false
    end
  end
  return true
end

-- Opens the instances of the prompt layer once; the drawing waits for their OnOpenLayer events.
function Panel.open_keys()
  local K = L.SQUAD_KEYS.prompt
  if menu_query(VRFW.commands.IS_EXIST_LAYER, K.layer) ~= true then
    return
  end
  for index = 0, K.instances - 1 do
    menu_command(VRFW.commands.OPEN_LAYER, K.layer, index)
  end
end

-- Draws `text` on prompt instance `index` with its glyph centre at (x, y) (the guide plate is right-anchored).
local function draw_prompt(index, text, x, y, scale, plate)
  local K = L.SQUAD_KEYS.prompt
  set_layer_visible(K.layer, index, true)
  menu_command(VRFW.commands.SET_MESH_VISIBLE, K.layer, K.plate, plate == true, index)
  menu_command(VRFW.commands.SET_MENU_TEXT_STRING, K.layer, K.button_node, "", index)
  menu_command(VRFW.commands.SET_MENU_TEXT_STRING, K.layer, K.text_node, text, index)
  menu_command(VRFW.commands.UPDATE_TEXT_PLATE, K.layer, index, K.text_node)
  menu_command(VRFW.commands.SET_DRAW_PRIORITY, K.layer, index, K.priority, true)
  menu_command(VRFW.commands.SET_LAYER_LOCAL_SCALE, K.layer, scale, scale, 1, index)
  menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, K.layer, x + K.text_cx * scale, y, 0, index)
end

local function text_of(id)
  local text = engine_query(@crc:CMND_TEXT_GET@, id)
  return type(text) == "string" and text or ""
end

-- The squad numbers "1 · 2 · 3": at most `numbers_max` around the shown one, the shown one tagged.
local function squad_numbers(shown, count)
  local S = L.SQUAD_KEYS.strip
  local first = math.max(1, math.min(shown - math.floor(S.numbers_max / 2), count - S.numbers_max + 1))
  local last = math.min(count, first + S.numbers_max - 1)
  local parts = {}
  for number = first, last do
    parts[#parts + 1] = number == shown and (S.highlight_open .. number .. S.highlight_close) or tostring(number)
  end
  return table.concat(parts, S.separator)
end

-- The squad list strip: its plate, the N key, the caption and the numbers; hidden without stored squads.
local function draw_strip(slots)
  local S, A = L.SQUAD_KEYS.strip, L.ATTACK_DEFENSE
  local templates = BasicQOL.team_templates
  local shown, count
  if type(templates) == "table" and type(templates.status) == "function" then
    shown, count = templates.status()
  end
  local x, y = global_position(A.layer, 0, A.number)
  local K = L.SQUAD_KEYS.prompt
  if type(shown) ~= "number" or type(count) ~= "number" or x == nil then
    for _, index in ipairs({slots.list_key, slots.list_text, slots.numbers, slots.plate}) do
      set_layer_visible(K.layer, index, false)
    end
    return
  end
  x, y = x + S.dx, y + S.dy
  draw_prompt(slots.plate, "", x, y, 1.0, true)
  menu_command(VRFW.commands.SET_LAYER_LOCAL_SCALE, K.layer, S.plate_w / S.plate_base_w, S.plate_h / S.plate_base_h, 1,
    slots.plate)
  draw_prompt(slots.list_key, L.SQUAD_KEYS.glyph.list, x + S.key_dx, y + S.key_dy, S.key_scale)
  draw_prompt(slots.list_text, text_of(@crc:basicqol_dock_squads@), x + S.caption_dx, y + S.caption_dy, S.caption_scale)
  draw_prompt(slots.numbers, squad_numbers(shown, count), x + S.numbers_dx, y + S.numbers_dy, S.numbers_scale)
end

-- Draws the header keys for the shown team: the tick when it is the active one, else the V key with its caption.
function Panel.draw_keys()
  Panel.keys_dirty = false
  if foreign_spec() ~= nil or not is_open(Panel.DOCK_NUMBER, 0) or not Panel.keys_open() then
    return
  end
  local active, shown = Panel.shown_active()
  local zx, zy = Panel.z_glyph()
  if active == nil or zx == nil then
    return
  end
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
    draw_prompt(slots.main_text, text_of(@crc:basicqol_dock_main@), zx + K.main.text_dx, zy + K.main.text_dy,
      K.main.text_scale)
  end
  draw_strip(slots)
end

------------------------------------------------------------------ menu callbacks

local function on_open_layer(layer, index)
  apply_layer(layer, index)
  if layer == Panel.DOCK_NUMBER or layer == L.SQUAD_KEYS.mark.layer or layer == L.SQUAD_KEYS.prompt.layer then
    Panel.draw_keys()
  end
  index = index or 0
  if layer ~= nil and layer == Panel.button_layer() then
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
  if layer == Panel.button.layer or layer == Panel.ICON or layer == Panel.FRAMES[1] or layer == Panel.FRAMES[2]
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
  if to == Panel.button_layer() then
    Panel.shift = nil
    show_help(select(2, Panel.button_layer()).help)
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
  place_button()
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
-- The team switch and the dock coming back from a child menu move the field.
after("UpdateTeamDockNo", function(...)
  Panel.arm_placing(...)
  Panel.draw_keys()
end)
-- Retail draws the active team's background (and its tick) when a team becomes active or another one is shown.
after("SetActiveDockBackground", Panel.draw_keys)
after("OnInit", Panel.open_keys)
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
