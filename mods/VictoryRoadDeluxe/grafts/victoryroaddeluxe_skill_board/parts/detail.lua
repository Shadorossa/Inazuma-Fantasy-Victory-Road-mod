-- The detail part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: a move row shows
-- its move as a move row on the move panel (the retail move window keeps only its tags), the detail windows sit where
-- each view puts them, and the stat radar stays hidden but in the set preview's stats page. Layout:
-- skill_board_layout.toml.
local DETAIL = @SKILL_BOARD_LAYOUT@
local move_panel = {shown = false, view = "compact"}    -- whether the move panel shows the focused move, and the view
local radar_state = {shown = false}   -- whether a panel of the board (the set preview) shows the stat radar

-- Shows (`on`) or hides the parts `parts` names on instance `instance` (default 0) of `layer`: its meshes, texts,
-- locators and numbers.
local function set_parts(layer, parts, on, instance)
  instance = instance or 0
  for _, mesh in ipairs(parts.hidden_meshes) do
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, layer, mesh, on, instance)
  end
  for _, text in ipairs(parts.hidden_texts) do
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, text, on, instance)
  end
  for _, locator in ipairs(parts.hidden_locators) do
    funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, on, instance)
  end
  for _, number in ipairs(parts.hidden_numbers) do
    funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, instance, number, on)
  end
end

--- Places the move panel's tension gauges: with the Spirit's pool (`pool_on`) the move's gauge and the pool's side by
--- side, both scaled down; without it the move's gauge at its layout place.
function Board.detail_tension_place(pool_on)
  local panel, P = DETAIL.layers.panel, DETAIL.pool
  if not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, panel) then
    return
  end
  for _, gauge in ipairs({{0, pool_on and P.move_x or P.x, pool_on and P.scale or 1}, {P.instance, P.pool_x, P.scale}}) do
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, panel, gauge[1], P.node, 0, gauge[2])
    funcLuaMenuCommand(VRFW.commands.NODE_POSITION, panel, gauge[1], P.node, 1, P.y)
    funcLuaMenuCommand(VRFW.commands.NODE_SIZE, panel, gauge[1], P.node, gauge[3], gauge[3])
  end
end

--- Places the detail windows for view `view` ("move": a move row, "compact": the Spirit / Mix row or an empty row).
function Board.detail_view(view)
  local P = DETAIL.places
  move_panel.view = view
  local base = DETAIL.layers.base
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, base) then
    for _, place in ipairs({{P.detail_locator, P.detail[view]}, {P.level_locator, P.level[view]}}) do
      funcLuaMenuCommand(VRFW.commands.NODE_POSITION, base, 0, place[1], 0, place[2][1])
      funcLuaMenuCommand(VRFW.commands.NODE_POSITION, base, 0, place[1], 1, place[2][2])
    end
  end
  local level_lock = DETAIL.layers.level_lock
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, level_lock) then
    local k = P.level_scale[view]
    funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, level_lock, k, k, 1, 0)
  end
end

--- The view the detail windows stand in now (Board.detail_view).
function Board.detail_view_current()
  return move_panel.view
end

--- Moves aura window `layer` to the Spirit / Mix row's place on the card.
function Board.detail_aura_place(layer)
  local P = DETAIL.places
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, 0, P.aura_node, 0, P.aura_shift[1])
  funcLuaMenuCommand(VRFW.commands.NODE_POSITION, layer, 0, P.aura_node, 1, P.aura_shift[2])
end

--- Sets up the move panel's layers (draw order, hidden until a move row shows); answers true when `layer` is one.
function Board.detail_setup_layer(layer, instance)
  local L, P = DETAIL.layers, DETAIL.panel
  local priority = layer == L.panel and P.priority or layer == L.panel_row and P.row_priority or nil
  if priority == nil then
    return false
  end
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, layer, instance, priority, true)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
  return true
end

--- Hides the move panel (its pool gauge too) and its move row.
function Board.detail_panel_hide()
  move_panel.shown = false
  local panel = DETAIL.layers.panel
  for _, shown in ipairs({{panel, 0}, {panel, DETAIL.pool.instance}, {DETAIL.layers.panel_row, 0}}) do
    if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, shown[1]) and VRFW.host.layers.open(shown[1], shown[2]) then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, shown[1], shown[2], false)
    end
  end
  -- The move row's badge slots hide with it.
  VRFW.move_badges.sync_row(DETAIL.layers.panel_row, 0)
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, panel) then
    VRFW.ui_plates.move_plate.tension_off(panel, 0)
    Board.detail_tension_place(false)
  end
end

--- Shows again the retail move window's parts the move view hid under the panel, so the next fill starts from the
--- retail window.
function Board.detail_restore()
  local layer, parts = DETAIL.layers.detail, DETAIL.detail.under_panel
  set_parts(layer, parts, true)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, layer, DETAIL.detail.ai_tag, true, 0)
end

