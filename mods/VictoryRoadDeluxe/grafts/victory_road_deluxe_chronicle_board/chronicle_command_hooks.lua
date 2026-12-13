-- runs at load but the definitions and the registrations (no engine call).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.chronicle_command = VictoryRoadDeluxe.chronicle_command or {}
@LINEUP@
@ORB_BAR@
local K = VictoryRoadDeluxe.chronicle_command

-- Returns the difficulty context of a battle list of kind `kind` (0 a match piece, 1 a gate piece).
function K.context_of(kind)
  return kind == 1 and "gate" or "route"
end

-- Returns the difficulty context of the open menu's piece.
function K.context()
  return K.context_of(VRFW.route_board_commands.L.n6)
end

-- Returns the rows for kind (1 is a gate piece).
function K.rows(rows, kind)
  local s = VRFW.match_difficulty ~= nil and VRFW.match_difficulty.set(K.context_of(kind)) or nil
  if s == nil or rows == nil then
    return rows
  end
  local keep = {}
  for i = 1, #rows do
    if s[rows[i].difficultyType] then
      keep[#keep + 1] = rows[i]
    end
  end
  return keep
end

-- Panel layout per list layer kind (0 normal, 1 gate).
K.PANEL = {
  [0] = {node = @crc:_list_base01@, width = 700, height = 644, slots = 8},
  [1] = {node = @crc:_list_base02@, width = 700, height = 472, slots = 5}
}
K.ROW_HEIGHT = 70
K.NODE_SCALE = VRFW.commands.NODE_SIZE         -- (layer, instance, node, width, height): a quad's size in px

function K.fit_panel(layer, kind, rows, extra)
  local p = K.PANEL[kind]
  if p == nil or rows == nil or rows < 1 then
    return
  end
  funcLuaMenuCommand(K.NODE_SCALE, layer, 0, p.node, p.width, p.height - K.ROW_HEIGHT * (p.slots - rows) + (extra or 0))
end

function K.service_piece()
  return (VRFW.route_board_commands ~= nil and VRFW.route_board_commands.service_piece ~= nil) and VRFW.route_board_commands.service_piece()
end

function K.fits_panel(kind)
  return VRFW.match_difficulty ~= nil
    and (VRFW.match_difficulty.set(K.context_of(kind)) ~= nil or K.service_piece())
end

-- Returns whether this mod's match panel (the team lineup band) owns the panel.
function K.owns_panel(kind)
  return K.fits_panel(kind) and not K.service_piece()
end

-- Autocomplete: Select on the Chronicle row asks the board (vs_route_town_menu) to record the win.
K.SELECT_FUNCTION = 692387310     -- the CMD_FUNCTION of CMD_FUNC2 in this menu's setting (Select, keyboard Tab)
K.SELECT_INPUT = @crc:CMD_FUNC2@
K.SELECT_GLYPH = 3401540579       -- the guide glyph retail pairs with CMD_FUNC2 on this menu
K.AUTOCOMPLETE_TEXT = @crc:chronicle_deluxe_autocomplete_prompt@
K.AUTOCOMPLETE_REQUEST = @crc:chronicle_deluxe_autocomplete_request@ -- read by the board
K.CHRONICLE = 1                   -- the Chronicle row's difficultyType
K.ROWS = @crc:vsroute01_16_sub_list@
K.MENU = @crc:vs_route_town_command_select_menu@
K.GUIDE_LAYER = @crc:mainmenu01_06_base_button_guide@
K.CMD = {
  GET_CLEAR = @crc:CMND_GET_CHRONICLE_CLEAR_STATUS@,         -- (slot, difficulty)
  GET_LOCK = @crc:CMND_GET_CHRONICLE_LOCK_STATUS@,          -- (slot, difficulty)
  GUIDE_EXTRA = 2190844859,       -- (parent menu, guide layer, 0, on): retail turns it on for a guide with two entries
  SOUND = @crc:CMND_SND_PLAY_SE@,
  SOUND_DECIDE = @crc:sy0000@,
  CLOSE_MENU = @crc:CMND_CLOSE_MENU_OBJECT@,
}

-- Returns the focused battle row.
function K.focused_row()
  local index = VRFW.focus.get(K.ROWS)
  return index ~= nil and VRFW.route_board_commands.L.t3[index + 1] or nil
end

-- Returns whether a row is an open, not yet beaten Chronicle battle.
function K.can_autocomplete(row)
  if row == nil or row.difficultyType ~= K.CHRONICLE or K.service_piece() then
    return false
  end
  local slot = VRFW.route_board_commands.L.n2
  return not funcLuaCommand(K.CMD.GET_LOCK, slot, K.CHRONICLE) and not funcLuaCommand(K.CMD.GET_CLEAR, slot, K.CHRONICLE)
end

-- Closes the menu with the board's request written (no retail result: the board goes back as after Back).
function K.request_autocomplete()
  local L = VRFW.route_board_commands.L
  funcLuaCommand(K.CMD.SOUND, K.CMD.SOUND_DECIDE)
  VictoryRoadDeluxe.chronicle_lineup.hide()
  SetupButtonGuide()
  VRFW.param.replace(K.AUTOCOMPLETE_REQUEST, 1)
  funcLuaCommand(K.CMD.CLOSE_MENU, K.MENU)
  L.flag = true
end

-- The level circle of a ranked row's difficulty ([config.row_art] level_circle, by MatchDifficulty id: the Deluxe
-- battle's in its own colours); nil = the retail circle. Read by VRFW 115_ranked_rows.lua.
function K.row_circle(difficulty)
  local m = VRFW.match_difficulty ~= nil and VRFW.match_difficulty.of(K.context(), difficulty) or nil
  local O = VictoryRoadDeluxe.chronicle_orb_bar
  local circle = m ~= nil and VRFW.host.config_optional(O.MOD, "row_art.level_circle." .. m.id, "string") or nil
  return circle ~= "" and circle or nil
end

-- The art in the place of a ranked row's mark box and tick: the hexagon set of its difficulty (its RankBadge, the node
-- badge's own sprites, also in the row atlas vsroute01_16) with its best rank, the
-- empty hexagon before the first win, the hexagon with a tick for a win with no rank recorded (a win from before its
-- rows were ranked). The second answer is false for a difficulty this part gives no hexagon set.
function K.row_tick(difficulty, best)
  local O = VictoryRoadDeluxe.chronicle_orb_bar
  local c = O.fold_config(K.context())
  if c == nil or c.prefix[difficulty] == nil then
    return nil, false
  end
  local won = best == nil and funcLuaCommand(K.CMD.GET_CLEAR, VRFW.route_board_commands.L.n2, difficulty) == true
  return O.rank_sprite(c, difficulty, best, won), true
end

-- The Deluxe battle folded into the Heroic battle's row ([config.deluxe_fold], owner 2026-11-24): a normal piece's
-- command menu shows two rows; once the Heroic battle is won the toggle key ([config.deluxe_fold] toggle_input, its
-- glyph beside the row) swaps that row to the Deluxe battle and back; once the Deluxe battle is won the row opens on it.
-- The Deluxe battle itself is unchanged: its match, its rewards and its rank. K.fold = the fold of the open menu (nil = none).
-- FUNCTION: the CMD_FUNCTION argument of the battle list's toggle row (Modes/Chronicle/Menus/deluxe_fold.toml: the menu's own input
-- row, so the pad and the keyboard binding of the action both reach OnFunction).
K.FOLD = {FUNCTION = @crc:chronicle_deluxe_fold_toggle@, SOUND = @crc:sy0005@}

