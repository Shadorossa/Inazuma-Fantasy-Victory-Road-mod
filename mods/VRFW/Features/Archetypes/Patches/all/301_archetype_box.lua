-- lua_patch.scope: wraps UpdateTeamBuildTypeInfo
-- The box «CONF. DE EQUIPO» of the team dock and its balloon (docs/framework/archetype.md §6): the icon, name and
-- explanation of a mod's main archetype, and for a team with several the icon of each in the box and a row of each in
-- the balloon. The rows are a layer of their own over the game's balloon (Menus/box_balloon.toml: one instance per
-- archetype), shown and hidden with it. Drawn where the game updates the box: at a team change, never every frame.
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
  -- the texts of a row: the name, and under it its part and points («1/2 - 30 pts»); the main archetype's are larger
  local MAIN = { VRFW.name_ids._text_user_name_title01, VRFW.name_ids._text_productid_title01 }
  local OTHER = { VRFW.name_ids._text_user_name01, VRFW.name_ids._text_productid01 }
  local EMPTY = { VRFW.name_ids._text_productid_title02, VRFW.name_ids._text_productid02 }  -- the retail object's others
  local ROW_Y = { [2] = { -70, -146 }, [3] = { -48, -108, -168 } }
  local ICON_X, MAIN_ICON, OTHER_ICON, PLATE_EDGE = 78, 40, 34, 4
  local LINE_X, LINE_Y, LINE_W, LINE_H = 435, -55, 18, 106
  local DETAIL_W = 440
  local GOLD = 0xD08A30                         -- the main archetype's row
  local BROWN_LINE = VRFW.name_ids.vrfw_archetype_line_brown
  local DARK_PLATE = VRFW.name_ids.vrfw_archetype_plate

  local several = false                         -- the team shown has several archetypes: the balloon holds the rows

  VRFW.paint.hidden({ ROWS })

  local function text(instance, node, value, colour)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, ROWS, node, value, instance)
    if colour ~= nil then
      VRFW.host.menu_command(C.TEXT_COLOUR, ROWS, instance, node, true, VRFW.text_colour(colour))
    end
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

  local function draw_rows(list)
    local A = VRFW.archetype
    for i, x in ipairs(list) do
      local instance, main = i - 1, i == 1
      local used, unused = main and MAIN or OTHER, main and OTHER or MAIN
      local side = main and MAIN_ICON or OTHER_ICON
      VRFW.host.menu_command(C.NODE_POSITION, ROWS, instance, ROW, 1, ROW_Y[#list][i])
      A.sprite(ROWS, instance, A.ICONS, DARK_PLATE, PLATE_SLOT)
      square(instance, PLATE, side + PLATE_EDGE)
      A.sprite(ROWS, instance, A.ICONS, A.icon(x.number), ICON_OWN_SLOT)
      square(instance, ICON, side)
      local values = { A.name(x.number),
        "1/" .. #list .. " - " .. A.text("archetype_points", string.format("%d", x.points)) }
      for column, node in ipairs(used) do text(instance, node, values[column], main and GOLD or nil) end
      for _, node in ipairs(unused) do text(instance, node, "") end
      for _, node in ipairs(EMPTY) do text(instance, node, "") end
      text(instance, DETAIL, main and in_lines(A.explanation(x.number)) or "")
      -- the line beside the explanation: the main archetype's row only
      if main then
        A.sprite(ROWS, instance, A.ICONS, BROWN_LINE, LINE_SLOT)
        A.quad(ROWS, instance, LINE, LINE_X, LINE_Y, LINE_W, LINE_H)
      else
        A.hide(ROWS, instance, LINE_SLOT)
      end
    end
  end

  local shown = 0                               -- how many rows of the team's archetypes there are now
  local function show_rows(on)
    for instance = 0, VRFW.archetype.MOST - 1 do VRFW.paint.show(ROWS, instance, on and several and instance < shown) end
  end

  VRFW.host.hook_command(C.SET_LAYER_VISIBLE, function(nxt, id, layer, instance, on, ...)
    if layer == BALLOON and several then show_rows(on == true) end
    return nxt(id, layer, instance, on, ...)
  end, "VRFW.archetype_box", { menu = true })

  VRFW.host.wrap_once("UpdateTeamBuildTypeInfo", "VRFW.archetype_box", function(orig, dock, party, box, balloon, ...)
    local r = orig(dock, party, box, balloon, ...)
    local A = VRFW.archetype
    box, balloon = box or BOX, balloon or BALLOON
    local list = A.team_list(dock, party or 0)
    local declared = A.info(A.declared(list))
    if declared ~= nil then
      local x = list[1].number
      A.sprite(box, 0, A.ICONS, A.icon(x), ICON_SLOT)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, box, BOX_NAME, A.name(x), 0)
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, balloon, EXPLANATION, A.explanation(x), 0)
    end
    local drawn = A.draw_icons(box, 0, list, A.PLACES.box, A.ICONS)
    local was = several
    several = drawn and balloon == BALLOON and VRFW.host.layer_exists(ROWS)
    if several then
      shown = #list
      VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, BALLOON, EXPLANATION, "", 0)
      draw_rows(list)
      show_rows(VRFW.host.menu_command(C.IS_LAYER_VISIBLE, BALLOON, 0) == true)
    elseif was then
      show_rows(false)
    end
    return r
  end)
end
