-- A run's settings on each of its matches (Campaign, Draft, Tournament, League): the script battle_bay_run_settings.lua
-- answers the level and the commentator of the next match (and writes its music into the match request); the level is
-- asked for that match on the row «Rival difficulty», the commentator set where the game reads it. A run started before
-- the settings existed gets no answer and plays as before (the stored rival level, the game's commentator).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_run_match_ids = {
  MATCH = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_MATCH@,
  CAMPAIGN_MATCH = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_RUN_SETTINGS_CAMPAIGN_MATCH@,
  LOCAL_SIDES = "coop", -- a run's rule of local sides (VRFW.side_select.use_rule): people in the player's team only
  COMMENTATOR = 4223057703 --[[the match's commentator param (retail SetSelectCommentatorId)]],
  NEXT_MATCH = 2227512519 --[[the Campaign next match request (bb_stadium_top_menu)]],
}

-- Applies the answer of a settings command: level name and commentator id (false: nothing to apply).
function VictoryRoadDeluxe.battle_bay_run_match_apply(ok, level, commentator)
  if not ok or type(level) ~= "string" then
    return false
  end
  VictoryRoadDeluxe.battle_bay_difficulty_play(level)
  if type(commentator) == "number" and commentator ~= 0 then
    funcLuaCommand(VRFW.commands.PARAM_SET, VictoryRoadDeluxe.battle_bay_run_match_ids.COMMENTATOR, 0, commentator, 1)
  end
  return true
end

-- The next match of the run whose settings text is `text` (a Tournament or League run).
function VictoryRoadDeluxe.battle_bay_run_match(text)
  VRFW.side_select.use_rule(VictoryRoadDeluxe.battle_bay_run_match_ids.LOCAL_SIDES)
  if type(text) ~= "string" then
    return false
  end
  return VictoryRoadDeluxe.battle_bay_run_match_apply(VRFW.host.try_command(VictoryRoadDeluxe.battle_bay_run_match_ids.MATCH, text))
end

-- The Campaign's next match (nothing when another mode borrows its fields or the Campaign keeps no settings).
function VictoryRoadDeluxe.battle_bay_run_match_campaign()
  VRFW.side_select.use_rule(VictoryRoadDeluxe.battle_bay_run_match_ids.LOCAL_SIDES)
  return VictoryRoadDeluxe.battle_bay_run_match_apply(VRFW.host.try_command(VictoryRoadDeluxe.battle_bay_run_match_ids.CAMPAIGN_MATCH))
end
