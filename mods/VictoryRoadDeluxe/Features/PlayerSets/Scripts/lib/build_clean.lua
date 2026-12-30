--- Library: the build texts' moves whose mod is not installed, put away until it is (pure: nothing is read or written).

local u32 = VRFW.ids.unsigned

local M = {}

--- The set of a build text with every move whose mod is not installed put away in `set.away` ({ moves = {…}, learned =
--- "hex;hex" }), and the ones put away that exist again (`exists`) back: in the learned list, and in their slot while it is
--- empty. A player may wear the set while its move comes back, without the move on him: the part is noted in
--- `set.pending` with what he wears in its place, so the next read of him does not take the move for a removed one.
--- Answers the set, how many moves were put away and how many came back.
function M.without_missing(set, exists)
  local away = set.away or { moves = {}, learned = "" }
  local removed, back, waiting = 0, 0, false
  local function note(part, worn)
    set.pending = set.pending or {}
    set.pending[part] = set.pending[part] or worn
  end
  for k, m in ipairs(set.moves or {}) do
    local kept = away.moves[k] or 0
    if m ~= 0 and not exists(m) then
      set.moves[k], kept, removed = 0, m, removed + 1
      if set.pending then set.pending["move" .. k] = nil end
    elseif kept ~= 0 and exists(kept) then
      if m == 0 then
        set.moves[k] = kept
        note("move" .. k, "0")
      end
      kept, back = 0, back + 1
    end
    away.moves[k], waiting = kept, waiting or kept ~= 0
  end
  local here, gone, seen = {}, {}, {}
  local function sort(words, is_away)
    for word in words:gmatch("%x+") do
      local found = exists(u32(tonumber(word, 16) or 0))
      if found and is_away then back = back + 1 elseif not found and not is_away then removed = removed + 1 end
      local list = found and here or gone
      if not seen[word] then list[#list + 1], seen[word] = word, true end
    end
  end
  if type(set.learned) == "string" then
    local slots_back, worn = back, set.learned
    sort(set.learned, false)
    sort(away.learned, true)
    if back > slots_back then note("learned", worn) end
    set.learned, away.learned = table.concat(here, ";"), table.concat(gone, ";")
  end
  set.away = (waiting or away.learned ~= "") and away or nil
  return set, removed, back
end

return M
