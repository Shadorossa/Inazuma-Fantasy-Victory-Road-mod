-- The key hints part of victoryroaddeluxe_skill_board_menu: the R2 glyph in the footer button's own key slot (R2 runs
-- the footer button's action, «Train»), where it
-- covers no text of the footer guide line under the button. The glyphs are the game's key tags, so they follow the
-- device (pad L2 / R2 or the keyboard's keys). The focused move row also gets, left of it, the evolution mark of the move's
-- NEXT grade with the level-up key's glyph on its bottom edge (at the last grade the L2 action's
-- name and key stand there instead; hidden on an empty slot), and right
-- of it the reset hint (the Y glyph tag and the game's «Reset» text on the guide's own pill, as the game's button
-- guides; hidden on a locked or read-only row). Layout:
-- player_sets_layout.toml [key_hints], the row hints in the layer's pixels (origin top left, y up); layers:
-- Features/SkillBoard/Menus/player_sets.toml (the row hints: instances 0-2 of the key hint layer).
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function key_hints_part()
  local S = Board.SETS
  local L, H, K = S.layers, S.key_hints, S.keys
  local CMD = {
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@,
    LOCAL_POSITION = @crc:CMND_SET_LAYER_LOCAL_POS@,     -- (layer, x, y, z, instance)
    LOCAL_SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@,      -- (layer, x, y, z, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
    MESH = @crc:CMND_SET_MESH_VISIBLE@,
  }
  -- Per hint ("layer:instance"): the place it was put at ("x,y") and whether it shows.
  local shown = {}
  local placed = {}
  local covered = false
  -- The commands' names in VRFW.commands, read at call time: VRFW exists only once the patch files ran, after the chunk.
  local LEVEL = {
    USES = "VICTORYROADDELUXE_HISSATSU_USES",           -- (chara, move) -> uses, grade, uses for the next grade
    LAST = "VICTORYROADDELUXE_HISSATSU_LAST_GRADE",      -- (move) -> its last grade, 0 = none
    INFO = "GET_SOCCER_SKILL_INFO",                      -- (move, field) -> known, value
    GROWTH = 16,
  }
  local row_hints = {text = nil, mark = nil, key = false, reset = false, key_of = nil}

  -- The hint instances the menu opened ("layer:instance"), recorded at their OnOpenLayer (Board.open_layer below), as
  -- the board records its rows' opens: a hint is placed and shown only once its instance is open.
  local opened = {}

  local function ready(layer, instance)
    return opened[layer .. ":" .. instance] == true
  end

  -- Puts hint `hint` (instance `hint.instance` of `hint.layer`, the key hint layer by default) with its glyph centre at
  -- (x, y), or hides it when x is nil. `scale`: the hint's size, 1 by default.
  local function put(hint, x, y, centre, scale)
    centre, scale = centre or H.glyph_centre, scale or 1
    local layer, i = hint.layer or L.key_hint, hint.instance
    if not ready(layer, i) then
      return
    end
    local id = layer .. ":" .. i
    local visible = x ~= nil and not covered
    if visible then
      local key = string.format("%.1f,%.1f,%.3f", x, y, scale)
      if placed[id] ~= key then
        placed[id] = key
        funcLuaMenuCommand(CMD.LOCAL_SCALE, layer, scale, scale, 1, i)
        funcLuaMenuCommand(CMD.LOCAL_POSITION, layer, x - centre[1] * scale, y - centre[2] * scale, 0, i)
      end
    end
    if shown[id] ~= visible then
      shown[id] = visible
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, i, visible)
    end
  end

  -- The next grade's evolution mark of the move on row `row`, or nil at the last grade, on an empty slot and for a move
  -- that never gains a grade (its technique look, VRFW.technique_looks).
  local function next_mark(row)
    local move = Board.move_at(row)
    if move == nil or move == 0 or type(AppendEvoCodeToSkillName) ~= "function"
        or not VRFW.technique_looks.levelable(move) then
      return nil
    end
    local chara = Board.chara()
    local commands = VRFW.commands
    local _, grade = VRFW.host.command(commands[LEVEL.USES], chara, move)
    local last = VRFW.host.command(commands[LEVEL.LAST], move)
    local known, growth = VRFW.host.command(commands[LEVEL.INFO], move, LEVEL.GROWTH)
    if type(grade) ~= "number" or type(last) ~= "number" or grade >= last or not known or type(growth) ~= "number" then
      return nil
    end
    local ok, mark = pcall(AppendEvoCodeToSkillName, "", grade + 1, growth)
    return ok and type(mark) == "string" and mark ~= "" and mark or nil
  end

  -- Writes hint `instance`'s texts once per change (the glyph node `glyph`, the words node `words`).
  local function set_texts(instance, glyph, words)
    local key = tostring(glyph) .. "|" .. tostring(words)
    if row_hints[instance] ~= key and ready(L.key_hint, instance) then
      row_hints[instance] = key
      funcLuaMenuCommand(CMD.TEXT, L.key_hint, H.glyph_node, glyph, instance)
      funcLuaMenuCommand(CMD.TEXT, L.key_hint, H.words_node, words, instance)
    end
  end

  -- The size the words `text` take left of the row (their width is read once, at full size: the node is not scaled yet).
  local word_widths = {}
  local function word_scale(text)
    local width = word_widths[text]
    if width == nil and ready(L.key_hint, H.level_icon.instance) then
      width = VRFW.text_fold.measure(L.key_hint, H.level_icon.instance, H.words_node, text)
      word_widths[text] = width
    end
    return width ~= nil and width > 0 and math.min(1, H.level_icon.width / width) or 1
  end

  -- The focused move row's three hints; each one follows the focus and hides when it has nothing to say.
  local function place_row_hints()
    local row = Board.focused_row()
    local R = H.rows
    local editable = row ~= nil and row >= 1 and not Board.read_only() and not Board.locked(row)
    local cy = editable and (R.first_y + (row - 1) * R.pitch) or nil
    local mark = editable and next_mark(row) or nil
    local side = editable and mark == nil and Board.side_action(Board.HOST.L2, row) or nil
    local icon, key, reset = H.level_icon, H.level_key, H.reset
    if mark ~= nil or side ~= nil then
      local words = mark or side
      local scale = side ~= nil and word_scale(side) or 1
      set_texts(icon.instance, "", words)
      put(icon, R.left + icon.dx, cy + icon.dy, H.text_centre, scale)
      set_texts(key.instance, side ~= nil and key.side_glyph or key.glyph, "")
      put(key, R.left + key.dx, cy + key.dy)
    else
      put(icon, nil)
      put(key, nil)
    end
    if editable then
      set_texts(reset.instance, reset.glyph, Board.text(H.reset_text))
      put(reset, R.right + reset.dx, cy)
    else
      put(reset, nil)
    end
  end

  local function place()
    place_row_hints()
  end

  local button_setup = Board.button_setup
  function Board.button_setup(layer, instance)
    button_setup(layer, instance)
    if Board.button_entry() ~= nil then
      funcLuaMenuCommand(CMD.TEXT, layer, H.footer.key_node, H.footer.glyph, instance)
    end
  end

  -- Places the hints (defined below); a hint's instance is placed again at its setup.
  local place_safely
  --- Sets up instance `instance` of a layer made from the key hint object (this part's layers and the card skin
  --- button's): the guide's plate and words hidden, no glyph, hidden until placed.
  function Board.key_hint_setup(layer, instance)
    funcLuaMenuCommand(CMD.PRIORITY, layer, instance, S.priority.key_hint, true)
    for _, mesh in ipairs(H.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, layer, mesh, false, instance)
    end
    for _, node in ipairs(H.hidden_texts) do
      funcLuaMenuCommand(CMD.TEXT, layer, node, "", instance)
    end
    funcLuaMenuCommand(CMD.TEXT, layer, H.glyph_node, "", instance)
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, false)
  end

  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    if layer ~= L.key_hint then
      return setup_layer(layer, instance)
    end
    Board.key_hint_setup(layer, instance)
    if instance == H.reset.instance and H.reset.plate_mesh ~= nil then
      -- The reset hint keeps the guide's own pill behind its key and words.
      funcLuaMenuCommand(CMD.MESH, layer, H.reset.plate_mesh, true, instance)
    end
    row_hints[instance] = nil
    local id = layer .. ":" .. instance
    shown[id], placed[id], opened[id] = false, nil, false
    place_safely()
    return true
  end

  -- The open of a hint's instance: from now on it takes its place and shows. The screen's first open runs the same
  -- placement as a player change; until 2026-11-28 a hint placed only before its instance's open stayed hidden until
  -- the first L1 / R1.
  local open_layer = Board.open_layer
  function Board.open_layer(layer, instance)
    if layer ~= L.key_hint then
      return open_layer(layer, instance)
    end
    local id = layer .. ":" .. instance
    opened[id], shown[id], placed[id] = true, nil, nil
    row_hints[instance] = nil
    place_safely()
    return true
  end

  -- Places the hints; the first failure is logged once, the board goes on without them.
  local failed = false
  function place_safely()
    local ok, err = pcall(place)
    if not ok and not failed then
      failed = true
      Board.log("key hints failed", tostring(err))
    end
  end

  local cover_changed = Board.sets_cover_changed
  function Board.sets_cover_changed(cover)
    cover_changed(cover)
    covered = cover
    place_safely()
  end

  -- The hints follow the board's events, never a frame: a focus change (Board.show_focus, also run by every refresh), a
  -- player change, the end of an action (a placement, a picker, a level up, the training mode),
  -- the rows' cover (above) and the setup and open of a hint's instance (above). Until 2026-11-24 a Step placed them every frame,
  -- reading the focused move's grade with three commands each time.
  for _, name in ipairs({"show_focus", "player_changed", "action_ended"}) do
    local inner = Board[name]
    Board[name] = function(...)
      inner(...)
      place_safely()
    end
  end

  local on_function = Board.on_function
  function Board.on_function(key_id, ...)
    if key_id == K.open_footer then
      if not Board.busy() and not Board.closing and Board.button_entry() ~= nil then
        Board.run(Board.button_press)
      end
      return
    end
    return on_function(key_id, ...)
  end
end
key_hints_part()
