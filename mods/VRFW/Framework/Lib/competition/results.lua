-- The result of the last finished competition run (a tournament, a league), readable from any mod's script
-- (docs/framework/competition.md §2b). Call: in a handler (not while the script loads).

local M = {}

local PREFIX = "VRFW.competition_result."
--- Advanced: The signal sent once a run's result is written (trigger script:signal:VRFW.competition_end).
M.SIGNAL = "VRFW.competition_end"

-- the keys and their kinds: "int", "bool" (0 / 1)
local KEYS = { seq = "int", kind = "int", format = "int", champion = "bool", won = "int", drawn = "int", lost = "int" }
-- the formats as numbers in the keys
local FORMATS = { "knockout", "groups", "league" }

local index_of = VRFW.lists.index_of

local function get(key)
  local ok, v = pcall(VRFW.state.get, PREFIX .. key)
  if ok and type(v) == "number" then return v end
  return nil
end

--- Advanced: A mode's run `run` (VRFW.competition.run) is over: writes its result (`kind` = the mode's competition key,
--- "<mod>.<competition>"; the player's won / drawn / lost matches; champion) and sends the
--- signal. Answers the result written.
function M.finish(run, kind)
  local Run = VRFW.competition.run
  local won, drawn, lost = Run.player_record(run)
  local r = { seq = (get("seq") or 0) + 1, kind = VRFW.crc32(tostring(kind)), format = index_of(FORMATS, run.fmt) or 0,
              champion = Run.champion(run) == run.player, won = won, drawn = drawn, lost = lost }
  for key, kind_of in pairs(KEYS) do
    if key ~= "seq" then
      local v = r[key]
      if kind_of == "bool" then v = v and 1 or 0 end
      pcall(VRFW.state.set, PREFIX .. key, v)
    end
  end
  pcall(VRFW.state.set, PREFIX .. "seq", r.seq)
  pcall(VRFW.signal, M.SIGNAL)
  return r
end

--- Advanced: The last finished run's result: { seq, kind, format, champion, won, drawn, lost }, or nil when none.
function M.last()
  if not get("seq") then return nil end
  local r = {}
  for key, kind_of in pairs(KEYS) do
    local v = get(key)
    if kind_of == "bool" then v = v == 1 end
    r[key] = v
  end
  r.format = FORMATS[r.format or 0]
  return r
end

return M
