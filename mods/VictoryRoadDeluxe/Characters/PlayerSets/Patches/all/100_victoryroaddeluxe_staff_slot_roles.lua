-- lua_patch.scope: every (the formation include asks the game's staff slot rule in about 45 menus)
-- The role follows the team slot of the team the game checks (Characters/PlayerSets/Scripts/board_role.lua): before the
-- game's staff slot rule answers for a player of a team (CMND_CHECK_TEAM_CHARA_ORGANIZATION, asked for each card a
-- formation screen draws and for its error line), the player takes the role of his slot in that team, so the answer and
-- the lineup's «Aceptar» see the roles of the team shown, whichever team set or team (11v11, 5v5) it is. The game's
-- whole-team check (CMND_TEAM_MEMBER_CHECK, MENU_DEF.IsRequestToDisplayTeamDockMemberErrorMessage: the active team at the
-- team list's Back and edit rows, a match's start screens) reads every member's badge without that rule: before it
-- answers, every member of the team it checks takes the role of his slot there, so a team list that shows another team
-- set (whose slots gave the roles meanwhile) never fails the active team.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.staff_slot_roles == nil then
  local R = {
    OWNER = "VictoryRoadDeluxe.staff_slot_roles",
    CHECK = VRFW.commands.CHECK_TEAM_CHARA_ORGANIZATION,         -- (handle, team set, team) -> code, staff detail
    FOLLOW = VRFW.commands.VICTORYROADDELUXE_FOLLOW_SLOT_ROLE,    -- (handle, team set, team) -> role worn | false
    TEAM_CHECK = VRFW.commands.TEAM_MEMBER_CHECK,                 -- (team set, team, flag) -> error code, 0 when none
    FOLLOW_TEAM = VRFW.commands.VICTORYROADDELUXE_FOLLOW_TEAM_ROLES, -- (team set, team) -> roles changed | false
    -- Inside the mods' default hooks (priority 0), so a hook that maps a listed row to its real team set (BasicQOL
    -- team templates) has run: the roles follow the team set the game really checks.
    TEAM_CHECK_PRIORITY = 100,
  }
  --- Victory Road Deluxe: the role of the team slot put on at the game's staff slot check.
  VictoryRoadDeluxe.staff_slot_roles = R

  if type(VRFW.host) == "table" and type(VRFW.host.hook_command) == "function" then
    VRFW.host.hook_command(R.CHECK, function(nxt, id, handle, set, team, ...)
      if type(handle) == "number" and handle ~= 0 and type(set) == "number" and type(team) == "number" then
        VRFW.host.command(R.FOLLOW, handle, set, team)
      end
      return nxt(id, handle, set, team, ...)
    end, R.OWNER)
    VRFW.host.hook_command(R.TEAM_CHECK, function(nxt, id, set, team, ...)
      if type(set) == "number" and set >= 0 and type(team) == "number" then
        VRFW.host.command(R.FOLLOW_TEAM, set, team)
      end
      return nxt(id, set, team, ...)
    end, R.OWNER .. ".team", { priority = R.TEAM_CHECK_PRIORITY })
  else
    VRFW.logger.new(R.OWNER)("no command hooks in this menu: the staff slot check reads the roles as they are")
  end
end
