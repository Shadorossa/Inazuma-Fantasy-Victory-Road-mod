-- vrfw: read_order = "StoppageTime", switch = "stoppage_time", budget = 200000, memory_kb = 8192, allow = ["effects", "save", "flags"]
-- The built-in values, kept over the mod's [defaults.script] (options.toml).

BasicQOL = BasicQOL or {}
BasicQOL.StoppageTime = BasicQOL.StoppageTime or {}
local info = VRFW.logger("stoppage_time")

-- The settings are options.toml [config.stoppage_time] (with .seconds and .technique), [config.play_on] and
-- [config.stoppage_telop], read strictly (VRFW.settings): a missing or out-of-range value stops this script with an
-- error naming it, never a default written again here.
local get, of_type = VRFW.settings.get, VRFW.settings.of_type

local function set_of(list)
  local s = {}
  for _, v in ipairs(list) do s[v] = true end
  return s
end

local SETTINGS = {
  halves = set_of(of_type("stoppage_time.halves", "table")),
  round_up = of_type("stoppage_time.rounding", "string") == "up",
  min_minutes = math.floor(get("stoppage_time.min_minutes", 0, 60)),
  max_minutes = math.floor(get("stoppage_time.max_minutes", 0, 60)),
  blocked_modes = of_type("stoppage_time.blocked_modes", "table"),
  blocked_states = of_type("stoppage_time.blocked_states", "table"),
  skip_match_tags = of_type("stoppage_time.skip_match_tags", "table"),
  log = of_type("stoppage_time.log", "boolean"),
  seconds = {
    foul = get("stoppage_time.seconds.foul", 0, 600),
    technique = get("stoppage_time.seconds.technique", 0, 600),
    keeper_scene = get("stoppage_time.seconds.keeper_scene", 0, 600),
    goal = get("stoppage_time.seconds.goal", 0, 600),
    substitution = get("stoppage_time.seconds.substitution", 0, 600),
  },
  technique_groups = set_of(of_type("stoppage_time.technique.groups", "table")),
  play_on = of_type("play_on.enabled", "boolean"),
  own_half_until = get("play_on.own_half_until", 0, 1),
  near_goal_from = get("play_on.near_goal_from", 0, 1),
  back_pass_margin = get("play_on.back_pass_margin", 0, 1),
  max_overrun = get("play_on.max_overrun_seconds", 0, 600),
  midfield_max_overrun = get("play_on.midfield_max_overrun_seconds", 0, 600),
  wait_step = get("play_on.wait_step_seconds", 1, 120),
  wait_max = get("play_on.wait_max_seconds", 0, 600),
  shot_settle = get("play_on.shot_settle_seconds", 1, 120),
  end_states = of_type("play_on.end_states", "table"),
  telop = of_type("stoppage_telop.enabled", "boolean"),
  telop_x = get("stoppage_telop.center_x", 0, 1920),
  telop_y = get("stoppage_telop.middle_y", 0, 1080),
  telop_height = get("stoppage_telop.text_height", 8, 120),
  telop_end_states = of_type("stoppage_telop.end_states", "table"),
}
if SETTINGS.max_minutes < SETTINGS.min_minutes then
  error("options.toml [config.stoppage_time] max_minutes " .. SETTINGS.max_minutes .. " is below min_minutes "
    .. SETTINGS.min_minutes)
end

local function log(...)
  if SETTINGS.log then info(...) end
end

local TELOP_MENU = "soccer_constant_menu"   -- the screen of the scoreboard, in every kind of match
local TELOP_REFRESH = "BasicQOL.stoppage_telop_refresh" -- the telop patch's function, called by its global name
local MENU_CALL_SLOT = 0x70 / 8

