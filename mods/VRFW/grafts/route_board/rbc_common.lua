-- VRFW route_board BEGIN VRFW
VRFW.route_board_commands = VRFW.route_board_commands or {}
VRFW.route_board_commands.STEM = "vs_route_town_command_select_menu"
VRFW.route_board_commands.LOCALS = {
  n = {function() return n end, function(v) n = v end},             -- the piece's index on the board
  n2 = {function() return n2 end, function(v) n2 = v end},         -- the piece's save slot (statusFlagIndex)
  n4 = {function() return n4 end, function(v) n4 = v end},         -- the piece's game id
  n6 = {function() return n6 end, function(v) n6 = v end},         -- the battle list's kind: 0 a match piece, 1 a gate piece
  n12 = {function() return n12 end, function(v) n12 = v end},      -- the parent menu (the board)
  t3 = {function() return t3 end, function(v) t3 = v end},         -- the menu's rows ({difficultyType, ...}, OnInit)
  flag = {function() return flag end, function(v) flag = v end},
  flag2 = {function() return flag2 end, function(v) flag2 = v end} -- the drop-rate window is open
}
VRFW.route_board_commands.L = setmetatable({}, {
  __index = function(_, k)
    local a = VRFW.route_board_commands.LOCALS[k]
    if a == nil then
      error("VRFW.route_board_commands.L: the command menu serves no local " .. tostring(k), 2)
    end
    return a[1]()
  end,
  __newindex = function(_, k, v)
    local a = VRFW.route_board_commands.LOCALS[k]
    if a == nil then
      error("VRFW.route_board_commands.L: the command menu serves no local " .. tostring(k), 2)
    end
    a[2](v)
  end
})

-- Warns once per menu when save slot `slot` the game's piece info answered is not the slot of the piece's route node:
-- an extended node read through its proxy byte (route-board.md section 6), so every slot reader of the menu misses the
-- node. The line tells whether the route slot hook was in before the rows were asked and whether it read the slots.
function VRFW.route_board_commands.check_slot(slot)
  local RS = VRFW.route_slots
  local hooked = RS ~= nil and RS.installed == true
  if VRFW.route_nodes == nil or VRFW.route_nodes.load == nil then
    return
  end
  local idx = VRFW.route_board_commands.L.n
  local node = VRFW.route_nodes.load().byIdx[idx]
  if node ~= nil and node.slot ~= slot then
    VRFW.logger.new("VRFW route_board").warn("command menu of piece index", idx, "piece", node.piece, "answered slot",
      slot, "but its route node has slot", node.slot, "; route slot hook in before the rows:", tostring(hooked),
      "; extended slots read:", tostring(RS ~= nil and RS.by_idx ~= nil))
  end
end

function VRFW.route_board_commands.rows(rows, kind, slot)
  VRFW.route_board_commands.check_slot(slot)
  if VRFW.node_menu ~= nil and VRFW.node_menu.rows_for ~= nil then
    local g = VRFW.node_menu.rows_for(slot, rows)
    if g ~= nil then
      return g
    end
  end
  if (VRFW.route_nodes ~= nil and VRFW.route_nodes.rows ~= nil) then
    return VRFW.route_nodes.rows(rows, slot)
  end
  return rows
end

function VRFW.route_board_commands.guide(item, icons, texts, cmds)
end

VRFW.route_board_commands.ROWS = @crc:vsroute01_16_sub_list@
-- The commands a row refresh leaves out: the row's open (it plays the row's open animation again) and, on the focused
-- row, the focus flag and the cursor placement (the row already has both).
VRFW.route_board_commands.OPEN_LAYER = @crc:CMND_OPEN_LAYER@
VRFW.route_board_commands.SET_FOCUS = VRFW.commands.FOCUS_SET          -- (layer, instance, on)
VRFW.route_board_commands.CURSOR_LOCATOR = VRFW.commands.SET_CURSOR_LOCATOR      -- (layer, cursor, instance, count)

-- Runs fn(...) with the calls of each menu command of `skips` left out when skips[command](layer, at) answers true;
-- answers fn's results.
function VRFW.route_board_commands.without_commands(skips, fn, ...)
  local menu = {}
  for command, skip in pairs(skips) do
    menu[command] = function(continue, ...)
      local _, layer, at = ...
      if skip(layer, at) then
        return nil
      end
      return continue(...) -- the arguments as given (their count kept)
    end
  end
  return VRFW.host.with_commands({ menu = menu }, fn, ...)
end

-- Sets battle row `instance` (0-based) up again from the menu's rows (t3) in place, for a mod that changed that row: the
-- retail OnSetupLayer and every hook on it run without the row's closing CMND_OPEN_LAYER, so the row does not play its
-- open animation again; on the focused row the retail OnChangeFocus runs again (button guide, level-sync icon) without
-- its focus flag and cursor placement. Call only from OnInit, Step or another callback.
function VRFW.route_board_commands.refresh_row(instance)
  local C = VRFW.route_board_commands
  local function this_row(layer, at)
    return layer == C.ROWS and at == instance
  end
  local function rows(layer)
    return layer == C.ROWS
  end
  C.without_commands({ [C.OPEN_LAYER] = this_row }, OnSetupLayer, C.ROWS, instance)
  if VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, C.ROWS) == instance then
    C.without_commands({ [C.SET_FOCUS] = rows, [C.CURSOR_LOCATOR] = rows }, OnChangeFocus, C.ROWS, instance)
  end
