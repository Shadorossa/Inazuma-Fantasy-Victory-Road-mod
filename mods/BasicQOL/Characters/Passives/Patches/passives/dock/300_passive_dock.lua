-- BasicQOL passive editor, team dock entry: the row «Inherited Passives» of the player command window opens the
-- passive editor on the player plate for a player whose passives can be configured (docs/mods/basicqol.md, B13).
BasicQOL = BasicQOL or {}
if BasicQOL.passive_dock == nil then
  local C = VRFW.commands
  local Rows = VRFW.list_rows
  local STEM = VRFW.host.script()
  local D = {
    -- The lineup screen's menu object (its input), and its layer group: retail opens the menu object
    -- soccer_formation_menu with the script team_dock_formation_menu, and the screen's layers belong to the group
    -- soccer_formation_menu only with a match team, else to team_dock_formation_menu (soccer_formation_menu_inc
    -- OpenAndWaitTeamSkillParameterMenu: `flag14 and soccer_formation_menu or team_dock_formation_menu`).
    FORMATION_MENU = VRFW.crc32("soccer_formation_menu"),
    DOCK_LAYER_GROUP = VRFW.crc32("team_dock_formation_menu"),
    -- CMND_GET_SOCCER_TEAM_INFO's team of side 0 when no match team exists (OnInitFormationCommon).
    NO_SOCCER_TEAM = 255,
    -- The plate page that shows the passive rows.
    PASSIVE_PAGE = 2,
  }
  BasicQOL.passive_dock = D

  -- Whether the passive configuration is on for a player, and its mode (above 0: some slot can be edited).
  local function info(handle)
    if handle == nil or handle == 0 then
      return false, 0
    end
    local got, mode = VRFW.host.command(C.VRFW_PASSIVE_CONFIG_INFO, handle)
    if type(mode) ~= "number" then
      return false, 0
    end
    return got == true, mode
  end

  local function session()
    local S = BasicQOL.passive_session
    if type(S) == "table" and type(S.run) == "function" then
      return S
    end
    return nil
  end

  --- BasicQOL.passive_dock.layer_group(): the lineup screen's layer group, chosen as retail does (one read at the session's start).
  function D.layer_group()
    local has_team, team = VRFW.host.command(C.GET_SOCCER_TEAM_INFO, 0)
    if has_team == true and team ~= D.NO_SOCCER_TEAM then
      return D.FORMATION_MENU
    end
    return D.DOCK_LAYER_GROUP
  end

  --- BasicQOL.passive_dock.edit(handle): runs an editor session for a player inside the dock's per-player coroutine; false when the player has none.
  function D.edit(handle)
    local on, mode = info(handle)
    local S = session()
    if not on or mode <= 0 or S == nil then
      return false
    end
    if type(ChangePageInfo) == "function" then
      pcall(ChangePageInfo, D.PASSIVE_PAGE)
    end
    -- Only the lineup screen's input goes off and comes back: its guide owner (the dock under it) keeps the input the
    -- game gave it, which is off while the lineup screen is open. The screen's layers are not drawn for the session
    -- (formation faces, bench, header), so the editor list on the plate is the only thing over the left side. They are
    -- hidden (MENU_HIDE), not suspended: the group team_dock_formation_menu is also the menu camera the player page's
    -- 3D model draws through, and a suspended group left the model on another camera, far and small.
    VRFW.menu_input.while_off(D.FORMATION_MENU, S.run, handle, g_parentMenuId or 0, { hide_screen = D.layer_group() })
    if type(SetupDefaultFormationButtonGuide) == "function" then
      pcall(SetupDefaultFormationButtonGuide)
    end
    return true
  end

  -- The command rows of a configurable player: the passive row always shows, never greyed, and the retail clear row goes.
  VRFW.host.on(STEM, "GetSelectSettingTypeOrderList", { id = "BasicQOL.passive_dock_rows", phase = "around",
    fn = function(retail_rows, ...)
      local rows = retail_rows(...)
      if type(rows) ~= "table" or Rows == nil or type(GetFormationSelectCharaStHdl) ~= "function" then
        return rows
      end
      local on, mode = info(GetFormationSelectCharaStHdl())
      if not on then
        return rows
      end
      local command = Rows.PLAYER_COMMAND
      local out, has_passives = {}, false
      for i = 1, #rows do
        local row = rows[i]
        if row == command.INHERITED_PASSIVES then
          has_passives = true
        end
        if row ~= command.CLEAR_INHERITED_PASSIVE and (mode > 0 or row ~= command.INHERITED_PASSIVES) then
          out[#out + 1] = row
        end
      end
      if mode > 0 then
        if not has_passives then
          out[#out + 1] = command.INHERITED_PASSIVES
        end
        if type(RemoveToGrayoutList) == "function" then
          RemoveToGrayoutList(command.INHERITED_PASSIVES)
        end
      end
      return out
    end })

  if Rows ~= nil then
    Rows.handle(Rows.PLAYER_COMMANDS, { id = "BasicQOL.passive_editor",
      row = Rows.PLAYER_COMMAND.INHERITED_PASSIVES,
      when = function(context)
        local on, mode = info(context.handle)
        return on and mode > 0
      end,
      run = function(context)
        D.edit(context.handle)
      end })
  end
end
