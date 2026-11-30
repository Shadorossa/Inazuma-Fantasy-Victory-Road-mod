-- Campaign end window
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_end", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if a1 == @crc:cmn03_06_sel_button@ and a2 == 0 then
      local t = VictoryRoadDeluxe.battle_bay_tournament_info()
      if t.active and t.loaded then   -- a tournament match, not a campaign match while a tournament exists
        VictoryRoadDeluxe.battle_bay_tournament_log("end window: continue -> back to the Battle Bay (tournament)")
        return decide(a1, 1, ...)
      end
    end
    return decide(a1, a2, ...)
  end })
end

-- A won match that ends the run (INFO ends_run)
VictoryRoadDeluxe.battle_bay_tournament_end_window = {
  BUTTON = @crc:cmn03_06_sel_button@,
  TELOP = @crc:vs11_03_next_stage_telop@,
  NEXT_TEXT = 1834965033 --[[menu_text row 0x6D5F5829: Next]],
  TEXT_OFF = @crc:_text_cmd_off01@,
  TEXT_ON = @crc:_text_cmd_on01@,
  FOCUS_NEXT = @crc:CMD_FCS_NEXT@,
  LIST_COUNT = @crc:CMND_RUN_PHOTO_START_INFO@,
  SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
}

function VictoryRoadDeluxe.battle_bay_tournament_end_window_only_next()
  local t = VictoryRoadDeluxe.battle_bay_tournament_info()
  return t.active == true and t.loaded == true and t.ends_run == true
end

-- Layers hidden in that case
function VictoryRoadDeluxe.battle_bay_tournament_end_window_hides_layer(layer, instance)
  local W = VictoryRoadDeluxe.battle_bay_tournament_end_window
  return layer == W.TELOP or (layer == W.BUTTON and instance == 1)
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_end", "OnSetupLayer", { around = function(setup_layer, a1, a2, ...)
    local r = table.pack(setup_layer(a1, a2, ...))
    local W = VictoryRoadDeluxe.battle_bay_tournament_end_window
    if (a1 == W.BUTTON or a1 == W.TELOP) and VictoryRoadDeluxe.battle_bay_tournament_end_window_only_next() then
      if VictoryRoadDeluxe.battle_bay_tournament_end_window_hides_layer(a1, a2) then
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
      elseif a2 == 0 then
        funcLuaMenuCommand(W.LIST_COUNT, a1, 1)
        funcLuaMenuCommand(VRFW.commands.FOCUS_KEY_ENABLE, a1, W.FOCUS_NEXT, false)
        local text = funcLuaCommand(@crc:CMND_TEXT_GET@, W.NEXT_TEXT)
        funcLuaMenuCommand(W.SET_TEXT, a1, W.TEXT_OFF, text, a2)
        funcLuaMenuCommand(W.SET_TEXT, a1, W.TEXT_ON, text, a2)
        VictoryRoadDeluxe.battle_bay_tournament_log("end window: no match left in the run, only Next")
      end
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_tournament_end", "OnOpenLayer", { around = function(open_layer, a1, a2, ...)
    local r = table.pack(open_layer(a1, a2, ...))
    if VictoryRoadDeluxe.battle_bay_tournament_end_window_hides_layer(a1, a2) and VictoryRoadDeluxe.battle_bay_tournament_end_window_only_next() then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2, false)
    end
    return table.unpack(r, 1, r.n)
  end })
end
