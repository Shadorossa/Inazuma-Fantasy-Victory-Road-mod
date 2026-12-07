--- Library: the build texts' clean-up of moves whose mod is gone (pure: nothing is read or written).

local u32 = VRFW.ids.unsigned

local M = {}

--- The set of a build text with every move whose mod is gone taken off (`exists` answers whether a move still exists):
--- its move slots emptied, its learned list without them. Answers the set and how many moves left it.
--- Nothing is read or written.
function M.without_missing(set, exists)
  local removed = 0
  for k, m in ipairs(set.moves or {}) do
    if m ~= 0 and not exists(m) then set.moves[k], removed = 0, removed + 1 end
  end
  if type(set.learned) == "string" then
    local kept = {}
    for word in set.learned:gmatch("%x+") do
      if exists(u32(tonumber(word, 16) or 0)) then kept[#kept + 1] = word else removed = removed + 1 end
    end
    set.learned = table.concat(kept, ";")
  end
  return set, removed
end

return M
