-- The data row of the skill board's move detail (the move panel, or the retail move window without it: the screen's
-- detail_layer), owner 2026-12-18 (approved sketch F:/IEVR/Temp/r047/boceto_fila_tecnica.svg, «Después»): on the line of
-- the retail window's «IA activada» tag and the learn level tab («Lv. 13»), right of them and as high as the tag, four
-- cells of one width, always in this order and always shown:
--   * recast: the game's clock glyph and the move's recast at this player's grade («● 90 s»,
--     CMND_VICTORYROADDELUXE_MOVE_VALUES(move, chara)), the seconds in the «TENSIÓN» label's orange (255 135 0);
--   * difficulty: «Dif. 170» (VRFW.technique_looks.difficulty_text) in the same orange;
--   * barrier damage: a shot's damage to the keeper's barrier at its first grade («✸ 242»,
--     VRFW.technique_looks.barrier / barrier_look, [config.barrier_badge] of VRFW's options, so every screen draws it
--     alike; this screen's cards keep the game's pill: barrier_drawn_here);
--   * level: the use bar of the move's uses towards its next level («N1 12 ━━━━ 30 N2», the grade marks at its ends,
--     the grades and colours of the level runtime, Features/TechniqueRules/Scripts/hissatsu_levels.lua), or in its
--     place the max badge (IE3's orange «Cap. MÁX», Features/SkillBoard/Images/hissatsu_max_icon) when uses raise the
--     move no further; it gets smaller as a whole to fit its cell.
-- A move without one of them shows «—» in that cell (text VictoryRoadDeluxe.MoveValueNone), never an empty or moved
-- cell. The cells have no plate of their own: they sit straight on the card's dark panel (owner 2026-12-20: the plates
-- showed the gauge's cyan fill, «quita esos fondos azules»), the orange figures and the level bar on it.
-- The cells' place comes from the «IA activada» tag of the retail move window (its top-left, its height), so the row is
-- the same on every move, locked or not; the window unit from that window's tension row. No captions over the cells
-- (the sketch's «RECARGA»…: at the cells' height they would be too small to read, and the longer languages do not fit).
-- The layers are victoryroaddeluxe_skill_board_use_bar (bar segments and the max badge) and
-- victoryroaddeluxe_skill_board_use_label (texts) of Features/SkillBoard/Menus/menu.toml; the texts are
-- Features/SkillBoard/Texts/hissatsu_levels.toml. The layers open and close with the screen (default group flags) and
-- stay hidden until a move detail shows them (VRFW.paint.hidden / show, docs/framework/paint.md §5). Drawn on the
-- screen's move detail event and on the layers' setup, never per frame.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.skill_board_use_bar = VictoryRoadDeluxe.skill_board_use_bar or {}
do
  local UseBar = VictoryRoadDeluxe.skill_board_use_bar
  local STEM = VRFW.host.script()   -- the skill board screen (the script of this folder's lua_patch.toml record)
  local OWNER = "VictoryRoadDeluxe.skill_board_use_bar"
  local crc = VRFW.crc32
  local menu, command = VRFW.host.menu_command, VRFW.host.command
  local COMMAND = {
    USES = VRFW.commands.VICTORYROADDELUXE_HISSATSU_USES,               -- (chara, move) -> uses, grade, uses of the next grade (0 = none)
    VALUES = VRFW.commands.VICTORYROADDELUXE_MOVE_VALUES,               -- (move, chara) -> recast in seconds at his grade, 0 = none
    GRADE_COLOR = VRFW.commands.VICTORYROADDELUXE_HISSATSU_GRADE_COLOR, -- (grade) -> r, g, b 0..255
    MOVE_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,                    -- (move, field) -> known, value
    EXIST = VRFW.commands.IS_EXIST_LAYER,
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,
    MESH_POSITION = VRFW.commands.GET_MESH_GLOBAL_POSITION,             -- (layer, instance, node) -> x, y in screen px, y up
    POSITION = VRFW.commands.SET_LAYER_LOCAL_POS,
    SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE,
    GET_PRIORITY = VRFW.commands.GET_DRAW_PRIORITY,
    SET_PRIORITY = VRFW.commands.SET_DRAW_PRIORITY,
    PRIM_INDEX = VRFW.commands.SEARCH_PRIM_INDEX,
    PRIM_COLOR = VRFW.commands.SET_PRIM_COLOR,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    NODE_POSITION = VRFW.commands.NODE_POSITION,
    NODE_SIZE = VRFW.commands.NODE_SIZE,
    GROUP_RATE = VRFW.commands.GROUP_RATE,
    GROUP_RESET = VRFW.commands.GROUP_RESET,                            -- (layer, rate, group index, instance): binds a rate
    GROUP_INDEX = VRFW.commands.GET_GROUP_INDEX,                        -- (layer, instance, group) -> group index
    PRIM_VALUE = VRFW.commands.PRIM_VALUE,
    PRIM_VISIBLE = VRFW.commands.PRIM_VISIBLE,
    SPRITE = VRFW.commands.SET_SPRITE,
  }
  local MOVE_INFO_GROWTH = 16
  local AXIS_X, AXIS_Y = 0, 1
  local COLOR_MAX = 255

  -- The retail move window (layout victoryroaddeluxe_skill_board_move_detail): its tension row gives the window unit
  -- (SPAN: _pos_tension01 to _num_tension01, in its units), its «IA activada» tag (a top-left anchored quad, WIDTH x
  -- HEIGHT units) the row's line.
  local WINDOW = {LAYER = crc("team02_02_skill_detail_info"), TENSION = crc("_pos_tension01"),
    TENSION_NUMBER = crc("_num_tension01"), SPAN = 231, TAG = crc("_ai_use01"), TAG_HEIGHT = 36}
  -- The four cells, in window units from the tag's left: the first starts at LEFT (right of the tag and the learn level
  -- tab), the last ends at RIGHT (the move panel band's right end); GAP between cells, PAD inside them.
  local CELLS = {LEFT = 410, RIGHT = 888, GAP = 8, PAD = 8, COUNT = 4}
  CELLS.WIDTH = (CELLS.RIGHT - CELLS.LEFT - CELLS.GAP * (CELLS.COUNT - 1)) / CELLS.COUNT
  local CELL_RECAST, CELL_DIFFICULTY, CELL_BARRIER, CELL_LEVEL = 0, 1, 2, 3
  local NONE = crc("VictoryRoadDeluxe.MoveValueNone")
  local NONE_COLOUR = 0x9A9A9A

  -- The screen's layers of the bar: the retail training gauge, stacked for the colour fade, and three text labels.
  local L_BAR, L_LABEL = crc("victoryroaddeluxe_skill_board_use_bar"), crc("victoryroaddeluxe_skill_board_use_label")
  local SEGMENTS = 8
  local LABEL_GRADE_NOW, LABEL_GRADE_NEXT, LABEL_CLOCK, LABEL_RECAST, LABEL_BARRIER_ICON, LABEL_BARRIER = 0, 1, 2, 3, 4, 5
  local LABEL_DIFFICULTY = 6
  -- The label that writes «—» in each cell (the cell's own value label: a cell shows one or the other).
  local LABEL_NONE = {[CELL_RECAST] = LABEL_RECAST, [CELL_DIFFICULTY] = LABEL_DIFFICULTY, [CELL_BARRIER] = LABEL_BARRIER,
    [CELL_LEVEL] = LABEL_GRADE_NOW}
  -- The max badge: the gauge instance after the segments, its fill drawn as the badge sprite of the language atlas, as
  -- wide as the bar and as high as the badge's 80 x 12 picture keeps it.
  local BADGE = {INSTANCE = SEGMENTS, SPRITE = crc("victoryroaddeluxe_hissatsu_max"),
    ATLAS = crc("#/menu/00_soccer/soccer11/victoryroaddeluxe_hissatsu_max/<LG>/victoryroaddeluxe_hissatsu_max.g4tx"),
    ASPECT = 80 / 12}
  local INSTANCES = {[L_BAR] = SEGMENTS + 1, [L_LABEL] = 7}
  -- The recast: the clock glyph, the seconds' text ({1} = the seconds), their colour (0xRRGGBB, the «TENSIÓN» label's
  -- orange, also the difficulty's) and the gap (window units) between glyph and seconds.
  local RECAST = {ICON = "[$gaiji_vroad_time02]", UNIT = crc("VictoryRoadDeluxe.MoveCooldownSeconds"), COLOUR = 0xFF8700,
    ICON_GAP = 6}
  -- The retail training gauge (team13_16_beans_gauge): its nodes, its number primitives and its own sizes.
  local GAUGE = {
    BAR_NODE = crc("_pos_bar01"), FILL = crc("_beans_bar01"), TRACK = crc("_beans_bar_base01"),
    RATE = crc("gauge01"), RATE_RED = crc("gauge01_red"), GROUP = crc("bar"),
    VALUE_NODE = crc("_pos_num_param01"), MAX_NODE = crc("_pos_num_param02"),
    HIDDEN = {crc("_beans_param_base01"), crc("_icon_parameter_dmy01"), crc("_beans_bar_slash01")},
    NUMBER_VALUE = 3484572139, NUMBER_VALUE_UP = 1455097937, NUMBER_MAX = 1533119290,
    ATLAS = crc("#/menu/102_team/team13/team13_16/team13_16.g4tx"), FILL_SPRITE = crc("mask0_tx"),
    BAR_X = -64, BAR_TOP = -13, BAR_WIDTH = 176, BAR_HEIGHT = 16, VALUE_HEIGHT = 36, MAX_HEIGHT = 30,
  }
  -- The shared text label (vrfw_mp_label): its text node, its plates and its own sizes.
  local LABEL = {NODE = crc("_text_cmd_back01"), PLATES = {crc("_cmd_back_base01"), crc("_cmd_back_base01_add")},
    LEFT = -384, MIDDLE_Y = 144, SCALE = 0.6, UNIT_PX = 20}
  -- The level cell's bar at full size, in the window's units: the bar, the numbers at its ends, the grade marks beyond.
  -- NUMBER_WIDTH holds three digits of DIGIT_WIDTH each (a «2» measured 16.4 units wide on the owner's 2026-12-08 shot).
  local ROW = {BAR_WIDTH = 80, BAR_HEIGHT = 20, GAP = 10, NUMBER_WIDTH = 48, NUMBER_DIGITS = 3, DIGIT_HEIGHT = 24}
  ROW.DIGIT_WIDTH = ROW.NUMBER_WIDTH / ROW.NUMBER_DIGITS
  local WHITE = {1, 1, 1}

  local function exists(layer)
    return menu(COMMAND.EXIST, layer) == true
  end

  -- Whether every instance of the bar's layers has been set up by the screen.
  local function all_ready()
    for layer, count in pairs(INSTANCES) do
      if not exists(layer) then
        return false
      end
      for instance = 0, count - 1 do
        if not VRFW.paint.ready(layer, instance) then
          return false
        end
      end
    end
    return true
  end

  -- Hides every instance of the bar's layers.
  local function hide_all()
    for layer, count in pairs(INSTANCES) do
      for instance = 0, count - 1 do
        VRFW.paint.show(layer, instance, false)
      end
    end
  end

  --- Hides the bar and its labels; no move is wanted on it any more.
  function UseBar.hide()
    UseBar.want = nil
    hide_all()
  end

  --- The uses, the grade and the uses of the next grade (0 at the last one) of the move, or nil for a move with no levels.
  function UseBar.progress(chara, move)
    if (chara or 0) == 0 or (move or 0) == 0 then
      return nil
    end
    local uses, grade, next_at = command(COMMAND.USES, chara, move)
    uses, grade, next_at = tonumber(uses), tonumber(grade), tonumber(next_at)
    if uses == nil or grade == nil or next_at == nil or uses < 0 or grade < 0 then
      return nil
    end
    if next_at <= 0 and grade == 0 then
      return nil
    end
    return uses, grade, next_at
  end

  -- The colour of a grade as 0..1 parts; white when the settings declare none.
  local function grade_color(grade)
    local r, g, b = command(COMMAND.GRADE_COLOR, grade)
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
      return WHITE
    end
    return {r / COLOR_MAX, g / COLOR_MAX, b / COLOR_MAX}
  end

  -- The grade's mark as the move lists draw it (the game's evolution mark of the move's growth type), "" at the base grade.
  local function grade_mark(move, grade)
    if grade <= 0 or type(AppendEvoCodeToSkillName) ~= "function" then
      return ""
    end
    local known, growth = command(COMMAND.MOVE_INFO, move, MOVE_INFO_GROWTH)
    if known ~= true or type(growth) ~= "number" then
      return ""
    end
    local ok, mark = pcall(AppendEvoCodeToSkillName, "", grade, growth)
    return ok and type(mark) == "string" and mark or ""
  end

  local function set_number(instance, number, value, visible)
    if value ~= nil then
      local index = menu(COMMAND.PRIM_INDEX, L_BAR, instance, number)
      if index ~= nil then
        menu(COMMAND.PRIM_VALUE, L_BAR, instance, index, value, true)
      end
    end
    menu(COMMAND.PRIM_VISIBLE, L_BAR, instance, number, visible)
  end

  local function place_node(layer, instance, node, x, y)
    menu(COMMAND.NODE_POSITION, layer, instance, node, AXIS_X, x)
    menu(COMMAND.NODE_POSITION, layer, instance, node, AXIS_Y, y)
  end

  local function blend(from, to, share)
    return {from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, from[3] + (to[3] - from[3]) * share}
  end

  -- Label `instance` holding `text`: its width on the screen at `unit` x `size` (1 = the row's own text size).
  local function label_width(instance, text, unit, size)
    for _, plate in ipairs(LABEL.PLATES) do
      menu(COMMAND.MESH_VISIBLE, L_LABEL, plate, false, instance)
    end
    menu(COMMAND.SET_TEXT, L_LABEL, LABEL.NODE, text, instance)
    local width = VRFW.text_fold.measure(L_LABEL, instance, LABEL.NODE, text)
    return (width or VRFW.text_fold.units(text) * LABEL.UNIT_PX) * unit * LABEL.SCALE * size
  end

  -- Label `instance` with `text` anchored at x ("left", "right" or "centre"), centred on the line `middle_y`, at `size`
  -- (none = 1) of the row's own text; answers the text's left edge (x for an empty text, which draws nothing).
  local function draw_label(instance, text, x, middle_y, unit, align, priority, size)
    if text == "" then
      return x
    end
    size = size or 1
    local scale = unit * LABEL.SCALE * size
    local width = label_width(instance, text, unit, size)
    local left = x
    if align == "right" then
      left = x - width
    elseif align == "centre" then
      left = x - width / 2
    end
    if priority > 0 then
      menu(COMMAND.SET_PRIORITY, L_LABEL, instance, priority, true)
    end
    menu(COMMAND.SCALE, L_LABEL, scale, scale, 1, instance)
    menu(COMMAND.POSITION, L_LABEL, left - LABEL.LEFT * scale, middle_y - LABEL.MIDDLE_Y * scale, 0, instance)
    VRFW.paint.show(L_LABEL, instance, true)
    return left
  end

  -- Gauge `instance` with its left edge at screen x on the line middle_y: a fill of `size` (width, height in window
  -- units) drawn as `picture` (atlas, sprite, colour rgb), filled to `rate`, over the track when `track`.
  local function shape_gauge(instance, x, middle_y, unit, size, picture, rate, priority, track)
    if priority > 0 then
      menu(COMMAND.SET_PRIORITY, L_BAR, instance, priority, true)
    end
    for _, mesh in ipairs(GAUGE.HIDDEN) do
      menu(COMMAND.MESH_VISIBLE, L_BAR, mesh, false, instance)
    end
    menu(COMMAND.MESH_VISIBLE, L_BAR, GAUGE.TRACK, track, instance)
    menu(COMMAND.SCALE, L_BAR, unit, unit, 1, instance)
    menu(COMMAND.POSITION, L_BAR, x, middle_y, 0, instance)
    local scale_x, scale_y = size.width / GAUGE.BAR_WIDTH, size.height / GAUGE.BAR_HEIGHT
    place_node(L_BAR, instance, GAUGE.BAR_NODE, -GAUGE.BAR_X * scale_x, size.height / 2 - GAUGE.BAR_TOP * scale_y)
    menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.BAR_NODE, scale_x, scale_y)
    menu(COMMAND.SPRITE, L_BAR, picture.atlas, picture.sprite, GAUGE.FILL, 0, instance)
    menu(COMMAND.PRIM_COLOR, L_BAR, instance, GAUGE.FILL, picture.rgb[1], picture.rgb[2], picture.rgb[3])
    menu(COMMAND.GROUP_RATE, L_BAR, GAUGE.RATE, 0, rate, instance, false, GAUGE.GROUP)
    menu(COMMAND.GROUP_RATE, L_BAR, GAUGE.RATE_RED, 0, rate, instance, false, GAUGE.GROUP)
  end

  -- Gauge `instance` on the row, `bar_width` window units long, filled to `rate` in colour `rgb`; instance 0 also draws
  -- the track and the two numbers.
  local function draw_segment(instance, x, middle_y, unit, bar_width, rate, rgb, priority, numbers)
    shape_gauge(instance, x, middle_y, unit, {width = bar_width, height = ROW.BAR_HEIGHT},
      {atlas = GAUGE.ATLAS, sprite = GAUGE.FILL_SPRITE, rgb = rgb}, rate, priority, instance == 0)
    local shown = instance == 0 and numbers ~= nil
    if shown then
      local value_scale, max_scale = ROW.DIGIT_HEIGHT / GAUGE.VALUE_HEIGHT, ROW.DIGIT_HEIGHT / GAUGE.MAX_HEIGHT
      place_node(L_BAR, instance, GAUGE.VALUE_NODE, -ROW.GAP, GAUGE.VALUE_HEIGHT / 2 * value_scale)
      menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.VALUE_NODE, value_scale, value_scale)
      place_node(L_BAR, instance, GAUGE.MAX_NODE, bar_width + ROW.GAP, GAUGE.MAX_HEIGHT / 2 * max_scale)
      menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.MAX_NODE, max_scale, max_scale)
    end
    set_number(instance, GAUGE.NUMBER_VALUE_UP, nil, false)
    set_number(instance, GAUGE.NUMBER_VALUE, shown and numbers.uses or nil, shown)
    set_number(instance, GAUGE.NUMBER_MAX, shown and numbers.next_at or nil, shown)
    VRFW.paint.show(L_BAR, instance, true)
  end

  -- The max badge in the bar's place on row `place`, its centre on the bar's centre.
  local function draw_badge(place, priority)
    local height = place.bar_width / BADGE.ASPECT
    shape_gauge(BADGE.INSTANCE, place.x, place.middle_y, place.unit, {width = place.bar_width, height = height},
      {atlas = BADGE.ATLAS, sprite = BADGE.SPRITE, rgb = WHITE}, 1, priority, false)
    for _, number in ipairs({GAUGE.NUMBER_VALUE_UP, GAUGE.NUMBER_VALUE, GAUGE.NUMBER_MAX}) do
      set_number(BADGE.INSTANCE, number, nil, false)
    end
    VRFW.paint.show(L_BAR, BADGE.INSTANCE, true)
  end

  -- The use bar of `move` on row `place` (uses, grade, uses of the next grade from UseBar.progress): the bar from
  -- place.x, the counts at its ends, the grade marks beyond them.
  local function draw_bar(place, move, uses, grade, next_at)
    local function above(steps)
      return place.priority > 0 and place.priority + steps or 0
    end
    if next_at <= 0 then
      return draw_badge(place, above(1))
    end
    local from, to = grade_color(grade), grade_color(grade + 1)
    local rate = math.max(0, math.min(1, uses / next_at))
    local numbers = {uses = uses, next_at = next_at}
    -- Instance i fills up to (SEGMENTS - i) / SEGMENTS in the colour of its slice; the shorter ones draw above.
    for instance = 0, SEGMENTS - 1 do
      local stop = (SEGMENTS - instance) / SEGMENTS
      local rgb = blend(from, to, (SEGMENTS - instance - 0.5) / SEGMENTS)
      draw_segment(instance, place.x, place.middle_y, place.unit, place.bar_width, math.min(rate, stop), rgb,
        above(1 + instance), numbers)
    end
    local label_priority = above(SEGMENTS + 1)
    local edge = (ROW.GAP * 2 + ROW.NUMBER_WIDTH) * place.unit
    draw_label(LABEL_GRADE_NEXT, grade_mark(move, grade + 1), place.x + place.bar_width * place.unit + edge,
      place.middle_y, place.unit, "left", label_priority)
    draw_label(LABEL_GRADE_NOW, grade_mark(move, grade), place.x - edge, place.middle_y, place.unit, "right",
      label_priority)
  end

  -- The row's place on the screen: x where the first cell starts, its centre line, the screen px of one window unit and
  -- the draw priority its parts go above (the move panel's while it shows, else the move window's); nil while the
  -- retail move window or its parts cannot be read.
  local function row_place(detail)
    if not exists(WINDOW.LAYER) then
      return nil
    end
    local x = menu(COMMAND.MESH_POSITION, WINDOW.LAYER, 0, WINDOW.TENSION)
    local number_x = menu(COMMAND.MESH_POSITION, WINDOW.LAYER, 0, WINDOW.TENSION_NUMBER)
    local tag_x, tag_y = menu(COMMAND.MESH_POSITION, WINDOW.LAYER, 0, WINDOW.TAG)
    if type(x) ~= "number" or type(number_x) ~= "number" or number_x <= x or type(tag_x) ~= "number"
        or type(tag_y) ~= "number" then
      return nil
    end
    local unit = (number_x - x) / WINDOW.SPAN
    local priority = tonumber((menu(COMMAND.GET_PRIORITY, detail, 0))) or 0
    return {x = tag_x + CELLS.LEFT * unit, middle_y = tag_y - WINDOW.TAG_HEIGHT / 2 * unit, unit = unit,
      priority = priority}
  end

  -- The draw priority `steps` above the row's window (0 = leave the layer's own).
  local function above(place, steps)
    return place.priority > 0 and place.priority + steps or 0
  end

  -- The screen x where cell `cell` (0..3) starts on row `place`.
  local function cell_x(place, cell)
    return place.x + cell * (CELLS.WIDTH + CELLS.GAP) * place.unit
  end

  -- Label `instance` with `text` in colour `colour` (0xRRGGBB; nil = the text's own), its left at screen x on the row's
  -- line, at `size` (none = 1) of the row's text; answers the screen x where it ends.
  local function draw_text(place, instance, text, x, colour, size)
    size = size or 1
    local left = draw_label(instance, text, x, place.middle_y, place.unit, "left",
      above(place, SEGMENTS + 1), size)
    if colour ~= nil then
      menu(VRFW.commands.TEXT_COLOUR, L_LABEL, instance, LABEL.NODE, true, VRFW.text_colour(colour))
    end
    return left + label_width(instance, text, place.unit, size)
  end

  -- «—» in cell `cell`: the move has no such value.
  local function draw_none(place, cell)
    draw_text(place, LABEL_NONE[cell], VRFW.host.text(NONE), cell_x(place, cell) + CELLS.PAD * place.unit, NONE_COLOUR)
  end

  -- The recast cell: the clock glyph, then the seconds at this player's grade; «—» for a move without a recast.
  local function draw_recast(place, chara, move)
    local seconds = (chara or 0) ~= 0 and tonumber((command(COMMAND.VALUES, move, chara))) or 0
    if seconds <= 0 then
      return draw_none(place, CELL_RECAST)
    end
    local shown = string.format("%g", math.floor(seconds * 10 + 0.5) / 10)
    local text = VRFW.text_fold.fill_template(VRFW.host.text(RECAST.UNIT), shown)
    local x = draw_text(place, LABEL_CLOCK, RECAST.ICON, cell_x(place, CELL_RECAST) + CELLS.PAD * place.unit)
    draw_text(place, LABEL_RECAST, text, x + RECAST.ICON_GAP * place.unit, RECAST.COLOUR)
  end

  -- The difficulty cell («Dif. 170»); «—» for a move without one.
  local function draw_difficulty(place, move)
    local text = VRFW.technique_looks.difficulty_text(move)
    if text == nil then
      return draw_none(place, CELL_DIFFICULTY)
    end
    draw_text(place, LABEL_DIFFICULTY, text, cell_x(place, CELL_DIFFICULTY) + CELLS.PAD * place.unit, RECAST.COLOUR)
  end

  -- The barrier cell: the glyph, then what shot `move` takes from a keeper's barrier at its first grade when `chara`
  -- shoots it, in the look of every screen; «—» for a move that is no shot or while the barrier's row is off.
  local function draw_barrier(place, move, chara)
    local damage, look = VRFW.technique_looks.barrier(move, 0, chara), VRFW.technique_looks.barrier_look()
    if damage == nil or look == nil then
      return draw_none(place, CELL_BARRIER)
    end
    local x = draw_text(place, LABEL_BARRIER_ICON, look.glyph, cell_x(place, CELL_BARRIER) + CELLS.PAD * place.unit,
      look.colour, look.size)
    draw_text(place, LABEL_BARRIER, tostring(damage), x + look.icon_gap * place.unit, look.colour, look.size)
  end

  -- The level cell: the use bar with its numbers and grade marks, as a whole as large as fits the cell (full size at
  -- most), or the max badge across the cell; «—» for a move with no levels.
  local function draw_level(place, move, uses, grade, next_at)
    local left, width = cell_x(place, CELL_LEVEL) + CELLS.PAD * place.unit, CELLS.WIDTH - 2 * CELLS.PAD
    if uses == nil then
      return draw_none(place, CELL_LEVEL)
    end
    if next_at <= 0 then
      draw_badge({x = left, middle_y = place.middle_y, unit = place.unit, bar_width = width},
        above(place, 1))
      return
    end
    -- the bar's full-size room in window units: left of it the current mark (else the count), right of it the next
    -- count and the next mark
    local edge = ROW.GAP * 2 + ROW.NUMBER_WIDTH
    local now, after = grade_mark(move, grade), grade_mark(move, grade + 1)
    local before = now ~= "" and edge + label_width(LABEL_GRADE_NOW, now, 1, 1)
      or ROW.GAP + #tostring(math.floor(uses)) * ROW.DIGIT_WIDTH
    local past = after ~= "" and edge + label_width(LABEL_GRADE_NEXT, after, 1, 1)
      or ROW.GAP + #tostring(math.floor(next_at)) * ROW.DIGIT_WIDTH
    local k = math.min(1, width / (before + ROW.BAR_WIDTH + past))
    local unit = place.unit * k
    draw_bar({x = left + before * unit, middle_y = place.middle_y, unit = unit, priority = place.priority,
      bar_width = ROW.BAR_WIDTH}, move, uses, grade, next_at)
  end

  -- Draws the wanted move's four cells on the line of the retail move window's «IA activada» tag once every instance
  -- of the row's layers is set up; answers whether the use bar is shown.
  local function draw()
    hide_all()
    local want = UseBar.want
    if want == nil or not all_ready() then
      return false
    end
    local screen, move = want.screen, want.move
    local detail = screen.detail_layer()
    if not exists(detail) then
      return false
    end
    local place = row_place(detail)
    if place == nil then
      return false
    end
    local chara = screen.chara()
    draw_recast(place, chara, move)
    draw_difficulty(place, move)
    draw_barrier(place, move, chara)
    local uses, grade, next_at = UseBar.progress(chara, move)
    draw_level(place, move, uses, grade, next_at)
    return uses ~= nil
  end

  --- Shows the data row of `move` on the line of `screen`'s «IA activada» tag: now when the row's layers are set up,
  --- else at the setup of their last instance; answers whether its use bar is shown now.
  function UseBar.show(screen, move)
    UseBar.want = {screen = screen, move = move}
    return draw()
  end

  -- The bar's layers open and close with the screen and start hidden; a setup of one of their instances draws the
  -- wanted move again (the bar shows once its last instance is set up).
  -- A gauge instance's two rates are bound to their animation at its setup, like the retail training screen does:
  -- unbound, GROUP_RATE moves nothing and the fill stays empty at any count (owner 2026-12-09, «3 ━━ 10» never filled).
  -- A bind starts the group over, so it runs once per setup, before the instance is drawn.
  local function bind_rates(instance)
    local group = tonumber((menu(COMMAND.GROUP_INDEX, L_BAR, instance, GAUGE.GROUP))) or 0
    menu(COMMAND.GROUP_RESET, L_BAR, GAUGE.RATE, group, instance)
    menu(COMMAND.GROUP_RESET, L_BAR, GAUGE.RATE_RED, group, instance)
  end

  VRFW.paint.hidden({L_BAR, L_LABEL})
  VRFW.paint.every(OWNER .. ".setup", function(layer, instance)
    if layer == L_BAR then
      bind_rates(instance)
    end
    if INSTANCES[layer] ~= nil and UseBar.want ~= nil then
      draw()
    end
  end)

  -- The screen tells which move its move detail window shows (0 when it is hidden); asked at each opening of the screen.
  VRFW.host.on(STEM, "OnInit", {id = OWNER .. ".listen", phase = "after", fn = function()
    UseBar.want = nil
    VRFW.technique_looks.barrier_drawn_here()
    local screen = VictoryRoadDeluxe.skill_board_screen
    screen.on_move_detail(OWNER, function(move)
      if move ~= 0 then
        UseBar.show(screen, move)
      else
        UseBar.hide()
      end
    end)
  end})
end
