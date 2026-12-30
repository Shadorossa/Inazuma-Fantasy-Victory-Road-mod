-- vrfw: order = 510

local NO_SCORE = -1   -- VRFW.match_rank.last's «no match played»

-- The score of the match under way and whether it is unranked, read after it ends (VRFW.match_rank.last): written at
-- once, since a friendly that returns to the title loads the slot from its file, which drops the mod data the game has
-- not saved.
local function keep(f, a)
  VRFW.save.set("mr_last_for", f)
  VRFW.save.set("mr_last_against", a)
  VRFW.save.set("mr_last_unranked", VRFW.match.unranked.on() and 1 or 0)
  VRFW.save.commit("mr_last_for", "mr_last_against", "mr_last_unranked")
end

-- A match the player only watches is not the last match he played.
local function store(m)
  if VRFW.match.watched.on() or m == nil or m.score == nil or m.user_team == nil then
    return
  end
  local s0, s1 = m.score[1], m.score[2]
  if s0 == nil or s1 == nil then
    return
  end
  local f, a = s0, s1
  if m.user_team == 1 then
    f, a = s1, s0
  end
  keep(f, a)
end

VRFW.on("match:start", function(ev)
  if not VRFW.match.watched.on() then
    keep(0, 0)
  end
end)

VRFW.on("match:goal", function(ev)
  store(ev.match)
end)

-- A match left before its full time (match_result.lua) has no score: a lead at that moment is no win.
VRFW.on("script:signal:VRFW.match_left", function()
  if not VRFW.match.watched.on() then
    keep(NO_SCORE, NO_SCORE)
  end
end)
