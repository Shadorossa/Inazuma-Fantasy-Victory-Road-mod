-- CPU vs CPU manager: what each team's coach decides (attitude, playing style, substitutions, supertactic moments, the
-- Furor phase, formation changes and who stands where). Pure logic (no engine calls): the script hands it snapshots of
-- the match and carries out its answers with VRFW.ai.*; every number comes from options.toml [config.cpu_vs_cpu.manager].
local Manager = {}
Manager.__index = Manager

local KEEPER_ROLE = "GK"
local KEEPER_FIELD_INDEX = 0

-- A number from low to high drawn with draw() (0 up to 1).
local function between(draw, low, high)
  return low + draw() * (high - low)
end

-- ------------------------------------------------------------------------------------------------ settings

-- The sections and numbers options.toml [config.cpu_vs_cpu.manager] must hold.
Manager.REQUIRED = {
  [""] = { "decide_seconds", "seed" },
  attitude = { "goal_weight", "early_share", "time_exponent", "level_late_push", "momentum_weight", "band_margin" },
  styles = { "phase_seconds_min", "phase_seconds_max" },
  substitutions = { "max_per_match", "earliest_share", "min_gap_seconds", "threshold", "tired_weight", "form_weight",
    "booked_weight", "late_share_weight", "good_event", "bad_event" },
  fit = { "own_role_bonus", "stat_scale" },
  tactics = { "cooldown_seconds", "chance", "attack_zone", "defend_zone", "attack_attitude", "defend_attitude" },
  furor = { "trailing_chance", "level_chance", "leading_chance", "late_share", "late_level_chance", "attack_zone" },
  formation = { "depth_span", "min_gain", "min_gap_seconds", "max_swaps", "min_swap_gain" },
}

-- The settings checked: the table, or nil and the first problem.
function Manager.check(raw)
  if type(raw) ~= "table" then
    return nil, "missing"
  end
  for section, keys in pairs(Manager.REQUIRED) do
    local t = section == "" and raw or raw[section]
    if type(t) ~= "table" then
      return nil, "[" .. section .. "] missing"
    end
    for _, key in ipairs(keys) do
      if tonumber(t[key]) == nil then
        return nil, (section ~= "" and section .. "." or "") .. key .. " missing"
      end
    end
  end
  if type(raw.attitude.bands) ~= "table" or #raw.attitude.bands == 0 then
    return nil, "attitude.bands must be a list"
  end
  if type(raw.styles.list) ~= "table" or #raw.styles.list == 0 then
    return nil, "styles.list must be a list"
  end
  if type(raw.fit.weights) ~= "table" then
    return nil, "fit.weights missing"
  end
  if raw.styles.phase_seconds_min > raw.styles.phase_seconds_max then
    return nil, "styles.phase_seconds_min above phase_seconds_max"
  end
  return raw
end

-- ------------------------------------------------------------------------------------------------ the manager

-- A manager of one team. settings: checked settings; draw(): a number from 0 up to 1.
function Manager.new(settings, draw)
  return setmetatable({
    settings = settings, draw = draw,
    band = nil, style = nil, style_seconds_left = 0,
    seconds_since_tactic = math.huge, seconds_since_substitution = math.huge, seconds_since_formation = math.huge,
    substitutions = 0, home_formation = nil, swaps_wanted = false,
  }, Manager)
end

-- Live seconds pass for this team's timers.
function Manager:step(seconds)
  self.seconds_since_tactic = self.seconds_since_tactic + seconds
  self.seconds_since_substitution = self.seconds_since_substitution + seconds
  self.seconds_since_formation = self.seconds_since_formation + seconds
  self.style_seconds_left = self.style_seconds_left - seconds
end

-- ------------------------------------------------------------------------------------------------ attitude

-- The attitude (-1 all back .. 1 all forward) for a goal difference (own - other), the share of the match played (0..1)
-- and the team's momentum swing.
function Manager:attitude(goal_difference, share_played, momentum)
  local a = self.settings.attitude
  local time_weight = math.max(0, share_played) ^ a.time_exponent
  local per_goal = a.goal_weight * (a.early_share + (1 - a.early_share) * time_weight)
  local value = -goal_difference * per_goal + (momentum or 0) * a.momentum_weight
  if goal_difference == 0 then
    value = value + a.level_late_push * time_weight
  end
  if self.style then
    value = value + (tonumber(self.style.lean) or 0)
  end
  return VRFW.value.clamp(value, 0, -1, 1)
