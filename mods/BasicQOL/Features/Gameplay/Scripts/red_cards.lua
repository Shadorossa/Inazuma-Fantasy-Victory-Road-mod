-- The red cards of each side in the running match, for the scoreboard's red card icons (graft basicqol_red_cards).
-- Red cards on the match scoreboard: counts the players each side has had sent off in the running match and publishes
-- the counts as the menu feed BasicQOL.red_cards (the user's side, then the rival's), which the scoreboard's red card
-- icons hear (graft basicqol_red_cards; sent only when a count changed). Counted when the game shows the card (match:card_shown, red = a
-- direct red or the second yellow), never polled. A player a mod takes off the pitch through VRFW.OffPitch
-- («exhausted counts as sent off», */Resource.OffPitch) gets no card and is not counted.
local FEED = "BasicQOL.red_cards"
local OFF_PITCH = "*/Resource.OffPitch"
-- The scoreboard's sides: the own plate (left) is the user's side.
local SIDE_OF = { user = 0, rival = 1 }

-- Red cards per side, and the players already counted, in the running match.
local counts = { [0] = 0, [1] = 0 }
local counted = {}

local function publish()
  VRFW.menu_feed.set(FEED, { counts[0], counts[1] })
end

VRFW.on("match:start", function()
  counts, counted = { [0] = 0, [1] = 0 }, {}
  publish()
  return nil
end)

VRFW.on("match:card_shown", function(ev)
  local actor = ev.actor
  if ev.arg ~= "red" or actor == nil or actor.handle == nil then
    return nil
  end
  local side = SIDE_OF[actor.side]
  if side == nil or counted[actor.handle] or VRFW.native.table_get(OFF_PITCH, actor.handle) ~= nil then
    return nil
  end
  counted[actor.handle] = true
  counts[side] = counts[side] + 1
  publish()
  return nil
end)
