-- ability_list_menu: the box under the move card on the «Habilidades» aura tabs, one kind per tab ([passive.kinds]):
-- the keshin's passive (owner 2026-12-05) and what each slot of the totem's reel gives (owner 2026-12-06: «un recuadro
-- abajo que ponga lo que da cada slot de la ruleta como el de pasivas de keshin»).
-- The box is a second keshin card (layer victoryroaddeluxe_keshin_passive_box, Keshin/Menus/passive_box.toml) hung
-- on the cards' anchor: the same plate cut to its kind's width and its content's height, plain (owner 2026-12-05: no element band, no border,
-- no keshin name), the «Supertécnica Keshin» title style holding its kind's title, under it the kind's text.
-- Keshin: the passive's team buff icon and, right of it, the passive's text in at most its kind's `fit` lines (4, its
-- own line breaks kept, owner 2026-12-07; the plate as tall as its content, the icon centred on the lines); the passive is the aura's effect row (CMND_GET_SOCCER_SKILL_INFO field 22, CMND_GET_COMMAND_EFFECT_INFO:
-- description, its VALUE, the buff icon), read as the retail card reads it; a keshin without one shows no box.
-- Totem: its 6 reel slots in 2 rows of 3 cells (owner 2026-12-06), each the reel's label and what it gives (percent,
-- tension, how long), asked from the totem scripts (CMND_VICTORYROADDELUXE_TOTEM_SLOTS, Souls/Scripts/souls.lua, from
-- the totem's VictoryRoadDeluxe.Totem `roulette`); each cell is a layer of its own (totem_cells.lua), the box only
-- its plate and title. The keshin's text is a text column ([passive] text_columns): a text node keeps its layout place,
-- so a column is placed by moving its page joint (node translation of the text itself does nothing).
-- The box's card copy (B.open_copy) and the style fit (B.fit_style) serve the cells and the top card (top_card.lua).
-- While the box shows, card and box end above the button guide (card_place.lua places the card); on a card whose body
-- keeps nothing (keshin, totem) the box hangs under the «Supertécnica» box instead (B.shift, top_card.lua). On the skill
-- board's pickers too, but not on a Mix create entry. Event-driven: the card fill, a tab focus, a filter and Back;
-- about 40 menu commands per move focused. No engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.keshin_passive_box = VictoryRoadDeluxe.keshin_passive_box or {}
do
  local B = VictoryRoadDeluxe.keshin_passive_box
  local G = @PASSIVE@
  local CARD = @CARD@
  local C = {
    LAYER = @crc:victoryroaddeluxe_keshin_passive_box@,
    ANCHOR = @crc:item01_20_detail_win_attach_locator@,
    TAB_ITEM = @crc:cmn06_20_list_tab_item@,
    LIST = @crc:team05_03_ability_list@,
    OPEN = @crc:CMND_OPEN_LAYER@,                         -- (layer, instance)
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,    -- (parent layer, instance, crc32(piece), on)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                   -- (layer, mesh, on, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
    EFFECT_INFO = @crc:CMND_GET_COMMAND_EFFECT_INFO@,     -- (effect, field[, index]) -> known, value
    SLOTS = @crc:CMND_VICTORYROADDELUXE_TOTEM_SLOTS@,     -- (move) -> one line per reel slot: label, TAB, what it gives
    ATLAS_CARD = VRFW.crc32("#/menu/102_team/team00/team00_30/<LG>/team00_30.g4tx"),
    ATLAS_BUFF = VRFW.crc32("#/menu/200_icon/08_icon_teambuff/<LG>/icon_teambuff.g4tx"),
  }
  -- CMND_GET_SOCCER_SKILL_INFO fields: the move kind, its aura type, its effect row.
  local INFO = { KIND = 9, AURA = 13, EFFECT = 22 }
  -- CMND_GET_COMMAND_EFFECT_INFO fields: the description text, the buff icon type, its kind, the VALUE.
  local EFFECT = { DESC = 1, ICON = 2, KIND = 3, VALUE = 25 }
  local BUFF_BASES = { @crc:passive_teambuff_base01@, @crc:passive_teambuff_base02@ }
  local BUFF_KIND_TEAM = 6                                -- an effect of this kind keeps the first buff base
  local N = {
    PLATE = @crc:_fs_win_base01@, TITLE_ROW = @crc:_pos_page_title01@,
    TITLE = @crc:_text_page_title01@,
    BUFF_BASE = @crc:_passive_teambuff_base01@, BUFF_ICON = @crc:_passive_teambuff_icon_dmy01@,
    BUFF_ICON_SPRITE = @crc:passive_teambuff_icon_dmy01@, BUFF_BASE_SPRITE = @crc:passive_teambuff_base01@,
  }
  -- The card parts the box leaves out: nodes (with what hangs on them), meshes (the element band and the description's
  -- bar too) and texts (the keshin's name too).
  local HIDE_NODES = { @crc:_pos_list01@, @crc:_pos_list02@, @crc:_pos_fsp01@, @crc:_pos_area01@, @crc:_pos_power01@,
    @crc:_pos_page_title02@, @crc:_pos_page04@, @crc:_pos_page_title05@ }
  local HIDE_MESHES = { @crc:_icon_fs_area_dmy01@, @crc:_icon_fs_dmy01@, @crc:_icon_chr_dmy01@, @crc:_gtxt_armed01@,
    @crc:_ai_use01@, @crc:_win_pw_cube01@, @crc:_fs_win_line01_02@, @crc:_fs_base01@,
    @crc:_fs_win_line02@ }
  local HIDE_TEXTS = { @crc:_text_fs01@, @crc:_text_fsp01@, @crc:_text_area01@, @crc:_text_power01@,
    @crc:_text_page_title02@, @crc:_text_page_title04@, @crc:_text_page_title05@, @crc:_text_scr_btn01@ }
  -- the page joints that carry the title, the buff icon and the text columns (all at the plate's origin)
  local SHOW_NODES = { @crc:_pos_page01@, @crc:_pos_page02@, @crc:_pos_page03@, @crc:_pos_page05@ }
  -- every page joint and text node of the card, and the parts of page02 besides its text (a copy shows only its own)
  local ALL_PAGES = { @crc:_pos_page01@, @crc:_pos_page02@, @crc:_pos_page03@, @crc:_pos_page04@, @crc:_pos_page05@ }
  local ALL_TEXTS = { @crc:_text_fs01@, @crc:_text_fsp01@, @crc:_text_area01@, @crc:_text_power01@,
    @crc:_text_page_title01@, @crc:_text_page_title02@, @crc:_text_page_title04@, @crc:_text_page_title05@,
    @crc:_text_scr_btn01@, @crc:_text_flavor01@, @crc:_text_flavor02@, @crc:_text_flavor05@ }
  local PAGE02_PARTS = { @crc:_pos_page_title02@, @crc:_passive_teambuff_base01@, @crc:_passive_teambuff_icon_dmy01@ }
  local SHOW_TEXTS = { @crc:_text_page_title01@ }
  -- the text columns, column 1 first ([passive] text_columns; a kind shows its first `columns`): text node, its page
  -- joint, the text's top left on that joint
  local COLUMNS = {}
  for i, column in ipairs(G.text_columns) do
    COLUMNS[i] = { text = VRFW.crc32(column.text), page = VRFW.crc32(column.page), at = column.at, box = column.box }
  end
  -- A line break in a game text: the escape the text tables carry, or a real one.
  local LINE_BREAKS = { "\\n", "\n" }
  -- one character of a UTF-8 text
  local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
  local AXIS = { X = 0, Y = 1 }
  -- TEMP diagnostics (owner's next log, 2026-12-06): one line per distinct message, at most LOG_LINES a session, so
  -- the totem tab's lines are not crowded out by the keshin tab's.
  local LOG_LINES = 60
  local logs, logger, said = 0, nil, {}

  local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do
      parts[i] = tostring(parts[i])
    end
    local line = table.concat(parts, " ", 1, parts.n)
    if logs >= LOG_LINES or said[line] then
      return
    end
    said[line] = true
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe keshin_passive_box")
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

  -- Field `field` of effect row `effect` (and its value `index`), or nil. Asked with exactly the retail card's arguments:
  -- field 1 without an index (a trailing nil is one more argument for the engine; suspected cause of «keshin: nothing
  -- to show» for every keshin in the 2026-12-06 log).
  local function effect_info(effect, field, index)
    local ok, known, value
    if index == nil then
      ok, known, value = pcall(funcLuaCommand, C.EFFECT_INFO, effect, field)
    else
      ok, known, value = pcall(funcLuaCommand, C.EFFECT_INFO, effect, field, index)
    end
    if ok and known == true then
      return value
    end
    return nil
  end

  --- The box's state on this opening: nil = not built, else { kind = the [passive.kinds] entry laid out, shown = the
  --- box shows, hung = px it hangs under the card }.
  B.state = nil

  -- Puts node `node` of the box at x, y (px of its parent, y up).
  local function place(node, x, y)
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, node, AXIS.X, x)
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, node, AXIS.Y, y)
  end

  -- A set of the crcs in list `list`.
  local function set_of(list)
    local set = {}
    for _, crc in ipairs(list) do
      set[crc] = true
    end
    return set
  end

  --- Opens copy `layer` of the box's card (one instance, hidden) on the cards' anchor at x, y (its px, y up): only the
  --- page joints `pages` and the text nodes `texts` show (crcs), and its plate when `plate` is true.
  function B.open_copy(layer, x, y, pages, texts, plate)
    menu(C.OPEN, layer, 0)
    menu(C.TRACE, C.ANCHOR, 0, layer, true)
    menu(C.POS, layer, x, y, 0, 0)
    local nodes, shown, kept = VRFW.commands.NODE_VISIBLE, set_of(pages), set_of(texts)
    -- pages first: showing a joint shows what hangs on it again
    for _, page in ipairs(ALL_PAGES) do
      menu(nodes, layer, page, shown[page] == true, 0)
    end
    for _, list in ipairs({ HIDE_NODES, PAGE02_PARTS }) do
      for _, node in ipairs(list) do
        menu(nodes, layer, node, false, 0)
      end
    end
    for _, mesh in ipairs(HIDE_MESHES) do
      menu(C.MESH, layer, mesh, false, 0)
    end
    menu(C.MESH, layer, N.PLATE, plate == true, 0)
    for _, text in ipairs(ALL_TEXTS) do
      menu(VRFW.commands.TEXT_VISIBLE, layer, text, kept[text] == true, 0)
    end
    menu(C.VISIBLE, layer, 0, false)
  end

  --- Sets on text node `node` of `layer` the first style of `styles` (retail font_style names) in which `text` is at
  --- most `width` px wide (CMND_GET_MENU_TEXT_RECT_SIZE), else the last; returns that style and the text's width.
  function B.fit_style(layer, node, text, width, styles)
    local style, wide
    for _, name in ipairs(styles) do
      style = name
      menu(VRFW.commands.TEXT_STYLE, layer, 0, node, VRFW.crc32(name))
      wide = tonumber((menu(VRFW.commands.GET_MENU_TEXT_RECT_SIZE, layer, 0, node, text)))
      if wide ~= nil and wide <= width then
        break
      end
    end
    return style, wide
  end

  --- `text` with its line breaks made "\n" and its spaces collapsed, no space at either end.
  function B.plain_text(text)
    for _, mark in ipairs(LINE_BREAKS) do
      text = text:gsub(mark:gsub("%p", "%%%0"), "\n")
    end
    text = text:gsub("[ \t\r]+", " "):gsub(" ?\n ?", "\n"):gsub("\n+", "\n")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
  end

  --- Sets plain text `text` (B.plain_text) on text node `node` of `layer` in at most `spec.lines` lines each under
  --- `spec.width` px: its own lines when they are few enough and each fits, else wrapped by words, in the first style
  --- of `spec.styles` ({ style, line }) where it fits; else in the last style, its lines filled up to the last one,
  --- which takes the rest cut with `spec.ellipsis`. Answers that style entry, the line count and true when it was cut.
  --- Without `spec.styles` the node keeps its own style (answered false); with `spec.send` the lines go to
  --- spec.send(text) instead of CMND_SET_MENU_TEXT_STRING (a command hook passing them on to the game).
  function B.set_lines(layer, node, text, spec)
    local function fits(line)
      return (tonumber((menu(VRFW.commands.GET_MENU_TEXT_RECT_SIZE, layer, 0, node, line))) or 0) < spec.width
    end
    -- the words from word `from` on as lines that fit, at most `max`; the lines and the first word left (nil: none)
    local function fill_lines(words, from, max)
      local lines, i = {}, from
      while i <= #words and #lines < max do
        local line = words[i]
        i = i + 1
        if not fits(line) then
          return lines, i - 1                      -- a word wider than the box: left to the cut
        end
        while i <= #words and fits(line .. " " .. words[i]) do
          line = line .. " " .. words[i]
          i = i + 1
        end
        lines[#lines + 1] = line
      end
      return lines, i <= #words and i or nil
    end
    -- the most characters of `rest` that fit with the ellipsis after them
    local function cut(rest)
      local chars = {}
      for char in rest:gmatch(CHAR) do
        chars[#chars + 1] = char
      end
      local low, high = 0, #chars
      while low < high do
        local mid = math.ceil((low + high) / 2)
        if fits(table.concat(chars, "", 1, mid) .. spec.ellipsis) then
          low = mid
        else
          high = mid - 1
        end
      end
      return (table.concat(chars, "", 1, low):gsub(" $", "")) .. spec.ellipsis
    end
    local words, own = {}, {}
    for word in text:gmatch("%S+") do
      words[#words + 1] = word
    end
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
      own[#own + 1] = line
    end
    local style, lines
    for _, candidate in ipairs(spec.styles or { false }) do
      style = candidate
      if candidate then
        menu(VRFW.commands.TEXT_STYLE, layer, 0, node, VRFW.crc32(candidate.style))
      end
      local fit = #own <= spec.lines
      for _, line in ipairs(own) do
        fit = fit and fits(line)
      end
      if fit then
        lines = own
        break
      end
      local wrapped, left = fill_lines(words, 1, spec.lines)
      if left == nil then
        lines = wrapped
        break
      end
    end
    local cut_off = lines == nil
    if cut_off then
      local left
      lines, left = fill_lines(words, 1, spec.lines - 1)
      if left ~= nil then
        lines[#lines + 1] = cut(table.concat(words, " ", left))
      end
    end
    if spec.send ~= nil then
      spec.send(table.concat(lines, "\n"))
    else
      menu(C.TEXT, layer, node, table.concat(lines, "\n"), 0)
    end
    return style, #lines, cut_off
  end

  -- Opens the box once per opening, hung on the cards' anchor under the card, with the parts it leaves out hidden, the
  -- title row and the buff icon in place; the text columns are laid out per kind (lay_out).
  local function build()
    if B.state ~= nil then
      return B.state
    end
    menu(C.OPEN, C.LAYER, 0)
    menu(C.TRACE, C.ANCHOR, 0, C.LAYER, true)
    menu(C.POS, C.LAYER, 0, -(CARD.size[2] + G.gap) + B.dy, 0, 0)
    -- the pages first, then the parts on them: showing a joint shows what hangs on it again (the technique bar and the
    -- move-kind pill of page01 showed in the box, «AT» and blank squares, when they were hidden before their page)
    local nodes = VRFW.commands.NODE_VISIBLE
    for _, node in ipairs(SHOW_NODES) do
      menu(nodes, C.LAYER, node, true, 0)
    end
    for _, node in ipairs(HIDE_NODES) do
      menu(nodes, C.LAYER, node, false, 0)
    end
    for _, mesh in ipairs(HIDE_MESHES) do
      menu(C.MESH, C.LAYER, mesh, false, 0)
    end
    for _, text in ipairs(HIDE_TEXTS) do
      menu(VRFW.commands.TEXT_VISIBLE, C.LAYER, text, false, 0)
    end
    for _, text in ipairs(SHOW_TEXTS) do
      menu(VRFW.commands.TEXT_VISIBLE, C.LAYER, text, true, 0)
    end
    place(N.TITLE_ROW, G.title[1], G.title[2])
    for node, icon in pairs({ [N.BUFF_BASE] = G.icon_base, [N.BUFF_ICON] = G.icon }) do
      menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, node, icon[2], icon[2])
      menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, node, AXIS.X, icon[1])
    end
    menu(C.VISIBLE, C.LAYER, 0, false)
    B.state = { kind = nil, shown = false, hung = 0, height = 0, plate = nil }
    return B.state
  end

  -- The text columns kind `kind` shows (its `columns`, 1 by default; 0 for the totem, whose cells are layers), at most
  -- the card's text nodes.
  local function columns_of(kind)
    return math.min(kind.columns or 1, #COLUMNS)
  end

  -- Lays the box out for kind `kind` when it shows another kind: its columns' text nodes shown (fill places them), the
  -- other text nodes hidden and their joints back at the origin, unscaled; the buff icon shown or hidden, the title.
  local function lay_out(state, kind)
    if state.kind == kind then
      return
    end
    state.kind = kind
    local shown = columns_of(kind)
    for c, column in ipairs(COLUMNS) do
      local on = c <= shown
      menu(VRFW.commands.TEXT_VISIBLE, C.LAYER, column.text, on, 0)
      if not on then
        menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, column.page, 1, 1)
        place(column.page, 0, 0)
      end
    end
    for _, node in ipairs({ N.BUFF_BASE, N.BUFF_ICON }) do
      menu(VRFW.commands.NODE_VISIBLE, C.LAYER, node, kind.icon == true, 0)
    end
    menu(C.TEXT, C.LAYER, N.TITLE, VRFW.host.text(kind.title), 0)
  end

  -- Shows the box laid out for kind `kind` (nil hides it); while it shows, its gap and plate hang under the card
  -- (VictoryRoadDeluxe.skill_card).
  local function show(kind)
    local state = B.state
    if state == nil then
      return
    end
    local shown = kind ~= nil
    local hung = shown and G.gap + state.height or 0
    if state.shown == shown and state.hung == hung then
      return
    end
    state.shown, state.hung = shown, hung
    VictoryRoadDeluxe.skill_card.set_hung(hung)
    menu(C.VISIBLE, C.LAYER, 0, shown)
    if not shown then
      VictoryRoadDeluxe.totem_cells.hide()
    end
  end

  --- Hides the box (a move without a box, another tab, an empty list, Back).
  function B.hide()
    show(nil)
  end

  --- The px the box and the totem cells hang over their place under the card (0 = under the card; top_card.lua puts
  --- them under the «Supertécnica» box when the card body keeps nothing). Moves them only when it changes.
  B.dy = 0

  function B.shift(dy)
    dy = tonumber(dy) or 0
    if dy == B.dy then
      return
    end
    B.dy = dy
    if B.state ~= nil then
      menu(C.POS, C.LAYER, 0, -(CARD.size[2] + G.gap) + dy, 0, 0)
    end
    local cells = VictoryRoadDeluxe.totem_cells
    if type(cells) == "table" and cells.place ~= nil then
      cells.place()
    end
  end

  -- The text of description id `id` as the retail keshin card reads it: the move text table, else (an empty answer)
  -- the move description table.
  local function description(id)
    local text = funcLuaCommand(VRFW.commands.SKILL_NAME, id)
    if type(text) ~= "string" or text == "" then
      text = funcLuaCommand(VRFW.commands.SKILL_TEXT, id)
    end
    return type(text) == "string" and text or ""
  end

  -- The passive of keshin move `move` as { icon type, effect kind, columns = { description } }, or nil and why not.
  local function passive_of(move)
    local effect = info(move, INFO.EFFECT)
    if type(effect) ~= "number" or effect == 0 then
      return nil, "no effect row (" .. tostring(effect) .. ")"
    end
    local desc_id = effect_info(effect, EFFECT.DESC)
    if type(desc_id) ~= "number" then
      return nil, "effect " .. tostring(effect) .. ": no description id"
    end
    local desc = description(desc_id)
    if desc == "" then
      return nil, "effect " .. tostring(effect) .. ": description " .. tostring(desc_id) .. " empty"
    end
    local value = effect_info(effect, EFFECT.VALUE, 0)
    if value ~= nil then
      desc = funcLuaCommand(VRFW.commands.TEXT_FILL_VALUE, desc, "VALUE", value)
    end
    return { icon = effect_info(effect, EFFECT.ICON), kind = effect_info(effect, EFFECT.KIND, 0),
      columns = { desc } }
  end

  --- The passive of move `move` (its effect row, CMND_GET_SOCCER_SKILL_INFO field 22) as { icon = buff icon type, kind
  --- = effect kind, columns = { description with its VALUE } }, or nil and why not (the move panel's band too).
  B.passive_of = passive_of

  --- Paints on `layer` the buff icon of passive `p` (B.passive_of) and the base its effect kind takes.
  function B.buff_icon(layer, p)
    if p.icon == nil or type(GeTeamBuffIconTextureName) ~= "function" then
      return
    end
    menu(VRFW.commands.SET_SPRITE, layer, C.ATLAS_BUFF, GeTeamBuffIconTextureName(p.icon), N.BUFF_ICON_SPRITE, 0, 0)
    local base = (p.kind ~= nil and p.kind ~= BUFF_KIND_TEAM) and BUFF_BASES[2] or BUFF_BASES[1]
    menu(VRFW.commands.SET_SPRITE, layer, C.ATLAS_CARD, base, N.BUFF_BASE_SPRITE, 0, 0)
  end

  -- The reel slots of totem move `move` as { columns = {}, cells }, slot 1 first: each cell { label, level, terms }
  -- (the reel's label without its level «Tiro +», the level «Nv.2», what it gives «+15 % - ∞»; a miss: its label, no
  -- level and no terms). Nil when the move has no reel.
  local function reel_of(move)
    local answer = VRFW.host.command(C.SLOTS, move)
    if type(answer) ~= "string" or answer == "" then
      return nil, "no reel slots"
    end
    local cells = {}
    for slot in string.gmatch(answer, "[^\n]+") do
      local label, level, terms = string.match(slot, "^([^\t]*)\t?([^\t]*)\t?(.*)$")
      cells[#cells + 1] = { label = label, level = level, terms = terms }
    end
    return { columns = {}, cells = cells }
  end

  -- What a kind's box shows, by its `source`.
  local SOURCES = { passive = passive_of, reel = reel_of }

  -- The [passive.kinds] entry of move `move` and what its box shows, or nil and why not (logged: a keshin whose
  -- passive never showed, build train 27).
  local function content_of(move)
    if info(move, INFO.KIND) ~= G.aura_category then
      return nil, nil, "not an aura"
    end
    local aura = info(move, INFO.AURA)
    if type(aura) ~= "number" then
      return nil, nil, "no aura type"
    end
    for name, kind in pairs(G.kinds) do
      local test = rawget(_ENV, kind.test)
      if type(test) == "function" and test(aura) == true then
        local source = SOURCES[kind.source]
        if source == nil then
          return nil, nil, name .. ": no source " .. tostring(kind.source)
        end
        local p, why = source(move, kind)
        if p == nil then
          return nil, nil, name .. ": " .. tostring(why)
        end
        return kind, p, name
      end
    end
    return nil, nil, "aura type " .. tostring(aura) .. " of no kind"
  end

  -- The lowest point of the totem's cells in the box (layout px, y up): the grid's top down its rows and row gaps.
  local function cells_bottom()
    local cells = G.cells
    local cell = cells.label.line + cells.line_gap + cells.value.line
    return cells.grid[2] - cells.rows * cell - (cells.rows - 1) * cells.row_gap
  end

  -- Sets plain text `text` on column `column` in at most `fit.lines` lines of `fit.width` px (B.set_lines); a text that
  -- does not fit shrinks: the column's page joint scaled down by `fit.scale_step` until it fits, never under
  -- `fit.min_scale` (there cut). Answers the style entry, the line count and the scale.
  local function fit_column(column, text, fit)
    local scale = 1
    while true do
      local spec = { width = fit.width / scale, lines = math.floor(fit.lines / scale + 1e-6), ellipsis = fit.ellipsis,
        styles = fit.styles }
      local style, count, cut = B.set_lines(C.LAYER, column.text, text, spec)
      local next_scale = scale - (fit.scale_step or 1)
      if not cut or fit.min_scale == nil or next_scale < fit.min_scale - 1e-6 then
        if cut then
          log("TEMP passive too long at", style.style, scale, text)
        end
        return style, count, scale
      end
      scale = next_scale
    end
  end

  -- Fills the box of kind `kind` with `p`: each column's text from the kind's `text` place down (fit_column), its page
  -- joint scaled and putting the text's layout box centre on the lines' centre (the engine draws a text centred on
  -- that box); the reel's cells; the buff icon's top on the first column's top. The plate is the kind's `width` wide
  -- and its `height` high, else from its top ([passive] top) to `margin` + `inset` px under the content's lowest point
  -- (the lines, the buff icon, the cells): the margin under the content as wide as the one over the title.
  local function fill(kind, p, state)
    local top, bottom = nil, nil
    for c, text in ipairs(p.columns) do
      local column = COLUMNS[c]
      if column ~= nil and c <= columns_of(kind) then
        local style, count, scale = fit_column(column, B.plain_text(text), kind.fit)
        local lines = count * style.line * scale
        local middle = kind.text[2] - lines / 2
        local x = kind.text[1] + (c - 1) * (kind.column_step or 0)
        menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, column.page, scale, scale)
        place(column.page, x - scale * column.at[1], middle - scale * (column.at[2] - column.box[2] / 2))
        top = top or kind.text[2]
        local low = kind.text[2] - lines
        bottom = bottom == nil and low or math.min(bottom, low)
      end
    end
    local side = math.max(G.icon[2], G.icon_base[2])
    if kind.icon == true and top ~= nil then
      bottom = math.min(bottom, top - side)
    end
    if p.cells ~= nil then
      bottom = bottom == nil and cells_bottom() or math.min(bottom, cells_bottom())
    end
    local height = kind.height
    if height == nil and bottom ~= nil then
      height = G.top - bottom + G.margin + G.inset
    end
    if height == nil then
      log("box of", kind.title, "shows no content: plate not sized")
    elseif state.height ~= height or state.plate ~= kind then
      state.height, state.plate = height, kind
      menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, N.PLATE, kind.width, height)
    end
    if p.cells ~= nil then
      VictoryRoadDeluxe.totem_cells.show(p.cells)
    else
      VictoryRoadDeluxe.totem_cells.hide()
    end
    if kind.icon ~= true or top == nil then
      return
    end
    for node, icon in pairs({ [N.BUFF_BASE] = G.icon_base, [N.BUFF_ICON] = G.icon }) do
      menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, node, AXIS.Y, top - (side - icon[2]) / 2)
    end
    B.buff_icon(C.LAYER, p)
  end

  --- The card shows move `move`: the box shows what its kind shows, or goes.
  function B.focus(move)
    local kind, p, why = nil, nil, "no move or a create entry"
    if type(move) == "number" and move ~= 0 and not VictoryRoadDeluxe.skill_card.retail(move) then
      kind, p, why = content_of(move)
    end
    if why ~= "not an aura" then
      log("move", move, why)
    end
    if kind == nil then
      return B.hide()
    end
    lay_out(build(), kind)
    fill(kind, p, B.state)
    show(kind)
  end

  local function guarded(why, f, ...)
    local ok, err = pcall(f, ...)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  -- a new opening builds its layers again: the box is built again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      B.state, B.dy = nil, 0
      return game_init(...)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      local r = table.pack(game_detail(move, ...))
      guarded("card fill", B.focus, move)
      return table.unpack(r, 1, r.n)
    end
  end)

  -- another tab or filter: a list with rows fills the card again (and so shows or hides the box); an empty one fills
  -- no card, so the box goes
  local function hide_when_empty()
    local rows = menu(VRFW.commands.LIST_COUNT, C.LIST)
    if type(rows) ~= "number" or rows <= 0 then
      B.hide()
    end
  end

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(layer, ...)
      local r = table.pack(game_focus(layer, ...))
      if layer == C.TAB_ITEM then
        guarded("tab focus", hide_when_empty)
      end
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnAfterReceiveFilterParam", function(game_filter)
    return function(...)
      local r = table.pack(game_filter(...))
      guarded("filter", hide_when_empty)
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("OnBack", function(game_back)
    return function(...)
      guarded("back", B.hide)
      return game_back(...)
    end
  end)
end
