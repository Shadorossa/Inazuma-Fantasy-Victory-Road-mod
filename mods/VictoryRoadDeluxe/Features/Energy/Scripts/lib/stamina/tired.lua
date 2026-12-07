-- The tired run of an exhausted player: which locomotion set he uses and when he stops for a breath ([config.tired_motion]).
local M = {}

-- How far above idle_at a PE share still counts as at it (a float compare of a share that drains to 0).
local IDLE_TOLERANCE = 0.002

-- The place in run_sets that the random number r (0..1) picks, by run_weights when they have one per set.
function M.draw_run(settings, r)
  local count = math.max(#settings.run_sets, 1)
  local weighted = #settings.run_weights == #settings.run_sets
  local weights, total = {}, 0
  for i = 1, count do
    local w = weighted and math.max(tonumber(settings.run_weights[i]) or 0, 0) or 1
    weights[i] = w
    total = total + w
  end
  if total <= 0 then return 1 end
  local x = r * total
  for i = 1, count do
    if x < weights[i] then return i end
    x = x - weights[i]
  end
  return count
end

-- A number of the range { low, high } that the random number r (0..1) picks.
local function in_range(r, range)
  local low = math.max(tonumber(range[1]) or 0, 0)
  local high = math.max(tonumber(range[2]) or low, low)
  return low + (high - low) * r
end

-- A new track of one player: no run chosen, no pause planned.
function M.new_track()
  return { run = nil, idle_until = 0, next_idle = 0 }
end

-- Forgets the pause plan of a track.
local function reset_pause(track)
  track.idle_until = 0
  track.next_idle = 0
end

-- Turns a track off: the pause plan goes, and the chosen run too unless it is kept for the whole match.
local function off(track, settings)
  if not settings.reroll_each_match then track.run = nil end
  reset_pause(track)
  return "off"
end

-- One step of a player's track: "off", "idle" or the place of his run set; facts = { tired, eligible, ratio, in_play, now, has_ball() }.
function M.step(track, settings, facts, rng)
  if not settings.enabled or not facts.eligible or not facts.tired or #settings.run_sets == 0 then
    return off(track, settings)
  end
  if not track.run or track.run > #settings.run_sets then track.run = M.draw_run(settings, rng()) end
  if settings.idle_set == "" or facts.ratio > settings.idle_at + IDLE_TOLERANCE then
    reset_pause(track)
    return track.run
  end
  if facts.has_ball() then
    if track.idle_until > 0 then
      track.idle_until = 0
      track.next_idle = facts.now + in_range(rng(), settings.idle_every_s)
    end
    return track.run
  end
  if track.idle_until > 0 then
    if facts.now < track.idle_until then return "idle" end
    track.idle_until = 0
  end
  if track.next_idle <= 0 then
    track.next_idle = facts.now + in_range(rng(), settings.idle_every_s)
  elseif facts.now >= track.next_idle and facts.in_play then
    track.idle_until = facts.now + in_range(rng(), settings.idle_for_s)
    track.next_idle = track.idle_until + in_range(rng(), settings.idle_every_s)
    return "idle"
  end
  return track.run
end

return M
