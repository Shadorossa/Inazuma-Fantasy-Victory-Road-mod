-- Battle Bay: a lost or drawn match that keeps the player in the Tournament or League closes the results page the
-- normal way, with no game over.
-- The retail results page (soccer_result_menu_item ToNextScene) runs GameOverCoroutine after a Battle Bay match that is
-- not won: it opens game_over_menu and waits until its telop layer opens and the menu is gone before it closes the
-- results. A run that goes on after the match (CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_STILL_IN: a League match,
-- or a group-stage defeat that keeps the player in) takes the page's own close path instead (coroutine 1, as
-- BBStadiumEndWindowCoroutine does after a win), so game_over_menu never opens. Every other case runs the retail game over.
if VRFW.host ~= nil then
  local STEM = "soccer_result_menu_item"
  local STILL_IN = VRFW.commands.VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_STILL_IN
  local CLOSE = 1   -- the page's CloseMenu_Coroutine slot (retail OnInit)

  VRFW.host.on(STEM, "GameOverCoroutine", {
    id = "VictoryRoadDeluxe.battle_bay_still_in_close", phase = "around",
    fn = function(nxt, ...)
      if VRFW.host.command(STILL_IN) ~= true then
        return nxt(...)
      end
      pcall(funcLuaCommand, VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe.battle_bay_tournament",
        "results closed without the game over: the run goes on")
      if not IsRunningManageCoroutine(CLOSE) then
        RunManageCoroutine(CLOSE)
      end
    end,
  })
end
