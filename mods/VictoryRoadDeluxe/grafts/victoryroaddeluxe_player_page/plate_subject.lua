-- This screen shows the player plate (personal_plate_menu) for its focused cell and tells the plate's script when that
-- cell has no player. The screen hides the plate's own layers itself (retail SetVisiblePersonalPlateLayerAll(false) on
-- an empty cell, run in this script), which the plate's script never hears; the layers the player page block draws
-- (band, slant, own passive card, passive strips, dots) then kept the last player's page (owner 2026-12-11, team dock
-- «Formación»). Event-driven: one menu event per hide and per player the screen shows, nothing per frame.
do
  local stem = VRFW.host.script()
  local function tell(shown)
    VRFW.menu_event.emit(VictoryRoadDeluxe.PLATE_SUBJECT_EVENT, shown)
  end
  VRFW.host.on(stem, "SetVisiblePersonalPlateLayerAll", {id = "VictoryRoadDeluxe.plate_subject.hide", phase = "after",
    fn = function(_, shown)
      tell(shown == true)
    end})
  -- the two fills of a focused player's plate header (a player, the coach)
  for _, point in ipairs({"UpdateCharaStatusPlateInfo", "UpdateLeaderCharaStatusInfo"}) do
    VRFW.host.on(stem, point, {id = "VictoryRoadDeluxe.plate_subject." .. point, phase = "after",
      fn = function()
        tell(true)
      end})
  end
end
