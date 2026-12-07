-- The set list part of victoryroaddeluxe_skill_board_menu, ported from CharacterReforged's skill table: a list over the
-- board's left column (the blue backdrop, the technique list frame and its rows, the export and import buttons on the
-- sixth row, or two cells a row for the Builds screen's docks) that the player sets and the role picker run inside the
-- screen's action coroutine. The 3D player and his shadow make way while a list is open. Layers and values:
-- player_sets_layout.toml.
Board.SETS = @PLAYER_SETS_LAYOUT@
-- The part runs as its own function so its locals do not count against the screen chunk's 200.
local function set_list_part()
  local S = Board.SETS
  local L, K, LIST = S.layers, S.keys, S.list
  local CMD = {
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, MESH = @crc:CMND_SET_MESH_VISIBLE@,
    LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, PRIORITY = @crc:CMND_SET_DRAW_PRIORITY@, EXIST = @crc:CMND_IS_EXIST_LAYER@,
    OPEN = @crc:CMND_OPEN_LAYER@, CURSOR = @crc:CMND_SET_CURSOR_LOCATOR@,
  }
  -- The open list: its entries, first shown entry and selected entry, the mode drawing it, the export / import half (or
  -- the column of a row of cells).
  local open_list = nil
  -- The rows shown as halves: { [row] = { layer, first instance, count of that layer's instances, halves (the
  -- instances of the row), shown = { [half] = whether that half shows } } }.
  local split_rows = {}
  local panel_parts             -- shows or hides the move window's parts the plain card leaves out (below)

  -- The menu_text rows read so far ({[id] = text}): a row's text is fixed for the screen's life (the language does not
  -- change under an open screen), so each is asked of the game once; a redraw reads them from here.
  local texts = {}
  --- The menu_text row `id` with {1}, {2}... filled from the arguments.
  function Board.sets_text(id, ...)
    local s = texts[id]
    if s == nil then
      s = VRFW.host.text(id)
      texts[id] = s
    end
    return VRFW.text_fold.fill_template(s, ...)
  end

  -- The current input news, or nil where this VM hears none (then every read asks the game).
  local function input_news()
    local lib = VRFW.input_news
    return lib ~= nil and lib.version() or nil
  end

  --- True when menu input `input` (a CMD_* hash) fired this frame on either menu control. The controls are asked only
  --- in a frame with input news; a quiet frame answers what the last read answered (the game's answer is the same).
  function Board.sets_key(input)
    return VRFW.input_news.down(input, K.controls)
  end

  --- True when the pointer moved since the last frame with input news (a pointer move is news: a quiet frame asks the
  --- game nothing and answers false).
  local pointer_news = nil
  function Board.sets_pointer_moved()
    local news = input_news()
    if news ~= nil and news == pointer_news then
      return false
    end
    pointer_news = news
    return VRFW.host.menu_command(VRFW.commands.POINTER_MOVED) == true
  end

  local function open_layer(layer, instance)
    instance = instance or 0
    if funcLuaMenuCommand(CMD.EXIST, layer) and not VRFW.host.layers.open(layer, instance) then
      funcLuaMenuCommand(CMD.OPEN, layer, instance)
    end
  end
  Board.sets_open_layer = open_layer

  --- The guide line under the screen.
  function Board.sets_guide_line(text)
    funcLuaMenuCommand(CMD.TEXT, L.guide, @crc:_text_guide01@, text or "", 0)
  end

  --- The footer prompts of `keys` ({text, glyph, input}).
  function Board.sets_footer(keys)
    local list = {}
    for k, e in ipairs(keys) do
      list[k] = {text = e.text, icon = e.glyph, command = e.input, offset = k == 1 and 0 or K.glyph_step}
    end
    VRFW.footer_prompts.set(Board.STEM, parent_menu, list, VRFW.footer_prompts.GUIDE)
  end

  --- Draws row instance `k` of `layer` as a row that cannot be chosen (`disabled`) in the game's own look, or plain.
  function Board.sets_row_disabled(layer, k, disabled)
    local shade = disabled and LIST.disabled_shade or 0
    local color = disabled and LIST.disabled_color or 1
    funcLuaMenuCommand(VRFW.commands.TEXT_SHADE, layer, k, LIST.text_on, shade)
    funcLuaMenuCommand(VRFW.commands.TEXT_SHADE, layer, k, LIST.text_off, shade)
    funcLuaMenuCommand(VRFW.commands.MATERIAL_COLOR, layer, k, LIST.gray_material, color, color, color)
  end

  --- Draws list row `k` as a plain row: its name (in the disabled look with `e.grey`), its check mark (`e.check`), no
  --- icon; `e.keep_icon` keeps the texture bound to the icon quad (a cell's crest). `k` is an instance of `layer`
  --- (a half or a cell is not a list row): the list row's halves (`split_rows`) belong to draw(), which clears them.
  function Board.sets_row_base(layer, k, e, selected)
    for _, mesh in ipairs(LIST.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, layer, mesh, false, k)
    end
    funcLuaMenuCommand(CMD.MESH, layer, LIST.plate_on, selected, k)
    funcLuaMenuCommand(CMD.MESH, layer, LIST.plate_off, not selected, k)
    Board.sets_row_disabled(layer, k, e.grey == true)
    funcLuaMenuCommand(CMD.TEXT, layer, LIST.text_on, e.name, k)
    funcLuaMenuCommand(CMD.TEXT, layer, LIST.text_off, e.name, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, LIST.text_on, selected, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, LIST.text_off, not selected, k)
    funcLuaMenuCommand(CMD.MESH, layer, LIST.icon_mesh, false, k)
    funcLuaMenuCommand(CMD.MESH, layer, LIST.small_icon_mesh, false, k)
    funcLuaMenuCommand(CMD.MESH, layer, LIST.check_mesh, e.check == true, k)
    for _, locator in ipairs(LIST.hidden_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, false, k)
    end
    for _, number in ipairs(LIST.hidden_numbers) do
      funcLuaMenuCommand(VRFW.commands.PRIM_VISIBLE, layer, k, number, false)
    end
    -- The face bound to the icon quad is released; VRFW.commands exists only once the patch files ran.
    if not e.keep_icon then
      VRFW.host.try_menu_command(VRFW.commands.MODEL_SLOT_RESET, layer, k, LIST.icon_slot)
    end
  end

  --- Draws list row `k` as the export / import row: the row itself empty, the two buttons over it.
  function Board.sets_file_row(k, names, selected, half)
    Board.sets_row_base(L.row, k, {name = ""}, false)
    split_rows[k] = {layer = L.file_button, first = 0, count = 2, halves = 2, shown = {[0] = true, [1] = true}}
    funcLuaMenuCommand(CMD.MESH, L.row, LIST.plate_on, false, k)
    funcLuaMenuCommand(CMD.MESH, L.row, LIST.plate_off, false, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.row, LIST.text_on, false, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.row, LIST.text_off, false, k)
    local icons = S.file_icons
    for h = 0, 1 do
      local lit = selected and half == h
      open_layer(L.file_button, h)
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.file_button, h, true)
      Board.sets_row_base(L.file_button, h, {name = names[h + 1]}, lit)
      local sprite = h == 0 and (lit and icons.export_lit or icons.export_dark) or (lit and icons.import_lit or icons.import_dark)
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.file_button, icons.atlas, sprite, LIST.icon_slot, 0, h)
      funcLuaMenuCommand(CMD.MESH, L.file_button, LIST.icon_mesh, true, h)
    end
  end

  -- The crests of the cells: { [instance] = emblem }. A crest is the cell instance's paint (VRFW.paint): asked for once
  -- while it stays the same, when the instance is built, and again after every new build of it (the build puts the
  -- layout's defaults back); the slots are released when the list closes.
  local crests = {}
  local CREST_PAINT = "VictoryRoadDeluxe.skill_board.cell_crest"

  local function crest_mesh(instance, on)
    funcLuaMenuCommand(CMD.MESH, L.cell, S.cell_crest.mesh, on, instance)
  end

  -- Paints crest `emblem` on cell instance `instance` of layer `layer`: the crest asked for, its quad shown.
  local function paint_crest(layer, instance, emblem)
    VRFW.team.crest(layer, instance, emblem, nil, S.cell_crest.mesh, S.cell_crest.texture)
    crest_mesh(instance, true)
  end

  -- Wants `emblem` (0 = none) on cell `instance`: a new crest releases the old one and is painted on the cell.
  local function want_crest(instance, emblem)
    local now = crests[instance]
    if now == emblem then
      crest_mesh(instance, VRFW.paint.ready(L.cell, instance))
      return
    end
    if now ~= nil then
      VRFW.host.try_menu_command(VRFW.commands.MODEL_SLOT_RESET, L.cell, instance, S.cell_crest.texture)
    end
    crest_mesh(instance, false)
    if emblem == 0 or VRFW.team == nil then
      crests[instance] = nil
      VRFW.paint.off(L.cell, instance, CREST_PAINT)
      return
    end
    crests[instance] = emblem
    VRFW.paint.on(L.cell, instance, CREST_PAINT, function(layer, inst)
      paint_crest(layer, inst, emblem)
    end)
  end

  -- Releases every crest slot and its paint (the list closes).
  local function release_crests()
    for instance in pairs(crests) do
      VRFW.paint.off(L.cell, instance, CREST_PAINT)
      VRFW.host.try_menu_command(VRFW.commands.MODEL_SLOT_RESET, L.cell, instance, S.cell_crest.texture)
    end
    crests = {}
  end

  --- Draws list row `k` as a row of cells (the Builds screen's docks): the row itself empty, `cells[c]` = {name, grey,
  --- crest, check} (or nil) on cell instance k * columns + c - 1; the cell of column `half` is lit when the row is
  --- `selected`. A grey cell is drawn in the game's disabled row look, a `check` cell with the row's check mark (the
  --- build worn now). Crests load as the game's team lists load emblems (above).
  function Board.sets_cell_row(k, cells, selected, half)
    local columns = LIST.columns
    Board.sets_row_base(L.row, k, {name = ""}, false)
    split_rows[k] = {layer = L.cell, first = k * columns, count = LIST.rows * columns, halves = columns, shown = {}}
    funcLuaMenuCommand(CMD.MESH, L.row, LIST.plate_on, false, k)
    funcLuaMenuCommand(CMD.MESH, L.row, LIST.plate_off, false, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.row, LIST.text_on, false, k)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, L.row, LIST.text_off, false, k)
    for c = 0, columns - 1 do
      local instance, cell = k * columns + c, cells[c + 1]
      open_layer(L.cell, instance)
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.cell, instance, cell ~= nil)
      split_rows[k].shown[c] = cell ~= nil
      if cell ~= nil then
        Board.sets_row_base(L.cell, instance, {name = cell.name, grey = cell.grey, check = cell.check, keep_icon = true},
          selected and half == c)
        want_crest(instance, cell.crest or 0)
      end
    end
  end

  -- Hides the halves of every split row layer (the export / import buttons, the cells).
  local function hide_split_layers()
    for layer, count in pairs({[L.file_button] = 2, [L.cell] = LIST.rows * LIST.columns}) do
      for h = 0, count - 1 do
        if VRFW.host.layers.open(layer, h) then
          funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, h, false)
        end
      end
    end
  end

  -- The 3D model and its shadow show (`visible`) or make way for a list.
  function Board.sets_model_visible(visible)
    local model = funcLuaMenuCommand(VRFW.commands.MODEL_HANDLE, L.model, 0, 0)
    if type(model) == "number" and model ~= 0 then
      funcLuaCommand(VRFW.commands.MODEL_VISIBLE, model, visible)
    end
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.shadow, 0, visible)
  end

  -- The board's rows, the cursor and the player card make way for the list (and come back after it).
  -- The backdrop behind the list (the game's blue menu background), shown or hidden; the layer is opened here (no group
  -- opens it) and dressed again after each build of it (Board.setup_layer).
  local function dress_backdrop(show)
    if show then
      funcLuaMenuCommand(VRFW.commands.SET_SPRITE, L.back, LIST.back_atlas, LIST.back_sprite, LIST.back_slot, 0, 0)
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_MODEL_ALPHA@, L.back, 0, 0, LIST.back_alpha)   -- the retail sprite is see-through
    end
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.back, 0, show)
  end

  local function backdrop(show)
    if show then
      open_layer(L.back)
    end
    if VRFW.host.layers.open(L.back, 0) then
      dress_backdrop(show)
    end
  end

  -- The «Player sets» button makes way for a list (its visibility is kept and given back when the list closes).
  local button_shown = nil
  local function button_cover(show)
    if show and button_shown == nil and funcLuaMenuCommand(CMD.EXIST, L.button) then
      button_shown = funcLuaMenuCommand(@crc:CMND_IS_LAYER_VISIBLE@, L.button, 0) ~= false
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.button, 0, false)
    elseif not show and button_shown ~= nil then
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.button, 0, button_shown)
      button_shown = nil
    end
  end

  local function cover(show)
    backdrop(show)
    for row = 0, Board.ROWS - 1 do
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L_ROW, row, not show)
    end
    Board.rows_cover(show)
    -- The row plates and their badge slots follow the list rows.
    Board.sync_plates()
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L_CURSOR, 0, not show)
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L_BTN, 0, not show and Board.button_entry() ~= nil)
    button_cover(show)
    Board.sets_model_visible(not show)
    Board.sets_cover_changed(show)
  end

  --- Hook for the screen's other parts: one frame of an open list.
  function Board.sets_list_frame()
  end

  --- Hook for the screen's other parts: the list covers the board (`show`) or no longer does.
  function Board.sets_cover_changed(_)
  end

  -- Shows the open list (or hides it).
  local function draw(show)
    local o = open_list
    open_layer(L.list)
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.list, 0, show)
    local split_layers = {}
    hide_split_layers()                    -- the halves a row draws show again below
    for k = 0, LIST.rows - 1 do
      local e = show and o.list[o.first + k + 1] or nil
      open_layer(L.row, k)
      split_rows[k] = nil
      if e ~= nil then
        o.mode.row(k, e, o.first + k == o.selected)
        if split_rows[k] ~= nil then
          split_layers[split_rows[k].layer] = split_rows[k].count
        end
      end
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, L.row, k, e ~= nil)
    end
    if not show then
      return
    end
    local selected = o.list[o.selected + 1]
    local on_split = selected ~= nil and split_rows[o.selected - o.first] or nil
    -- the cursor sits on the selected row, or on the lit half of a split row (every other layer's cursor off)
    funcLuaMenuCommand(CMD.CURSOR, L.row, LIST.cursor, on_split ~= nil and LIST.rows or o.selected - o.first, LIST.rows)
    for layer, count in pairs(split_layers) do
      local lit = on_split ~= nil and on_split.layer == layer
      funcLuaMenuCommand(CMD.CURSOR, layer, LIST.cursor, lit and (on_split.first + o.half) or count, count)
    end
    pcall(o.mode.focus, selected)
    o.keys = o.mode.keys(selected) or {}
    Board.sets_footer(o.keys)
    Board.sets_guide_line(o.mode.guide)
  end

  --- The half of the export / import row the keys act on: 0 export, 1 import.
  function Board.sets_half()
    return open_list ~= nil and open_list.half or 0
  end

  function Board.sets_set_half(half)
    if open_list ~= nil then
      open_list.half = half
    end
  end

  -- Moves the selection to entry `selected`, scrolling the shown rows so it stays on screen.
  local function select(selected)
    local o = open_list
    o.selected = math.max(0, math.min(#o.list - 1, selected))
    if o.selected < o.first then
      o.first = o.selected
    elseif o.selected >= o.first + LIST.rows then
      o.first = o.selected - LIST.rows + 1
    end
  end

  -- The entry Up / Down (`direction`) goes to, or nil.
  local function vertical(direction)
    local o = open_list
    if o.mode.vert ~= nil then
      local to = o.mode.vert(o.list, o.selected, direction)
      if to == false then
        return nil
      elseif type(to) == "number" then
        return to
      end
    end
    local to = o.selected + direction
    return (to >= 0 and to < #o.list) and to or nil
  end

  -- The mouse in an open list. The list holds the menu input off (its keys are read here), so the list asks the
  -- engine itself, the retail way of a screen that runs its own input (chara_bank_menu's Step, the stamp palette, the
  -- camera options): only when the pointer moved, the left button or the wheel fired, the engine answers which shown
  -- row, export / import button or cell has the pointer on its touch box (LIST.touch). No box is measured here.
  local function on_touch(layer, instance)
    return VRFW.host.menu_command(VRFW.commands.POINTER_ON_TOUCH, Board.MENU, layer, instance, LIST.touch) and true or false
  end

  -- The shown entry under the pointer as {row, half} (half nil on a plain row), or nil.
  local function entry_under_pointer()
    local o = open_list
    for k = 0, LIST.rows - 1 do
      local split = split_rows[k]
      if o.first + k >= #o.list then
        return nil
      elseif split ~= nil then
        for h = 0, split.halves - 1 do
          if split.shown[h] and on_touch(split.layer, split.first + h) then
            return {row = k, half = h}
          end
        end
      elseif on_touch(L.row, k) then
        return {row = k}
      end
    end
    return nil
  end

  -- Moves the selection to entry `under` (a row and its half); true when it changed.
  local function select_under(under)
    local o = open_list
    local changed = o.first + under.row ~= o.selected or (under.half ~= nil and under.half ~= o.half)
    o.selected = o.first + under.row
    if under.half ~= nil then
      o.half = under.half
    end
    return changed
  end

  -- The one diagnostic that tells whether the engine's own mouse event reaches the screen while a list holds the
  -- menu input off (owner check 2026-11-25): if it does, the trigger of mouse_step below can become that event (only
  -- mouse_step depends on the answer). Each answer is logged once a session.
  local probe = {moved = false, told = false}

  --- The engine's OnMouseMove came: an answer while a list or the training mode holds the menu input off.
  function Board.sets_probe_event(layer, instance)
    if probe.told or (open_list == nil and not Board.training_active()) then
      return
    end
    probe.told = true
    Board.log("probe list mouse: OnMouseMove reaches the screen while the menu input is off", VRFW.ids.hex_text(layer),
      tostring(instance), "focus", VRFW.ids.hex_text(focus_layer or 0))
  end

  --- The pointer moved while a list or the training mode held the menu input off.
  function Board.sets_probe_moved()
    probe.moved = true
  end

  --- A list or the training mode closed: when the pointer moved while it was open and no engine event came, that is
  --- the other answer.
  function Board.sets_probe_close()
    if probe.told or not probe.moved then
      return
    end
    probe.told = true
    Board.log("probe list mouse: no OnMouseMove reached the screen while the menu input was off, though the pointer moved")
  end

  -- One frame of mouse input: "pick" (a left click on an entry, which it selects), "moved" (the pointer or the wheel
  -- moved the selection) or nil.
  local function mouse_step()
    local o = open_list
    local wheel = Board.sets_key(K.wheel_up) and -1 or (Board.sets_key(K.wheel_down) and 1 or 0)
    if wheel ~= 0 then
      local first = math.max(0, math.min(o.first + wheel, #o.list - LIST.rows))
      if first ~= o.first then
        o.first = first
        o.selected = math.max(first, math.min(o.selected, first + LIST.rows - 1))
        local under = entry_under_pointer()
        if under ~= nil then
          select_under(under)
        end
        return "moved"
      end
    end
    local click = Board.sets_key(K.mouse_left)
    local moved = Board.sets_pointer_moved()
    probe.moved = probe.moved or moved
    if not (click or moved) then
      return nil
    end
    local under = entry_under_pointer()
    if under == nil then
      return nil
    end
    local changed = select_under(under)
    if click then
      return "pick"
    end
    return changed and "moved" or nil
  end

  -- The key of the shown keys pressed this frame, or nil. A left click is Accept only on an entry (`pick`); elsewhere
  -- it is no key, though CMD_ENTER_CLICK fires on it too.
  local function pressed_key(pick)
    local mouse = Board.sets_key(K.mouse_left)
    for _, e in ipairs(open_list.keys) do
      local enter = e.input == K.enter
      if e.act ~= nil and ((enter and pick == "pick")
          or (not (enter and mouse) and (Board.sets_key(e.input) or (enter and Board.sets_key(K.click))))) then
        return e
      end
    end
    return nil
  end

  --- Runs list `list` from entry `init` (inside the screen's action coroutine) until an action closes it or Back:
  --- the selected index and the closing action (-1 and nil on Back). `mode` = {row, focus, keys, act, guide, refresh,
  --- turn, side, vert}.
  function Board.sets_list(list, init, mode)
    open_list = {list = list, first = 0, selected = 0, half = 0, mode = mode, keys = {}}
    select(init or 0)
    VRFW.menu_input.set(Board.MENU, false)
    Board.sets_clear_hover()
    cover(true)
    draw(true)
    coroutine.yield()
    local result, action = -1, nil
    while true do
      coroutine.yield()
      Board.sets_list_frame()
      local o = open_list
      local pick = mouse_step()
      local key = pressed_key(pick)
      local side = key == nil and mode.side ~= nil and mode.side(o.list, o.selected) or nil
      if Board.sets_key(K.back) or Board.sets_key(K.right_click) then
        Board.sound("BACK")
        break
      elseif key ~= nil then
        if mode.act(key.act, o.list[o.selected + 1], o.selected) == "close" then
          result, action = o.selected, key.act
          break
        end
        if mode.refresh ~= nil then
          o.list = mode.refresh()
          select(o.selected)
        end
        draw(true)
      elseif side ~= nil then
        Board.sound("MOVE")
        draw(true)
      elseif mode.turn ~= nil and (Board.sets_key(K.previous_page) or Board.sets_key(K.next_page)) then
        if mode.turn(Board.sets_key(K.previous_page) and -1 or 1) then
          o.list = mode.refresh()
          select(o.selected)
          Board.sound("MOVE")
          draw(true)
        end
      elseif Board.sets_key(K.down) and vertical(1) ~= nil then
        select(vertical(1))
        Board.sound("MOVE")
        draw(true)
      elseif Board.sets_key(K.up) and vertical(-1) ~= nil then
        select(vertical(-1))
        Board.sound("MOVE")
        draw(true)
      elseif pick == "moved" then
        Board.sound("MOVE")
        draw(true)
      end
    end
    Board.sets_probe_close()
    draw(false)
    split_rows = {}
    hide_split_layers()
    release_crests()
    panel_parts(true)
    cover(false)
    open_list = nil
    coroutine.yield()                      -- the closing input must not reach the board
    Board.child_menu_closed()
    return result, action
  end

  -- `text` broken at its spaces into lines of at most `units` wide.
  local function wrap(text, units)
    local out = {}
    for paragraph in (text .. "\n"):gmatch("(.-)\n") do
      local line, width = "", 0
      for word in paragraph:gmatch("%S+") do
        local w = VRFW.text_fold.units(word)
        if width > 0 and width + 1 + w > units then
          out[#out + 1], line, width = line, "", 0
        end
        line, width = line == "" and word or (line .. " " .. word), width == 0 and w or (width + 1 + w)
      end
      out[#out + 1] = line
    end
    return table.concat(out, "\n")
  end

  panel_parts = function(on)
    local P, layer = S.panel, L.detail
    for _, mesh in ipairs(P.hidden_meshes) do
      funcLuaMenuCommand(CMD.MESH, layer, mesh, on, 0)
    end
    for _, locator in ipairs(P.hidden_locators) do
      funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, on, 0)
    end
    for _, text in ipairs(P.hidden_texts) do
      funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, text, on, 0)
    end
  end

  --- Shows the move detail window as a plain card: `name`, `text` (each line wrapped at [panel] line_units) and the
  --- category icon of `move` (none for 0 or nil).
  function Board.sets_panel(name, text, move)
    local P, layer = S.panel, L.detail
    if not funcLuaMenuCommand(CMD.EXIST, layer) then
      return
    end
    Board.detail_panel_hide()
    panel_parts(false)
    text = text ~= nil and text ~= "" and wrap(text, P.line_units) or ""
    funcLuaMenuCommand(CMD.TEXT, layer, P.name, name or "", 0)
    funcLuaMenuCommand(CMD.TEXT, layer, P.text, text, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, P.name, true, 0)
    funcLuaMenuCommand(VRFW.commands.TEXT_VISIBLE, layer, P.text, text ~= "", 0)
    local icon = move ~= nil and move ~= 0 and type(SetupCommandActionSkillInfoCategoryIcon) == "function"
      and pcall(SetupCommandActionSkillInfoCategoryIcon, layer, 0, move)
    funcLuaMenuCommand(CMD.MESH, layer, P.icon, icon == true, 0)
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, 0, true)
  end

  -- The board's own targets beside the rows (the «Player sets» button, the role medal): each {id, layer, hover = f(on),
  -- guide = f() -> the guide line, click = f()}. Each target's layer has its own touch box, so the engine's own mouse
  -- events tell them apart, as on retail screens: the pointer over a target (OnMouseMove, Board.mouse_over) or the menu
  -- focus on it lights it, and a click on it is the engine's decide on its layer (Board.decide). Until 2026-11-25 the
  -- board read the pointer itself every frame (VRFW.pointer boxes around each target).
  local zones = {}
  local hot_zone = nil
  local focused_zone = nil

  --- Adds target `zone` to the board.
  function Board.sets_add_zone(zone)
    zones[#zones + 1] = zone
  end

  local function zone_of(id)
    for _, zone in ipairs(zones) do
      if zone.id == id then
        return zone
      end
    end
    return nil
  end

  local function set_hot(id)
    if hot_zone == id then
      return
    end
    local old, new = zone_of(hot_zone), zone_of(id)
    hot_zone = id
    if old ~= nil then
      pcall(old.hover, false)
    end
    if new ~= nil then
      pcall(new.hover, true)
    end
  end

  --- Turns off the hover of the board's targets (before a list covers the board).
  function Board.sets_clear_hover()
    set_hot(nil)
  end

  -- The footer and the guide line of the focused target.
  local function zone_guide(zone)
    Board.sets_footer({{text = K.accept_text, glyph = K.glyph_enter, input = K.enter}})
    Board.sets_guide_line(zone.guide())
  end

  --- The menu focus moved to `layer`, a layer that is neither a row nor the footer button: a target's layer takes it.
  function Board.focus_other(layer)
    for _, zone in ipairs(zones) do
      if zone.layer == layer then
        focused_zone = zone
        set_hot(zone.id)
        zone_guide(zone)
        return
      end
    end
  end

  local focused_row = Board.focused_row
  function Board.focused_row()
    if focused_zone ~= nil then
      return nil
    end
    return focused_row()
  end

  local show_focus = Board.show_focus
  function Board.show_focus()
    if focused_zone ~= nil and focus_layer ~= focused_zone.layer then
      focused_zone = nil                   -- the focus went back to a row or the footer button
      set_hot(nil)
    elseif focused_zone ~= nil and hot_zone == nil then
      set_hot(focused_zone.id)             -- a closed list leaves the focus on its target
    end
    return show_focus()
  end

  local guide = Board.guide
  function Board.guide()
    if focused_zone ~= nil then
      zone_guide(focused_zone)
      return
    end
    return guide()
  end

  local decide = Board.decide
  function Board.decide(layer, instance)
    for _, zone in ipairs(zones) do
      if zone.layer == layer then
        if not Board.busy() and not Board.closing then
          zone.click()
        end
        return
      end
    end
    return decide(layer, instance)
  end

  --- The engine's mouse event (OnMouseMove): the pointer is over instance `instance` of `layer`. A target's layer lights
  --- that target; any other layer gives the light back to the focused target, if any.
  function Board.mouse_over(layer, instance)
    Board.sets_probe_event(layer, instance)
    if Board.busy() or Board.closing then
      return
    end
    for _, zone in ipairs(zones) do
      if zone.layer == layer then
        set_hot(zone.id)
        return
      end
    end
    set_hot(focused_zone ~= nil and focused_zone.id or nil)
    Board.spirit_row_mouse_over(layer, instance)
  end

  -- The list layers start hidden, above the board; the export / import half resets with each list.
  local own = {[L.back] = S.priority.back, [L.list] = S.priority.list, [L.row] = S.priority.row,
    [L.file_button] = S.priority.file_button, [L.cell] = S.priority.cell, [L.build_plate] = S.priority.build_plate}
  local setup_layer = Board.setup_layer
  function Board.setup_layer(layer, instance)
    local priority = own[layer]
    if priority == nil then
      return setup_layer(layer, instance)
    end
    funcLuaMenuCommand(CMD.PRIORITY, layer, instance, priority, true)
    if layer == L.list then
      for _, locator in ipairs(LIST.frame_hidden_locators) do
        funcLuaMenuCommand(VRFW.commands.NODE_VISIBLE, layer, locator, false, instance)
      end
    end
    if layer == L.cell and crests[instance] ~= nil then
      crests[instance].asked = nil         -- the build put the layout's default back: ask for the crest again
    end
    funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, false)
    if layer == L.back and open_list ~= nil then
      dress_backdrop(true)                 -- built while a list is open: the backdrop shows at once
    end
    return true
  end

  local open_layer_previous = Board.open_layer
  function Board.open_layer(layer, instance)
    if own[layer] == nil then
      return open_layer_previous(layer, instance)
    end
    if open_list == nil then
      funcLuaMenuCommand(CMD.LAYER_VISIBLE, layer, instance, false)
    end
    return true
  end
end
set_list_part()
