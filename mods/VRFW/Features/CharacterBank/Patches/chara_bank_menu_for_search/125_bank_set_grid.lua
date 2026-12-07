-- The search bank's grid filters on a player's sets (VRFW.bank_set_grid, docs/plans/bank-sets.md §4); a greyed card is
-- no press there, as in the game. While a pick asks a set (spec.sets: the miximax partner pick) the player's own card is
-- never picked, even while he has no set (owner 2026-12-02).
if VRFW.bank_set_grid ~= nil then
  VRFW.bank_set_grid.attach("chara_bank_menu_for_search", {
    refuse_greyed = true,
    base_never_picked = function()
      return VRFW.param.get(VRFW.bank_pick.SETS) == 1
    end,
  })
end
