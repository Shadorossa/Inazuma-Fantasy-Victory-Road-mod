-- Red cards on the match scoreboard: counts the players each side has had sent off in the running match and writes
-- the counts to the native table BasicQOL.RedCards (key 0 = the user's side, 1 = the rival's), which the scoreboard's
-- red card icons read (graft basicqol_red_cards). Counted when the game shows the card (match:card_shown, red = a
-- direct red or the second yellow), never polled. A player a mod takes off the pitch through VRFW.OffPitch
-- («exhausted counts as sent off», */Resource.OffPitch) gets no card and is not counted.
local TABLE = "BasicQOL.RedCards"
local OFF_PITCH = "*/Resource.OffPitch"
-- The scoreboard's sides: the own plate (left) is the user's side.
local SIDE_OF = { user = 0, rival = 1 }

-- Red cards per side, and the players already counted, in the running match.
local counts = { [0] = 0, [1] = 0 }
local counted = {}

local function write(side)
  VRFW.native.table_set(TABLE, side, counts[side])
end

VRFW.on("match:start", function()
  counts, counted = { [0] = 0, [1] = 0 }, {}
  write(0)
  write(1)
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
  write(side)
  return nil
end)
