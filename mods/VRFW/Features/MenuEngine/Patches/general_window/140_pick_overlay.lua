-- VRFW pick overlay: the technique card, the item icons and the choice tiles drawn over the pick window
-- (docs/framework/level-picker.md §7).
-- A pick message that starts with an overlay line (130_pick_window.lua strips it) asks for the technique card on its
-- card line: the retail move plate (layer vrfw_pick_card) filled by the retail fill (VRFW.ui_plates.move_plate.row) with
-- the move, the chara and the grade the message reaches, so element plate, category icon, name and AT/DF label with the
-- power are the game's own. The cost row puts each item's own icon (the game's item icon command, from the item's data)
-- with its cost beside it, all on one row centred in the window (the tokens <VRFW_ICONn> of the row); the icon quads are
-- the layer vrfw_pick_overlay and the cost texts the layer vrfw_pick_overlay_text (Features/MenuEngine/Menus/pick_overlay.toml). The card and
-- the icons are paints (VRFW.paint): each runs once its instance is set up and again at every later setup, never per
-- frame; an icon is asked once its quad's instance finished loading (VRFW.paint.loaded), as retail asks one. One line
-- per open logs the card fill, one line per icon its request with the answer. Every position,
-- size, priority and the text label's own
-- geometry are VRFW's options.toml [config.pick_overlay]. When a layer or the layout is missing the window keeps its
-- text: 130_pick_window.lua then writes the card line and the item names itself. No engine call at load time.
-- The choice tiles (fields tile1..tileN, cubes1..cubesN, tile_at, tile_line, tile_lines, tile_keys:
-- VRFW.question.tiles_line) are a row of the game's move plate ends (sprite tile_sprite), each with its number and, under
-- it, its tension squares (cube_sprite, one row), the shown choice in the game's focus frame (focus_sprite);
-- with tile_keys the L1 / R1 glyphs stand left and right of the row. The sprites are VRFW's own of the move plate's
-- atlas (Features/MenuEngine/Images/vrfw_pick_tiles/image.toml), which the window's technique card already loads.
-- Layers vrfw_pick_tile (the plates, then the frame), vrfw_pick_cube (cube_count squares per tile) and
-- vrfw_pick_tile_text (the numbers, then the two glyphs).
-- The layers open and close with the window (their layer group, pick_overlay.toml) and are hidden at their setup
-- (VRFW.paint.hidden); a pick message shows them and its end hides them again. Opened by hand, they stayed outside the
-- window's close and could hold it closing for ever (docs/framework/paint.md §5, 2026-12-04).
do
  local LAYER_NAME = "vrfw_pick_overlay"
  local TEXT_LAYER_NAME = "vrfw_pick_overlay_text"
  local CARD_LAYER_NAME = "vrfw_pick_card"
  local TILE_LAYER_NAME, TILE_TEXT_LAYER_NAME, CUBE_LAYER_NAME = "vrfw_pick_tile", "vrfw_pick_tile_text", "vrfw_pick_cube"
  local GRID_LAYER_NAME, GRID_TEXT_LAYER_NAME = "vrfw_pick_grid", "vrfw_pick_grid_text"
  local TILE_PAINT, GRID_PAINT = "VRFW.pick_overlay.tile", "VRFW.pick_overlay.grid"
  local CARD_INSTANCE = 0                           -- the one instance of the card layer
  local NODE_QUAD, MESH_QUAD = VRFW.name_ids.icon_new01, VRFW.name_ids._icon_new01 -- icon_new01 / the cmn01_10 quad's mesh
  local ITEM_ICON = VRFW.commands.SET_ITEM_ICON       -- (layer, instance, mesh, node, item): an item's own icon on a quad
  local SPRITE = VRFW.commands.SET_SPRITE             -- (layer, atlas, sprite, node, 0, instance)
  local CARD_PAINT, ICON_PAINT = "VRFW.pick_overlay.card", "VRFW.pick_overlay.icon"
  local ICON_LOAD = "VRFW.pick_overlay.icon_request"   -- the wait (VRFW.paint.loaded) before an icon is asked
  local KEYS = {"centre_x", "centre_y", "line_pitch", "card_scale", "card_dx", "card_dy", "icon_size", "icon_gap",
    "priority", "dim", "off_x", "off_y", "icon_count", "text_priority", "text_scale", "cost_gap",
    "label_centre_x", "label_middle_y", "label_unit_px", "tile_count", "tile_w", "tile_h", "tile_gap", "tile_dy",
    "tile_number_dy", "tile_text_scale", "tile_number_room", "focus_w", "focus_h", "cube_count", "cube_size", "cube_gap",
    "cube_dy", "key_gap", "key_scale", "grid_count", "grid_amount_scale", "grid_amount_dy"}
  local NAMES = {"label_node", "tile_atlas", "tile_sprite", "focus_sprite", "cube_sprite", "key_left", "key_right"}

  -- diag_said: the card fill's line of this open is written; icons[slot]: the item whose icon quad `slot` holds; tiles:
  -- the tile row drawn (its line, keys, values and squares; nil = none yet)
  local state = {opened = false, shown = nil, layout = nil, ok = nil, diag_said = false, icons = {}}
  local log = nil

  local function warn(...)
    log = log or VRFW.logger.new("VRFW pick overlay")
    log(...)
  end

  local function command(name)
    return VRFW.crc32(name)
  end

  local function config_value(key)
    return VRFW.host.config_or_warn("VRFW", "pick_overlay." .. key)
  end

  local function read_layout()
    local layout = {}
    for _, key in ipairs(KEYS) do
      layout[key] = config_value(key)
      if type(layout[key]) ~= "number" then
        warn("options.toml [config.pick_overlay] has no number", key, ": no overlay")
        return nil
      end
    end
    for _, key in ipairs(NAMES) do
      layout[key] = config_value(key)
      if type(layout[key]) ~= "string" then
        warn("options.toml [config.pick_overlay] has no text", key, ": no overlay")
        return nil
      end
    end
    layout.label_node = command(layout.label_node)
    layout.label_meshes = {}
    for _, mesh in ipairs({config_value("label_meshes")}) do
      if type(mesh) == "string" then
        layout.label_meshes[#layout.label_meshes + 1] = command(mesh)
      end
    end
    return layout
  end

  VRFW.paint.hidden({LAYER_NAME, TEXT_LAYER_NAME, CARD_LAYER_NAME, TILE_LAYER_NAME, TILE_TEXT_LAYER_NAME, CUBE_LAYER_NAME,
    GRID_LAYER_NAME, GRID_TEXT_LAYER_NAME})

  local overlay = {}
  --- VRFW.pick_overlay: the technique card and the item icons over a pick window.
  VRFW.pick_overlay = overlay

  --- VRFW.pick_overlay.available(): whether the overlay's layers are in this window, the move plate helper is loaded and the layout is declared.
  function overlay.available()
    if state.ok == nil then
      state.layout = read_layout()
      local exist = command("CMND_IS_EXIST_LAYER")
      local quads = VRFW.host.menu_command(exist, command(LAYER_NAME))
      local texts = VRFW.host.menu_command(exist, command(TEXT_LAYER_NAME))
      local card = VRFW.host.menu_command(exist, command(CARD_LAYER_NAME))
      local tiles = VRFW.host.menu_command(exist, command(TILE_LAYER_NAME)) == true
        and VRFW.host.menu_command(exist, command(TILE_TEXT_LAYER_NAME)) == true
        and VRFW.host.menu_command(exist, command(CUBE_LAYER_NAME)) == true
        and VRFW.host.menu_command(exist, command(GRID_LAYER_NAME)) == true
        and VRFW.host.menu_command(exist, command(GRID_TEXT_LAYER_NAME)) == true
      local plate = type(VRFW.ui_plates) == "table" and type(VRFW.ui_plates.move_plate) == "table"
      state.ok = state.layout ~= nil and quads == true and texts == true and card == true and tiles and plate
      if not state.ok then
        warn("overlay not available: layout", state.layout ~= nil, "layer", tostring(quads), "text layer", tostring(texts),
          "card layer", tostring(card), "tile layers", tostring(tiles), "move plate", tostring(plate))
      end
    end
    return state.ok
  end

  local function hide(layer, index)
    VRFW.paint.show(layer, index, false)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_POS"), layer, state.layout.off_x, state.layout.off_y, 0, index)
  end

  -- The card's badge slots show and hide with the card (VRFW move badges: soccer_common, which this menu includes).
  local function follow_badges()
    pcall(VRFW.move_badges.follow_rows)
  end

  -- One quad centred on (x, y) screen px (y down), w x h px.
  local function place(layer, index, x, y, w, h)
    local L = state.layout
    VRFW.paint.show(layer, index, true)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_SCALE"), layer, w / VRFW.screen_kit.QUAD_SIDE, h / VRFW.screen_kit.QUAD_SIDE, 1, index)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_POS"), layer, x, -y, 0, index)
    VRFW.host.menu_command(command("CMND_SET_DRAW_PRIORITY"), layer, index, L.priority, true)
  end

  local function dim(layer, index, factor)
    VRFW.screen_kit.tint(layer, index, factor, factor, factor)
  end

  -- Writes `text` on instance `index` of a label layer (the cost texts' by default; its plates hidden) and answers its
  -- drawn width in screen px at `scale` (the cost texts' text_scale by default).
  local function write(index, text, layer, scale)
    local L = state.layout
    layer, scale = layer or command(TEXT_LAYER_NAME), scale or L.text_scale
    for _, mesh in ipairs(L.label_meshes) do
      VRFW.host.menu_command(command("CMND_SET_MESH_VISIBLE"), layer, mesh, false, index)
    end
    VRFW.host.menu_command(command("CMND_SET_MENU_TEXT_STRING"), layer, L.label_node, text, index)
    local width = VRFW.text_fold.measure(layer, index, L.label_node, text)
    return (width or VRFW.text_fold.units(text) * L.label_unit_px) * scale
  end

  -- Puts text instance `index`, `width` px wide (write's answer), with its drawn left edge at x, centred on the line y
  -- (screen px, y down). The label's style centres its text in the text node, so the node's centre goes to the text's
  -- centre: the left edge then follows the measured text for any length and language.
  local function put_text(index, x, y, width, layer, scale)
    local L = state.layout
    layer, scale = layer or command(TEXT_LAYER_NAME), scale or L.text_scale
    VRFW.host.menu_command(command("CMND_SET_DRAW_PRIORITY"), layer, index, L.text_priority, true)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_SCALE"), layer, scale, scale, 1, index)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_POS"), layer, x + width / 2 - L.label_centre_x * scale,
      -y - L.label_middle_y * scale, 0, index)
    VRFW.paint.show(layer, index, true)
  end

  local function lines_of(text)
    local lines = {}
    for line in ((text or ""):gsub("\\n", "\n") .. "\n"):gmatch("(.-)\n") do
      lines[#lines + 1] = line
    end
    return lines
  end

  -- The index of the card line of the written message, nil when it has none.
  local function card_line_of(written)
    for index, line in ipairs(written) do
      if line:find(VRFW.question.CARD_MARK, 1, true) ~= nil then
        return index
      end
    end
    return nil
  end

  -- The cost row of the written message: its index and, per item token, {place, text} (the cost after the token, up to
  -- the next token, without the join text between two items).
  local function cost_row_of(written)
    local Q = VRFW.question
    local join = VRFW.level_picker.fill("VRFW.Text.LevelPickerCostJoin")
    for index, line in ipairs(written) do
      if line:find(Q.ICON_PATTERN) ~= nil then
        local costs = {}
        local at = line:find(Q.ICON_PATTERN)
        while at ~= nil do
          local _, token_end, place = line:find(Q.ICON_PATTERN, at)
          local next_at = line:find(Q.ICON_PATTERN, token_end + 1)
          local text = line:sub(token_end + 1, (next_at or (#line + 1)) - 1)
          if join ~= "" and text:sub(-#join) == join then
            text = text:sub(1, #text - #join)
          end
          costs[#costs + 1] = {place = tonumber(place), text = (text:gsub("^%s+", ""))}
          at = next_at
        end
        return index, costs
      end
    end
    return nil, {}
  end

  -- Fills the card on its set-up instance, then shows it with its visual centre on (centre_x, card.y); answers the
  -- fill's result for the diagnostics line.
  local function fill_card(card)
    local L, layer = state.layout, command(CARD_LAYER_NAME)
    local plate = VRFW.ui_plates.move_plate
    local called, ok, why = pcall(plate.row, layer, CARD_INSTANCE, card.chara, card.move,
      {grade = card.grade, power = card.power})
    if not called or not ok then
      why = called and why or ok
      warn("card fill failed", VRFW.ids.hex_text(card.move), tostring(why))
      hide(layer, CARD_INSTANCE)
      return "failed: " .. tostring(why)
    end
    local scale = L.card_scale
    -- The card's scale goes through the move badges, so its badge slots take the same size.
    VRFW.move_badges.set_row_scale(layer, CARD_INSTANCE, scale, scale)
    VRFW.host.menu_command(command("CMND_SET_LAYER_LOCAL_POS"), layer, L.centre_x - L.card_dx * scale,
      -card.y - L.card_dy * scale, 0, CARD_INSTANCE)
    VRFW.host.menu_command(command("CMND_SET_DRAW_PRIORITY"), layer, CARD_INSTANCE, L.priority, true)
    VRFW.paint.show(layer, CARD_INSTANCE, true)
    follow_badges()
    return "drawn"
  end

  -- Item `item`'s own icon on quad `slot`: the plain blank sprite first (the game paints an item icon only on a quad
  -- whose sprite is set), then, once the instance finished loading (VRFW.paint.loaded on CMND_IS_LOADING_LAYER), the
  -- game's item icon command, asked once. Retail asks an item icon only on a loaded instance (get_item_popup opens its
  -- popup, waits while CMND_IS_LOADING_LAYER answers true, then sends the command); these quads open with the window,
  -- whose first frame draws the request, and an icon asked on a still-loading instance never shows. The instance's
  -- texture loading byte is no such wait: it stays quiet while the layer itself still loads. One line per icon when it
  -- is asked.
  local function item_icon(layer, slot, item)
    local atlas, sprite = VRFW.screen_art.plain("blank")
    local drawn = VRFW.host.menu_command(SPRITE, layer, atlas, sprite, NODE_QUAD, 0, slot)
    local function ask(l, i)
      local answer = VRFW.host.menu_command(ITEM_ICON, l, i, MESH_QUAD, NODE_QUAD, item)
      local hex = VRFW.ids.hex_text
      warn(string.format("item icon asked: cmd %s(layer %s, inst %d, mesh %s, node %s, item %s) sprite %s -> %s %s",
        hex(ITEM_ICON), hex(l), i, hex(MESH_QUAD), hex(NODE_QUAD), hex(item), tostring(drawn), type(answer),
        tostring(answer)))
    end
    if not VRFW.paint.loaded(layer, slot, ICON_LOAD, ask, VRFW.commands.IS_LOADING_LAYER) then
      warn("item icon not asked: quad", slot, "is not set up")
    end
  end

  -- One line per dialog open, written at its first draw: the card fill's result (each icon logs its own request).
  local function say_once(card_result)
    if state.diag_said then
      return
    end
    state.diag_said = true
    warn("dialog drawn: card", tostring(card_result))
  end

  -- Drops the paint `id` of instance `index` of `layer` and hides it.
  local function unpaint(layer, index, id)
    if id == ICON_PAINT then
      state.icons[index] = nil
    end
    VRFW.paint.off(layer, index, id)
    VRFW.paint.unload(layer, index, ICON_LOAD)
    hide(layer, index)
  end

  -- The cost row on line y: each item's icon with its cost text right of it, the whole row centred in the window.
  local function draw_costs(fields, y, costs)
    local L, layer, text_layer = state.layout, command(LAYER_NAME), command(TEXT_LAYER_NAME)
    local widths, total = {}, 0
    for index, cost in ipairs(costs) do
      if index <= L.icon_count then
        widths[index] = write(index - 1, cost.text)
        total = total + L.icon_size + L.icon_gap + widths[index] + (index > 1 and L.cost_gap or 0)
      end
    end
    local x = L.centre_x - total / 2
    for index = 1, L.icon_count do
      local slot = index - 1
      local cost = costs[index]
      local item = cost ~= nil and fields["item" .. cost.place] or nil
      if cost ~= nil then
        if item ~= nil then
          local icon_x, factor = x + L.icon_size / 2, fields["zero" .. cost.place] == 1 and L.dim or 1
          -- The icon is asked once per quad and item (docs/framework/paint.md): a new message with the same item on a
          -- quad still set up only moves and dims it. Asking again set the blank sprite, which wipes the icon, and the
          -- game's icon command does not paint an item its quad already holds, so every level step left both cost
          -- icons blank (owner 2026-12-08). A later setup of the quad (a fresh instance) asks it again.
          local keep = state.icons[slot] == item and VRFW.paint.ready(layer, slot)
          VRFW.paint.on(layer, slot, ICON_PAINT, function()
            place(layer, slot, icon_x, y, L.icon_size, L.icon_size)
            if keep then
              keep = false
            else
              item_icon(layer, slot, item)
              state.icons[slot] = item
            end
            dim(layer, slot, factor)
          end)
        else
          unpaint(layer, slot, ICON_PAINT)
        end
        put_text(slot, x + L.icon_size + L.icon_gap, y, widths[index])
        x = x + L.icon_size + L.icon_gap + widths[index] + L.cost_gap
      else
        unpaint(layer, slot, ICON_PAINT)
        hide(text_layer, slot)
      end
    end
  end

  -- Instance `index` of `layer` showing sprite `sprite` of the tile atlas, centred on (x, y), w x h px, at draw
  -- priority `priority` (the overlay's by default).
  local function tile_quad(layer, index, sprite, x, y, w, h, priority)
    local L = state.layout
    VRFW.paint.on(layer, index, TILE_PAINT, function()
      VRFW.host.menu_command(SPRITE, layer, command(L.tile_atlas), command(sprite), NODE_QUAD, 0, index)
      place(layer, index, x, y, w, h)
      if priority ~= nil then
        VRFW.host.menu_command(command("CMND_SET_DRAW_PRIORITY"), layer, index, priority, true)
      end
    end)
  end

  -- The tile values of the message's fields (tile1, tile2 … up to tile_count), in order.
  local function tile_values(fields)
    local values = {}
    for index = 1, state.layout.tile_count do
      local value = fields["tile" .. index]
      if value == nil then
        break
      end
      values[index] = value
    end
    return values
  end

  -- The tension squares of tile `index` (cubes of them; at most cube_count) under the tile centred on (x, y): one row,
  -- centred, cube_dy below the tile; squares and gaps shrink together when the row is wider than the tile.
  local function draw_cubes(index, x, y, cubes)
    local L, layer = state.layout, command(CUBE_LAYER_NAME)
    if cubes > L.cube_count then
      warn("tile", index, "has", cubes, "tension squares, over cube_count", L.cube_count, ": the first", L.cube_count, "drawn")
      cubes = L.cube_count
    end
    local fit = math.min(1, L.tile_w / math.max(1, cubes * L.cube_size + (cubes - 1) * L.cube_gap))
    local size, pitch = L.cube_size * fit, (L.cube_size + L.cube_gap) * fit
    for cube = 1, L.cube_count do
      local slot = (index - 1) * L.cube_count + cube - 1
      if cube <= cubes then
        local cx = x + (cube - (cubes + 1) / 2) * pitch
        local cy = y + L.tile_h / 2 + L.cube_dy + size / 2
        tile_quad(layer, slot, L.cube_sprite, cx, cy, size, size)
      else
        unpaint(layer, slot, TILE_PAINT)
      end
    end
  end

  -- Glyph `index` of the tile text layer (after the numbers) showing `text` with its centre at (x, y), or hidden.
  local function draw_key(index, text, x, y)
    local L, texts = state.layout, command(TILE_TEXT_LAYER_NAME)
    if text == nil then
      hide(texts, index)
      return
    end
    local width = write(index, text, texts, L.key_scale)
    put_text(index, x - width / 2, y, width, texts, L.key_scale)
  end

  -- The choice tiles centred on line y: per tile its plate, its number and its tension squares, the shown choice
  -- (tile_at) in the focus frame, the L1 / R1 glyphs beside the row with tile_keys. A message whose row is the one drawn
  -- (only the shown choice moved: an L1 / R1 step) moves the frame alone.
  local function draw_tiles(fields, y)
    local L = state.layout
    local quads, texts = command(TILE_LAYER_NAME), command(TILE_TEXT_LAYER_NAME)
    local values = tile_values(fields)
    local focus = L.tile_count
    local row_w = #values * L.tile_w + (#values - 1) * L.tile_gap
    local first_x = L.centre_x - row_w / 2 + L.tile_w / 2
    y = y + L.tile_dy
    local function x_of(index)
      return first_x + (index - 1) * (L.tile_w + L.tile_gap)
    end
    unpaint(quads, focus, TILE_PAINT)
    if values[fields.tile_at or 0] ~= nil then
      tile_quad(quads, focus, L.focus_sprite, x_of(fields.tile_at), y, L.focus_w, L.focus_h, L.text_priority)
    end
    local row = {y, fields.tile_keys or 0}
    for index, value in ipairs(values) do
      row[#row + 1] = value .. "x" .. (fields["cubes" .. index] or 0)
    end
    row = table.concat(row, ";")
    if state.tiles == row then
      return
    end
    state.tiles = row
    for index = 1, L.tile_count do
      local label = index - 1
      local value = values[index]
      if value ~= nil then
        local x = x_of(index)
        tile_quad(quads, label, L.tile_sprite, x, y, L.tile_w, L.tile_h)
        -- the number inside the tile: at tile_text_scale, smaller when it is wider than the tile's tile_number_room
        local width = write(label, tostring(value), texts, L.tile_text_scale)
        local scale = L.tile_text_scale * math.min(1, L.tile_w * L.tile_number_room / math.max(1, width))
        if scale < L.tile_text_scale then
          width = write(label, tostring(value), texts, scale)
        end
        put_text(label, x - width / 2, y - L.tile_number_dy, width, texts, scale)
        draw_cubes(index, x, y, fields["cubes" .. index] or 0)
      else
        unpaint(quads, label, TILE_PAINT)
        hide(texts, label)
        draw_cubes(index, 0, 0, 0)
      end
    end
    local keys = fields.tile_keys == 1 and #values > 0
    local key_x = row_w / 2 + L.key_gap
    draw_key(L.tile_count, keys and L.key_left or nil, L.centre_x - key_x, y)
    draw_key(L.tile_count + 1, keys and L.key_right or nil, L.centre_x + key_x, y)
  end

  -- The item grid of VRFW.question.ask_items centred on line y: item g<i> of the shown page as its own icon (asked by
  -- the screen kit, which loads the atlases of an item of any mod), its amount n<i> on the icon's lower right corner.
  -- A page that is not full keeps the columns and rows of a full one.
  local function draw_grid(fields, y)
    if fields.g1 == nil and state.grid == nil then
      return
    end
    local L, quads, texts = state.layout, command(GRID_LAYER_NAME), command(GRID_TEXT_LAYER_NAME)
    if state.grid == nil then
      state.grid = VRFW.screen_kit.new({log = warn})
    end
    for index = 1, L.grid_count do
      local slot, item = index - 1, fields["g" .. index]
      local amount = nil
      if item ~= nil then
        local column, row, size = slot % fields.grid_columns, math.floor(slot / fields.grid_columns), fields.grid_icon
        local icon_x = L.centre_x + (column - (fields.grid_columns - 1) / 2) * fields.grid_x
        local icon_y = y + (row - (fields.grid_rows - 1) / 2) * fields.grid_y
        VRFW.paint.on(quads, slot, GRID_PAINT, function()
          place(quads, slot, icon_x, icon_y, size, size)
        end)
        state.grid.icon_on(quads, slot, item)
        amount = fields["n" .. index]
        if amount ~= nil then
          local width = write(slot, "x" .. string.format("%d", amount), texts, L.grid_amount_scale)
          put_text(slot, icon_x + size / 2 - width, icon_y + size / 2 - L.grid_amount_dy, width, texts, L.grid_amount_scale)
        end
      else
        unpaint(quads, slot, GRID_PAINT)
      end
      if amount == nil then
        hide(texts, slot)
      end
    end
  end

  local function draw(fields, text, written)
    local L = state.layout
    local lines = lines_of(text)
    local written_lines = lines_of(written or text)
    local function line_y(index)
      return L.centre_y + (index - (#lines + 1) / 2) * L.line_pitch
    end
    local card_layer = command(CARD_LAYER_NAME)
    unpaint(card_layer, CARD_INSTANCE, CARD_PAINT)
    follow_badges()
    local card_result = "none"
    if (fields.move or 0) ~= 0 then
      local card = {move = fields.move, chara = fields.chara or 0, grade = fields.grade or 0, power = fields.power,
        y = line_y(card_line_of(written_lines) or 1)}
      card_result = "waits for its setup"
      VRFW.paint.on(card_layer, CARD_INSTANCE, CARD_PAINT, function()
        card_result = fill_card(card)
      end)
    end
    local cost_line, costs = cost_row_of(written_lines)
    draw_costs(fields, cost_line ~= nil and line_y(cost_line) or 0, costs)
    local first, count = fields.tile_line or 1, fields.tile_lines or 1
    draw_tiles(fields, (line_y(first) + line_y(first + count - 1)) / 2)
    local grid_first = fields.grid_line or 1
    draw_grid(fields, (line_y(grid_first) + line_y(grid_first + (fields.grid_lines or 1) - 1)) / 2)
    say_once(card_result)
  end

  -- Every instance hidden and moved off (the window opened them with its group, hidden at their setup).
  local function hide_all()
    local layer, text_layer, card_layer = command(LAYER_NAME), command(TEXT_LAYER_NAME), command(CARD_LAYER_NAME)
    for index = 0, state.layout.icon_count - 1 do
      hide(layer, index)
      hide(text_layer, index)
    end
    hide(card_layer, CARD_INSTANCE)
    for index = 0, state.layout.tile_count do
      hide(command(TILE_LAYER_NAME), index)
    end
    for index = 0, state.layout.tile_count + 1 do
      hide(command(TILE_TEXT_LAYER_NAME), index)
    end
    for index = 0, state.layout.tile_count * state.layout.cube_count - 1 do
      hide(command(CUBE_LAYER_NAME), index)
    end
    for index = 0, state.layout.grid_count - 1 do
      hide(command(GRID_LAYER_NAME), index)
      hide(command(GRID_TEXT_LAYER_NAME), index)
    end
  end

  local function open_all()
    hide_all()
    state.opened = true
  end

  local function close_all()
    if state.opened then
      for index = 0, state.layout.icon_count - 1 do
        VRFW.paint.off(command(LAYER_NAME), index, ICON_PAINT)
        VRFW.paint.unload(command(LAYER_NAME), index, ICON_LOAD)
      end
      VRFW.paint.off(command(CARD_LAYER_NAME), CARD_INSTANCE, CARD_PAINT)
      for index = 0, state.layout.tile_count do
        VRFW.paint.off(command(TILE_LAYER_NAME), index, TILE_PAINT)
      end
      for index = 0, state.layout.tile_count * state.layout.cube_count - 1 do
        VRFW.paint.off(command(CUBE_LAYER_NAME), index, TILE_PAINT)
      end
      for index = 0, state.layout.grid_count - 1 do
        VRFW.paint.off(command(GRID_LAYER_NAME), index, GRID_PAINT)
      end
      if state.grid ~= nil then
        state.grid.reset()
        state.grid = nil
      end
      hide_all()
      follow_badges()
    end
    state.opened, state.shown, state.diag_said, state.icons, state.tiles = false, nil, false, {}, nil
  end

  -- frame-calls: reads only the pick window's Lua state each frame; it shows, draws or hides the layers only when the
  -- shown message changes or the window goes (the layer check is asked once per window)
  VRFW.host.wrap("Step", function(step)
    return function(...)
      local r = table.pack(step(...))
      if type(VRFW.question.pick_view) == "function" then
        local fields, text, written, shown = VRFW.question.pick_view()
        if fields ~= nil and overlay.available() then
          if not state.opened then
            open_all()
          end
          -- the messages of one window may share a text and differ only in their overlay (the choice tiles' tile_at)
          local key = tostring(shown) .. "\n" .. (written or text)
          if state.shown ~= key then
            local ok, err = pcall(draw, fields, text, written)
            state.shown = key
            if not ok then
              warn("overlay draw failed", tostring(err))
            end
          end
        elseif state.opened then
          close_all()
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.question_pick.overlay_Step" })
end
