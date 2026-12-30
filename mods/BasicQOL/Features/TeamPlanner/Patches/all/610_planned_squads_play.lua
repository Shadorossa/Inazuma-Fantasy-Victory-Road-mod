-- lua_patch.scope: menus (hooks the game's two team checks, which any menu that starts a match may ask)
-- A squad whose empty starter places are all planned can play: the game's team checks take those places for filled. The
-- planned players join the match when the game builds the team (Features/TeamPlanner/Scripts/team_planner.lua). The menus
-- of the online matches keep the game's answer: the rival's PC does not know the planned players.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.planned_squads_play == nil then
  local Cmd = VRFW.commands
  local OWNER = "BasicQOL.planned_squads_play"
  local STEM = VRFW.host.stem()
  local EMPTY_PLACE = 2   -- TEAM_MEMBER_CHECK's answer: a starter place holds no player
  BasicQOL.planned_squads_play = true

  local real_only = nil
  -- Whether this menu starts online matches ([config.team_planner] real_only_menus: the starts of their names).
  local function is_real_only()
    if real_only == nil then
      real_only = false
      for _, start in ipairs({ VRFW.host.config("BasicQOL", "team_planner.real_only_menus", "string") }) do
        real_only = real_only or tostring(STEM):sub(1, #start) == start
      end
    end
    return real_only
  end

  -- Whether planned players fill every empty starter place of squad (set, ty).
  local function plans_fill(set, ty)
    return type(set) == "number" and not is_real_only()
      and VRFW.host.command(Cmd.BASICQOL_TP_FILLS, set, type(ty) == "number" and ty or 0) == true
  end

  VRFW.host.hook_command(Cmd.TEAM_CAN_BE_ACTIVE, function(nxt, id, set, ty, ...)
    local answer = table.pack(nxt(id, set, ty, ...))
    if answer[1] == false and plans_fill(set, ty) then
      return true
    end
    return table.unpack(answer, 1, answer.n)
  end, OWNER)

  VRFW.host.hook_command(Cmd.TEAM_MEMBER_CHECK, function(nxt, id, set, ty, ...)
    local answer = table.pack(nxt(id, set, ty, ...))
    if answer[1] == EMPTY_PLACE and plans_fill(set, ty) then
      VRFW.host.command(Cmd.BASICQOL_TP_COUNT_PLANNED, true)
      answer = table.pack(pcall(nxt, id, set, ty, ...))
      VRFW.host.command(Cmd.BASICQOL_TP_COUNT_PLANNED, false)
      if not answer[1] then
        error(answer[2], 0)
      end
      return table.unpack(answer, 2, answer.n)
    end
    return table.unpack(answer, 1, answer.n)
  end, OWNER)
end
