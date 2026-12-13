--@section soccer_battle_setting_flow_formation_menu.SetupTeamInfo.PrematchLineups
  t2[a1][4] = ret4

--@section soccer_battle_setting_flow_formation_menu.SeqFormationScreen.PrematchLineupsBefore
  if BasicQOL.prematch.on() and BasicQOL.prematch.reshow(a1) and flag5 == true then -- shown again after the editor: no skill telop
    flag5 = false
    funcLuaMenuCommand(@crc:CMND_OPEN_LAYER@, @crc:soccer08_12_tactics_cmd@, 3)
    funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@, @crc:team00_10_tactics_base@, 0, @crc:Open@, 0, 312708591)
  end

--@section soccer_battle_setting_flow_formation_menu.SeqFormationScreen.PrematchLineups2
  BasicQOL.prematch.guide_close()

--@section soccer_battle_setting_flow_formation_menu.OnSetupLayer.PrematchLineups
  if BasicQOL.prematch.left_setup(a1, a2) then -- the left big button («Edit» / «Data»)
    return
  end

--@section soccer_battle_setting_flow_formation_menu.OnEnter.PrematchLineups
  if a1 == BasicQOL.prematch.LEFT then -- «Edit» / «Data» by click or Enter
    BasicQOL.prematch.press("enter")
    return
  end

--@section soccer_battle_setting_flow_formation_menu.OnFunction.PrematchLineups
  if a1 == BasicQOL.prematch.FUNCTION_ROW then -- the CMD_FUNC3 row of the Next button
    BasicQOL.prematch.press("function")
    return
  end

--@section soccer_battle_setting_flow_formation_menu.SeqFormationScreen.PrematchLineups4
    if BasicQOL.prematch.tick(a1) then -- «Edit» (own) / «Data» (rival): the team editor, then this screen again
      BasicQOL.prematch.editor(a1)
      if a1 then
        SetupTeamInfo(1)
        ChangeTeamInfo(t[1].teamNo, t[1].formationId, true)
      end
      t[team_table_id].eventCoroutine = nil
      StartFormationScreen(a1)
      return
    end
