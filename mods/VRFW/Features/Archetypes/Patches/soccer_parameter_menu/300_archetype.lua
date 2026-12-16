-- The archetypes of the team on «Bonificaciones de equipo» (docs/framework/archetype.md §6): their icons in the header
-- of every page, and for a team with several a cell of each before the team passives: icon, name, level and its part
-- of the effect. The rows come from Scripts/team_bonus_rows.lua as a passive effect of our own whose value is the
-- archetype's place (0: an empty cell); the layout pieces from Menus/team_bonus_row.toml.
if VRFW.host ~= nil then
  local C = VRFW.commands
  local STEM = "soccer_parameter_menu"
  local LIST_BASE = VRFW.name_ids.soccer11_21_formation_team_passive_list_base
  local ICON_DMY = VRFW.name_ids.icon_build_dmy01
  local HEADER_NAME = VRFW.name_ids._text_build01

  local list = {}                               -- the shown team's archetypes
  local opened = false                          -- list read for this opening

  local function read_list()
    if opened then return list end
    opened = true
    local team = VRFW.team_bonus_pages ~= nil and VRFW.team_bonus_pages.context() or nil
    if team == nil then
      list = {}
    elseif team.in_match then
      list = VRFW.archetype.match_list(team.side)
    else
      list = VRFW.archetype.team_list(team.dock, team.kind)
    end
    return list
  end

  -- ------------------------------------------------------------------------------------------------- the pages' header
  local function set_text(layer, instance, node, value)
    VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, layer, node, value, instance)
  end

  local function header_name(layer, instance, value)
    set_text(layer, instance, HEADER_NAME, value)
    VRFW.host.menu_command(C.UPDATE_TEXT_PLATE, layer, instance, HEADER_NAME)
  end

  VRFW.host.on(STEM, "OnInit", { id = "VRFW.archetype_list", phase = "after", fn = function() opened = false end })

  VRFW.host.on(STEM, "OnSetupLayer", { id = "VRFW.archetype_header", phase = "after", fn = function(_, layer, instance)
    local pages = VRFW.team_bonus_pages         -- every page frame: the game's three and the ones mods add
    if layer ~= LIST_BASE and not (pages ~= nil and pages.is_frame(layer)) then return end
    local A = VRFW.archetype
    local of = read_list()
    if A.draw_icons(layer, instance, of, A.PLACES.header, A.ICONS_LG) then
      header_name(layer, instance, "")          -- the icons take the name's place
    elseif A.declared(of) ~= nil then
      A.sprite(layer, instance, A.ICONS_LG, A.icon(of[1].number), ICON_DMY)
      header_name(layer, instance, A.name(of[1].number))
    end
  end })

  -- ------------------------------------------------------------------------------------------------ the archetypes' cells
  local EFFECT = VRFW.name_ids.vrfw_archetype_row
  local ROW_ATLAS = VRFW.name_ids["#/menu/00_soccer/soccer11/soccer11_20/soccer11_20.g4tx"]
  local ROW_PICTURE = VRFW.name_ids.passive_base01
  local CELL = VRFW.name_ids._pos_base01
  local NAME = VRFW.name_ids._text_passive01
  local RIGHT = VRFW.name_ids._text_archetype01
  local ICON, ICON_SLOT = VRFW.name_ids._icon_teambuff_dmy01, VRFW.name_ids.icon_teambuff_dmy01
  local MARKS, MARKS_SLOT = VRFW.name_ids._icon_archetype_marks, VRFW.name_ids.icon_archetype_marks
  local SQUARE = VRFW.name_ids.teambuff_base01
  local DOUBLE_ICON = 397052763                 -- the node of a passive with two icons (retail node, name unknown)
  local OFF_NODES = { VRFW.name_ids._pos_icon02, DOUBLE_ICON, VRFW.name_ids._pos_build01, VRFW.name_ids._pos_type01,
    VRFW.name_ids._pos_position01 }
  -- the pieces a row starts without (the game shows the ones a row needs)
  local CLOSED_MESHES = { VRFW.name_ids._icon_inheritance01, VRFW.name_ids._passive_base01_ol01,
    VRFW.name_ids._passive_base01_ol02 }
  local OFF_MESHES = { VRFW.name_ids._icon_teambuff_tgt_dmy01, VRFW.name_ids._build_ef01 }
  local LEVELS = {}
  for level = 0, 5 do LEVELS[level] = VRFW.crc32("vrfw_archetype_level" .. level) end
  -- px from the cell's centre, y up: the icon's side (the game's is 64), the right end of the texts, the marks
  local ICON_SIDE, GAME_ICON_SIDE, RIGHT_X, MARKS_W, MARKS_H, GAP = 44, 64, 362, 108, 18, 14

  local ours = {}                               -- row instances that hold a cell of ours (the list reuses them)

  local function node_visible(layer, instance, node, on)
    VRFW.host.menu_command(C.NODE_VISIBLE, layer, node, on, instance)
  end

  local function icon_side(layer, instance, side)
    VRFW.archetype.quad(layer, instance, ICON, -side / 2, side / 2, side, side)
  end

  local function width_of(layer, instance, value)
    return VRFW.text_fold.measure(layer, instance, RIGHT, value) or VRFW.text_fold.width(value, 13)
  end

  -- «Nv. 2 [marks] 1/3 del efecto»: one text, spaces where the marks stand
  local function draw_level(layer, instance, x)
    local A = VRFW.archetype
    local level = A.text("archetype_level", string.format("%d", x.rank))
    local share = A.text("archetype_share", string.format("%d", #list))
    local space = math.max(1, width_of(layer, instance, "0 0") - width_of(layer, instance, "00"))
    local spaces = math.ceil((MARKS_W + 2 * GAP) / space)
    set_text(layer, instance, RIGHT, level .. string.rep(" ", spaces) .. share)
    local right = RIGHT_X - width_of(layer, instance, share) - (spaces * space - MARKS_W) / 2
    A.sprite(layer, instance, A.ICONS_LG, LEVELS[math.max(0, math.min(x.rank, #LEVELS))], MARKS_SLOT)
    A.quad(layer, instance, MARKS, right - MARKS_W, MARKS_H / 2, MARKS_W, MARKS_H)
  end

  local function hide_meshes(layer, instance, meshes)
    for _, mesh in ipairs(meshes) do
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, mesh, false, instance)
    end
  end

  local function draw_cell(layer, instance, place)
    local A = VRFW.archetype
    local x = read_list()[place]
    node_visible(layer, instance, CELL, x ~= nil)
    if x == nil then return end
    -- (showing the cell shows every piece below it: these are put away after it, and no node is shown later)
    for _, node in ipairs(OFF_NODES) do node_visible(layer, instance, node, false) end
    hide_meshes(layer, instance, OFF_MESHES)
    hide_meshes(layer, instance, CLOSED_MESHES)
    A.sprite(layer, instance, ROW_ATLAS, ROW_PICTURE, ROW_PICTURE)
    A.sprite(layer, instance, ROW_ATLAS, SQUARE, SQUARE)
    A.sprite(layer, instance, A.ICONS_LG, A.icon(x.number), ICON_SLOT)
    icon_side(layer, instance, ICON_SIDE)
    set_text(layer, instance, NAME, A.name(x.number))
    draw_level(layer, instance, x)
  end

  -- a row of the game in an instance that held a cell of ours
  local function give_back(layer, instance)
    node_visible(layer, instance, CELL, true)
    hide_meshes(layer, instance, CLOSED_MESHES)
    icon_side(layer, instance, GAME_ICON_SIDE)
    set_text(layer, instance, RIGHT, "")
    VRFW.archetype.hide(layer, instance, MARKS_SLOT)
  end

  VRFW.host.wrap_once("UpdateListItem", "VRFW.archetype_cells", function(orig, layer, instance, effect, value, ...)
    local key = layer .. ":" .. instance
    if effect == EFFECT then
      ours[key] = true
      return draw_cell(layer, instance, math.floor(value + 0.5))
    end
    if ours[key] then
      ours[key] = nil
      give_back(layer, instance)
    end
    return orig(layer, instance, effect, value, ...)
  end)
end
