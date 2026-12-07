-- CPU vs CPU momentum: each team's strength swings in phases of drawn length and intensity, and a goal sends the team
-- that conceded into a surge or a collapse. Pure logic (no engine calls): the script feeds it live seconds and goals.
local Momentum = {}
Momentum.__index = Momentum

local TEAMS = { 0, 1 }

-- The settings options.toml [config.cpu_vs_cpu.momentum] must hold, each a number.
Momentum.SETTINGS = {
  "amplitude", "phase_seconds_min", "phase_seconds_max", "change_per_second",
  "concede_surge_chance", "concede_swing", "score_swing",
}

-- A number from lo to hi drawn with draw() (0 up to 1).
local function between(draw, lo, hi)
  return lo + draw() * (hi - lo)
end

-- One step of value towards target, at most `most`.
local function approach(value, target, most)
  if value < target then
    return math.min(value + most, target)
  end
  return math.max(value - most, target)
end

-- A new swing tracker. settings: Momentum.SETTINGS; draw(): a number from 0 up to 1 (the match's random stream).
function Momentum.new(settings, draw)
  local self = setmetatable({ settings = settings, draw = draw, teams = {} }, Momentum)
  self.limit = math.max(settings.amplitude, settings.concede_swing, settings.score_swing)
  for _, team in ipairs(TEAMS) do
    self.teams[team] = { value = 0, target = 0, seconds_left = 0 }
  end
  return self
end

-- A new phase for a team: its target strength and how many live seconds it lasts.
function Momentum:start_phase(team, target)
  local s, t = self.settings, self.teams[team]
  t.target = math.max(-self.limit, math.min(target, self.limit))
  t.seconds_left = between(self.draw, s.phase_seconds_min, s.phase_seconds_max)
end

-- Advances both teams by `seconds` of live play.
function Momentum:step(seconds)
  if seconds <= 0 then
    return
  end
  local s = self.settings
  for _, team in ipairs(TEAMS) do
    local t = self.teams[team]
    t.seconds_left = t.seconds_left - seconds
    if t.seconds_left <= 0 then
      self:start_phase(team, between(self.draw, -s.amplitude, s.amplitude))
    end
    t.value = approach(t.value, t.target, s.change_per_second * seconds)
  end
end

-- A goal by `scorer`: the scorer rides it, the other team surges or collapses.
function Momentum:goal(scorer)
  local s = self.settings
  local conceder = 1 - scorer
  local surges = self.draw() < s.concede_surge_chance
  self:start_phase(scorer, s.score_swing)
  self:start_phase(conceder, surges and s.concede_swing or -s.concede_swing)
  return surges
end

-- A team's strength factor now (1 = its own strength).
function Momentum:factor(team)
  return 1 + self.teams[team].value
end

return Momentum
