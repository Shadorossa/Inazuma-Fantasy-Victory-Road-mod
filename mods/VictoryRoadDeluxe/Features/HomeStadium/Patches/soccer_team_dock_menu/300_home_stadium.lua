if type(VictoryRoadDeluxe) == "table" and type(VictoryRoadDeluxe.HomeStadium) == "table" and type(VictoryRoadDeluxe.HomeStadium.stadiums) == "function" then
  local H = VictoryRoadDeluxe.HomeStadium
  local C = VictoryRoadDeluxe.TeamChoice   -- the choices of a team (290_team_choice.lua)
  local K = {
    LIST = VRFW.crc32("team01_02_list_item"),
    -- commands
    SPRITE = VRFW.commands.SET_SPRITE, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, TEXT_SET = VRFW.commands.SET_MENU_TEXT_STRING,
    TEXT_ROW = VRFW.crc32("VictoryRoadDeluxe.home_stadium_row"),
    TEXT_HELP = VRFW.crc32("VictoryRoadDeluxe.home_stadium_row_help"),
    TEXT_NONE = VRFW.crc32("VictoryRoadDeluxe.home_stadium_none"),
    MAP_NAME = VRFW.commands.GET_MAP_NAME,      -- CMND_GET_MAP_NAME (map)
    LOGS = 12,
  }
  local logs = 0

  local function once(...)
    if logs < K.LOGS then
      logs = logs + 1
      H.log(...)
    end
  end

  -- the stadium of a team that is not the player's (0 = none); nil for his own team
  local function foreign_stadium()
    local foreign = C.foreign_team()
    return foreign ~= nil and (foreign.stadium or 0) or nil
  end

  -- The «Estadio local» block above FORMACIÓN (Menus/home_stadium_block.toml, owner 2026-12-06): Basic QOL's dock panel
  -- places it (a twin of the FORMACIÓN box and as wide; the ball's square is at its right: owner 2026-12-24);
  -- this file writes its title and the team's stadium on events only (its open, a team switch, its screen closing)
  -- and opens the screen of the choice on Enter (Graft/victoryroaddeluxe_stadium_menu).
  local B = {
    LAYER = VRFW.crc32("home_stadium_dock_button"),
    FORMATION = VRFW.crc32("team00_12_formation_style"),
    TITLE_ATLAS = VRFW.crc32("#/menu/107_vs/vs01/vs01_21/<LG>/vs01_21.g4tx"),   -- the VS screen's stadium title
    TITLE = VRFW.crc32("victoryroaddeluxe_gtxt_home_stadium01"),   -- gtxt_stadium01 re-centred on a 480x72 canvas (Images/home_stadium_title)
    TITLE_SLOT = VRFW.crc32("gtxt_formation01"),     -- the copied box's title slot
    NAME_NODE = VRFW.crc32("_text_formation01"),     -- its gold text
    BOX = VRFW.crc32("_base_formation01"),
    BOX_BLANK = VRFW.crc32("_base_formation_blank_stop01"),
  }

  -- True while Basic QOL's dock panel can place the block (else the dock list row stays).
  local function block_placed()
    return type(BasicQOL) == "table" and type(BasicQOL.add_dock_button) == "function"
  end

  -- opening: called from the block's own OnOpenLayer, where IS_OPEN_LAYER still answers false for it
  local function dress_block(why, opening)
    if not opening and not C.is_open(B.LAYER) then return end
    VRFW.host.menu_command(K.MESH_VISIBLE, B.LAYER, B.BOX, true, 0)
    VRFW.host.menu_command(K.MESH_VISIBLE, B.LAYER, B.BOX_BLANK, false, 0)
    VRFW.host.menu_command(K.SPRITE, B.LAYER, B.TITLE_ATLAS, B.TITLE, B.TITLE_SLOT, 0, 0)
    local set = C.shown_set()
    if type(set) ~= "number" then return end
    local map = foreign_stadium() or H.get(set)
    local name = nil
    if map ~= 0 then
      local n = VRFW.host.command(K.MAP_NAME, map)
      name = type(n) == "string" and n or nil
    end
    VRFW.host.menu_command(K.TEXT_SET, B.LAYER, B.NAME_NODE, name or VRFW.host.text(K.TEXT_NONE) or "", 0)
    once("dock: block team", set, "stadium", string.format("0x%08X", map), "(" .. tostring(why) .. ")")
  end

  -- opens the screen where the team on screen picks its home stadium, asked on layer `from`
  local function choose(from)
    C.open({
      screen = VRFW.crc32("victoryroaddeluxe_stadium_menu"),
      param = "VictoryRoadDeluxe.HomeStadium.set",
      open_wait = VRFW.host.config("VictoryRoadDeluxe", "home_stadium.open_wait", "number"),
      closed = function() dress_block("screen closed") end,
    }, from)
  end

  -- Without Basic QOL «Home stadium» is a full row of the dock list, declared on the framework's dock rows
  -- (docs/framework/team-dock.md); with it the block above FORMACIÓN takes its place.
  if type(VRFW.team_dock) == "table" and type(VRFW.team_dock.half_rows) == "table" then
    VRFW.team_dock.half_rows.add({
      id = "VictoryRoadDeluxe.home_stadium",
      place = "end",
      cells = { { value = "home_stadium", name = K.TEXT_ROW, help = K.TEXT_HELP } },
      when = function() return not block_placed() end,
      decide = function() choose(K.LIST) end,
    })
  else
    H.log("dock: VRFW.team_dock.half_rows is missing: no home stadium row")
  end

  if VRFW.host ~= nil then
    local STEM = "soccer_team_dock_menu"
    VRFW.host.on(STEM, "OnInit", { id = "VictoryRoadDeluxe.home_stadium_block", phase = "after", fn = function()
      if block_placed() then
        BasicQOL.add_dock_button({
          id = "VictoryRoadDeluxe.home_stadium", layer = B.LAYER, help = K.TEXT_HELP, twin = B.FORMATION,
        })
      end
    end })
    VRFW.host.on(STEM, "OnOpenLayer", { id = "VictoryRoadDeluxe.home_stadium_block_open", phase = "after",
      fn = function(_, layer)
        if layer == B.LAYER then pcall(dress_block, "open", true) end
      end })
    VRFW.host.on(STEM, "UpdateTeamDockNo", { id = "VictoryRoadDeluxe.home_stadium_block_team", phase = "after",
      fn = function() pcall(dress_block, "team switch") end })
    VRFW.host.on(STEM, "OnEnter", { id = "VictoryRoadDeluxe.home_stadium_block_enter", phase = "around",
      fn = function(nxt, layer, ...)
        if layer == B.LAYER then
          choose(layer)
          return 1
        end
        return nxt(layer, ...)
      end })
    VRFW.host.on(STEM, "OnDecideFocus", { id = "VictoryRoadDeluxe.home_stadium_block_decide", phase = "around",
      fn = function(nxt, layer, ...)
        if layer == B.LAYER then choose(layer) return end
        return nxt(layer, ...)
      end })
  end

end
