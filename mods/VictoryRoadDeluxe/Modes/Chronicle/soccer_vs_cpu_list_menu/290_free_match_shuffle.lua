if VRFW.host ~= nil then
  local SHUFFLE = VRFW.commands.VICTORYROADDELUXE_FREE_MATCH_SHUFFLE
  local ITEM = VRFW.ids.crc32("mainmenu90_19_vs_cpu_list_item")

  local log = VRFW.logger.new("VictoryRoadDeluxe free_match_shuffle")

  -- the command answers how many teams it dealt (0: nothing to deal) and logs a team it could not deal itself; only a
  -- call that did not run is this menu's to report
  local function deal()
    local ran, why = VRFW.host.try_command(SHUFFLE)
    if not ran then log("shuffle command failed:", tostring(why)) end
  end

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnInit", {
    id = "VictoryRoadDeluxe.FreeMatchShuffle", phase = "before",
    fn = function()
      deal()
    end,
  })

  VRFW.host.on("soccer_vs_cpu_list_menu", "OnChangeFocus", {
    id = "VictoryRoadDeluxe.FreeMatchShuffle", phase = "before",
    fn = function(a1)
      if a1 == ITEM then
        deal()
      end
    end,
  })
end
