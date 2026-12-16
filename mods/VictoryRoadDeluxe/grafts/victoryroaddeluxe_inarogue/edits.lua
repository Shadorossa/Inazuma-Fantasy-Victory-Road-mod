--@section title_menu_2.OnInit.InarogueBefore
  VictoryRoadDeluxe.InaRogue.slot_changed() -- EVT INAROGUE: INAROGUE's slot asked again by this title instance

--@section title_menu_2

-- EVT INAROGUE: in INAROGUE's slot (the INAROGUE save) the title's mode list is never shown, not even for one frame
do
  local inarogue_ir_open_layer = OnOpenLayer
  function OnOpenLayer(a1, a2)
    local r = table.pack(inarogue_ir_open_layer(a1, a2))
    if VictoryRoadDeluxe.InaRogue.in_rogue_slot() then
      VictoryRoadDeluxe.InaRogue.hide_layer(a1)
    end
    return table.unpack(r, 1, r.n)
  end
  for _, name in ipairs({"OpenVroadNoticeWindow", "OpenTournamentDeliveryUpdate", "UpdateTitleMenuFirstOpen",
                         "CheckInviteReceive"}) do
    VictoryRoadDeluxe.InaRogue.block_in_rogue_slot(name)
  end
end

--@section title_main.SwitchCaseTitleFade.Inarogue
  local inarogue_ir_rs, inarogue_ir_act = nil, nil -- EVT INAROGUE: INAROGUE's slot = black fade (no white flash)
  pcall(function() inarogue_ir_rs, inarogue_ir_act = funcLuaCommand(@crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@) end)
  if type(inarogue_ir_rs) == "number" and inarogue_ir_rs == inarogue_ir_act then
    funcLuaCommand(VRFW.commands.FADE, 1, 0.3)
  else
    funcLuaCommand(VRFW.commands.WHITE_FADE, 1, 0.3)
  end
  n16 = 9
