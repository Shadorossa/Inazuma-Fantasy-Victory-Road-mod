-- The Battle Bay top menu's Campaign next match request (its Continue, and the Tournament's and the daily challenge's
-- requests on the lent fields, for which the script answers nothing): the Campaign's settings for that match.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VRFW.host.hook_command(VictoryRoadDeluxe.battle_bay_run_match_ids.NEXT_MATCH, function(nxt, id, ...)
  local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_match_campaign)
  if not ok then
    VictoryRoadDeluxe.battle_bay_difficulty_log("Campaign match settings error", tostring(err))
  end
  return nxt(id, ...)
end, "VictoryRoadDeluxe.battle_bay_run_match_top", {menu = true})
