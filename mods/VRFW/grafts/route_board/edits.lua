--@section vs_route_town_menu.OpenCommandSelect.RouteBoard
  elseif VRFW.route_board.is_command(n34) then -- VRFW route_board
    if not VRFW.route_board.command(n34, a1) then
      funcLuaCommand(1917805374, 2086672038 --[[sy0003]])
      goto L0
    end
  else
    local conv_select_command_to_diffi = ConvSelectCommandToDifficulty(n34)

--@section vs_route_town_menu.PreStep.RouteBoard
    VRFW.route_board.back_on_board() -- VRFW route_board

--@section vs_route_town_menu.PreStep.RouteBoard2
    local vrfw_c = {diff = ret13, piece = ret14, slot = ret17, kind = town_map_resource_event4, ok = ret16 == true, wait = false, force = false} -- VRFW route_board
    VRFW.route_board.clear(vrfw_c)

--@section vs_route_town_menu.PreStep.RouteBoardReplace
      if vrfw_c.wait then -- VRFW route_board
      elseif not funcLuaCommand(4034518619 --[[CMND_GET_CHRONICLE_CLEAR_STATUS]], ret17, ret13) or vrfw_c.force then

--@section vs_route_town_menu.PreStep.RouteBoard3
        VRFW.route_board.cleared(vrfw_c) -- VRFW route_board

--@section vs_route_town_menu.PreStep.RouteBoard4
        if not VRFW.route_board.unlock_next(vrfw_c) then -- VRFW route_board
          local game_difficulty_array_idx = GetGameDifficultyArrayIdx(ret13, town_map_resource_event4)
          local game_difficulty_array = GetGameDifficultyArray(town_map_resource_event4)
          if game_difficulty_array_idx < #game_difficulty_array then
            funcLuaCommand(1778321182 --[[CMND_SET_CHRONICLE_LOCK_STATUS]], ret17, false, game_difficulty_array[game_difficulty_array_idx + 1])
          end

--@section vs_route_town_menu.PreStep.RouteBoard5
    if not vrfw_c.wait then -- VRFW route_board
      funcLuaCommand(3964465990 --[[CMND_SET_TEMP_BIT_FLAG]], 2046383450, false)
    end

--@section vs_route_town_menu.UpdateClearEffect.RouteBoard
  local vrfw_open = VRFW.route_board.open_effect(ret4 == 2) == true -- VRFW route_board

--@section vs_route_town_menu.UpdateClearEffect.RouteBoardReplace
    local l9 = vrfw_open

--@section vs_route_town_menu.UpdateClearEffect.RouteBoard2
  if vrfw_open then
    local obtain_gate_key_info, obtain_gate_key_info2 = GetObtainGateKeyInfo(ret2)

--@section vs_route_town_menu.UpdateClearEffect.RouteBoard3
  if vrfw_open then

--@section vs_route_town_menu.UpdatePieceClearIcon.RouteBoard
    if chronicle_clear_status and not VRFW.route_board.dot_shown(town_map_resource_event2, game_difficulty_array[i]) then -- VRFW route_board
      chronicle_clear_status = false
    end

--@section vs_route_town_menu.OnGateOpen.RouteBoard
  for i = 0, VRFW.route_board.lock_keys(ret3) - 1 do -- VRFW route_board: the lock's keys
    local gate_open_info, gate_open_info2 = GetGateOpenInfo(ret3, i)

--@section vs_route_town_menu.UpdateGateKeyholeIcon.RouteBoard
    for i = 0, VRFW.route_board.key_slots() - 1 do -- VRFW route_board: every key slot of the keyhole
      local gate_key_icon_layer_idx = GetGateKeyIconLayerIdx(a3, i)

--@section vs_route_town_menu.UpdateGateKeyholeIcon.RouteBoard2
  for i2 = 0, VRFW.route_board.lock_keys(a4) - 1 do -- VRFW route_board: the lock's keys
    local gate_key_icon_layer_idx2 = GetGateKeyIconLayerIdx(a3, i2)

--@section vs_route_town_menu.GetGateKeyIconLayerIdx.RouteBoard
  return VRFW.route_board.key_instance(a1, a2) -- VRFW route_board: the keyhole's key slots

--@section vs_route_town_menu.UpdatePieceClearIcon.RouteBoardBefore
  VRFW.route_board.badge(a1, a2, a3) -- VRFW route_board

--@section vs_route_town_menu.PreStep.RouteBoard6
  if (VRFW.route_nodes ~= nil and VRFW.route_nodes.start_neighbours_step ~= nil) then -- VRFW route_nodes: the start's neighbours stay open on a fresh Chronicle
    VRFW.route_nodes.start_neighbours_step()
  end
  VRFW.route_board.invite_check() -- VRFW route_board

--@section vs_route_town_menu.SetupButtonGuideInfo.RouteBoard
  if VRFW.footer_prompts ~= nil then -- VRFW route_board: footer prompts
    VRFW.footer_prompts.apply("vs_route_town_menu", t17, t18, t19, t20, t21, t22)
  end

--@section vs_route_town_menu
-- VRFW (docs/framework/route-board.md): the board script is a VRFW.host host; nothing runs at load but the
-- hooking of the handlers mods registered (no engine call)
if VRFW.host ~= nil and VRFW.host.host ~= nil then
  VRFW.host.host("vs_route_town_menu", {})
end

--@section vs_route_town_command_select_menu.OnInit.RouteBoard
  t3 = VRFW.route_board_commands.rows(t[n6], n6, n2) or t[n6] -- VRFW route_board

--@section vs_route_town_command_select_menu.SetupButtonGuide.RouteBoard
  VRFW.route_board_commands.guide(a1, t5, t4, t9) -- VRFW route_board: icons, texts, commands

--@section vs_route_town_command_select_menu.OnSetupLayer.RouteBoard
      VRFW.route_board_commands.list_layer(a1, 0, #t3) -- VRFW route_board

--@section vs_route_town_command_select_menu.OnSetupLayer.RouteBoardAfter
      VRFW.route_board_commands.list_layer(a1, 1, #t3) -- VRFW route_board

--@section vs_route_town_command_select_menu
-- VRFW (docs/framework/route-board.md): the command menu script is a VRFW.host host (no engine call at load)
if VRFW.host ~= nil and VRFW.host.host ~= nil then
  VRFW.host.host("vs_route_town_command_select_menu", {})
end
