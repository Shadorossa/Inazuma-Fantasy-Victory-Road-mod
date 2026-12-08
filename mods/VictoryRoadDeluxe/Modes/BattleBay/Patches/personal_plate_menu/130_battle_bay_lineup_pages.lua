VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.battle_bay_lineup_pages == nil and VRFW.player_pages ~= nil and type(VRFW.player_pages.screen) == "function" then
  local Lineup = {
    -- The parameter a Battle Bay lineup screen sets while it shows the player plate.
    SHOWING_PLATE = VRFW.crc32("VictoryRoadDeluxe.battle_bay_lineup"),
    -- The framework's game mode key of the Battle Bay menus.
    MODE = "battle_bay",
    SCREEN = "VictoryRoadDeluxe.battle_bay_lineup",
    -- The framework's pages a fixed Battle Bay set has nothing to show on; another mod's page takes the same rule from the part made for that mod.
    HIDDEN_PAGES = {"VRFW.SixthSense", "VRFW.TeamPassives"},
  }
  VictoryRoadDeluxe.battle_bay_lineup_pages = Lineup

  --- Whether the hidden pages show: false while a Battle Bay lineup screen shows the player plate.
  function Lineup.pages_shown()
    if not VRFW.param.has(Lineup.SHOWING_PLATE) then
      return true
    end
    return not VRFW.mode.is(Lineup.MODE)          -- kept until a menu changes (the page dots ask every frame)
  end

  VRFW.player_pages.screen(Lineup.SCREEN, {
    active = function() return not Lineup.pages_shown() end,
    hides = Lineup.HIDDEN_PAGES,
  })
end
