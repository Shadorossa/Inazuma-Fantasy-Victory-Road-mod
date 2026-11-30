-- BasicQOL team dock: the per-player command window is a one-column list in a fixed row order, without the rows the
-- team commands window and the pad already cover (move, AI role, build change).
BasicQOL = BasicQOL or {}
if BasicQOL.player_commands == nil then
  local C = VRFW.commands
  local Rows = VRFW.list_rows
  local OWNER = "BasicQOL.player_commands"
  local P = {
    -- The retail callback name of the per-player window.
    CALLBACK = "CallbackCloseSelectCharaSetting",
    -- The retail sub window types: the two-column grid the game opens, and the one-column list.
    GRID_KIND = 26,
    LIST_KIND = 0,
    -- The retail size code of a one-column list by its row count (sub_window_group getMaxParamNum).
    SIZE_BY_ROWS = { [1] = 0, [2] = 0, [3] = 1, [4] = 2, [5] = 6, [6] = 3, [7] = 7, [8] = 8, [9] = 4 },
    -- The place the retail opener gives a tall grid, and the row count it calls tall.
    TALL_POSITION = { 500, -190 },
    TALL_ROWS = 6,
    rows = nil,
  }
  BasicQOL.player_commands = P

  local command = Rows.PLAYER_COMMAND
  Rows.hide(Rows.PLAYER_COMMANDS, { id = "BasicQOL.player_move", row = command.MOVE })
  Rows.hide(Rows.PLAYER_COMMANDS, { id = "BasicQOL.player_ai_role", row = command.AI_ROLE })
  Rows.hide(Rows.PLAYER_COMMANDS, { id = "BasicQOL.player_build", row = command.BUILD })
  Rows.order(Rows.PLAYER_COMMANDS, { id = "BasicQOL.player_commands_order",
    rows = { command.SKILL_TABLE, command.EQUIPMENT, command.INHERITED_PASSIVES, command.CAPTAIN } })

  -- The game's window opener: the per-player grid opens as a list of the size its row count asks for.
  local function wrap_window_opener()
    if P.open_sub_window ~= nil or type(MENU_DEF) ~= "table" or type(MENU_DEF.OpenSubWindow) ~= "function" then
      return
    end
    P.open_sub_window = MENU_DEF.OpenSubWindow
    MENU_DEF.OpenSubWindow = function(callback, focus_callback, count, texts, size, title, grey, focus, b1, b2, kind, ...)
      if callback == P.CALLBACK and kind == P.GRID_KIND and P.SIZE_BY_ROWS[count] ~= nil then
        P.rows = count
        size, kind = P.SIZE_BY_ROWS[count], P.LIST_KIND
      end
      return P.open_sub_window(callback, focus_callback, count, texts, size, title, grey, focus, b1, b2, kind, ...)
    end
  end
  VRFW.host.on("team_dock_formation_menu", "OnInit",
    { id = OWNER .. ".window_opener", phase = "before", fn = wrap_window_opener })

  -- The retail opener places the window for a grid: a tall list goes where the retail puts a tall grid.
  VRFW.host.wrap_once("OpenSubWinSelectCharaSetting", OWNER, function(prev, ...)
    P.rows = nil
    local r = table.pack(prev(...))
    local rows = P.rows
    P.rows = nil
    if rows ~= nil and rows >= P.TALL_ROWS then
      funcLuaCommand(C.SET_SUB_WINDOW_POSITION, P.TALL_POSITION[1], P.TALL_POSITION[2])
    end
    return table.unpack(r, 1, r.n)
  end)
end