-- The toggle key's glyph and its place ([config.deluxe_fold]), read once; glyph nil = a key missing (no glyph).
function K.fold_keys()
  if K.keys == nil then
    local O = VictoryRoadDeluxe.chronicle_orb_bar
    local input = O.config_value("deluxe_fold.toggle_input")
    K.keys = {glyph = input ~= nil and ("<" .. input .. ">") or nil, x = tonumber(O.config_value("deluxe_fold.key_x")),
              dy = tonumber(O.config_value("deluxe_fold.key_dy")), scale = tonumber(O.config_value("deluxe_fold.key_scale"))}
    if K.keys.x == nil or K.keys.dy == nil or K.keys.scale == nil then
      K.keys.glyph = nil
    end
  end
  return K.keys
end

-- Folds the alternate row of a piece into its base row's place (a match piece: the Heroic battle's; a gate piece: the gate
-- battle's, [config.deluxe_fold] gate_base): the rows without it, the base row's place showing the alternate when it is
-- won. Rows of a piece without both stay as they are.
function K.fold_rows(rows, kind, slot)
  K.fold = nil
  local O = VictoryRoadDeluxe.chronicle_orb_bar
  local c = O.fold_config(K.context_of(kind))
  if c == nil or rows == nil or K.service_piece() then
    return rows
  end
  local out, base, alternate = {}, nil, nil
  for i = 1, #rows do
    local d = rows[i].pattern == 1 and rows[i].difficultyType or nil
    if d == c.alternate then
      alternate = rows[i]
    else
      out[#out + 1] = rows[i]
      if d == c.base then
        base = #out
      end
    end
  end
  if alternate == nil or base == nil then
    return rows
  end
  local top, _, alternate_won = O.fold_state(c, slot, true)
  local base_won = funcLuaCommand(K.CMD.GET_CLEAR, slot, c.base) == true
  K.fold = {index = base, c = c, open = base_won or (top == c.alternate and alternate_won), prev = false, shown = false,
            ready = false, rows = {[c.base] = out[base], [c.alternate] = VRFW.route_row_art.badged(alternate)}}
  if top == c.alternate then
    out[base] = K.fold.rows[c.alternate]
  end
  return out
end

function K.log(...)
  K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe fold")
  K.logger(...)
end

-- Swaps the folded row between its base and its alternate and sets the row up again in place (no open animation).
function K.fold_toggle(f)
  local L = VRFW.route_board_commands.L
  local d = L.t3[f.index].difficultyType == f.c.base and f.c.alternate or f.c.base
  L.t3[f.index] = f.rows[d]
  funcLuaCommand(K.CMD.SOUND, K.FOLD.SOUND)
  VRFW.route_board_commands.refresh_row(f.index - 1)
end

-- Each frame: the key glyph beside the folded row while it can swap (the press comes through OnFunction).
function K.fold_step()
  local f = K.fold
  local k = K.fold_keys()
  local open = K.fold_can_swap(f) and k.glyph ~= nil
  if f ~= nil and open ~= f.shown then
    f.shown = open
    VictoryRoadDeluxe.chronicle_lineup.key_label(open and k.glyph or nil, k.x,
      VRFW.route_board_commands.row_mid_y(f.index) + k.dy, k.scale)
  end
end

-- Whether the fold `f` can swap now: the base or the alternate is won (a win with no rank counts), its row is set up and
-- the menu takes input (not closing, no drop-rate window).
function K.fold_can_swap(f)
  local L = VRFW.route_board_commands.L
  return f ~= nil and f.open and f.ready and not L.flag and not L.flag2
end

if VRFW.host ~= nil then
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_row_art.tick", {id = "VictoryRoadDeluxe.row_art_tick", phase = "around",
    fn = function(nxt, difficulty, best)
      local sprite, ours = K.row_tick(difficulty, best)
      if not ours then
        return nxt(difficulty, best)
      end
      return sprite
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_row_art.circle", {id = "VictoryRoadDeluxe.row_art_circle", phase = "around",
    fn = function(nxt, difficulty)
      return K.row_circle(difficulty) or nxt(difficulty)
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_board_commands.rows", {id = "VictoryRoadDeluxe.chronicle_board", phase = "around",
    fn = function(nxt, rows, kind, slot)
      return K.fold_rows(nxt(K.rows(rows, kind), kind, slot), kind, slot)
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "OnSetupLayer", {id = "VictoryRoadDeluxe.deluxe_fold", phase = "after",
    fn = function(r, layer, instance)
      if K.fold ~= nil and layer == K.ROWS and instance == K.fold.index - 1 then
        K.fold.ready = true
      end
    end})
  -- frame-calls: writes the fold key glyph only when the swap state changes (K.fold.shown); idle frames read Lua state only
  VRFW.host.on("vs_route_town_command_select_menu", "Step", {id = "VictoryRoadDeluxe.deluxe_fold", phase = "after",
    fn = function()
      K.fold_step()
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_board_commands.list_layer", {id = "VictoryRoadDeluxe.panel_fit",
    phase = "after", fn = function(r, layer, kind, rows)
      if K.fits_panel(kind) then
        K.fit_panel(layer, kind, rows, VRFW.route_board_commands ~= nil and VRFW.route_board_commands.panel.extra or 0)
      end
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_board_commands.panel_extra", {id = "VictoryRoadDeluxe.panel_band",
    phase = "after", fn = function(r, layer, kind, rows, extra)
      if layer ~= nil and K.fits_panel(kind) then
        K.fit_panel(layer, kind, rows, extra)
      end
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "VRFW.route_board_commands.guide", {id = "VictoryRoadDeluxe.autocomplete",
    phase = "after", fn = function(r, item, icons, texts, commands)
      if K.can_autocomplete(item) then
        icons[#icons + 1], texts[#texts + 1], commands[#commands + 1] = K.SELECT_GLYPH, K.AUTOCOMPLETE_TEXT, K.SELECT_INPUT
        VRFW.host.menu_command(K.CMD.GUIDE_EXTRA, VRFW.route_board_commands.L.n12, K.GUIDE_LAYER, 0, true)
      end
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "OnFunction", {id = "VictoryRoadDeluxe.autocomplete",
    phase = "before", fn = function(a1)
      local L = VRFW.route_board_commands.L
      if a1 ~= K.SELECT_FUNCTION or L.flag or L.flag2 or not K.can_autocomplete(K.focused_row()) then
        return
      end
      K.request_autocomplete()
      return VRFW.host.HALT
    end})
  VRFW.host.on("vs_route_town_command_select_menu", "OnFunction", {id = "VictoryRoadDeluxe.deluxe_fold",
    phase = "before", fn = function(a1)
      if a1 ~= K.FOLD.FUNCTION then
        return
      end
      local f = K.fold
      local swap = K.fold_can_swap(f)
      K.log("fold key: piece slot", VRFW.route_board_commands.L.n2, "fold", tostring(f ~= nil), "swap", tostring(swap),
        "row", f ~= nil and VRFW.route_board_commands.L.t3[f.index].difficultyType or "-")
      if swap then
        K.fold_toggle(f)
      end
      return VRFW.host.HALT
    end})
  VictoryRoadDeluxe.chronicle_lineup.register("vs_route_town_command_select_menu", K.owns_panel)
end
