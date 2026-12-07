-- Discord Rich Presence (docs/framework/discord-presence.md): the match HUD tells the presence the scoreboard's two team
-- names and the match phase when the game sets the scoreboard up, writes a score or swaps the half icon (the game's own
-- calls; the goals are read by the framework from the match). CMND_VRFW_DISCORD_MATCH (own team, rival team, phase).
do
  local MATCH = VRFW.commands.VRFW_DISCORD_MATCH
  local setup = SetupScoreBoard
  local set_score = SetScore
  local set_half = SwapLayerGamePhaseHalfIconTex
  local team_name = GetTextTeamName

  if type(setup) == "function" and type(set_score) == "function" and type(set_half) == "function" and type(team_name) == "function" then
    local phase = 0

    -- Report, then hand back what the game's function returned.
    local function report(...)
      VRFW.host.command(MATCH, team_name(true), team_name(false), phase)
      return ...
    end

    SetupScoreBoard = function(...)
      return report(setup(...))
    end
    VRFW.host.record_wrapper(SetupScoreBoard, setup)

    SetScore = function(...)
      return report(set_score(...))
    end
    VRFW.host.record_wrapper(SetScore, set_score)

    SwapLayerGamePhaseHalfIconTex = function(now, ...)
      phase = tonumber(now) or 0
      return report(set_half(now, ...))
    end
    VRFW.host.record_wrapper(SwapLayerGamePhaseHalfIconTex, set_half)
  else
    VRFW.logger.new("VRFW discord_presence")("the scoreboard functions are missing: no match line on Discord")
  end
end
