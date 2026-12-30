-- BasicQOL team lists, dock side (team_dock_formation_menu): two rows of the team commands window open the celebration
-- list as the shirt numbers or the AI roles of the whole team; the per-player shirt number row is hidden.
@TEAM_LISTS@
do
  local Rows = VRFW.list_rows
  -- The dock's team type: retail OnInit reads (and deletes) it from this parameter.
  local DOCK_TEAM_TYPE_KEY = VRFW.menu_keys.LINEUP_TEAM_TYPE
  -- Row ids of the added rows in the team commands window.
  local SHIRT_NUMBERS_ROW = 100
  local AI_ROLES_ROW = 101

  Lists.dock = {team_type = 0, armed = nil}
  -- The hosted dock screen whose team commands window opens the lists.
  Lists.DOCK_STEM = "team_dock_formation_menu"
  local dock = Lists.dock

  local function read_team_type()
    dock.team_type = VRFW.param.has(DOCK_TEAM_TYPE_KEY) and VRFW.param.get(DOCK_TEAM_TYPE_KEY) or 0
  end

  -- Hands the chosen list to the celebration menu the retail row is about to open; any other opening gets the retail list.
  local function hand_over()
    if dock.armed ~= nil then
      VRFW.param.replace(Lists.MODE_KEY, dock.armed)
      VRFW.param.replace(Lists.TEAM_TYPE_KEY, dock.team_type)
    else
      VRFW.param.clear(Lists.MODE_KEY)
    end
    dock.armed = nil
  end

  local function open_as(mode)
    return function(context)
      dock.armed = mode
      return context.retail(Rows.TEAM_COMMAND.GOAL_CELEBRATION)
    end
  end

  VRFW.host.on(Lists.DOCK_STEM, "OnInit", {id = "BasicQOL.team_lists_team_type", phase = "before", fn = read_team_type})
  -- Retail starts WaitExecPerfromanceChangeMenu (sic) through the global as a coroutine: the host hook wraps that global.
  VRFW.host.on(Lists.DOCK_STEM, "WaitExecPerfromanceChangeMenu", {id = "BasicQOL.team_lists_mode", phase = "before", fn = hand_over})

  -- TEMP (2026-12-24, install 221): the game greyed «Goal Celebration Settings» on a full team, while its two conditions
  -- hold by the save and the tables. Each time the team commands window opens, the answers it reads are logged: the
  -- celebrations whose condition holds, the members of the team, the ones the row counts (staff badges left out), and
  -- that count with either staff badge let in. Remove with the fix.
  local USABLE_CELEBRATIONS = 589837020
  local function trace_celebration_row()
    local set = BasicQOL.team_level ~= nil and BasicQOL.team_level.set or nil
    if type(set) ~= "number" then return end
    local function members(...)
      local ok, count = VRFW.host.command(VRFW.commands.GET_TEAM_SET_INFO, set, 0, 0, ...)
      return tostring(ok) .. "/" .. tostring(count)
    end
    dock.log = dock.log or VRFW.logger.new("BasicQOL celebration row")
    dock.log("set", set, "celebrations", tostring((VRFW.host.command(USABLE_CELEBRATIONS, 1))), "members", members(),
      "counted", members(false, false, false, true), "with coaches", members(false, true, false, true),
      "with managers", members(false, false, true, true))
  end
  VRFW.host.on(Lists.DOCK_STEM, "OpenSelectTeamMemberControlSubWindowCore",
    {id = "BasicQOL.team_lists_celebration_trace", phase = "before", fn = trace_celebration_row})

  Rows.hide(Rows.PLAYER_COMMANDS, {id = "BasicQOL.player_shirt_number", row = Rows.PLAYER_COMMAND.SHIRT_NUMBER})
  Rows.add(Rows.TEAM_COMMANDS, {id = "BasicQOL.shirt_numbers", row = SHIRT_NUMBERS_ROW,
    text = @crc:basicqol_shirt_numbers_row@, run = open_as(Lists.SHIRT_NUMBERS)})
  Rows.add(Rows.TEAM_COMMANDS, {id = "BasicQOL.ai_roles", row = AI_ROLES_ROW, after = SHIRT_NUMBERS_ROW,
    text = @crc:basicqol_ai_roles_row@, run = open_as(Lists.AI_ROLES)})
end
