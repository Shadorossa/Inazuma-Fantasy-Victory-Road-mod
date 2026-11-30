VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.battle_bay_career_page == nil and VRFW.player_pages ~= nil and type(VRFW.player_pages.show_when) == "function" then
  local CareerPage = {
    -- Basic QOL's career page of the player plate: a fixed Battle Bay set has no career to show.
    PAGE = "BasicQOL.Career",
  }
  VictoryRoadDeluxe.battle_bay_career_page = CareerPage

  --- Whether the career page shows: the Battle Bay part's rule for its lineup screens; always while that part is not loaded.
  function CareerPage.shown()
    local lineup = VictoryRoadDeluxe.battle_bay_lineup_pages
    return lineup == nil or lineup.pages_shown()
  end

  VRFW.player_pages.show_when(CareerPage.PAGE, CareerPage.shown)
end