end

function VRFW.route_board_commands.service_piece()
  if VRFW.node_menu == nil or VRFW.node_menu.menu_of_slot == nil or VRFW.route_board_commands == nil or VRFW.route_board_commands.L == nil then
    return false
  end
  local ok, slot = pcall(function() return VRFW.route_board_commands.L.n2 end)
  return ok and type(slot) == "number" and VRFW.node_menu.menu_of_slot(slot) ~= nil
end

VRFW.route_board_commands.panel = VRFW.route_board_commands.panel or {extra = 0, bands = {}}
-- The battle list as placed: a match piece's list (vsroute01_15c) has its first row's centre line at screen y 442; a gate
-- piece's list (vsroute01_15d) places its rows 40 px lower (its first row locator _atc_list01 at 69 px under the list's
-- origin, the match list's at 29), so ROW_SHIFT gives that offset per list kind.
VRFW.route_board_commands.GEOMETRY = {FIRST_ROW_MID_Y = 442, ROW_STEP = 70, ROW_HALF_HEIGHT = 30, PANEL_MID_X = 436,
  ROW_SHIFT = {[0] = 0, [1] = 40}}

-- Returns the screen y (1920 x 1080, y down) of the centre line of battle row `index` (from 1) in the list as placed (its
-- kind's layout: a match or a gate piece).
function VRFW.route_board_commands.row_mid_y(index)
  local g = VRFW.route_board_commands.GEOMETRY
  local kind = VRFW.route_board_commands.panel.kind
  return g.FIRST_ROW_MID_Y + (g.ROW_SHIFT[kind] or 0) + g.ROW_STEP * (math.max(index or 1, 1) - 1)
end

function VRFW.route_board_commands.list_layer(layer, kind, rows)
  local p = VRFW.route_board_commands.panel
  p.layer, p.kind, p.rows, p.extra, p.bands, p.reserved = layer, kind, rows, 0, {}, {}
  local ok, x, y = pcall(funcLuaMenuCommand, @crc:CMND_GET_LAYER_LOCAL_POS@, layer, 0)
  p.x = ok and type(x) == "number" and x or nil
  p.y = ok and type(y) == "number" and y or nil
end

function VRFW.route_board_commands.panel_extra(layer, kind, rows, extra)
  VRFW.route_board_commands.panel.extra = extra
end

-- Returns a band's height as laid out.
function VRFW.route_board_commands.band_height(p, id)
  local band = (p.bands or {})[id]
  local reserve = (p.reserved or {})[id]
  local h = band ~= nil and band.height or 0
  if reserve ~= nil and reserve.height > h then
    h = reserve.height
  end
  return h
end

function VRFW.route_board_commands.band_order(p, id)
  local band = (p.bands or {})[id] or (p.reserved or {})[id]
  return band ~= nil and band.order or 0
end

function VRFW.route_board_commands.bands_changed(p)
  local total, seen = 0, {}
  for _, list in ipairs({p.bands or {}, p.reserved or {}}) do
    for id in pairs(list) do
      if not seen[id] then
        seen[id] = true
        total = total + VRFW.route_board_commands.band_height(p, id)
      end
    end
  end
  if total == p.extra then
    return
  end
  if p.layer ~= nil then
    VRFW.route_board_commands.panel_extra(p.layer, p.kind, p.rows, total)
  else
    p.extra = total
  end
end

function VRFW.route_board_commands.panel_band(id, height, order)
  local p = VRFW.route_board_commands.panel
  p.bands = p.bands or {}
  local old = p.bands[id]
  height = height or 0
  order = order or 0
  if height <= 0 then
    if old == nil then
      return
    end
    p.bands[id] = nil
  elseif old ~= nil and old.height == height and old.order == order then
    return
  else
    p.bands[id] = {height = height, order = order}
  end
  VRFW.route_board_commands.bands_changed(p)
end

function VRFW.route_board_commands.panel_band_reserve(id, height, order)
  local p = VRFW.route_board_commands.panel
  p.reserved = p.reserved or {}
  if (height or 0) <= 0 then
    p.reserved[id] = nil
  else
    p.reserved[id] = {height = height, order = order or 0}
  end
  VRFW.route_board_commands.bands_changed(p)
end

function VRFW.route_board_commands.panel_band_top(id)
  local p = VRFW.route_board_commands.panel
  local y = VRFW.route_board_commands.row_mid_y(p.rows) + VRFW.route_board_commands.GEOMETRY.ROW_HALF_HEIGHT
  local own = VRFW.route_board_commands.band_order(p, id)
  local seen = {[id] = true}
  for _, list in ipairs({p.bands or {}, p.reserved or {}}) do
    for other in pairs(list) do
      if not seen[other] then
        seen[other] = true
        local o = VRFW.route_board_commands.band_order(p, other)
        if o < own or (o == own and other < id) then
          y = y + VRFW.route_board_commands.band_height(p, other)
        end
      end
    end
  end
  return y
end

function VRFW.route_board_commands.panel_shift()
  local p = VRFW.route_board_commands.panel
  if p.layer == nil or p.x == nil or p.y == nil then
    return 0, 0
  end
  local ok, x, y = pcall(funcLuaMenuCommand, @crc:CMND_GET_LAYER_LOCAL_POS@, p.layer, 0)
  if not ok or type(x) ~= "number" or type(y) ~= "number" then
    return 0, 0
  end
  return x - p.x, y - p.y
end
-- VRFW route_board END