-- the half being counted
local S = {
  half = nil,          -- its number (1-4), nil = none yet
  counting = false,
  total = 0,           -- game seconds its events added
  counts = {},         -- events by kind
  announced = nil,     -- the minutes set at the regular end
  announced_end = nil, -- the clock second the announced time ends
  over_time = false,   -- the announced time is used up
  whistled = false,
  whistle_clock = nil,
  refusal_logged = false,
  half_over_logged = false,
  play_on = nil,
  waiting = false,
  waited = 0,          -- game seconds added while waiting
  pending_whistle = nil, -- the reason of a whistle that waits for the same
  shot_running = false,  -- the ball is in the shot state
  shot_over = false,   -- past the announced time, the ball left the shot state
  chain_open = false,
  last_owner = nil,
  telop_text = nil,    -- "+N" from the half's regular end to its end, nil = no telop
  cutin_running = false, -- a cut-in is playing
  skip_logged = nil,
  guest = false,       -- the guest of a native online match: the room host counts and ends the half
}

-- who decides the added time and the half end here: "this_pc", "online_host" or "online_guest"
local function decider()
  local ok, who = pcall(VRFW.match.period_decider)
  return (ok and type(who) == "string") and who or "this_pc"
end

local function telop_notify()
  local ok, menu = pcall(VRFW.call, "BasicQOL.StoppageMenuFind", VRFW.crc32(TELOP_MENU))
  if not ok or type(menu) ~= "number" or menu == 0 then return end
  if S.refresh_name == nil then
    local bytes = { string.byte(TELOP_REFRESH, 1, -1) }
    bytes[#bytes + 1] = 0
    S.refresh_name = VRFW.memory.buffer("telop_refresh_name", #bytes)
    VRFW.memory.write_array("u8", S.refresh_name, bytes)
  end
  local called, why = pcall(VRFW.call_vslot, menu, MENU_CALL_SLOT, "ptr, ptr, u32 -> ptr", S.refresh_name, 0, 0)
  if not called then log("telop: the scoreboard's screen was not told (" .. tostring(why) .. ")") end
end

local function telop_set(text)
  if S.telop_text == text then return end
  S.telop_text = text
  telop_notify()
end

local function telop_end()
  S.cutin_running = false
  telop_set(nil)
end

local function period()
  local ok, p = pcall(VRFW.match.period)
  return (ok and type(p) == "table") and p or nil
end

local function skipped_tag()
  for _, t in ipairs(SETTINGS.skip_match_tags) do
    local ok, on = pcall(VRFW.match.has_tag, tostring(t))
    if ok and on then return "match tag " .. tostring(t) end
  end
  return nil
end

local function blocked()
  local tag = skipped_tag()
  if tag then return tag, true end
  for _, k in ipairs(SETTINGS.blocked_modes) do
    local ok, on = pcall(VRFW.mode_is, k)
    if ok and on then return "mode " .. k end
  end
  for _, k in ipairs(SETTINGS.blocked_states) do
    local ok, v = pcall(VRFW.state, k)
    if ok and v ~= nil and v ~= false and v ~= 0 then return "state " .. k end
  end
  return nil
end

-- nothing decided yet about the end of a half
local function reset_half_end()
  S.announced_end, S.over_time, S.whistled = nil, false, false
  S.whistle_clock, S.refusal_logged, S.half_over_logged = nil, false, false
  S.play_on, S.waiting, S.waited, S.pending_whistle = nil, false, 0, nil
  S.shot_running, S.shot_over, S.chain_open = false, false, false
end

local function start_half(p)
  S.half, S.total, S.counts = p.half, 0, {}
  S.announced = nil
  reset_half_end()
  S.last_owner = nil
  telop_end()
  local why, by_tag = nil, false
  if not SETTINGS.halves[p.half] then
    why = "half not in halves"
  else
    why, by_tag = blocked()
  end
  S.guest = decider() == "online_guest"
  if S.guest and why == nil then
    why = "online guest: the room host counts the added time and ends the half, this PC shows his +N"
  end
  S.counting = why == nil
  if by_tag then
    if S.skip_logged ~= why then
      S.skip_logged = why
      log(string.format("no added time in this match (%s, skip_match_tags)", why))
    end
  elseif S.guest then
    log(string.format("half %d: %s", p.half, why))
  elseif why then
    log(string.format("half %d: no added time (%s)", p.half, why))
  end
end

local function current()
  local p = period()
  if p == nil then return nil end
  if S.half ~= p.half then start_half(p) end
  return p
end

local function add(kind)
  if not S.counting then return end
  local p = period()
  if p == nil or p.half ~= S.half or p.clock >= p.length then return end
  S.total = S.total + SETTINGS.seconds[kind]
  S.counts[kind] = (S.counts[kind] or 0) + 1
end

local function minutes_of(total)
  local m = total / 60
  m = SETTINGS.round_up and math.ceil(m - 1e-9) or math.floor(m + 0.5)
  if m < SETTINGS.min_minutes then m = SETTINGS.min_minutes end
  if m > SETTINGS.max_minutes then m = SETTINGS.max_minutes end
  return m
end

local function summary()
  local parts = {}
  for _, k in ipairs({ "foul", "technique", "keeper_scene", "goal", "substitution" }) do
    if S.counts[k] then parts[#parts + 1] = string.format("%s %d", k, S.counts[k]) end
  end
  return #parts > 0 and table.concat(parts, ", ") or "no events"
end

local function telop_text(minutes)
  return "+" .. tostring(minutes)
end

local function attack_fraction(team, x, z)
  local ok_own, ox, oz = pcall(VRFW.ai.own_goal, team)
  local ok_rival, rx, rz = pcall(VRFW.ai.own_goal, 1 - team)
  if not (ok_own and ox and ok_rival and rx) then return nil end
  local ax, az = rx - ox, rz - oz
  local len2 = ax * ax + az * az
  if len2 <= 0 then return nil end
  return ((x - ox) * ax + (z - oz) * az) / len2
end

local function attacker()
  local ok, hdl, team, x, z = pcall(VRFW.ai.ball)
  if ok and hdl and team and x and z then return team, x, z, "carrier" end
  local last = S.last_owner
  if last == nil then return nil end
  local okp, players = pcall(VRFW.ai.players, last.team)
  if not okp or type(players) ~= "table" then return nil end
  for _, pl in ipairs(players) do
    if pl.handle == last.handle then return last.team, pl.x, pl.z, "last owner" end
  end
  return nil
end

local function play_running()
  return S.shot_running or S.chain_open or S.cutin_running
end

local function blow_whistle(why)
  local p = period()
  local past = (p and S.announced_end) and math.max(0, p.clock - S.announced_end) or 0
  local ok, done = pcall(VRFW.match.end_period)
  log(string.format("half %s: whistle (%s), %.0f game s past the announced +%s, clock %.0f, end of the half %s",
    tostring(S.half), why, past, tostring(S.announced), p and p.clock or -1, (ok and done) and "asked" or "NOT asked"))
  S.whistled, S.play_on, S.waiting, S.pending_whistle = true, nil, false, nil
  S.whistle_clock = p and p.clock or nil
end

local function whistle(why)
  if S.guest or S.whistled or not S.over_time then return end
  if play_running() then
    S.pending_whistle = S.pending_whistle or why
    return
  end
  blow_whistle(why)
end

-- the half's end moves to `added` game seconds past its length
local function set_end(added)
  local ok, done = pcall(VRFW.match.set_added_time, math.ceil(added))
  return ok and done == true
end

local function decide(p)
  local team, x, z, whose = attacker()
  if team == nil then
    whistle("nobody has the ball, no owner seen")
    return
  end
  local f = attack_fraction(team, x, z)
  if f == nil or f < SETTINGS.own_half_until then
    whistle(string.format("team %d in its own half, %s at %s of the pitch", team, whose,
      f and string.format("%.2f", f) or "?"))
    return
  end
  local near = f >= SETTINGS.near_goal_from
  local zone = near and "near goal" or "midfield"
  local stop_at = S.announced_end + (near and SETTINGS.max_overrun or SETTINGS.midfield_max_overrun)
  if p.clock >= stop_at - 3 then
    whistle(string.format("%s limit reached, team %d, %s at %.2f of the pitch", zone, team, whose, f))
    return
  end
  if not set_end(stop_at - p.length) then
    whistle("the added time was not written")
    return
  end
  local was = S.play_on
  if was == nil or was.zone ~= zone or was.team ~= team then
    log(string.format("half %d: time up, team %d plays on (%s, %s at %.2f of the pitch), at most until clock %.0f",
      p.half, team, zone, whose, f, stop_at))
  end
  S.play_on = { team = team, zone = zone, front = (was and was.team == team) and math.max(was.front, f) or f }
end

local function running_ended()
  if S.whistled or play_running() then return end
  if S.pending_whistle then
    blow_whistle(S.pending_whistle)
  elseif S.waiting then
    S.waiting = false
    local p = period()
    if p and not S.shot_over then decide(p) end
  end
end

-- the clock when a half with added time ended, once per half
local function log_half_over(state)
  if not S.announced_end or S.half_over_logged then return end
  S.half_over_logged = true
  local p = period()
  log(string.format("half %s over in state %d: clock %.0f, length %s, announced end %.0f", tostring(S.half), state,
    p and p.clock or -1, p and tostring(p.length) or "?", S.announced_end))
end

-- A match start or end clears the half, the count and the telop.
local function reset_match()
  S.half, S.counting, S.skip_logged = nil, false, nil
  reset_half_end()
  telop_end()
  return nil
end
VRFW.on("match:start", reset_match)
VRFW.on("match:end", reset_match)

VRFW.on("match:state_enter:9", function()
  current()
  return nil
end)

VRFW.on("match:state_enter:11", function()
  log_half_over(11)
  S.counting = false
  reset_half_end()
  return nil
end)

VRFW.on("match:foul", function()
  add("foul")
  whistle("foul")
  return nil
end)

VRFW.on("match:goal", function()
  add("goal")
  S.shot_running = false
  whistle("goal")
  return nil
end)

VRFW.on("match:cutin_start", function(ev)
  if SETTINGS.technique_groups[ev.arg] then add("technique") end
  S.cutin_running = true
  return nil
end)

VRFW.on("match:cutin_end", function()
  S.cutin_running = false
  running_ended()
  return nil
end)

VRFW.on("match:shot_start", function()
  S.shot_running, S.shot_over, S.pending_whistle = true, false, nil
  return nil
end)

VRFW.on("match:shot_end", function()
  S.shot_running = false
  if S.over_time and not S.whistled then
    S.shot_over = true
    local p = period()
    if p and not S.pending_whistle and not play_running() then
      set_end(math.floor(p.clock) - p.length + SETTINGS.shot_settle)
    end
  end
  running_ended()
  return nil
end)

VRFW.on("match:chain_window_start", function()
  S.chain_open = true
  return nil
end)

VRFW.on("match:chain_window_end", function()
  S.chain_open = false
  running_ended()
  return nil
end)

VRFW.on("match:keeper_save", function()
  whistle("the keeper saved the shot")
  return nil
end)

VRFW.on("match:ball_stopped", function()
  whistle("the shot was stopped")
  return nil
end)

VRFW.on("match:keeper_scene", function()
  add("keeper_scene")
  return nil
end)

VRFW.on("match:substitution:post", function()
  add("substitution")
  return nil
end)

VRFW.on("match:possession", function(ev)
  local a = ev.actor
  if a == nil or a.team == nil then return nil end
  S.last_owner = { team = a.team, handle = a.handle }
  if S.whistled then
    local now = period()
    if now and S.whistle_clock and not S.refusal_logged and now.clock >= S.whistle_clock + SETTINGS.wait_max then
      S.refusal_logged = true
      log(string.format("half %d: the engine has not whistled: clock %.0f, %.0f game s after the end was asked",
        now.half, now.clock, now.clock - S.whistle_clock))
    end
    return nil
  end
  if not S.over_time then return nil end
  if S.shot_over then
    whistle("the shot is over, the ball has a new owner")
    return nil
  end
  local play = S.play_on
  if play == nil then return nil end
  if a.team ~= play.team then
    whistle("the rival won the ball")
    return nil
  end
  if play_running() then return nil end
  local p = period()
  local team, x, z, whose = attacker()
  local f = (p and team) and attack_fraction(team, x, z) or nil
  if f == nil then return nil end
  if play.zone == "midfield" and f < SETTINGS.near_goal_from and f < play.front - SETTINGS.back_pass_margin then
    whistle(string.format("pass back in midfield, %s at %.2f of the pitch, it had reached %.2f", whose, f, play.front))
  else
    decide(p)
  end
  return nil
end)

for _, st in ipairs(SETTINGS.end_states) do
  local n = tonumber(st)
  if n then
    VRFW.on("match:state_enter:" .. math.floor(n), function()
      S.shot_running = false
      whistle("state " .. math.floor(n))
      return nil
    end)
  end
end

VRFW.on("match:time_up:regular", function()
  local p = current()
  if p == nil or not S.counting or S.announced then return nil end
  S.counting = false
  local minutes = minutes_of(S.total)
  local want = minutes * 60
  local wrote = true
  if want > p.added then
    local ok, done = pcall(VRFW.match.set_added_time, want)
    wrote = ok and done == true
  end
  S.announced = minutes
  S.announced_end = p.length + math.max(want, p.added)
  if SETTINGS.telop and minutes > 0 then
    telop_set(telop_text(minutes))
  end
  local who = decider()
  local ok_sent, sent = pcall(VRFW.match.announce_added, minutes)
  log(string.format("half %d: +%d min at clock %.0f, length %d (%.0f s of events: %s; added time %d -> %d game s, write %s), decided by %s%s",
    p.half, minutes, p.clock, p.length, S.total, summary(), p.added, math.max(want, p.added), tostring(wrote), who,
    who == "online_host" and ((ok_sent and sent) and ", sent to the guest" or ", NOT sent to the guest") or ""))
  return nil
end)

-- The guest of a native online match: the room host's announced minutes and added time arrived.
VRFW.on("native_online:added_time", function(ev)
  local p = current()
  if p == nil or not S.guest or ev.half ~= p.half then return nil end
  local minutes = tonumber(ev.minutes) or -1
  if minutes < 0 or S.announced == minutes then return nil end
  S.announced = minutes
  if SETTINGS.telop and minutes > 0 then
    telop_set(telop_text(minutes))
  end
  log(string.format("half %d: +%d min from the room host (his added time %d game s), shown here; this PC is the online guest and decides nothing",
    p.half, minutes, tonumber(ev.added) or -1))
  return nil
end)

-- the announced time is used up, or a limit set after it is reached
VRFW.on("match:time_up:end", function()
  local p = current()
  if p == nil or S.guest or S.announced == nil or not SETTINGS.play_on or S.whistled then return nil end
  -- only at the end itself (length + added time, the trigger's 2 s lead)
  if p.clock < p.length + p.added - 3 then return nil end
  S.over_time = true
  if play_running() then
    if S.waited >= SETTINGS.wait_max then
      -- a running flag never cleared must not hold the half
      S.shot_running, S.chain_open = false, false
      blow_whistle(S.pending_whistle or "wait limit reached")
      return nil
    end
    S.waited = S.waited + SETTINGS.wait_step
    S.waiting = true
    log(string.format("half %d: time up at clock %.0f, the whistle waits for the running play", p.half, p.clock))
    set_end(math.ceil(p.clock) - p.length + SETTINGS.wait_step)
    return nil
  end
  if S.shot_over then
    whistle("the shot is over, loose ball")
    return nil
  end
  decide(p)
  return nil
end)

for _, st in ipairs(SETTINGS.telop_end_states) do
  VRFW.on("match:state_enter:" .. math.floor(st), function()
    log_half_over(math.floor(st))
    telop_end()
    return nil
  end)
end

function BasicQOL.StoppageTime.Telop()
  return S.telop_text or "", SETTINGS.telop_x, SETTINGS.telop_y, SETTINGS.telop_height
end

info(string.format("loaded: %s, %g-%g min, play-on %s (own half until %.2f, near goal from %.2f, at most %g game s, midfield %g), telop %s",
  table.concat((function()
    local t = {}
    for _, k in ipairs({ "foul", "technique", "keeper_scene", "goal", "substitution" }) do
      t[#t + 1] = string.format("%s %gs", k, SETTINGS.seconds[k])
    end
    return t
  end)(), ", "), SETTINGS.min_minutes, SETTINGS.max_minutes, tostring(SETTINGS.play_on), SETTINGS.own_half_until,
  SETTINGS.near_goal_from, SETTINGS.max_overrun, SETTINGS.midfield_max_overrun, tostring(SETTINGS.telop)))
