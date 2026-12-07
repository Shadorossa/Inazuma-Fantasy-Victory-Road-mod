VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.battle_bay_lineup_pages == nil and VRFW.player_pages ~= nil and type(VRFW.player_pages.show_when) == "function" then
  local Lineup = {
    -- The parameter a Battle Bay lineup screen sets while it shows the player plate.
    SHOWING_PLATE = VRFW.crc32("VictoryRoadDeluxe.battle_bay_lineup"),
    -- The framework's game mode key of the Battle Bay menus.
    MODE = "battle_bay",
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

  for _, page in ipairs(Lineup.HIDDEN_PAGES) do
    VRFW.player_pages.show_when(page, Lineup.pages_shown)
  end
end
