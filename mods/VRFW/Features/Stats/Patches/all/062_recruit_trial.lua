-- lua_patch.scope: every (a cross-VM call target: the contact map calls "VRFW.recruit_trial" in its hub menu's VM)

-- VRFW › recruit trial: the global "VRFW.recruit_trial" (one key with the dot in it) the contact map calls through the
-- cross-menu call to start a recruit trial match (062_recruit.lua is the RECRUIT library, loaded on first use).
do
  local NAME = "VRFW.recruit_trial"
  local GAME_RIVAL = VRFW.commands.GAME_RIVAL_TEAM   -- (game, difficulty) -> has, the match row's rival team
  local GAME_STADIUM = VRFW.commands.VRFW_RECRUIT_GAME_STADIUM     -- (game) -> map crc (0 = none)

  -- Starts a recruit trial match from the menu VM; answers true when it started.
  local function Trial(friendly, game, difficulty, tag, sub, objective, friendly_team)
    if type(VRFW.match_start) ~= "table" or type(VRFW.match_start.start) ~= "function" or type(friendly) ~= "string" then
      return false
    end
    difficulty = difficulty or 1
    local has, rival = VRFW.host.command(GAME_RIVAL, game, difficulty)   -- (has, team), as the retail menus read it
    rival = (has == true and type(rival) == "number" and rival ~= 0) and rival or nil
    local stadium = VRFW.host.command(GAME_STADIUM, game)
    stadium = (type(stadium) == "number" and stadium ~= 0) and stadium or nil
    local ok, started, why = pcall(VRFW.match_start.start, {friendly = friendly, game = game, difficulty = difficulty,
      tag = tag, sub = sub, objective = objective, rival = rival, stadium = stadium,
      set = function() return VRFW.match_start.pachanga_team(friendly_team) end,
      overrides = rival and {{"teams.rival.team", rival}} or nil, settle = 20, black = false})
    VRFW.recruit.log("trial start", friendly, game, difficulty, tag, sub, objective, "rival", tostring(rival),
      "stadium", tostring(stadium), tostring(ok), tostring(started), tostring(why))
    return ok and started == true
  end

  if rawget(_ENV, NAME) == nil then
    rawset(_ENV, NAME, Trial)
  end
end
