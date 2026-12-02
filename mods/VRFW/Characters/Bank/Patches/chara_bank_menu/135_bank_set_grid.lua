-- The player bank's grid filters on a player's sets (VRFW.bank_set_grid, docs/plans/bank-sets.md §4); his own card is never
-- picked there, even while he has no set (owner 2026-12-02).
if VRFW.bank_set_grid ~= nil then
  VRFW.bank_set_grid.attach("chara_bank_menu", { base_never_picked = true })
end
