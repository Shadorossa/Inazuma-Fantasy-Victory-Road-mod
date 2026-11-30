--- Advanced: Library of the match ranks of the scripts ([MatchRank.<Id>] rows of the options files' defaults, route-board.md).
local M = {}

--- Advanced: The defaults table of the options files that declares the match ranks.
M.DEFAULTS = "match_rank"
--- Advanced: The rule flag that holds the Order of the rank a ranked win earned (set by the menu side, VRFW.match_rank_signal).
M.ORDER_FLAG = "VRFW.match_rank.order"
--- Advanced: The rank Ids of the old won-tile codes 1, 2 and 3 of a chain board's saved progress (chain-board.md §2; the
--- menu side reads them with VRFW.match_rank.from_legacy).
M.LEGACY = { "B", "A", "S" }

return M
