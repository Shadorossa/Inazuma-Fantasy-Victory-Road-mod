--- Library: the club's uses of each move on the skill board, kept per holder and changed one holder at a time.

-- A holder is a saved player's handle. His uses are the club moves of his board entry (the moves on his slots he has not
-- learned himself), bound to the card the entry belongs to: a use counts only while the player with that handle has that
-- card (a player who left the club, or whose card changed, carries nothing). The skill board sets a holder's uses again
-- at every change of his entry, so the counts are never read again from the whole book after a load.

local M = {}

--- A new, empty set of uses.
function M.new()
  return { by_move = {}, by_holder = {} }
end

--- Replaces holder `hdl`'s uses with `moves` (a list of move ids; empty or nil: none), bound to card `card`.
function M.set(t, hdl, card, moves)
  local old = t.by_holder[hdl]
  if old then
    for move in pairs(old.moves) do
      local holders = t.by_move[move]
      if holders then
        holders[hdl] = nil
        if next(holders) == nil then t.by_move[move] = nil end
      end
    end
    t.by_holder[hdl] = nil
  end
  if type(moves) ~= "table" or #moves == 0 then return end
  local mine = { card = card, moves = {} }
  for _, move in ipairs(moves) do
    if move ~= 0 and not mine.moves[move] then
      mine.moves[move] = true
      t.by_move[move] = t.by_move[move] or {}
      t.by_move[move][hdl] = card
    end
  end
  t.by_holder[hdl] = mine
end

--- The holders of move `move` that count now: { [handle] = true } of each holder whose card is `present[handle]`
--- (present: { [handle] = card } of the saved players now).
function M.holders(t, move, present)
  local out = {}
  for hdl, card in pairs(t.by_move[move] or {}) do
    if present[hdl] == card then out[hdl] = true end
  end
  return out
end

--- How many holders other than `me` carry move `move` now (see M.holders).
function M.others(t, move, me, present)
  local n = 0
  for hdl in pairs(M.holders(t, move, present)) do
    if hdl ~= me then n = n + 1 end
  end
  return n
end

return M
