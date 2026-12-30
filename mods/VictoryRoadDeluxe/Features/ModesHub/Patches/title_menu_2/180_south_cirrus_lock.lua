-- VictoryRoadDeluxe: the main menu's «South Cirrus school» button is locked until the setting `south_cirrus.open` is on
-- (`locked` of Features/ModesHub/Menus/south_cirrus_title_row.toml; the title row calls it).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.south_cirrus_button = VictoryRoadDeluxe.south_cirrus_button or {}

--- VictoryRoadDeluxe.south_cirrus_button.locked(): whether the main menu's «South Cirrus school» button is locked.
function VictoryRoadDeluxe.south_cirrus_button.locked()
  return VRFW.host.config("VictoryRoadDeluxe", "south_cirrus.open", "boolean") ~= true
end
