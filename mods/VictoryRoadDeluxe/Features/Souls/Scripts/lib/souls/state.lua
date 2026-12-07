-- The per-match state of the totems (Scripts/souls.lua): the match, its clock, its players and the totems they have out.

local M = {}

-- The team byte of a player of neither side, and the user team before the first frame names it.
M.NO_TEAM = 0xFF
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
  M.match = { running = false, on = false, user = M.NO_TEAM, frame = 0, clock = 0, live_seconds = 0, step_live = 0,
    scan_seconds = nil, scene = false }
  M.players = {}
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

-- The players of team `team` seen in the last walk over the pitch.
function M.on_pitch(team)
  local out = {}
  for _, q in pairs(M.players) do
    if q.team == team and q.seen == M.match.frame then out[#out + 1] = q end
  end
  return out
end

M.reset()

return M
