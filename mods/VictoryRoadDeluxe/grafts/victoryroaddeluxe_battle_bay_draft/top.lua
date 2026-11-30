-- OnInit reads the campaign block.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft_top_menu = {
  SYNC = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_SYNC@,
}

-- The logger (VRFW.logger) is created on the first call.
function VictoryRoadDeluxe.battle_bay_draft_top_log(...)
  VictoryRoadDeluxe.battle_bay_draft_top_menu.logger = VictoryRoadDeluxe.battle_bay_draft_top_menu.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_draft_top")
  VictoryRoadDeluxe.battle_bay_draft_top_menu.logger(...)
end

function VictoryRoadDeluxe.battle_bay_draft_top_sync()
  VictoryRoadDeluxe.battle_bay_draft_top_log("sync", funcLuaCommand(VictoryRoadDeluxe.battle_bay_draft_top_menu.SYNC))
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_top", "OnInit", { around = function(init, ...)
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_top_sync)
    if not ok then
      VictoryRoadDeluxe.battle_bay_draft_top_log("sync error", tostring(err))
    end
    return init(...)
  end })
end
