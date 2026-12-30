-- Inazuma Fantasy: the advent calendar owes the Christmas players (Patches/all/110_christmas_players.lua). A player's day
-- gives no prize: once it is claimed (menu feed VRFW.advent_claimed, by VRFW's advent_days.lua) he is signed and announced
-- here, in the calendar. Opening the calendar owes those whose day is past, so none is ever lost.
local players = InazumaFantasy.christmas_players

VRFW.host.wrap("OnOpenLayer", function(game_open)
  return function(...)
    players.owe(false)
    VRFW.menu_event.listen("VRFW.advent_claimed", "InazumaFantasy.christmas_claim", function()
      players.owe(true)
      VRFW.obtained_menus.now(players.visit)
    end)
    return game_open(...)
  end
end)
