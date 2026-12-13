-- vrfw: order = 510

-- The score of the match under way, read after it ends (VRFW.match_rank.last): written at once, since a friendly that
-- returns to the title loads the slot from its file, which drops the mod data the game has not saved.
local function keep(f, a)
  VRFW.save.set("mr_last_for", f)
  VRFW.save.set("mr_last_against", a)
  VRFW.save.commit("mr_last_for", "mr_last_against")
end

local function store(m)
  if m == nil or m.score == nil or m.user_team == nil then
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
  keep(0, 0)
end)

VRFW.on("match:goal", function(ev)
  store(ev.match)
end)
