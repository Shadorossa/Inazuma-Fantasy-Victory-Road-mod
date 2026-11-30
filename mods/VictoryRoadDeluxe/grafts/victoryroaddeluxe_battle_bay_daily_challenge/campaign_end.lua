-- The Campaign end window after a daily challenge match: Continue goes back to the Battle Bay top menu (the run's next
-- match is asked there), not on to the Campaign's next match.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
do
  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_end", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if a1 == @crc:cmn03_06_sel_button@ and a2 == 0 then
      if VictoryRoadDeluxe.battle_bay_tournament_call(@crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DAILY_LOADED@) == true then
        VictoryRoadDeluxe.battle_bay_tournament_log("daily: end window: continue -> back to the Battle Bay")
        return decide(a1, 1, ...)
      end
    end
    return decide(a1, a2, ...)
  end })
end
