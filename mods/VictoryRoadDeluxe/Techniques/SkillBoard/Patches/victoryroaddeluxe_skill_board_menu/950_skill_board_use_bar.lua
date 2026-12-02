-- The use bar of the skill board's move detail (the move panel, or the retail move window without it: the
-- screen's detail_layer): under the tension row, a bar of the move's uses towards its next level («12 ━━━━ 30»)
-- with the grade marks at its ends, and «Max.» on a full bar when uses raise the move no further. The uses, the
-- grades and the grade colours are the level runtime's (Techniques/Rules/Scripts/hissatsu_levels.lua); the layers are
-- victoryroaddeluxe_skill_board_use_bar and victoryroaddeluxe_skill_board_use_label of Techniques/SkillBoard/Menus/menu.toml;
-- the text is Techniques/SkillBoard/Texts/hissatsu_levels.toml.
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
    GRADE_COLOR = VRFW.commands.VICTORYROADDELUXE_HISSATSU_GRADE_COLOR, -- (grade) -> r, g, b 0..255
    TEXT = VRFW.commands.TEXT_GET,
    MOVE_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,                    -- (move, field) -> known, value
    EXIST = VRFW.commands.IS_EXIST_LAYER,
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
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
    PRIM_VALUE = VRFW.commands.PRIM_VALUE,
    PRIM_VISIBLE = VRFW.commands.PRIM_VISIBLE,
    SPRITE = VRFW.commands.SET_SPRITE,
  }
  local MOVE_INFO_GROWTH = 16
  local AXIS_X, AXIS_Y = 0, 1
  local COLOR_MAX = 255

  -- The tension row of the move detail window (retail team02_02 joints), in the window's own units.
  local TENSION = {POSITION = crc("_pos_tension01"), NUMBER = crc("_num_tension01"), SPAN = 231, SQUARE_HEIGHT = 24}

  -- The screen's layers of the bar: the retail training gauge, stacked for the colour fade, and three text labels.
  local L_BAR, L_LABEL = crc("victoryroaddeluxe_skill_board_use_bar"), crc("victoryroaddeluxe_skill_board_use_label")
  local SEGMENTS = 8
  local LABEL_MAX, LABEL_GRADE_NOW, LABEL_GRADE_NEXT = 0, 1, 2
  local INSTANCES = {[L_BAR] = SEGMENTS, [L_LABEL] = 3}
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
  -- The bar's row under the tension row, in the window's units: the bar, the numbers at its ends, the grade marks beyond.
  local ROW = {PITCH = 40, BAR_WIDTH = 160, BAR_HEIGHT = 20, GAP = 10, NUMBER_WIDTH = 48, DIGIT_HEIGHT = 24}
  local MAX_TEXT = crc("VictoryRoadDeluxe.HissatsuUseBarMax")
  local WHITE = {1, 1, 1}

  UseBar.ready = UseBar.ready or {}

  local function exists(layer)
    return menu(COMMAND.EXIST, layer) == true
  end

  local function is_ready(layer, instance)
    return (UseBar.ready[layer] or {})[instance] == true
  end

  local function all_ready()
    for layer, count in pairs(INSTANCES) do
      if not exists(layer) then
        return false
      end
      for instance = 0, count - 1 do
        if not is_ready(layer, instance) then
          return false
        end
      end
    end
    return true
  end

  --- Hides the bar and its labels.
  function UseBar.hide()
    for layer, count in pairs(INSTANCES) do
      if exists(layer) then
        for instance = 0, count - 1 do
          if is_ready(layer, instance) then
            menu(COMMAND.VISIBLE, layer, instance, false)
          end
        end
      end
    end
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

  -- Label `instance` with `text` anchored at x ("left", "right" or "centre"), centred on the line `middle_y`.
  local function draw_label(instance, text, x, middle_y, unit, align, priority)
    if text == "" then
      return
    end
    local scale = unit * LABEL.SCALE
    for _, plate in ipairs(LABEL.PLATES) do
      menu(COMMAND.MESH_VISIBLE, L_LABEL, plate, false, instance)
    end
    menu(COMMAND.SET_TEXT, L_LABEL, LABEL.NODE, text, instance)
    local width = VRFW.text_fold.measure(L_LABEL, instance, LABEL.NODE, text)
    width = (width or VRFW.text_fold.units(text) * LABEL.UNIT_PX) * scale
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
    menu(COMMAND.VISIBLE, L_LABEL, instance, true)
  end

  -- Gauge `instance` on the row, filled to `rate` in colour `rgb`; instance 0 also draws the track and the two numbers.
  local function draw_segment(instance, x, middle_y, unit, rate, rgb, priority, numbers)
    if priority > 0 then
      menu(COMMAND.SET_PRIORITY, L_BAR, instance, priority, true)
    end
    for _, mesh in ipairs(GAUGE.HIDDEN) do
      menu(COMMAND.MESH_VISIBLE, L_BAR, mesh, false, instance)
    end
    menu(COMMAND.MESH_VISIBLE, L_BAR, GAUGE.TRACK, instance == 0, instance)
    menu(COMMAND.SCALE, L_BAR, unit, unit, 1, instance)
    menu(COMMAND.POSITION, L_BAR, x, middle_y, 0, instance)
    local scale_x, scale_y = ROW.BAR_WIDTH / GAUGE.BAR_WIDTH, ROW.BAR_HEIGHT / GAUGE.BAR_HEIGHT
    place_node(L_BAR, instance, GAUGE.BAR_NODE, -GAUGE.BAR_X * scale_x, ROW.BAR_HEIGHT / 2 - GAUGE.BAR_TOP * scale_y)
    menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.BAR_NODE, scale_x, scale_y)
    menu(COMMAND.SPRITE, L_BAR, GAUGE.ATLAS, GAUGE.FILL_SPRITE, GAUGE.FILL, 0, instance)
    menu(COMMAND.PRIM_COLOR, L_BAR, instance, GAUGE.FILL, rgb[1], rgb[2], rgb[3])
    menu(COMMAND.GROUP_RATE, L_BAR, GAUGE.RATE, 0, rate, instance, false, GAUGE.GROUP)
    menu(COMMAND.GROUP_RATE, L_BAR, GAUGE.RATE_RED, 0, rate, instance, false, GAUGE.GROUP)
    local shown = instance == 0 and numbers ~= nil
    if shown then
      local value_scale, max_scale = ROW.DIGIT_HEIGHT / GAUGE.VALUE_HEIGHT, ROW.DIGIT_HEIGHT / GAUGE.MAX_HEIGHT
      place_node(L_BAR, instance, GAUGE.VALUE_NODE, -ROW.GAP, GAUGE.VALUE_HEIGHT / 2 * value_scale)
      menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.VALUE_NODE, value_scale, value_scale)
      place_node(L_BAR, instance, GAUGE.MAX_NODE, ROW.BAR_WIDTH + ROW.GAP, GAUGE.MAX_HEIGHT / 2 * max_scale)
      menu(COMMAND.NODE_SIZE, L_BAR, instance, GAUGE.MAX_NODE, max_scale, max_scale)
    end
    set_number(instance, GAUGE.NUMBER_VALUE_UP, nil, false)
    set_number(instance, GAUGE.NUMBER_VALUE, shown and numbers.uses or nil, shown)
    set_number(instance, GAUGE.NUMBER_MAX, shown and numbers.next_at or nil, shown)
    menu(COMMAND.VISIBLE, L_BAR, instance, true)
  end

  -- Where the row goes on the screen: its left edge, its centre line, the screen px of one window unit and the
  -- window's draw priority; nil while the window's tension row cannot be read.
  local function row_place(detail)
    local x, y = menu(COMMAND.MESH_POSITION, detail, 0, TENSION.POSITION)
    local number_x = menu(COMMAND.MESH_POSITION, detail, 0, TENSION.NUMBER)
    if type(x) ~= "number" or type(y) ~= "number" or type(number_x) ~= "number" or number_x <= x then
      return nil
    end
    local unit = (number_x - x) / TENSION.SPAN
    local priority = tonumber((menu(COMMAND.GET_PRIORITY, detail, 0))) or 0
    return {x = x, middle_y = y - (TENSION.SQUARE_HEIGHT / 2 + ROW.PITCH) * unit, unit = unit, priority = priority}
  end

  --- Draws the bar of `move` under the tension row of the screen's move detail window; answers whether it is shown.
  function UseBar.show(screen, move)
    UseBar.hide()
    local detail = screen.detail_layer()
    if not (all_ready() and exists(detail)) then
      return false
    end
    local uses, grade, next_at = UseBar.progress(screen.chara(), move)
    local place = uses ~= nil and row_place(detail) or nil
    if place == nil then
      return false
    end
    local function above(steps)
      return place.priority > 0 and place.priority + steps or 0
    end
    local at_max = next_at <= 0
    local from = grade_color(grade)
    local to = at_max and from or grade_color(grade + 1)
    local rate = at_max and 1 or math.max(0, math.min(1, uses / next_at))
    local numbers = not at_max and {uses = uses, next_at = next_at} or nil
    -- Instance i fills up to (SEGMENTS - i) / SEGMENTS in the colour of its slice; the shorter ones draw above.
    for instance = 0, SEGMENTS - 1 do
      local stop = (SEGMENTS - instance) / SEGMENTS
      local rgb = blend(from, to, (SEGMENTS - instance - 0.5) / SEGMENTS)
      draw_segment(instance, place.x, place.middle_y, place.unit, math.min(rate, stop), rgb, above(1 + instance), numbers)
    end
    local label_priority = above(SEGMENTS + 1)
    if at_max then
      local text = command(COMMAND.TEXT, MAX_TEXT)
      draw_label(LABEL_MAX, type(text) == "string" and text or "", place.x + ROW.BAR_WIDTH / 2 * place.unit, place.middle_y,
        place.unit, "centre", label_priority)
    else
      local edge = (ROW.GAP * 2 + ROW.NUMBER_WIDTH) * place.unit
      draw_label(LABEL_GRADE_NOW, grade_mark(move, grade), place.x - edge, place.middle_y, place.unit, "right", label_priority)
      draw_label(LABEL_GRADE_NEXT, grade_mark(move, grade + 1), place.x + ROW.BAR_WIDTH * place.unit + edge, place.middle_y,
        place.unit, "left", label_priority)
    end
    return true
  end

  -- The bar's layers start hidden; each instance is drawn only once the screen has set it up.
  VRFW.host.on(STEM, "OnSetupLayer", {id = OWNER .. ".setup", phase = "after", fn = function(_, layer, instance)
    if INSTANCES[layer] ~= nil and type(instance) == "number" then
      UseBar.ready[layer] = UseBar.ready[layer] or {}
      UseBar.ready[layer][instance] = true
      menu(COMMAND.VISIBLE, layer, instance, false)
    end
  end})

  -- The screen tells which move its move detail window shows (0 when it is hidden); asked at each opening of the screen.
  VRFW.host.on(STEM, "OnInit", {id = OWNER .. ".listen", phase = "after", fn = function()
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
