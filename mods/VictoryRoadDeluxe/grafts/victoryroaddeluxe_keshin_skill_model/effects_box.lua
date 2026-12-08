-- ability_list_menu: «Efectos del despertar» (owner 2026-12-08, mockup awaken_fx_mockup.png), [card.effects]: on the
-- Awakening tab's card, while the name band floats (compact panel), a box `gap` px above the card's plate: its title,
-- then one line per effect the behaviour rules give the awakening while it runs: its icon (a game icon, owner
-- 2026-12-08 «Con iconos»), its name in the game's words and its value coloured (green when it helps the player, red
-- when it hurts him), extras (how long) in grey.
-- The effects come from the rules the match runs (CMND_VRFW_RULE_EFFECTS(aura), the one source, asked once per card
-- fill): each (trigger, effect, side) the TOML `rows` name is one line; a rule effect no row names is left out (TEMP
-- log). The awakening rules hold with Furor on or off (owner 2026-12-08). The furor row (each save adds furor) is the
-- furor gauge's own script, not a rule: it shows only while option `furor.option` is on, from that script's config.
-- The box is a copy of the passive box's card (VictoryRoadDeluxe.keshin_passive_box.open_copy): its plate and the
-- title row; each line is a layer of its own ([card.effects.lines]: its icon quad and its one-line text node, placed
-- by the layer's position, the text shrunk to the box's width), so no line depends on another's place or style.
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
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
    OPTION = @crc:CMND_VRFW_OPTION_GET@,                  -- (row key) -> its value
    CONFIG = @crc:CMND_VRFW_CONFIG_GET@,                  -- (mod, key) -> its config value
  }
  -- CMND_GET_SOCCER_SKILL_INFO fields: the move kind, its aura type.
  local INFO = { KIND = 9, AURA = 13 }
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

  -- Field `field` of move `move`, or nil.
  local function info(move, field)
    local ok, known, value = pcall(funcLuaCommand, C.SKILL_INFO, move, field)
    if ok and known == true then
      return value
    end
    return nil
  end

  -- True when move `move` is an awakening (the retail aura test `test` on its aura type).
  local function is_awakening(move)
    if type(move) ~= "number" or move == 0 or info(move, INFO.KIND) ~= CARD.single_page.aura_category then
      return false
    end
    local test = rawget(_ENV, G.test)
    return type(test) == "function" and test(info(move, INFO.AURA)) == true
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

  -- `value` (a multiplier when `mult`, else an added amount) as the line shows it: signed, a multiplier as a percent
  -- (text `G.percent`), coloured good or bad (`lower`: a lower value helps the player).
  local function value_of(value, mult, lower)
    local amount = mult and (value - 1) * 100 or value
    amount = math.floor(amount * 10 + (amount < 0 and -0.5 or 0.5)) / 10
    local number = (amount > 0 and "+" or "") .. (amount == math.floor(amount) and string.format("%d", amount) or
      tostring(amount))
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

  -- The line { text, icon } of one rule effect on awakening `move`, or nil (no row names it).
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
    local line = name .. " " .. value_of(value, row.add ~= true, row.lower)
    if duration > 0 then
      local seconds = text_of(G.seconds):gsub("{value}", string.format("%d", math.floor(duration + 0.5)))
      line = line .. G.colours.extra .. G.separator .. seconds .. G.colours.close
    end
    return { text = line, icon = icon_of(row, key, move) }
  end

  -- The rule effects on awakening `move` (CMND_VRFW_RULE_EFFECTS: the count, then one row per index, so one answer stays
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
    local aura = VRFW.host.command(C.CONFIG, f.mod, f.aura)
    local value = tonumber((VRFW.host.command(C.CONFIG, f.mod, f.value))) or 0
    furor = ((type(on) == "number" and on ~= 0) or on == true) and type(aura) == "string" and aura ~= "" and value > 0
      and { aura = VRFW.crc32(aura), value = value } or false
    return furor
  end

  -- The lines of awakening `move`: its rule effects, then the furor row when it is the save awakening.
  local function lines_of(move)
    local lines = rule_lines(move)
    local f = furor_row()
    if f and VRFW.ids.unsigned(f.aura) == VRFW.ids.unsigned(move) then
      lines[#lines + 1] = { text = text_of(G.furor.text) .. " " .. value_of(f.value, false, false),
        icon = { atlas = LINE.BUFF, sprite = VRFW.crc32(G.furor.buff) } }
    end
    while #lines > #LINE.LAYERS do
      log("TEMP lines cut to", #LINE.LAYERS, "of", #lines)
      table.remove(lines)
    end
    return lines
  end

  --- The box's state on this opening: nil = not built, else { lines = the focused awakening's lines ({ text, icon },
  --- empty: none), key = what was laid out last }.
  E.state = nil

  -- Opens the box once per opening: its plate and the title row; then each line's layer, its icon quad `size` px
  -- square centred on the line's height on its left and its text node in the line's style.
  local function build()
    if E.state ~= nil then
      return E.state
    end
    local B = VictoryRoadDeluxe.keshin_passive_box
    B.open_copy(C.LAYER, 0, 0, { VRFW.crc32(G.title_page) }, { N.TITLE }, true)
    menu(C.TEXT, C.LAYER, N.TITLE, VRFW.host.text(G.title), 0)
    for _, layer in ipairs(LINE.LAYERS) do
      B.open_copy(layer, 0, 0, LINE.PAGES, { LINE.TEXT }, false)
      menu(VRFW.commands.NODE_VISIBLE, layer, LINE.NODE, true, 0)
      menu(VRFW.commands.NODE_SIZE, layer, 0, LINE.NODE, LINES.size, LINES.size)
      menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.NODE, AXIS.X, 0)
      menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.NODE, AXIS.Y, -(LINES.line - LINES.size) / 2)
      menu(VRFW.commands.TEXT_STYLE, layer, 0, LINE.TEXT, LINE.STYLE)
    end
    E.state = { lines = {}, key = nil }
    return E.state
  end

  -- What line `line` shows, as one string (the layout's key).
  local function key_of(line)
    local icon = line.icon
    return line.text .. (icon ~= nil and "|" .. icon.atlas .. ":" .. icon.sprite or "|")
  end

  -- Writes line `line` on its layer `layer`: its text, its page joint scaled down to fit TEXT_ROOM (never under
  -- `min_scale`) and placed so the text's layout box is centred on the line's height right of the icon.
  local function write_line(layer, line)
    local t = LINES.text
    menu(C.TEXT, layer, LINE.TEXT, line.text, 0)
    local wide = tonumber((menu(VRFW.commands.GET_MENU_TEXT_RECT_SIZE, layer, 0, LINE.TEXT, line.text))) or 0
    local scale = wide > TEXT_ROOM and math.max(LINES.min_scale, TEXT_ROOM / wide) or 1
    if wide * scale > TEXT_ROOM then
      log("TEMP line wider than the box at min_scale", wide, line.text)
    end
    menu(VRFW.commands.NODE_SIZE, layer, 0, LINE.TEXT_PAGE, scale, scale)
    menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.TEXT_PAGE, AXIS.X, TEXT_LEFT - scale * t.at[1])
    menu(VRFW.commands.NODE_POSITION, layer, 0, LINE.TEXT_PAGE, AXIS.Y,
      -LINES.line / 2 - scale * (t.at[2] - t.box[2] / 2))
  end

  local said_icons = {}

  -- Shows line `i` (nil `line`: hides its layer) with its top left at `left`, `top` (card px, y up): its text, then its
  -- icon, sent once the layer shows (none: the quad hidden).
  local function show_line(i, line, left, top)
    local layer = LINE.LAYERS[i]
    if line == nil then
      menu(C.VISIBLE, layer, 0, false)
      return
    end
    write_line(layer, line)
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
    -- card px (y up): the box's bottom `gap` px over the plate's top; the title, then the lines
    local height = 2 * G.pad[2] + G.title_height + n * LINES.line
    local top = PLATE_TOP + G.gap + height
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.PLATE, AXIS.Y, top)
    menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, N.PLATE, G.width, height)
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.TITLE_ROW, AXIS.X, G.title_row[1])
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, N.TITLE_ROW, AXIS.Y, top + G.title_row[2])
    menu(C.VISIBLE, C.LAYER, 0, true)
    local first = top - G.pad[2] - G.title_height
    for i = 1, #LINE.LAYERS do
      show_line(i, state.lines[i] ~= nil and i <= n and state.lines[i] or nil, LINES.left, first - (i - 1) * LINES.line)
    end
  end

  --- The card shows move `move`: the box shows its effects when it is an awakening, else nothing.
  function E.focus(move)
    local awakening = is_awakening(move)
    if not awakening and E.state == nil then
      return
    end
    local state = build()
    state.lines = awakening and lines_of(move) or {}
    state.key = nil
    lay_out(VictoryRoadDeluxe.skill_card.lift())
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  VictoryRoadDeluxe.skill_card.follow(function(lift)
    guarded("band", lay_out, lift)
  end)

  -- a new opening builds its layer again and reads the furor option again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      E.state, furor = nil, nil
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
      return game_back(...)
    end
  end)
end
