-- lua_patch.scope: wraps UpdateTeamBuildTypeInfo
-- The box «CONF. DE EQUIPO» of the team dock and its balloon (docs/framework/archetype.md §6): the icon, name and
-- explanation of a mod's main archetype, and the icon of each in the box. Where a team can play with several, a row of
-- each in the balloon with its points and their bar, and of the next one while it lacks points to get in. The rows are
-- a layer of their own over the game's balloon (Menus/box_balloon.toml: one instance per archetype), shown and hidden with it.
-- Painted where the game updates the box (a team change) and at each setup of the layers, never every frame.
if type(rawget(_ENV, "UpdateTeamBuildTypeInfo")) == "function" and VRFW.host ~= nil then
  local C = VRFW.commands
  local BOX = VRFW.name_ids.team00_14_build_type_icon
  local BALLOON = VRFW.name_ids.team00_15_build_type_balloon
  local ROWS = VRFW.name_ids.vrfw_archetype_balloon
  local ICON_SLOT = VRFW.name_ids.icon_build_dmy01
  local BOX_NAME = VRFW.name_ids._text_build01
  local EXPLANATION = VRFW.name_ids._text_flavor01

  -- the rows' layer: its nodes, and its measures (px from the balloon's top left corner, y up)
  local ROW = VRFW.name_ids._pos_productid_success01
  local ICON, ICON_OWN_SLOT = VRFW.name_ids._icon_archetype, VRFW.name_ids.icon_archetype
  local PLATE, PLATE_SLOT = VRFW.name_ids._icon_archetype_plate, VRFW.name_ids.icon_archetype_plate
  local LINE, LINE_SLOT = VRFW.name_ids._icon_archetype_line, VRFW.name_ids.icon_archetype_line
  local DETAIL = VRFW.name_ids._text_guide01
  -- the texts of a row: the name (the main archetype's is larger), the most points right of the bar, and under the bar the
  -- team's points and the least ones; these two move with their page joint
  local MAIN_NAME, OTHER_NAME = VRFW.name_ids._text_user_name_title01, VRFW.name_ids._text_user_name01
  local MOST = VRFW.name_ids._text_productid01
  local POINTS, POINTS_PAGE = VRFW.name_ids._text_archetype_points, VRFW.name_ids._pos_archetype_points
  local LEAST, LEAST_PAGE = VRFW.name_ids._text_archetype_least, VRFW.name_ids._pos_archetype_least
  -- the retail object's others
  local EMPTY = { VRFW.name_ids._text_productid_title01, VRFW.name_ids._text_productid_title02, VRFW.name_ids._text_productid02 }
  local NUMBER_GAP = 8                          -- the least space between the points and the least ones
  local ROW_Y = { { -108 }, { -70, -146 }, { -44, -107, -170 } }
  -- the points bar: its back, the points, and the mark of the points needed; its place and size in the row
  local BAR_BACK, BAR_BACK_SLOT = VRFW.name_ids._icon_archetype_bar_back, VRFW.name_ids.icon_archetype_bar_back
  local BAR_FILL, BAR_FILL_SLOT = VRFW.name_ids._icon_archetype_bar_fill, VRFW.name_ids.icon_archetype_bar_fill
  local BAR_LEAST, BAR_LEAST_SLOT = VRFW.name_ids._icon_archetype_bar_least, VRFW.name_ids.icon_archetype_bar_least
  local BAR_X, BAR_Y, BAR_W, BAR_H, MARK_W, MARK_H = 110, 1, 280, 5, 2, 11
  local ICON_X, MAIN_ICON, OTHER_ICON, PLATE_EDGE = 78, 40, 34, 4
  local LINE_X, LINE_Y, LINE_W, LINE_H = 435, -55, 18, 106
  local DETAIL_W = 440
  -- the palette roles of the texts (docs/framework/ui-palette.md): the main archetype's row, another one's, one not in yet
  local GOLD, INK, DIM = "gold_text", "text", "text_dim"
  local BROWN_LINE = VRFW.name_ids.vrfw_archetype_line_brown
  local DARK_PLATE = VRFW.name_ids.vrfw_archetype_plate
  -- the plain colours of a bar: its back, the mark, the points of the main one, of another one and of one not in yet. The
  -- game's balloon is light and the dark theme's dark, so the back, the mark and another one's points trade places.
  local MAIN_BAR, WAITING_BAR = VRFW.name_ids.vrfw_archetype_bar_main, VRFW.name_ids.vrfw_archetype_bar_waiting
  local ON_DARK = { back = VRFW.name_ids.vrfw_archetype_bar_back, mark = VRFW.name_ids.vrfw_archetype_bar_least,
    main = MAIN_BAR, other = VRFW.name_ids.vrfw_archetype_bar_other, waiting = WAITING_BAR }
  local ON_LIGHT = { back = VRFW.name_ids.vrfw_archetype_bar_other, mark = DARK_PLATE,
    main = MAIN_BAR, other = VRFW.name_ids.vrfw_archetype_bar_back, waiting = WAITING_BAR }

  local has_rows = false                        -- the balloon holds the rows of the team shown
  local balloon_on = false                      -- what the game last told its balloon: shown or hidden

  VRFW.paint.hidden({ ROWS })

  local function text(instance, node, value, role)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, ROWS, node, value, instance)
    VRFW.ui_palette.ink(ROWS, instance, node, role)
  end

  local function square(instance, node, side)
    VRFW.archetype.quad(ROWS, instance, node, ICON_X - side / 2, side / 2, side, side)
  end

  -- the explanation in lines that fit its box (the game's own line breaks are made for the whole balloon)
  local function in_lines(explanation)
    local function width(piece)
      return VRFW.text_fold.measure(ROWS, 0, DETAIL, piece) or VRFW.text_fold.width(piece, 14)
    end
    local lines = {}
    for i, line in ipairs(VRFW.text_fold.measured_lines(explanation, DETAIL_W, { width = width, space = 6 })) do
      lines[i] = VRFW.text_fold.line_text(line)
    end
    return table.concat(lines, "\n")
  end

  -- the bar of `points` of `most`, in colour `fill` of `bar` (ON_DARK or ON_LIGHT), with a mark at `needed` points; the x of the fill's end and of the mark
  local function draw_bar(instance, points, most, bar, fill, needed)
    local A = VRFW.archetype
    local filled, mark = BAR_W * math.min(1, points / most), BAR_X + BAR_W * math.min(1, needed / most)
    A.sprite(ROWS, instance, A.ICONS, bar.back, BAR_BACK_SLOT)
    A.quad(ROWS, instance, BAR_BACK, BAR_X, BAR_Y, BAR_W, BAR_H)
    A.sprite(ROWS, instance, A.ICONS, bar[fill], BAR_FILL_SLOT)
    A.quad(ROWS, instance, BAR_FILL, BAR_X, BAR_Y, filled, BAR_H)
    A.sprite(ROWS, instance, A.ICONS, bar.mark, BAR_LEAST_SLOT)
    A.quad(ROWS, instance, BAR_LEAST, mark - MARK_W / 2, BAR_Y + (MARK_H - BAR_H) / 2, MARK_W, MARK_H)
    return BAR_X + filled, mark
  end

  -- where the points (`points_w` wide, under the fill's end) and the least ones (`least_w`, under their mark) start: where
  -- they would touch, the smaller one ends at the mark and the other one goes on its right; none starts left of the bar
  local function number_places(fill_end, mark, points_w, least_w)
    local points, least = math.max(BAR_X, fill_end - points_w / 2), math.max(BAR_X, mark - least_w / 2)
    if points + points_w + NUMBER_GAP <= least or least + least_w + NUMBER_GAP <= points then return points, least end
    if fill_end >= mark then
      least = math.max(BAR_X, mark - least_w)
      return math.max(points, least + least_w + NUMBER_GAP), least
    end
    points = math.max(BAR_X, math.min(points, mark - NUMBER_GAP - points_w))
    return points, math.max(mark, points + points_w + NUMBER_GAP)
  end

  -- the points of a row: the bar, the most ones on its right, the team's and the least ones under it
  local function draw_points(instance, points, of, fill, ink)
    local said = string.format("%d", points)
    local least = VRFW.archetype.text("archetype_points_least", string.format("%d", of.needed))
    text(instance, MOST, string.format("%d", of.most), DIM)
    text(instance, POINTS, said, ink)
    text(instance, LEAST, least, DIM)
    local function wide(node, value, size)
      return VRFW.text_fold.measure(ROWS, instance, node, value) or VRFW.text_fold.width(value, size)
    end
    local bar = VRFW.ui_palette.is_dark() and ON_DARK or ON_LIGHT
    local fill_end, mark = draw_bar(instance, points, of.most, bar, fill, of.needed)
    local points_x, least_x = number_places(fill_end, mark, wide(POINTS, said, 14), wide(LEAST, least, 12))
    VRFW.host.menu_command(C.NODE_POSITION, ROWS, instance, POINTS_PAGE, 0, points_x)
    VRFW.host.menu_command(C.NODE_POSITION, ROWS, instance, LEAST_PAGE, 0, least_x)
  end

  -- the colours of the row of `x`: its points' in the bar and its texts'
  local function row_colours(x, main, of)
    if main then return "main", GOLD end
    if x == of.waiting then return "waiting", DIM end
    return "other", INK
  end

  -- the row of `x`, archetype `i` of `count`, with the points `of` the team (A.team_points)
  local function draw_row(instance, x, i, count, of)
    local A = VRFW.archetype
    local main = i == 1
    local side = main and MAIN_ICON or OTHER_ICON
    VRFW.host.menu_command(C.NODE_POSITION, ROWS, instance, ROW, 1, ROW_Y[count][i])
    A.sprite(ROWS, instance, A.ICONS, DARK_PLATE, PLATE_SLOT)
    square(instance, PLATE, side + PLATE_EDGE)
    A.sprite(ROWS, instance, A.ICONS, A.icon(x.number), ICON_OWN_SLOT)
    square(instance, ICON, side)
    local fill, ink = row_colours(x, main, of)
    text(instance, MAIN_NAME, main and A.name(x.number) or "", ink)
    text(instance, OTHER_NAME, main and "" or A.name(x.number), ink)
    draw_points(instance, x.points, of, fill, ink)
    for _, node in ipairs(EMPTY) do text(instance, node, "", INK) end
    text(instance, DETAIL, main and in_lines(A.explanation(x.number)) or "", INK)
    -- the line beside the explanation: the main archetype's row only
    if main then
      A.sprite(ROWS, instance, A.ICONS, BROWN_LINE, LINE_SLOT)
      A.quad(ROWS, instance, LINE, LINE_X, LINE_Y, LINE_W, LINE_H)
    else
      A.hide(ROWS, instance, LINE_SLOT)
    end
  end

  -- a row of each archetype of `rows` as the paint of its instance: the game updates the box before it sets this layer up
  -- when the dock opens or comes back from a window, and a setup wipes what was drawn (docs/framework/paint.md §1)
  local function paint_rows(rows, of)
    for i = 1, VRFW.archetype.MOST do
      local x = rows[i]
      if x ~= nil then
        VRFW.paint.on(ROWS, i - 1, "VRFW.archetype_box", function(_, instance) draw_row(instance, x, i, #rows, of) end)
      else
        VRFW.paint.off(ROWS, i - 1, "VRFW.archetype_box")
      end
    end
  end

  local shown = 0                               -- how many rows there are now
  local function show_rows()
    for instance = 0, VRFW.archetype.MOST - 1 do
      VRFW.paint.show(ROWS, instance, balloon_on and has_rows and instance < shown)
    end
  end

  -- the engine is not asked (IS_LAYER_VISIBLE) when the box updates: back from a window the box opens, and updates, before
  -- the balloon, which then answers hidden and shows again by itself, with no command
  VRFW.host.hook_command(C.SET_LAYER_VISIBLE, function(nxt, id, layer, instance, on, ...)
    if layer == BALLOON then
      balloon_on = on == true
      show_rows()
    end
    return nxt(id, layer, instance, on, ...)
  end, "VRFW.archetype_box", { menu = true })

  -- the archetypes of the team in the box and its balloon, over the game's own update, and their rows
  local function draw_team(box, balloon, dock, party)
    local A = VRFW.archetype
    local list = A.team_list(dock, party)
    local declared = A.info(A.declared(list))
    if declared ~= nil then
      local x = list[1].number
      A.sprite(box, 0, A.ICONS, A.icon(x), ICON_SLOT)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, box, BOX_NAME, A.name(x), 0)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, balloon, EXPLANATION, A.explanation(x), 0)
    end
    A.draw_icons(box, 0, list, A.PLACES.box, A.ICONS)
    local of = list[1] ~= nil and balloon == BALLOON and VRFW.host.layer_exists(ROWS) and A.team_points(dock, party) or nil
    has_rows = of ~= nil
    if has_rows then
      local rows = { table.unpack(list) }
      rows[#rows + 1] = of.waiting
      shown = #rows
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, BALLOON, EXPLANATION, "", 0)
      paint_rows(rows, of)
    end
    show_rows()
  end

  -- the box's paint: the game updates it from its OnOpenLayer too, where it may still load (a mesh of it asked then closes
  -- the game: VRFW.archetype.draw_icons)
  VRFW.host.wrap_once("UpdateTeamBuildTypeInfo", "VRFW.archetype_box", function(orig, dock, party, box, balloon)
    box, balloon, party = box or BOX, balloon or BALLOON, party or 0
    VRFW.paint.on(box, 0, "VRFW.archetype_box", function()
      orig(dock, party, box, balloon)
      draw_team(box, balloon, dock, party)
    end)
  end)
end
