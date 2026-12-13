-- Player cards in the spirit list (VRFW.spirit_list_view, docs/mods/victoryroaddeluxe-player-cards.md §3): opened from
-- the team dock's «Ficha de jugador» row, the list shows the kept cards, view only; each series tab the cards of its
-- season (0 = all). Asked at the opening and at each tab change. With no card kept the screen says so (empty_text).
if VRFW.spirit_list_view ~= nil then
  VRFW.spirit_list_view.register({
    id = "VictoryRoadDeluxe.player_cards",
    title = VRFW.crc32("VictoryRoadDeluxe.PlayerCardRow"),
    empty_text = "VictoryRoadDeluxe.PlayerCardsNone",
    cards = function(series)
      local list = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_PLAYER_CARDS, series)
      return type(list) == "table" and list or {}
    end,
  })
end
