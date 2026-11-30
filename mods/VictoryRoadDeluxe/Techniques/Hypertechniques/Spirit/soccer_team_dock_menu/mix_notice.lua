-- The team dock shows the «Mix partner left the club» notices (Techniques/Hypertechniques/Spirit/all_scripts/mix_notice.lua).
if type(VictoryRoadDeluxe) == "table" and type(VictoryRoadDeluxe.mix_notice) == "table" then
  VictoryRoadDeluxe.mix_notice.attach()
end
