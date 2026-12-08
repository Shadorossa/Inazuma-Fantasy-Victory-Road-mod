-- ability_list_menu: the stack under the floating name band of the «Habilidades» aura tabs (owner 2026-12-06),
-- [card.top]: one layer (victoryroaddeluxe_skill_top_card, Keshin/Menus/passive_box.toml, a copy of the passive box's
-- card, B.open_copy) holding, `gap` px apart:
-- * the description (keshin and totem, [card.top.description]; owner: «sin el fondo negro ese», «La
--   descripción puede ocupar 2 líneas, y debe estar pegada a la tarjeta de arriba»): the move's description
--   (CMND_GET_SOCCER_SKILL_INFO field 5, the text the retail card shows on its third page) in at most `lines`
--   centred lines under the band, centred on it as before the compact panel (owner 2026-12-07: the top card keeps
--   its size), with no plate, right under the band (`gap`), fitted by VictoryRoadDeluxe.keshin_passive_box.set_lines (TEMP log of each text cut with the ellipsis, for the
--   owner to shorten). The text node keeps its layout box (team00_30 `_text_flavor02`) and draws on it centred
--   whatever NODE_SIZE says, so its page joint puts the box's centre on the lines' centre;
-- * `gap` px under it, the «Supertécnica» box (owner: «las supertécnicas tienen que verse como en el miximax ... que sea genérica la
--   visualización»): the same box for every [card.single_page] kind, the top card's plate cut around the focused
--   card's technique page: its title row and «Hiperenergía» tag drawn smaller ([card.technique] scale, the tag
--   `power_drop` px down, its right end at `right`), each technique bar smaller still ([card.technique.bars] scale),
--   its plate as wide as the box's content (compact panel, owner 2026-12-06). A kind with `moves` (mode change: the
--   change partner's moves, CMND_VICTORYROADDELUXE_CHANGE_PARTNER_MOVES) shows one technique bar per move, 1 to
--   [card.technique.bars] max, the first on the card's own page, the others on bar layers of their own, each filled
--   as the retail UpdateChangeSkillPage fills the card's bar (element plate, name, power, kind icon); no move, no box.
--   A kind whose card body keeps nothing
--   (keshin, totem: `body` = false) has its body plate hidden, and the box under the card (passive_box.lua) hangs
--   under this box instead (B.shift).
-- It shows only while the band floats (VictoryRoadDeluxe.skill_card: lift > 0) and follows it (skill_card.follow); the
-- moved joints go back to the body's place when it hides. Event-driven: the card fill, the band's moves, Back. No
-- engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_top_card = VictoryRoadDeluxe.skill_top_card or {}
do
  local T = VictoryRoadDeluxe.skill_top_card
  local CARD = @CARD@
  local G, TECH = CARD.top, CARD.technique
  local DESC = G.description
  local C = {
    LAYER = VRFW.crc32(G.layer),
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    POS = @crc:CMND_SET_LAYER_LOCAL_POS@,                 -- (layer, x, y, z, instance)
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                   -- (layer, mesh, on, instance)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
    SKILL_INFO = @crc:CMND_GET_SOCCER_SKILL_INFO@,        -- (move, field) -> known, value
  }
  -- CMND_GET_SOCCER_SKILL_INFO field: the move's description text id.
  local INFO = { DESC = 5 }
  local TEXT = { text = VRFW.crc32(DESC.text), page = VRFW.crc32(DESC.page), at = DESC.at, box = DESC.box }
  -- the technique page's joints on a card: the page, its bar, the «Hiperenergía» tag
  local PAGE, BAR, POWER = VRFW.crc32(TECH.page), VRFW.crc32(TECH.bar), VRFW.crc32(TECH.power)
  local PLATE = @crc:_fs_win_base01@
  local AXIS = { X = 0, Y = 1 }
  -- the plate's layout top (layer px, y up): the card plate's top left is (-size / 2, size / 2)
  local PLATE_TOP = CARD.size[2] / 2
  -- the technique bars ([card.technique.bars]): the bar layers after the first, the fill's parts
  local BARS = TECH.bars
  -- The compact box's geometry (owner 2026-12-06, compact panel), card px (y up) unless said: the title row and the
  -- tag at `scale` (p), each bar at `bars.scale` (b) from content x `left` to `right`, one bar under the title and each
  -- next one `bars.gap` px under the one before. Page joint x: its title line at `left`; tag joint x: its right end at
  -- `right`; bar joint (page px): scale b / p, its plate's left at `left`, its top `bars.gap` px under the title row;
  -- the plate as wide as the content (bar px), its right parts that many bar px further right.
  local GEO = {}
  do
    local p, b, box = TECH.scale, BARS.scale, BARS.plate_box
    GEO.page_x = TECH.left - p * TECH.title_line
    GEO.power_x = TECH.right - p * TECH.power_right
    GEO.bar_scale = b / p
    GEO.bar_x = (TECH.left - GEO.page_x) / p - GEO.bar_scale * box[1]
    GEO.bar_y = TECH.top - TECH.title_height - BARS.gap / p - GEO.bar_scale * box[2]
    GEO.plate_width = (TECH.right - TECH.left) / b
    GEO.right_shift = GEO.plate_width - box[3]
    GEO.step = b * box[4] + BARS.gap
  end
  local BAR_PLATE = VRFW.crc32(BARS.plate_node)
  local BAR_RIGHT = {}
  for i, part in ipairs(BARS.right_parts) do
    BAR_RIGHT[i] = { VRFW.crc32(part[1]), part[2] }
  end
  local BAR_LAYERS = {}
  for i, name in ipairs(BARS.layers) do
    BAR_LAYERS[i] = VRFW.crc32(name)
  end
  local FILL = {
    ATLAS = VRFW.crc32(BARS.atlas), PLATE = VRFW.crc32(BARS.plate), NAME = VRFW.crc32(BARS.name),
    ICON_ATLAS = VRFW.crc32(BARS.icon_atlas), ICON = VRFW.crc32(BARS.icon), LABEL = VRFW.crc32(BARS.label),
    TITLE = VRFW.crc32(TECH.texts[2]), TITLE_ROW = @crc:_pos_page_title01@,
    SPRITE = 558735651,                                   -- (layer, atlas, sprite, slot sprite, instance, 0)
    PRIM = @crc:CMND_SEARCH_PRIM_INDEX@,                  -- (layer, instance, number) -> its primitive index
    NUMBER = 3609943765,                                  -- (layer, instance, primitive, value): a number's value
    NUMBER_VISIBLE = 1233047821,                          -- (layer, instance, number, on)
    NAME_TEXT = 720417636,                                -- (technique name id) -> its text
    PARTNER_MOVES = @crc:CMND_VICTORYROADDELUXE_CHANGE_PARTNER_MOVES@,  -- (character) -> n, move1..moveN
  }
  -- CMND_GET_SOCCER_SKILL_INFO fields of a technique: its name, its power, its element, its kind (1..4).
  local MOVE = { NAME = 4, POWER = 6, ELEMENT = 7, KIND = 9, CHARA = 17 }

  -- The box's plate height holding `n` technique bars: the title row, the bars a step each, `pad` over and under.
  local function box_height(n)
    return 2 * G.pad[2] + TECH.scale * TECH.title_height + n * GEO.step
  end
  -- TEMP diagnostics (owner's next log, 2026-12-06): one line per distinct message, at most LOG_LINES a session.
  local LOG_LINES = 150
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
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe skill_top_card")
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

  --- The stack's state on this opening: nil = not built, else { kind = the focused [card.single_page] kind or nil,
  --- move, text = its description ("" = none), key = what was laid out last, card = the card whose joints are moved }.
  T.state = nil

  -- Opens the top card once per opening: its plate and the description's text node only.
  local function build()
    if T.state ~= nil then
      return T.state
    end
    VictoryRoadDeluxe.keshin_passive_box.open_copy(C.LAYER, 0, 0, { TEXT.page }, { TEXT.text }, true)
    T.state = { kind = nil, move = 0, text = "", key = nil, card = nil, moves = nil, bars = 0, built = false }
    return T.state
  end

  -- True when aura move `move` passes one of the retail tests named in `tests`.
  local function passes(tests, move)
    local aura = info(move, 13)
    for _, name in ipairs(tests) do
      local test = rawget(_ENV, name)
      if type(test) == "function" and test(aura) == true then
        return true
      end
    end
    return false
  end

  -- The description of move `move`, its own line breaks made "\n" ("" = none or not a description kind).
  local function description_of(move)
    if not passes(DESC.tests, move) then
      return ""
    end
    local id = info(move, INFO.DESC)
    local text = type(id) == "number" and funcLuaCommand(VRFW.commands.SKILL_TEXT, id) or nil
    if type(text) ~= "string" then
      return ""
    end
    return VictoryRoadDeluxe.keshin_passive_box.plain_text(text)
  end

  -- Sets the description (VictoryRoadDeluxe.keshin_passive_box.set_lines, [card.top.description]); a text cut with the
  -- ellipsis is logged (TEMP, for the owner to shorten). Answers its line height and line count.
  local function set_description(move, text)
    local style, count, cut = VictoryRoadDeluxe.keshin_passive_box.set_lines(C.LAYER, TEXT.text, text, DESC)
    if cut then
      log("TEMP description too long at", style.style, "move", string.format("%08X", VRFW.ids.unsigned(move)), text)
    end
    return style.line, count
  end

  -- Shapes the technique bar of `layer`: compact in the box (`on`: its joint at GEO's place and scale, its plate as
  -- wide as the content, its right parts with it), else the retail bar.
  local function shape_bar(layer, on)
    local box = BARS.plate_box
    menu(VRFW.commands.NODE_POSITION, layer, 0, BAR, AXIS.X, on and GEO.bar_x or 0)
    menu(VRFW.commands.NODE_POSITION, layer, 0, BAR, AXIS.Y, on and GEO.bar_y or 0)
    menu(VRFW.commands.NODE_SIZE, layer, 0, BAR, on and GEO.bar_scale or 1, on and GEO.bar_scale or 1)
    menu(VRFW.commands.NODE_SIZE, layer, 0, BAR_PLATE, on and GEO.plate_width or box[3], box[4])
    for _, part in ipairs(BAR_RIGHT) do
      menu(VRFW.commands.NODE_POSITION, layer, 0, part[1], AXIS.X, part[2] + (on and GEO.right_shift or 0))
    end
  end

  -- Puts card `card`'s technique page and «Hiperenergía» tag in the box (`y` = the page joint's y, root joint px,
  -- which go up with the band), or back at the body's place (`y` nil: x 0, y -lift, full size, the retail bar) with
  -- the body plate shown.
  local function place_page(card, lift, y)
    local on = y ~= nil
    local scale = on and TECH.scale or 1
    y = on and y or -lift
    -- body joints of a banner card sit `back` px right of their card px (the band keeps its place: skill_card)
    local back = VictoryRoadDeluxe.skill_card.band_back(lift)
    menu(VRFW.commands.NODE_POSITION, card, 0, PAGE, AXIS.X, (on and GEO.page_x or 0) + back)
    menu(VRFW.commands.NODE_POSITION, card, 0, POWER, AXIS.X, (on and GEO.power_x or 0) + back)
    for _, node in ipairs({ PAGE, POWER }) do
      menu(VRFW.commands.NODE_SIZE, card, 0, node, scale, scale)
    end
    menu(VRFW.commands.NODE_POSITION, card, 0, PAGE, AXIS.Y, y)
    -- the tag's row sits above the title row on the card: in the box it goes down onto the title row
    menu(VRFW.commands.NODE_POSITION, card, 0, POWER, AXIS.Y, on and y - scale * TECH.power_drop or y)
    shape_bar(card, on)
  end


  -- Opens the bar layers once per opening: copies of the box's card showing only the technique bar of its page.
  local function build_bars(state)
    if state.built then
      return
    end
    state.built = true
    for _, layer in ipairs(BAR_LAYERS) do
      VictoryRoadDeluxe.keshin_passive_box.open_copy(layer, 0, 0, { PAGE }, { FILL.NAME }, false)
      menu(VRFW.commands.NODE_VISIBLE, layer, BAR, true, 0)
      VictoryRoadDeluxe.skill_card.hide_placeholders(layer)
      menu(VRFW.commands.NODE_VISIBLE, layer, FILL.TITLE_ROW, false, 0)
      menu(VRFW.commands.TEXT_VISIBLE, layer, FILL.TITLE, false, 0)
    end
  end

  -- Fills the technique bar on layer `layer` with technique `move`, as the retail UpdateChangeSkillPage fills the
  -- card's: the element's plate, the name, the power number, the kind's icon and its AT / DF label.
  local function fill_bar(layer, move)
    local element = tonumber(info(move, MOVE.ELEMENT)) or 0
    local plate = BARS.elements[element]
    if plate ~= nil then
      menu(FILL.SPRITE, layer, FILL.ATLAS, VRFW.crc32(plate), FILL.PLATE, 0, 0)
    end
    local name = info(move, MOVE.NAME)
    if name ~= nil then
      menu(C.TEXT, layer, FILL.NAME, funcLuaCommand(FILL.NAME_TEXT, name), 0)
    end
    menu(VRFW.commands.TEXT_VISIBLE, layer, FILL.NAME, true, 0)
    local power = info(move, MOVE.POWER)
    if power ~= nil then
      local prim = menu(FILL.PRIM, layer, 0, BARS.power_num)
      menu(FILL.NUMBER, layer, 0, prim, power)
    end
    menu(FILL.NUMBER_VISIBLE, layer, 0, BARS.power_num, power ~= nil)
    local kind = tonumber(info(move, MOVE.KIND)) or 0
    if BARS.icons[kind] ~= nil then
      menu(FILL.SPRITE, layer, FILL.ICON_ATLAS, VRFW.crc32(BARS.icons[kind]), FILL.ICON, 0, 0)
      menu(FILL.SPRITE, layer, FILL.ATLAS, VRFW.crc32(BARS.labels[kind]), FILL.LABEL, 0, 0)
    end
  end

  -- The moves kind `kind` shows bars for (its `moves` source) of aura move `move`, or nil (the card's own technique).
  local function moves_of(kind, move)
    if kind.moves ~= "change_partner" then
      return nil
    end
    local answer = table.pack(VRFW.host.command(FILL.PARTNER_MOVES, info(move, MOVE.CHARA) or 0))
    local moves = {}
    for i = 2, math.min(answer.n, (tonumber(answer[1]) or 0) + 1) do
      if type(answer[i]) == "number" and answer[i] ~= 0 and #moves < BARS.max then
        moves[#moves + 1] = answer[i]
      end
    end
    log("partner moves", string.format("%08X", VRFW.ids.unsigned(move)), #moves)
    return moves
  end

  -- Shows `n` technique bars: bar layers 2..n at the card page's place `y` (root joint px), a step under each other.
  local function place_bars(n, lift, y)
    for i, layer in ipairs(BAR_LAYERS) do
      local on = i + 1 <= n
      if on then
        menu(C.POS, layer, 0, lift, 0, 0)
        menu(VRFW.commands.NODE_POSITION, layer, 0, PAGE, AXIS.X, GEO.page_x)
        menu(VRFW.commands.NODE_POSITION, layer, 0, PAGE, AXIS.Y, y - i * GEO.step)
        menu(VRFW.commands.NODE_SIZE, layer, 0, PAGE, TECH.scale, TECH.scale)
        shape_bar(layer, true)
      end
      menu(C.VISIBLE, layer, 0, on)
    end
  end

  -- Puts the moved card's joints back (`lift` = the band's lift now).
  local function release(state, lift)
    if state.built then
      place_bars(0, lift, 0)
    end
    if state.card ~= nil then
      place_page(state.card, lift, nil)
      menu(C.MESH, state.card, PLATE, true, 0)
      state.card = nil
    end
  end

  -- Lays the stack out for band lift `lift`: hidden on the retail card or without a kind, else the description line
  -- and the box from `gap` px under the band's lowest part, and what hangs under the card moved under the box when the
  -- card body keeps nothing.
  local function lay_out(lift)
    local state = T.state
    if state == nil then
      return
    end
    local kind = lift ~= 0 and state.kind or nil
    local key = kind ~= nil and (kind.layer .. "|" .. state.move .. "|" .. lift) or "hidden"
    if key == state.key then
      return
    end
    state.key = key
    if kind == nil then
      release(state, lift)
      VictoryRoadDeluxe.keshin_passive_box.shift(0)
      menu(C.VISIBLE, C.LAYER, 0, false)
      return
    end
    if state.card ~= kind.layer then
      release(state, lift)
      state.card = kind.layer
    end
    -- layer px (y up): the layer moves its plate's layout top (PLATE_TOP) to the stack's top under the band: the
    -- description `gap` px under it, else the box `gap` px under it
    local shown = state.text ~= ""
    local lead = shown and DESC.gap or G.gap
    local top = lift + G.banner_bottom - lead
    menu(C.POS, C.LAYER, 0, top - PLATE_TOP, 0, 0)
    -- the description: its layout box centred on the band (the retail card's centre, `back` px left of the panel's
    -- anchor), its box's centre on the lines' centre
    local used = 0
    menu(VRFW.commands.TEXT_VISIBLE, C.LAYER, TEXT.text, shown, 0)
    if shown then
      local line, count = set_description(state.move, state.text)
      local height = line * count
      local back = VictoryRoadDeluxe.skill_card.band_back(lift)
      menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, TEXT.page, AXIS.X, -back - TEXT.box[1] / 2 - TEXT.at[1])
      menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, TEXT.page, AXIS.Y,
        PLATE_TOP - height / 2 - (TEXT.at[2] - TEXT.box[2] / 2))
      used = height + G.gap
    end
    -- the box: the plate from under the line, the page's title `pad` px under its top (band px: the card's root joint
    -- carries the band's lift), as many bars as moves (1: the card's own technique), as many as fit above [card]
    -- bottom (band px r is screen y banner top + band top - r)
    local box_top = G.banner_bottom - lead - used
    local n = state.moves ~= nil and #state.moves or 1
    local reach = CARD.banner.top + CARD.banner.band_top - CARD.bottom
    while n > 1 and box_top - box_height(n) < reach do
      log("TEMP bars cut to", n - 1, "of", #state.moves)
      n = n - 1
    end
    state.bars = n
    local height = n > 0 and box_height(n) or 0
    menu(VRFW.commands.NODE_POSITION, C.LAYER, 0, PLATE, AXIS.Y, PLATE_TOP - used)
    menu(VRFW.commands.NODE_SIZE, C.LAYER, 0, PLATE, G.width, height)
    menu(C.MESH, C.LAYER, PLATE, n > 0, 0)
    local page_y = box_top - G.pad[2] - TECH.scale * TECH.top
    place_page(kind.layer, lift, page_y)
    VictoryRoadDeluxe.skill_card.show_technique(kind.layer, n > 0)
    menu(C.MESH, kind.layer, PLATE, kind.body, 0)
    -- the kind's own title: a card two kinds share (miximax, mode change) keeps no other kind's title
    if kind.title ~= nil and n > 0 then
      menu(C.TEXT, kind.layer, FILL.TITLE, VRFW.host.text(kind.title), 0)
    end
    if state.moves ~= nil and n > 0 then
      fill_bar(kind.layer, state.moves[1])
      build_bars(state)
      for i = 2, n do
        fill_bar(BAR_LAYERS[i - 1], state.moves[i])
      end
    end
    if state.built then
      place_bars(state.moves ~= nil and n or 0, lift, page_y)
    end
    -- what hangs under the card: under the box when the card body keeps nothing (card px: the box's bottom plus the
    -- band's lift, measured from where it hangs, the card plate's bottom)
    local shift = 0
    if not kind.body then
      shift = lift + box_top - height + CARD.size[2] / 2
    end
    VictoryRoadDeluxe.keshin_passive_box.shift(shift)
    menu(C.VISIBLE, C.LAYER, 0, true)
    log("placed", kind.layer, "line", used, "box top", box_top, "bars", n, "height", height, "shift", shift)
  end

  --- The card shows move `move`: the stack shows its kind's box and description, or nothing.
  function T.focus(move)
    local kind = VictoryRoadDeluxe.skill_card.kind(move)
    if kind == nil and T.state == nil then
      return
    end
    local state = build()
    state.kind, state.move = kind, kind ~= nil and move or 0
    state.text = kind ~= nil and description_of(move) or ""
    state.moves = kind ~= nil and moves_of(kind, move) or nil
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

  -- a new opening builds its layers again: the top card is built again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      T.state = nil
      return game_init(...)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(move, ...)
      local r = table.pack(game_detail(move, ...))
      guarded("card fill", T.focus, move)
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