-- The move row of the panel: the shared move plate and the tension gauge of the move's cost (none for a move whose
-- technique look has no tension row, VRFW.technique_looks); answers true when drawn.
local function panel_row(move, team_info, open)
  local L = DETAIL.layers
  if not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, L.panel)
      or not funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, L.panel_row) then
    return false
  end
  open(L.panel)
  set_parts(L.panel, DETAIL.panel, false)
  local filled, why = VRFW.ui_plates.move_plate.fill(L.panel_row, 0, chara, move,
    {page = L.panel, open = open, restore = {nil, L.detail, 0, nil, nil}})
  if not filled then
    Board.log("move panel row not drawn", VRFW.ids.hex_text(move), tostring(why))
    return false
  end
  if VRFW.technique_looks.shows_tension(move) then
    local known, cost = funcLuaCommand(@crc:CMND_GET_SOCCER_SKILL_INFO@, move, DETAIL.panel.cost_field)
    -- the plain tension look back on the gauge: the Spirit card (parts/spirit_panel.lua) gives it the PEG / SP look
    VRFW.ui_plates.move_plate.tension(L.panel, 0, (known and type(cost) == "number") and cost or nil,
      {teams = table.pack(team_info, 255), look = function(layer, inst)
        pcall(VictoryRoadDeluxe.spirit_card.peg_look, layer, inst, false)
      end})
  else
    VRFW.ui_plates.move_plate.tension_off(L.panel, 0)
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L.panel, 0, true)
  move_panel.shown = true
  return true
end

--- After the retail fill of the move window: the move as a move row on the panel, the window's tags alone beside it
--- (no AI use tag on a locked row; without the panel the window keeps its own band, name and gauge); answers whether
--- the panel shows the move.
function Board.detail_move(move, team_info, locked, open)
  local drawn = panel_row(move, team_info, open)
  local layer = DETAIL.layers.detail
  set_parts(layer, DETAIL.detail.always_hidden, false)
  if drawn then
    set_parts(layer, DETAIL.detail.under_panel, false)
  end
  if locked then
    funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, layer, DETAIL.detail.ai_tag, false, 0)
  end
  return drawn
end

--- The window whose tension row the move detail shows (the use bar hangs under it): the move panel while it shows the
--- move, else the retail move window.
function Board.move_detail_layer()
  return move_panel.shown and DETAIL.layers.panel or Board.MOVE_DETAIL_LAYER
end

--- Where the «IA activada» tag of move window `layer` (default the board's move window) instance `instance` (default
--- 0) sits: its top-left corner in the screen's units (y up); nil while that window or its tag is hidden. Any technique
--- detail window built on the retail move plate carries the tag, so parts drawn under it work on each of them.
function Board.ai_tag_place(layer, instance)
  layer, instance = layer or DETAIL.layers.detail, instance or 0
  local tag = DETAIL.detail.ai_tag
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, layer) ~= true
      or VRFW.host.layers.open(layer, instance) ~= true
      or funcLuaMenuCommand(@crc:CMND_IS_LAYER_VISIBLE@, layer, instance) ~= true
      or funcLuaMenuCommand(VRFW.commands.IS_MESH_VISIBLE, layer, tag, instance) ~= true then
    return nil
  end
  local x, y = funcLuaMenuCommand(VRFW.commands.GET_MESH_GLOBAL_POSITION, layer, instance, tag)
  if type(x) ~= "number" or type(y) ~= "number" then
    return nil
  end
  return x, y
end

--- Whether the training mode is on (parts/training_mode.lua answers it).
function Board.training_active()
  return false
end

--- Whether `layer` is a layer of the stat radar, which the board shows only in the set preview's stats page.
function Board.is_radar_layer(layer)
  for _, radar in pairs(DETAIL.radar) do
    if radar == layer then
      return true
    end
  end
  return false
end

-- Shows (`visible`) or hides every open instance of the stat radar's layers; the stat box beside the radar shows only
-- where the frame opened it (the story attack / defence plate).
local function radar_visible(visible)
  radar_state.shown = visible
  for name, layer in pairs(DETAIL.radar) do
    if funcLuaMenuCommand(@crc:CMND_IS_EXIST_LAYER@, layer) then
      local wanted = visible and (name ~= "stat_box" or rpg_params)
      local instance = 0
      while VRFW.host.layers.open(layer, instance) do
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, wanted)
        instance = instance + 1
      end
    end
  end
end

--- Hides every instance of the stat radar's layers that is open.
function Board.radar_hide()
  radar_visible(false)
end

--- Shows the stat radar for the set preview's stats page, which draws the set's stats on it.
function Board.radar_show()
  radar_visible(true)
end

--- Whether a panel of the board shows the stat radar now (the player page of the right page then leaves it alone).
function Board.radar_shown()
  return radar_state.shown
end

--- Whether the right page has its white card (the player page block's host of this screen); the training mode then
--- draws no card of its own.
function Board.page_card_present()
  local host = VictoryRoadDeluxe.PLAYER_PAGE_HOST
  return type(host) == "table" and type(host.cards) == "table"
end

--- Sizes the white card of the right page (the player page block's host of this screen, host_player_page.lua) for what
--- the page shows: the training mode's card down to its content (Board.training_card) while it shows, the detail card
--- while a row's detail shows, the idle card while a button or the role medal holds the focus. Runs on the board's
--- events; a new rect marks the player page's layout due (the page applies the rect in its layout pass only).
function Board.page_card()
  if not Board.page_card_present() then
    return
  end
  local host = VictoryRoadDeluxe.PLAYER_PAGE_HOST
  local card
  if Board.training_active() then
    card = Board.training_card(host.cards.training)
  else
    card = Board.focused_row() ~= nil and host.cards.detail or host.cards.idle
  end
  local kept = type(host.card) == "table"
  for k = 1, 4 do
    kept = kept and host.card[k] == card[k]
  end
  if kept then
    return
  end
  host.card = card
  local page = VictoryRoadDeluxe.player_page
  if type(page) == "table" and type(page.layout_due) == "function" then
    page.layout_due()
  end
end

--- The Spirit / Mix row's level lock layout and the Mix half's lock layer.
Board.HALF_LOCK = DETAIL.half_lock
Board.MIX_LOCK_LAYER = DETAIL.layers.mix_lock
