-- This screen's header shows the player's own position (_all/100_victoryroaddeluxe_header_position.lua).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.header_position_wanted = true
if type(VictoryRoadDeluxe.enable_header_position) == "function" then
  VictoryRoadDeluxe.enable_header_position()
end
