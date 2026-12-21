-- The match a screen opened over the «Game modes» stadium noted (docs/framework/modes-hub.md §66, Code/pick_over_hub.toml):
-- a reservation made there never starts (the hub over the clubroom is the title's top menu, match-start.md §5c), so the
-- screen notes the calls of its yes here and the Competition menu's copy of the screen plays them. One noted match at a
-- time; a screen opened over the hub starts with none, so a screen left without a yes leaves nothing behind.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PickOverHub = VictoryRoadDeluxe.PickOverHub or {}
local P = VictoryRoadDeluxe.PickOverHub

local info = VRFW.logger("pick over hub")
local noted = nil   -- the flat list of the noted calls (command, count, args..., ...), nil = none

--- (command, count, args..., ...) -> true: the calls of a yes over the hub, in order; replaces a match noted before.
function P.Note(...)
  noted = table.pack(...)
  info(string.format("match noted: %d value(s)", noted.n))
  return true
end

--- () -> the noted calls (command, count, args..., ...), forgotten; nothing when none.
function P.Take()
  local out = noted
  noted = nil
  if out == nil then return end
  return table.unpack(out, 1, out.n)
end

--- () -> true while a match is noted.
function P.Noted() return noted ~= nil end

--- () -> true: forgets the noted match.
function P.Clear()
  noted = nil
  return true
end
