-- vrfw: allow = ["effects"]
-- Match clock: the option row `match_clock` gives the real seconds one minute of the match clock lasts at normal speed.
-- The rate is written at the match start and again at each kick-off, because the game writes its own rate there.
-- An online (synced) match keeps the game's rate: VRFW refuses the write there, so both PCs run one clock.
local OPTION = "match_clock"
-- The game state of open play (g_soccerState), entered at every kick-off.
local IN_PLAY_STATE = 9
-- Real seconds one match minute lasts at the game's own rate.
local RETAIL_MINUTE = VRFW.config("match_clock.retail_minute_seconds")
-- Two rates closer than this are the same rate (float rounding of the game's write).
local SAME_RATE = 1e-4
local log, warn = VRFW.logger("match_clock")

-- The rate this script wrote last in the running match (nil until it writes one).
local written_rate = nil
-- True once VRFW refused the write in the running match: the game's rate stays until the next match.
local refused = false

-- The real seconds per match minute the player chose; 0 means the game's own rate.
local function chosen_seconds()
  return tonumber(VRFW.option(OPTION)) or 0
end

-- The rate that makes one match minute last `seconds` real seconds, kept in proportion to the game's `current` rate.
local function rate_for(seconds, current)
  return current * RETAIL_MINUTE / seconds
end

local function apply(moment)
  if RETAIL_MINUTE == nil then
    return
  end
  local seconds = chosen_seconds()
  if seconds <= 0 or refused then
    return
  end
  local period = VRFW.match.period()
  if period == nil or period.rate <= 0 then
    return
  end
  if written_rate ~= nil and math.abs(period.rate - written_rate) < SAME_RATE then
    return
  end
  local rate = rate_for(seconds, period.rate)
  if not VRFW.match.set_clock_rate(rate) then
    refused = true
    log(string.format("%s: the game's clock rate stays for this match (a synced match, or no timed period)", moment))
    return
  end
  written_rate = rate
  log(string.format("%s: clock rate %.4f -> %.4f (%.1f real s per match minute)", moment, period.rate, rate, seconds))
end

if type(RETAIL_MINUTE) ~= "number" or RETAIL_MINUTE <= 0 then
  warn("options.toml [config.match_clock] retail_minute_seconds is missing or not a positive number: the match clock row does nothing")
  RETAIL_MINUTE = nil
end

VRFW.on("match:start", function()
  written_rate = nil
  refused = false
  apply("match start")
end)

VRFW.on("match:state_enter:" .. IN_PLAY_STATE, function()
  apply("kick-off")
end)
