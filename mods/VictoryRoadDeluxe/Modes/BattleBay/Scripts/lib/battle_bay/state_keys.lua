--- Library: the state keys and signals the Battle Bay scripts tell each other about the runs with: the Campaign, the
--- Tournament and the League, each with a saved run of its own (Code/battle_bay_tournament.toml declares the keys).
local Block = require "lib/battle_bay/campaign_block"

local Keys = {
  -- The modes a team is played in for a whole run, in the order the Draft looks for a drafted squad to show.
  MODES = { "campaign", "tournament", "league" },
  -- 1 while a Tournament or League is armed: the next start of the Campaign grid draws its run
  TOURNAMENT_ARMED = "VictoryRoadDeluxe.battle_bay_tournament.armed",
  -- the player team of each mode's running run (0 when none runs); the Campaign's is in its own fields (campaign_block.lua)
  RUN_TEAM = {
    tournament = "VictoryRoadDeluxe.battle_bay_tournament.player_team",
    league = "VictoryRoadDeluxe.battle_bay_league.player_team",
  },
}

--- The signal «a run of `mode` started with the Draft team».
function Keys.draft_run_started(mode)
  return "VictoryRoadDeluxe.battle_bay_draft_run_started." .. mode
end

--- The signal «the run of `mode` needs its drafted squad on the Draft tile's rows».
function Keys.draft_run_squad(mode)
  return "VictoryRoadDeluxe.battle_bay_draft_run_squad." .. mode
end

--- The signal «the drafted squad of the run of `mode` is not stored».
function Keys.draft_lost(mode)
  return "VictoryRoadDeluxe.battle_bay_draft_lost." .. mode
end

--- The player team of the running run of `mode` (one of Keys.MODES), 0 when none runs, nil when the game's
--- session cannot be read now. The Campaign's comes from its own fields, kept while another mode borrows them.
function Keys.run_team(mode)
  if Keys.RUN_TEAM[mode] == nil then
    local block = Block.campaign()
    if block == nil then
      return Block.read() ~= nil and 0 or nil
    end
    return VRFW.ids.unsigned(block.player or 0)
  end
  local ok, value = pcall(VRFW.state.get, Keys.RUN_TEAM[mode])
  return ok and type(value) == "number" and VRFW.ids.unsigned(value) or 0
end

return Keys