end

-- The attitude band of an attitude, kept while the attitude stays within band_margin of its edges: the band's index
-- and its profile ("" = none).
function Manager:attitude_band(attitude)
  local bands, margin = self.settings.attitude.bands, self.settings.attitude.band_margin
  local function band_of(value)
    for i, band in ipairs(bands) do
      if value <= tonumber(band.upto) or i == #bands then
        return i
      end
    end
  end
  local current = self.band
  if current then
    local low = current > 1 and tonumber(bands[current - 1].upto) or -math.huge
    local high = current < #bands and tonumber(bands[current].upto) or math.huge
    if attitude > low - margin and attitude <= high + margin then
      return current, bands[current].profile or ""
    end
  end
  self.band = band_of(attitude)
  return self.band, bands[self.band].profile or ""
end

-- ------------------------------------------------------------------------------------------------ playing styles

-- The style running now; a new one is drawn when its phase ends, by weight among the styles whose attitude range holds
-- the attitude (true as the second answer when it changed).
function Manager:playing_style(attitude)
  if self.style and self.style_seconds_left > 0 then
    return self.style, false
  end
  local s = self.settings.styles
  local fitting, total = {}, 0
  for _, style in ipairs(s.list) do
    local weight = tonumber(style.weight) or 0
    if weight > 0 and attitude >= (tonumber(style.attitude_min) or -1) and attitude <= (tonumber(style.attitude_max) or 1) then
      fitting[#fitting + 1] = style
      total = total + weight
    end
  end
  local before = self.style
  self.style = nil
  if total > 0 then
    local pick = self.draw() * total
    for _, style in ipairs(fitting) do
      pick = pick - style.weight
      if pick <= 0 then
        self.style = style
        break
      end
    end
    self.style = self.style or fitting[#fitting]
  end
  self.style_seconds_left = between(self.draw, s.phase_seconds_min, s.phase_seconds_max)
  return self.style, self.style ~= before
end

-- ------------------------------------------------------------------------------------------------ who fits where

-- How well a squad member fits a role: his own position counts own_role_bonus, his stats by the role's weights.
function Manager:fit(member, role)
  local f = self.settings.fit
  local score = member.own_role == role and f.own_role_bonus or 0
  for stat, weight in pairs(f.weights[role] or {}) do
    score = score + (tonumber(member.stats and member.stats[stat]) or 0) * weight / f.stat_scale
  end
  return score
end

-- The swaps that put the outfield players where they fit best: { {first, second}, ... }, the best gain first, at most
-- max_swaps, each gaining min_swap_gain; a player swaps once. pitch: the squad members on the pitch.
function Manager:swaps(pitch)
  local f = self.settings.formation
  local outfield = {}
  for _, m in ipairs(pitch) do
    if m.field_index ~= KEEPER_FIELD_INDEX and m.role ~= KEEPER_ROLE and m.role ~= "" then
      outfield[#outfield + 1] = m
    end
  end
  local candidates = {}
  for i = 1, #outfield do
    for j = i + 1, #outfield do
      local a, b = outfield[i], outfield[j]
      if a.role ~= b.role then
        local gain = self:fit(a, b.role) + self:fit(b, a.role) - self:fit(a, a.role) - self:fit(b, b.role)
        if gain >= f.min_swap_gain then
          candidates[#candidates + 1] = { a = a, b = b, gain = gain }
        end
      end
    end
  end
  table.sort(candidates, function(x, y) return x.gain > y.gain end)
  local used, out = {}, {}
  for _, c in ipairs(candidates) do
    if #out >= f.max_swaps then
      break
    end
    if not used[c.a.handle] and not used[c.b.handle] then
      used[c.a.handle], used[c.b.handle] = true, true
      out[#out + 1] = { c.a.handle, c.b.handle, c.gain }
    end
  end
  return out
end

-- ------------------------------------------------------------------------------------------------ substitutions

-- The substitution to ask for now, or nil: out = the pitch player with the highest need at or above the threshold,
-- in = the free bench player who fits his role best. view: { squad, share_played, stamina(handle) -> ratio or nil,
-- form(handle) -> number, booked(handle) -> bool, captain_kept, keeper_kept }.
function Manager:substitution(view)
  local s = self.settings.substitutions
  if self.substitutions >= s.max_per_match or view.share_played < s.earliest_share or self.seconds_since_substitution < s.min_gap_seconds then
    return nil
  end
  local worst, worst_need = nil, s.threshold
  for _, m in ipairs(view.squad) do
    local protected = (view.keeper_kept and (m.field_index == KEEPER_FIELD_INDEX or m.role == KEEPER_ROLE)) or (view.captain_kept and m.captain)
    if m.on_pitch and not protected then
      local stamina = view.stamina(m.handle)
      local need = s.tired_weight * (1 - (stamina or 1)) + s.form_weight * VRFW.value.clamp(-(view.form(m.handle) or 0), 0, 0, 1)
        + (view.booked(m.handle) and s.booked_weight or 0) + s.late_share_weight * view.share_played
      if need >= worst_need then
        worst, worst_need = m, need
      end
    end
  end
  if not worst then
    return nil
  end
  local best, best_fit = nil, -math.huge
  for _, m in ipairs(view.squad) do
    -- a keeper only for a keeper, and a keeper never for an outfield player; a player resting after going off waits
    local keeper_for_keeper = (m.own_role == KEEPER_ROLE) == (worst.role == KEEPER_ROLE)
    if not m.on_pitch and not m.subbed_off and not m.resting and keeper_for_keeper then
      local fit = self:fit(m, worst.role)
      if fit > best_fit then
        best, best_fit = m, fit
      end
    end
  end
  if not best then
    return nil
  end
  return worst, best, worst_need
end

-- A substitution was asked for.
function Manager:substitution_asked()
  self.substitutions = self.substitutions + 1
  self.seconds_since_substitution = 0
end

-- ------------------------------------------------------------------------------------------------ supertactics

-- "attack", "defend" or nil: whether to try a supertactic now. moment: { attitude, has_ball, zone (-1 own goal .. 1 the
-- other goal) }.
function Manager:tactic_moment(moment)
  local t = self.settings.tactics
  if self.seconds_since_tactic < t.cooldown_seconds then
    return nil
  end
  local kind = nil
  if moment.has_ball and moment.zone >= t.attack_zone and moment.attitude >= t.attack_attitude then
    kind = "attack"
  elseif not moment.has_ball and moment.zone <= t.defend_zone and moment.attitude <= t.defend_attitude then
    kind = "defend"
  end
  if kind and self.draw() < t.chance then
    return kind
  end
  return nil
end

-- A supertactic was tried: the cooldown starts.
function Manager:tactic_tried()
  self.seconds_since_tactic = 0
end

-- ------------------------------------------------------------------------------------------------ the Furor phase

-- Whether to start the Furor phase now. moment: { gauge_full, has_ball, zone, goal_difference, share_played }.
function Manager:furor_moment(moment)
  local f = self.settings.furor
  if not (moment.gauge_full and moment.has_ball and moment.zone >= f.attack_zone) then
    return false
  end
  local chance
  if moment.goal_difference < 0 then
    chance = f.trailing_chance
  elseif moment.goal_difference > 0 then
    chance = f.leading_chance
  else
    chance = moment.share_played >= f.late_share and f.late_level_chance or f.level_chance
  end
  return self.draw() < chance
end

-- ------------------------------------------------------------------------------------------------ formations

-- The formation to change to, or nil. formations: VRFW.ai.formations() rows; current: the formation id now; allowed: a
-- set of ids (nil = every named formation).
function Manager:formation(formations, current, attitude, allowed)
  local f = self.settings.formation
  if self.seconds_since_formation < f.min_gap_seconds then
    return nil
  end
  local by_id = {}
  for _, row in ipairs(formations) do
    by_id[row.id] = row
  end
  local now = by_id[current]
  self.home_formation = self.home_formation or current
  local home = by_id[self.home_formation]
  if not (now and home) then
    return nil
  end
  local target = home.attack_depth + attitude * f.depth_span
  local best, best_distance = nil, math.abs(now.attack_depth - target)
  for _, row in ipairs(formations) do
    local usable = row.players == now.players and row.id ~= current and (allowed and allowed[row.id] or (not allowed and row.named))
    if usable or row.id == self.home_formation and row.id ~= current then
      local distance = math.abs(row.attack_depth - target)
      if distance + f.min_gain <= best_distance then
        best, best_distance = row, distance
      end
    end
  end
  return best and best.id or nil, target
end

-- A formation change was asked for: the timer starts and the players will be put where they fit.
function Manager:formation_changed()
  self.seconds_since_formation = 0
  self.swaps_wanted = true
end

return Manager
