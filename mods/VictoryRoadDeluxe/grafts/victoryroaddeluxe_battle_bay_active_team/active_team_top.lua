-- The Battle Bay top menus' part: before the menu opens, each running run's Personal Teams tile keeps its template, the
-- Personal Teams tiles are mirrored (a saved Campaign of a tile whose team has no 11 starters ends), and the active team is
-- mirrored onto the Active team tile.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
do
  Wrap("VictoryRoadDeluxe.battle_bay_active_team_top", "OnInit", { around = function(init, ...)
    local B = VictoryRoadDeluxe.battle_bay_active_team
    local ok_docks, why_docks = pcall(function()
      VictoryRoadDeluxe.battle_bay_personal_runs_hold("hub opened")
      B.page = 0
      VictoryRoadDeluxe.battle_bay_personal_docks_sync("hub opened")
      VRFW.host.command(B.SYNC)
    end)
    if not ok_docks then
      VictoryRoadDeluxe.battle_bay_active_team_log("personal teams error", tostring(why_docks))
    end
    local r = table.pack(init(...))
    -- after the menu opened: a played Tournament or League match has given the Campaign its fields back
    VictoryRoadDeluxe.battle_bay_play_run_sets("battle bay hub")
    local ok, why = pcall(VictoryRoadDeluxe.battle_bay_active_team_sync, "hub opened")
    if not ok then
      VictoryRoadDeluxe.battle_bay_active_team_log("hub sync error", tostring(why))
    end
    return table.unpack(r, 1, r.n)
  end })
end
