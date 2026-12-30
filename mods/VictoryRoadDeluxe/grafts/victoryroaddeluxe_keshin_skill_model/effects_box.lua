-- ability_list_menu: what an awakening or a miximax gives, read from the rules, and «Efectos del Miximax» (owner
-- 2026-12-09 «Pon este cuadro de efectos para los miximax tmbn»), [card.effects]: on a miximax's card
-- ([card.effects.box]: its aura test and its title), while the name band floats (compact panel), a box `gap` px above
-- the card's plate: its title, then one line per effect: its icon (a game icon, owner 2026-12-08 «Con iconos»), its name
-- in the game's words and its value coloured (green when it helps the player, red when it hurts him), extras (how long)
-- in grey. The lines start under the title and go down; the box grows with them (owner 2026-12-09: before, the lines
-- drew over the title in a smaller size).
-- An awakening's lines go to its own panels (awakening_panel.lua), without icons.
-- A miximax box lists the stats the card's running fusion adds (CMND_VICTORYROADDELUXE_MIXIMAX_GAINS, the Spirit
-- part's stat transfer, the numbers its player page shows) when that fusion is this miximax, its max PE, then the
-- behaviour rules of the miximax aura like an awakening's.
-- The effects come from the rules the match runs (CMND_VRFW_RULE_EFFECTS(aura), the one source, asked once per card
-- fill): each (trigger, effect, side) the TOML `rows` name is one line; a rule effect no row names is left out (TEMP
-- log). The awakening rules hold with Furor on or off (owner 2026-12-08). The furor row (each save adds furor) is the
-- furor gauge's own script, not a rule: it shows only while option `furor.option` is on, from that script's config.
-- The box is a copy of the passive box's card (VictoryRoadDeluxe.keshin_passive_box.open_copy): its plate and the
-- title row; each line is a layer of its own ([card.effects.lines]: its icon quad and its text node, placed by the
-- layer's position), so no line depends on another's place or style. Every line keeps the box's one text size: a line
-- wider than the box wraps by words onto `rows` rows (its value never split) and takes that many rows' height; the box
-- grows upward with the rows, its bottom staying `gap` px over the card's plate, so the panel under it never moves.
-- Values are whole numbers, as the game writes percents (owner 2026-12-10: «-50.1 %» showed a decimal).
-- Event-driven: the card fill, the band's moves, Back. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.awakening_effects = VictoryRoadDeluxe.awakening_effects or {}
do
  local E = VictoryRoadDeluxe.awakening_effects
  local CARD = @CARD@
  local G = CARD.effects
  local LINES = G.lines
  local C = {
    LAYER = VRFW.crc32(G.layer),
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    OPTION = @crc:CMND_VRFW_OPTION_GET@,                  -- (row key) -> its value
    FUSION = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_FUSION_GET@, -- (card) -> exists, partner param, move 1, move 2, ...
    GAINS = @crc:CMND_VICTORYROADDELUXE_MIXIMAX_GAINS@,   -- (card) -> ok, favoured mask, stat 0 .. 8 gains, kind, max PE
    HOLDER = @crc:CMND_VICTORYROADDELUXE_SLOT_HOLDER@,    -- (move) -> the character of the player carrying it, his card
  }
  local N = { PLATE = @crc:_fs_win_base01@, TITLE_ROW = @crc:_pos_page_title01@, TITLE = @crc:_text_page_title01@ }
  local AXIS = { X = 0, Y = 1 }
  -- a line's layer: its pages, icon quad and slot, text node and its page joint, the icon atlases
  local LINE = { NODE = VRFW.crc32(LINES.node), SLOT = VRFW.crc32(LINES.slot), TEXT = VRFW.crc32(LINES.text.text),
    TEXT_PAGE = VRFW.crc32(LINES.text.page), STYLE = VRFW.crc32(LINES.style), COMMON = VRFW.crc32(LINES.common),
    POSITION = VRFW.crc32(LINES.position_atlas), BUFF = VRFW.crc32(LINES.buff), PAGES = {}, LAYERS = {} }
  for i, page in ipairs(LINES.pages) do
    LINE.PAGES[i] = VRFW.crc32(page)
  end
  for i, layer in ipairs(LINES.layers) do
    LINE.LAYERS[i] = VRFW.crc32(layer)
  end
  -- the rules' move kind word -> the game's category (1..4); stat key -> the game's param type (0..6)
  local CATEGORY, PARAM = {}, {}
  for i, kind in ipairs(G.kinds) do
    CATEGORY[kind] = i
  end
  for i, stat in ipairs(G.stats) do
    PARAM[stat] = i - 1
  end
  -- the miximax box and the awakening panels, by aura test ({ test, … } each)
  local BOXES, AWAKENING = { G.box }, { CARD.awakening }
  -- on a line's layer (its top left): the text's left after the icon and its gap; the room the text may take, the
  -- box's inner width less the icon, its gap and the right margin
  local TEXT_LEFT = LINES.size + LINES.gap
  local TEXT_ROOM = G.width - 2 * G.pad[1] - TEXT_LEFT - LINES.margin
  -- the card plate's top in the panel (card px, y up): [card.banner] plate_top while the band floats
  local PLATE_TOP = CARD.banner.plate_top
  local logger

  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe awakening_effects")
    logger(...)
  end

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  -- True when move `move` passes the retail aura test of an entry of `entries`.
  local function passes(entries, move)
    return VictoryRoadDeluxe.skill_info.first(entries, move) ~= nil
  end

  -- The game's own answer of MENU_DEF function `name` for `value` (the screen's menu definitions), or nil.
  local function menu_def(name, value)
    local f = type(MENU_DEF) == "table" and MENU_DEF[name] or nil
    if type(f) ~= "function" then
      return nil
    end
    local ok, answer = pcall(f, value)
    return ok and answer or nil
  end

  -- The game's name of move kind word `kind` (MENU_DEF.GetSkillCategoryNameText), or nil.
  local function kind_name(kind)
    local name = CATEGORY[kind] ~= nil and menu_def("GetSkillCategoryNameText", CATEGORY[kind]) or nil
    return type(name) == "string" and name ~= "" and name or nil
  end

  -- The text of key `text`, with `{kind}` made the game's name of kind word `kind` when given.
  local function text_of(text, kind)
    local s = tostring(VRFW.host.text(text) or "")
    if kind ~= nil then
      s = s:gsub("{kind}", (tostring(kind_name(kind) or kind):gsub("%%", "%%%%")))
    end
    return s
  end

  -- `value` (a multiplier when `mult`, else an added amount) as the line shows it: signed, a whole number (rounded
  -- half away from zero), a multiplier as a percent (text `G.percent`), coloured good or bad (`lower`: a lower value
  -- helps the player).
  local function value_of(value, mult, lower)
    local amount = mult and (value - 1) * 100 or value
    amount = amount < 0 and -math.floor(-amount + 0.5) or math.floor(amount + 0.5)
    local number = (amount > 0 and "+" or "") .. string.format("%d", amount)
    local shown = mult and (text_of(G.percent):gsub("{value}", (number:gsub("%%", "%%%%")))) or number
    local helps = (amount < 0) == (lower == true)
    return (helps and G.colours.good or G.colours.bad) .. shown .. G.colours.close
  end

  -- The [card.effects] row of a rule effect, or nil.
  local function row_of(trigger, side, effect)
    for _, row in ipairs(G.rows) do
      if row.trigger == trigger and row.effect == effect and (row.side or "actor") == side then
        return row
      end
    end
    return nil
  end

  -- The icon { atlas, sprite } of `row`'s line for rule key `key` (stat, move kind) on awakening `move`, or nil.
  local function icon_of(row, key, move)
    local sprite, atlas = nil, LINE.COMMON
    if row.icon == "stat" and PARAM[key] ~= nil then
      sprite = menu_def("GetStatusParamIconName", PARAM[key])
    elseif row.icon == "position" and CATEGORY[key] ~= nil then
      sprite, atlas = VRFW.crc32(LINES.positions[CATEGORY[key]]), LINE.POSITION
    elseif row.icon == "element" then
      local K = VictoryRoadDeluxe.keshin_skill_model
      local hdl = type(K) == "table" and type(K.card_of) == "function" and K.card_of(move) or 0
      local element = hdl ~= 0 and VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, VRFW.chara_status.ELEMENT) or nil
      sprite = type(element) == "number" and LINES.elements[element] ~= nil and VRFW.crc32(LINES.elements[element]) or nil
    elseif row.buff ~= nil then
      sprite, atlas = VRFW.crc32(row.buff), LINE.BUFF
    end
    if type(sprite) ~= "number" or sprite == 0 then
      return nil
    end
    return { atlas = atlas, sprite = sprite }
  end

  -- The line { name, value, extra = how long it lasts (nil: while the aura does), stat = a stat's, icon } of one rule
  -- effect on aura `move`, or nil (no row names it).
  local function line_of(move, trigger, side, effect, key, value, duration)
    local row = row_of(trigger, side, effect)
    if row == nil then
      log("TEMP no row for", trigger, side, effect, key)
      return nil
    end
    local name
    if row.stat then
      name = PARAM[key] ~= nil and menu_def("GetParamNameTextByParamType", PARAM[key]) or nil
      name = type(name) == "string" and name ~= "" and name or nil
    elseif key ~= "" and row.kind_text ~= nil and CATEGORY[key] ~= nil then
      name = text_of(row.kind_text, key)
    elseif key == "" then
      name = text_of(row.text)
    end
    if name == nil then
      log("TEMP no name for", trigger, effect, key)
      return nil
    end
    local seconds = duration > 0 and text_of(G.seconds):gsub("{value}", string.format("%d", math.floor(duration + 0.5)))
      or nil
    return { name = name, value = value_of(value, row.add ~= true, row.lower), extra = seconds, stat = row.stat == true,
      icon = icon_of(row, key, move) }
  end

  -- The rule effects on aura `move` (CMND_VRFW_RULE_EFFECTS: the count, then one row per index, so one answer stays
  -- within the C stack) as lines.
  local function rule_lines(move)
    local cmd = VRFW.commands.VRFW_RULE_EFFECTS
    local aura = VRFW.ids.unsigned(move)
    local lines = {}
    for i = 0, (tonumber(VRFW.host.command(cmd, aura)) or 0) - 1 do
      local trigger, side, effect, key, value, duration = VRFW.host.command(cmd, aura, i)
      if type(trigger) == "string" and type(value) == "number" then
        lines[#lines + 1] = line_of(move, trigger, side, effect, key or "", value, tonumber(duration) or 0)
      end
    end
    return lines
  end

  -- The furor row ([card.effects.furor]), read once per opening: { aura = the save awakening's id, value }, or false
  -- (the option off, or no save furor).
  local furor = nil

  local function furor_row()
    if furor ~= nil then
      return furor
    end
    local f = G.furor
    local on = VRFW.host.command(C.OPTION, f.option)
    local aura = VRFW.host.config_or_warn(f.mod, f.aura, "string")
    local value = VRFW.host.config_or_warn(f.mod, f.value, "number")
    furor = ((type(on) == "number" and on ~= 0) or on == true) and aura ~= nil and aura ~= "" and value ~= nil and value > 0
      and { aura = VRFW.crc32(aura), value = value } or false
    return furor
  end

  -- The lines of the stats miximax `move` adds ([card.effects.miximax]): the running fusion of the player whose Mix slot
  -- carries it, when that fusion is `move`'s; none else (nobody carries it, another miximax, the partner's stats
  -- unread: the Spirit part logs why).
  local function gain_lines(move)
    local M = G.miximax
    local _, card = VRFW.host.command(C.HOLDER, move)
    if type(card) ~= "number" or card == 0 then
      return {}
    end
    local fusion = table.pack(VRFW.host.command(C.FUSION, card))
    local own = VRFW.ids.unsigned(move)
    if fusion[1] ~= true or (VRFW.ids.unsigned(tonumber(fusion[3]) or 0) ~= own
        and VRFW.ids.unsigned(tonumber(fusion[4]) or 0) ~= own) then
      return {}
    end
    local g = table.pack(VRFW.host.command(C.GAINS, card))
    if g[1] ~= true then
      return {}
    end
    local lines = {}
    for i, stat in ipairs(M.stats) do
      local value = tonumber(g[2 + i]) or 0
      if stat ~= "" and value > 0 then
        local name, icon
        if PARAM[stat] ~= nil then
          name = menu_def("GetParamNameTextByParamType", PARAM[stat])
          local sprite = menu_def("GetStatusParamIconName", PARAM[stat])
          icon = type(sprite) == "number" and sprite ~= 0 and { atlas = LINE.COMMON, sprite = sprite } or nil
        else
          name = M.names[stat] ~= nil and text_of(M.names[stat]) or nil
        end
        if type(name) == "string" and name ~= "" then
          lines[#lines + 1] = { name = name, value = value_of(value, false, false), icon = icon }
        else
          log("no name for miximax stat", stat)
        end
      end
    end
    local pe = tonumber(g[2 + #M.stats + 2]) or 0
    if pe > 0 then
      lines[#lines + 1] = { name = text_of(M.pe), value = value_of(pe, false, false),
        icon = { atlas = LINE.BUFF, sprite = VRFW.crc32(M.pe_buff) } }
    end
    return lines
  end

  -- An awakening's lines: its rule effects, then the furor row when it is the save awakening.
  local function awakening_lines(move)
    local lines = rule_lines(move)
    local f = furor_row()
    if f and VRFW.ids.unsigned(f.aura) == VRFW.ids.unsigned(move) then
      lines[#lines + 1] = { name = text_of(G.furor.text), value = value_of(f.value, false, false) }
    end
    return lines
  end

  -- A miximax's lines: its stat gains, then its rule effects, how long one lasts in grey after its value.
  local function miximax_lines(move)
    local lines = gain_lines(move)
    for _, line in ipairs(rule_lines(move)) do
      if line.extra ~= nil then
        line.value = line.value .. G.colours.extra .. G.separator .. line.extra .. G.colours.close
      end
      lines[#lines + 1] = line
    end
    while #lines > #LINE.LAYERS do
      log("TEMP lines cut to", #LINE.LAYERS, "of", #lines)
      table.remove(lines)
    end
    return lines
  end

  --- The box's state on this opening: nil = not built, else { lines = the focused miximax's lines ({ name, value, icon },
  --- empty: none), key = what was laid out last }.
  E.state = nil
  --- The awakening shown: { move, lines }, or nil.
  E.awakening = nil

  -- Opens the box once per opening: its plate and the title row; then each line's layer, its icon quad `size` px
  -- square centred on the line's height on its left and its text node in the line's style.
  local function build()
    if E.state ~= nil then
      return E.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    B.open_copy(C.LAYER, 0, 0, { VRFW.crc32(G.title_page) }, { N.TITLE }, true)
    for _, layer in ipairs(LINE.LAYERS) do
      B.open_copy(layer, 0, 0, LINE.PAGES, { LINE.TEXT }, false)
      menu(VRFW.commands.NODE_VISIBLE, layer, LINE.NODE, true, 0)
      menu(VRFW.commands.NODE_SIZE, layer, 0, LINE.NODE, LINES.size, LINES.size)
      menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.NODE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.NODE, AXIS.Y, -(LINES.line - LINES.size) / 2)
      menu(VRFW.commands.TEXT_STYLE, layer, 0, LINE.TEXT, LINE.STYLE)
      menu(VRFW.commands.NODE_SIZE, layer, 0, LINE.TEXT_PAGE, 1, 1)
    end
    E.state = { lines = {}, key = nil }
    return E.state
  end

  -- What line `line` shows, as one string (the layout's key).
  local function key_of(line)
    local icon = line.icon
    return line.name .. " " .. line.value .. (icon ~= nil and "|" .. icon.atlas .. ":" .. icon.sprite or "|")
  end

  -- Line `line` as rows on layer `layer` (VRFW.text_fold.measured_lines): its name broken into rows of TEXT_ROOM px
  -- between words and Japanese / Chinese characters, its value glued to the last word (never split from it), at most
  -- LINES.rows rows (the last takes the rest: TEMP log when it is wider). Answers the rows joined by "\n" and their count.
  local function rows_of(layer, line)
    -- the drawn width of `text` in the line's style (VRFW.text_fold.measure)
    local function width(text)
      return VRFW.text_fold.measure(layer, 0, LINE.TEXT, text) or 0
    end
    local rows = VRFW.text_fold.measured_lines(line.name, TEXT_ROOM, {width = width,
      space = math.max(1, width("x x") - width("xx")), tail = line.value, most = LINES.rows})
    local texts = {}
    for i, row in ipairs(rows) do
      texts[i] = VRFW.text_fold.line_text(row)
      if row.w > TEXT_ROOM then
        log("TEMP effect row wider than the box", texts[i])
      end
    end
    return table.concat(texts, "\n"), #texts
  end

  -- Writes line `line` on its layer `layer` in the box's one text size and answers how many rows it takes. A text
  -- node draws centred on its layout box (as the top card's description and the level box), so the page joint puts
  -- that box's centre on the middle of the line's rows, right of the icon.
  local function write_line(layer, line)
    local t = LINES.text
    local text, rows = rows_of(layer, line)
    menu(C.TEXT, layer, LINE.TEXT, text, 0)
    VRFW.ui_palette.ink(layer, 0, LINE.TEXT, LINES.text_role)
    menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.TEXT_PAGE, AXIS.X, TEXT_LEFT - t.at[1])
    menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.TEXT_PAGE, AXIS.Y,
      -rows * LINES.line / 2 - (t.at[2] - t.box[2] / 2))
    return rows
  end

  local said_icons = {}

  -- Shows line `i` (nil `line`: hides its layer) with its top left at `left`, `top` (card px, y up), already written
  -- (write_line), then its icon on its first row, sent once the layer shows (none: the quad hidden).
  local function show_line(i, line, left, top)
    local layer = LINE.LAYERS[i]
    if line == nil then
      menu(C.VISIBLE, layer, 0, false)
      return
    end
    menu(C.POS, layer, left, top, 0, 0)
    menu(C.VISIBLE, layer, 0, true)
    local icon = line.icon
    menu(VRFW.commands.NODE_VISIBLE, layer, LINE.NODE, icon ~= nil, 0)
    if icon ~= nil then
      local drawn = menu(VRFW.commands.SET_SPRITE, layer, icon.atlas, icon.sprite, LINE.SLOT, 0, 0)
      -- TEMP diagnostic for the in-game check: SET_SPRITE answers true when the atlas had the sprite; once per sprite
      if not said_icons[icon.sprite] then
        said_icons[icon.sprite] = true
        log("TEMP line icon", VRFW.ids.unsigned(icon.atlas), VRFW.ids.unsigned(icon.sprite), "set:", tostring(drawn))
      end
    end
  end

  -- Lays the box out for band lift `lift`: hidden on the retail card or without lines, else `gap` px above the card's
  -- plate, as tall as its title, its lines and its pads; each line on its own layer under the title.
  local function lay_out(lift)
    local state = E.state
    if state == nil then
      return
    end
    local n = lift ~= 0 and #state.lines or 0
    local keys = {}
    for i = 1, n do
      keys[i] = key_of(state.lines[i])
    end
    local key = n > 0 and table.concat(keys, "\n") or "hidden"
    if key == state.key then
      return
    end
    state.key = key
    if n == 0 then
      menu(C.VISIBLE, C.LAYER, 0, false)
      for i = 1, #LINE.LAYERS do
        show_line(i, nil)
      end
      return
    end
    -- each line written first: its rows give its height
    local rows, total = {}, 0
    for i = 1, n do
      rows[i] = write_line(LINE.LAYERS[i], state.lines[i])
      total = total + rows[i]
    end
    -- card px (y up): the box's bottom `gap` px over the plate's top; the title, then the lines; the plate is given
    -- `plate_trim` px more than its content (it draws inside the size it gets)
    local height = 2 * G.pad[2] + G.title_height + total * LINES.line + G.plate_trim
    local top = PLATE_TOP + G.gap + height
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.PLATE, AXIS.Y, top)
    menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, N.PLATE, G.width, height)
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.TITLE_ROW, AXIS.X, G.title_row[1])
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.TITLE_ROW, AXIS.Y, top + G.title_row[2])
    menu(C.TEXT, C.LAYER, N.TITLE, VRFW.host.text(G.box.title), 0)
    menu(C.VISIBLE, C.LAYER, 0, true)
    local y = top - G.pad[2] - G.title_height
    for i = 1, #LINE.LAYERS do
      show_line(i, i <= n and state.lines[i] or nil, LINES.left, y)
      y = y - (rows[i] or 0) * LINES.line
    end
  end

  -- The awakening's panels show while the band floats, for band lift `lift`; else they go.
  local function show_awakening(lift)
    local shown, panel = E.awakening, VictoryRoadDeluxe.awakening_panel
    if shown ~= nil and lift ~= 0 then
      panel.show(shown.move, shown.lines)
    else
      panel.hide()
    end
  end

  --- The card shows move `move`: a miximax's effects show in the box, an awakening's in its panels; another move, none.
  function E.focus(move)
    local lift = VictoryRoadDeluxe.skill_card.lift()
    E.awakening = passes(AWAKENING, move) and { move = move, lines = awakening_lines(move) } or nil
    local miximax = passes(BOXES, move)
    if miximax or E.state ~= nil then
      local state = build()
      state.lines = miximax and miximax_lines(move) or {}
      state.key = nil
      lay_out(lift)
    end
    show_awakening(lift)
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  VictoryRoadDeluxe.skill_card.follow(function(lift)
    guarded("band", lay_out, lift)
    guarded("band", show_awakening, lift)
  end)

  -- a new opening builds its layer again and reads the furor option again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      E.state, E.awakening, furor = nil, nil, nil
      return game_init(...)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      local r = table.pack(game_detail(move, ...))
      guarded("card fill", E.focus, move)
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      guarded("back", lay_out, 0)
      guarded("back", show_awakening, 0)
      return game_back(...)
    end
  end)
end
