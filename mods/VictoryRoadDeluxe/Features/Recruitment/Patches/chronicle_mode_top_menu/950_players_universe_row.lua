-- The Chronicle top menu: no «Universo del jugador» (VictoryRoadDeluxe uses no Players Universe, owner 2026-12-10):
-- neither its row, nor the red reservation mark that hangs on it, nor the event that opens the screen by itself.
if VRFW.host ~= nil then
  VRFW.chronicle_rows.hide("players_universe_menu")

  -- A game command without a known name: whether a Players Universe reservation waits. The menu asks it only to show the
  -- mark (cmn01_17_menu_signal_icon), which without its row stays over the small rows (owner 2026-12-14).
  local HAS_RESERVATION = 0x805D7E89
  VRFW.host.hook_command(HAS_RESERVATION, function()
    return false
  end, "VictoryRoadDeluxe.players_universe_row")

  VRFW.host.wrap("IsReservedPlayersUniverseEvent", function()
    return function()
      return false
    end
  end, { id = "VictoryRoadDeluxe.players_universe_row.IsReservedPlayersUniverseEvent" })
end
