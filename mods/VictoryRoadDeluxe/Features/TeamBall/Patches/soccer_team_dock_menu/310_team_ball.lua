-- The square «Ball» of «Plantilla de equipo», right above CONF. DE EQUIPO (Menus/team_ball_block.toml): the ball the team
-- plays with (docs/framework/ball.md). Basic QOL's dock panel places it; this file draws the team's ball in it on events
-- only (its open, a team switch, the ball screen closing) and opens that screen (Graft/victoryroaddeluxe_ball_menu).
-- Places and sizes: VictoryRoadDeluxe's options.toml [config.team_ball].
if type(VictoryRoadDeluxe) == "table" and type(VictoryRoadDeluxe.TeamChoice) == "table" and VRFW.host ~= nil then
  local C = VictoryRoadDeluxe.TeamChoice
  local MOD, STEM = "VictoryRoadDeluxe", "soccer_team_dock_menu"
  local ID = "VictoryRoadDeluxe.team_ball"
  local K = {
    SCREEN = VRFW.crc32("victoryroaddeluxe_ball_menu"),
    SET = "VictoryRoadDeluxe.TeamBall.set",             -- the ball screen's parameter: the team set
    LIST = VRFW.crc32("team01_02_list_item"),
    LAYER = VRFW.crc32("team_ball_dock_button"), TWIN = VRFW.crc32("team00_14_build_type_icon"),
    BOX = VRFW.crc32("_base_build01"), PICTURE = VRFW.crc32("_icon_build_dmy01"), SLOT = VRFW.crc32("icon_build_dmy01"),
    TITLE_NODE = VRFW.crc32("_gtxt_teambuild01"), TITLE_SLOT = VRFW.crc32("gtxt_teambuild01"),
    TITLE_ATLAS = VRFW.crc32("#/menu/107_vs/vs01/vs01_21/<LG>/vs01_21.g4tx"),   -- the atlas of the title STADIUM
    TITLE = VRFW.crc32("victoryroaddeluxe_gtxt_ball01"),                       -- Images/team_ball_title
    BUILD_NAME = VRFW.crc32("_text_build01"),           -- the copied button's text: this one has none
    NORMAL_ATLAS = VRFW.crc32("#/menu/220_img/team_ball_ui/team_ball_ui.g4tx"), NORMAL = VRFW.crc32("team_ball_ui_normal"),
    TEXT_ROW = VRFW.crc32("VictoryRoadDeluxe.team_ball_row"), TEXT_HELP = VRFW.crc32("VictoryRoadDeluxe.team_ball_row_help"),
    AXIS_X = 0, AXIS_Y = 1,
  }
  local kit = nil                  -- the screen kit of the square's icon

  local function log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "team_ball", ...)
  end

  local function setting(name, kind)
    return VRFW.host.config(MOD, "team_ball." .. name, kind)
  end

  -- True while Basic QOL's dock panel can place the square (else the dock list has the row).
  local function placed()
    return type(BasicQOL) == "table" and type(BasicQOL.add_dock_button) == "function"
  end

  -- The item of the ball the team on screen plays with; nil = the game's ball (a team that is not the player's too).
  local function worn_item()
    local set = C.own_set()
    if set == nil then return nil end
    local key = VRFW.host.command(VRFW.commands.VRFW_BALL_GET, set)
    if key == nil or key == "" then return nil end
    local balls = VRFW.host.command(VRFW.commands.VRFW_BALL_LIST)
    for _, ball in ipairs(type(balls) == "table" and balls or {}) do
      if ball.key == key then return ball.item end
    end
    return nil
  end

  -- Node `node` of the square at width x height, centred on the square, its top edge at `top`.
  local function place(node, width, height, top)
    local Menu, Cmd = VRFW.host.menu_command, VRFW.commands
    Menu(Cmd.NODE_POSITION, K.LAYER, 0, node, K.AXIS_X, setting("centre_x", "number") - width / 2)
    Menu(Cmd.NODE_POSITION, K.LAYER, 0, node, K.AXIS_Y, top)
    Menu(Cmd.NODE_SIZE, K.LAYER, 0, node, width, height)
  end

  -- opening: called from the square's own OnOpenLayer, where IS_OPEN_LAYER still answers false for it
  local function dress(opening)
    if not opening and not C.is_open(K.LAYER) then return end
    local Menu, Cmd = VRFW.host.menu_command, VRFW.commands
    Menu(Cmd.SET_MESH_VISIBLE, K.LAYER, K.BOX, true, 0)
    Menu(Cmd.SET_MESH_VISIBLE, K.LAYER, K.PICTURE, true, 0)
    Menu(Cmd.SET_MENU_TEXT_STRING, K.LAYER, K.BUILD_NAME, "", 0)
    Menu(Cmd.SET_SPRITE, K.LAYER, K.TITLE_ATLAS, K.TITLE, K.TITLE_SLOT, 0, 0)
    place(K.TITLE_NODE, setting("title_width", "number"), setting("title_height", "number"), setting("title_y", "number"))
    kit = kit or VRFW.screen_kit.new({ log = log, quad_slot = K.SLOT, quad_mesh = K.PICTURE })
    if opening then kit.reset() end   -- a layer that opens again has no icon yet
    local item = worn_item()
    local side = setting(item ~= nil and "icon" or "normal_icon", "number")
    place(K.PICTURE, side, side, setting("centre_y", "number") + side / 2)
    if item ~= nil then
      kit.icon_on(K.LAYER, 0, item)
    else
      kit.reset()
      Menu(Cmd.SET_SPRITE, K.LAYER, K.NORMAL_ATLAS, K.NORMAL, K.SLOT, 0, 0)
    end
  end

  -- Opens the ball screen for the team on screen, asked on layer `from`.
  local function choose(from)
    C.open({
      screen = K.SCREEN, param = K.SET, open_wait = setting("open_wait", "number"),
      closed = function()
        VRFW.host.command(VRFW.commands.VRFW_BALL_PREVIEW)   -- the native table draws the ball in use again
        dress(false)
      end,
    }, from)
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. "_block", phase = "after", fn = function()
    if placed() then
      BasicQOL.add_dock_button({ id = ID, layer = K.LAYER, help = K.TEXT_HELP, twin = K.TWIN })
    end
  end })
  -- After the dock panel, which puts the nodes of a copied button in the places of the original's.
  VRFW.host.on(STEM, "OnOpenLayer", { id = ID .. "_open", phase = "after", after = "BasicQOL.dock_panel_OnOpenLayer",
    fn = function(_, layer)
      if layer == K.LAYER then dress(true) end
    end })
  VRFW.host.on(STEM, "UpdateTeamDockNo", { id = ID .. "_team", phase = "after", fn = function() dress(false) end })
  VRFW.host.on(STEM, "OnEnter", { id = ID .. "_enter", phase = "around", fn = function(nxt, layer, ...)
    if layer == K.LAYER then
      choose(layer)
      return 1
    end
    return nxt(layer, ...)
  end })
  VRFW.host.on(STEM, "OnDecideFocus", { id = ID .. "_decide", phase = "around", fn = function(nxt, layer, ...)
    if layer == K.LAYER then choose(layer) return end
    return nxt(layer, ...)
  end })

  -- Without Basic QOL the ball is a row of the dock list.
  VRFW.team_dock.half_rows.add({
    id = ID,
    place = "end",
    cells = { { value = "team_ball", name = K.TEXT_ROW, help = K.TEXT_HELP } },
    when = function() return not placed() end,
    decide = function() choose(K.LIST) end,
  })
end
