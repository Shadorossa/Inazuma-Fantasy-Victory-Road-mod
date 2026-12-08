-- The Campaign end window's Continue (the next Campaign match at once; the Tournament and the daily challenge turn it
-- into a way back before it reaches here): the Campaign's settings for that match.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
do
  Wrap("VictoryRoadDeluxe.battle_bay_run_match_end", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if a1 == @crc:cmn03_06_sel_button@ and a2 == 0 then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_run_match_campaign)
      if not ok then
        VictoryRoadDeluxe.battle_bay_difficulty_log("Campaign match settings error", tostring(err))
      end
    end
    return decide(a1, a2, ...)
  end })
end
