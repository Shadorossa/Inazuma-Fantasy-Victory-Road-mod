-- The per-match state of the totems (Scripts/souls.lua): the match, its clock, its players and the totems they have out.

local M = {}

-- The team byte of a player of neither side, and the user team before the first frame names it.
M.NO_TEAM = 0xFF
-- The two sides of a match (team bytes 0 and 1).
M.SIDES = { [0] = true, [1] = true }
local SIDES = M.SIDES
-- A percent value is this many hundredths.
M.PERCENT = 100

-- The rule flags passives set per player for the reel (VRFW block PlayerFlag, flag "<prefix><name>"): miss_pct and
-- double_pct (VictoryRoadDeluxe's «Reciclaje» archetype, the Recycling folders (`<kind>/Recycling/`)) and untouchable
-- (the reel result Invencible, Content/Techniques/Hypertechniques/Soul/Passives/soul_reel.toml).
local REEL_FLAG_PREFIX = "VictoryRoadDeluxe.totem_reel."

-- The value of reel rule flag `name` of player `hdl` (0 = unset).
function M.reel_flag(name, hdl)
  return VRFW.flag(REEL_FLAG_PREFIX .. name .. "." .. hdl) or 0
end

-- Forgets every player: a new match starts, or none runs. `running`: a match runs (its clock, its scenes and the level
-- pops count); `on`: the totem levels run in it too.
function M.reset()
  M.match = { running = false, on = false, user = M.NO_TEAM, clock = 0, live_seconds = 0, step_live = 0,
    scan_seconds = nil, scene = false }
  M.players = {}
  M.watched = {}
end

-- Watches player `hdl` from now until he loses his totem: his summon machine is read at every scan (a totem started on
-- him: match:aura_change).
function M.watch(hdl)
  M.watched[hdl] = true
end

-- Stops watching player `hdl` (he lost his totem: match:aura_lost).
function M.unwatch(hdl)
  M.watched[hdl] = nil
end

-- The match clock: the frame time in seconds since kick-off (advanced by the tick).
function M.now()
  return M.match.clock
end

-- Advances the match clock by `seconds` of frame time.
function M.advance(seconds)
  M.match.clock = M.match.clock + seconds
end

-- The record of player `hdl`, made on first use: his team, actor, the totem he has out (`active`), each totem's level
-- and level points (`levels`, by aura) and the reel results that run on him (`effects`, by skill family).
function M.player(hdl)
  local p = M.players[hdl]
  if p == nil then
    p = { hdl = hdl, team = M.NO_TEAM, actor = nil, active = nil, levels = {}, effects = {}, rolls = 0 }
    M.players[hdl] = p
  end
  return p
end

-- True when player `p` plays for the user's team.
function M.is_user(p)
  return p.team == M.match.user
end

-- True when player `p` is on the user's rival team (a match without a user team has none).
function M.is_rival(p)
  return M.match.user ~= M.NO_TEAM and p.team ~= M.match.user
end

-- The records of the players on the pitch now (VRFW.players.frame), each with his team and actor; asked only when a
-- reel result needs them, not every frame.
function M.pitch()
  local out = {}
  local list, base = VRFW.players.frame()
  if base == nil then return out end
  for _, entry in ipairs(list) do
    if SIDES[entry.team] then
      local p = M.player(entry.handle)
      p.team, p.actor = entry.team, entry.address
      out[#out + 1] = p
    end
  end
  return out
end

-- The players of team `team` on the pitch now.
function M.on_pitch(team)
  local out = {}
  for _, q in ipairs(M.pitch()) do
    if q.team == team then out[#out + 1] = q end
  end
  return out
end

M.reset()

return M
