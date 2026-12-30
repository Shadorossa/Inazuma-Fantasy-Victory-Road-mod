--- Library: the players of the two PCs in a match of the game's own online, and a value of each of this PC's players kept
--- in the match manifest (docs/framework/online.md §3.5). An actor handle names the same player on both PCs.
local M = {}

--- VRFW.online_players.side(): this PC's side (0 or 1) and its role ("host" or "guest") in a native online match, nil outside one. Call: in a handler (not while the script loads).
function M.side()
  local state, team = VRFW.native_online.state()
  if (state == "host" or state == "guest") and team >= 0 then return team, state end
  return nil
end

--- VRFW.online_players.list(team, own): the actors of side `team` (own = true) or of the other side, each with its `handle` and `chara`, and their handles as one text. Call: in a handler, in a match.
function M.list(team, own)
  local out, keys = {}, {}
  for _, a in ipairs(VRFW.players.list({ chara = true })) do
    if a.team <= 1 and (a.team == team) == own and a.chara ~= 0 then
      out[#out + 1] = a
      keys[#keys + 1] = string.format("%X", a.handle)
    end
  end
  return out, table.concat(keys, " ")
end

--- VRFW.online_players.share(key, value_of): keeps the text `value_of(actor)` (nil = none) of each of this PC's players under `key` in the match manifest, from the first possession and after every substitution; the other PC reads it with VRFW.native_online.value(key, handle). Returns a function that reads and sends the values again at once. Call: while the script loads.
function M.share(key, value_of)
  local sent = ""
  local function send(again)
    local team = M.side()
    if not team then return end
    local own, keys = M.list(team, true)
    if keys == sent and not again then return end
    sent = keys
    for _, a in ipairs(own) do VRFW.native_online.set_value(key, a.handle, value_of(a)) end
  end
  for _, event in ipairs({ "match:start", "match:end" }) do
    VRFW.on(event, function() sent = "" end)
  end
  -- the actors are on the pitch from the first possession; a substitution changes them
  for _, event in ipairs({ "match:possession", "match:substitution:post" }) do
    VRFW.on(event, function() send(false) end)
  end
  return function() send(true) end
end

return M
