-- vrfw: order = 990

TeamMomentum = TeamMomentum or {}

local D = VRFW.declarations
local Live = VRFW.match.live

local info, warn = VRFW.logger("team_momentum")

local LIST = {}            -- momentums in load order
local BY_KEY = {}          -- key -> momentum
local GAINS = {}           -- trigger text -> { { momentum, to, amount } }
local HANDLES = {}         -- team -> a soccer actor handle seen this match
local SCORE = nil          -- { team 0, team 1 } at the last tick
local USER = nil           -- the user's team
local STATE = -1           -- the soccer state at the last tick

local EPS = 1e-6
-- The running phases of this PC's team in a match of the game's own online, sent to the other PC under the team's number
-- (docs/framework/team-momentum.md section 5): the keys of the momentums, one per line.
local ONLINE_KEY = "VRFW.team_momentum"
-- The HUDs' menu feed of each momentum (VRFW.feed:VRFW.team_momentum.<key>): per side (own, rival) its gauge share in
-- steps of 1 / FEED_STEPS, phase, full (1 / 0) and trend (-1 went down, 1 went up, 0 stayed in the last step, whatever
-- moved it, a slow fill or drain whose share stays inside one feed step included); no numbers while it is off or no team is known. A HUD draws from it
-- instead of asking CMND_VRFW_TEAM_MOMENTUM each frame; it is sent only when it changed.
local FEED_PREFIX = "VRFW.team_momentum."
local FEED_STEPS = 256
local FEED_FIELDS = 4
local SIDE_ORDER = { [0] = { 0, 1 }, [1] = { 1, 0 } }   -- user team -> teams in feed order (own, rival)

local function load_declarations()
  local schema, why = D.schema("VRFW.Match.TeamMomentum")
  if not schema then
    warn(why)
    return
  end
  local decls = D.load(schema, warn)
  for _, d in ipairs(decls) do
    if d.entry == "TeamMomentum" then
      if BY_KEY[d.key] then
        warn(string.format("%s: %s declared twice: the first one is kept", d.where, d.key))
      else
        local live = {}
        for _, s in ipairs(d.v.live_states or {}) do live[s] = true end
        local play = {}
        for _, s in ipairs(d.v.play_states or {}) do play[s] = true end
        local m = {
          key = d.key, resource = d.v.resource, switch = d.live, fill = d.v.fill_per_s, behind = d.v.behind_per_s,
          live = live, play = play, drain_only_in_play = d.v.drain_only_in_play == true, levels = math.floor(d.v.levels), start_at = d.v.start_at, phase_seconds = d.v.phase_seconds,
          gains_in_phase = d.v.gains_in_phase, gain_count = 0, flags = {}, pending = { [0] = 0, [1] = 0 },
          team = { [0] = { cur = 0, max = 0, phase = false, level = 0, full = false, trend = 0 }, [1] = { cur = 0, max = 0, phase = false, level = 0, full = false, trend = 0 } },
          on = VRFW.mod_is_on_now(d.live), was_on = nil,
          start_action = d.v.start_action or "", refused = {},
        }
        m.feed_key, m.feed = FEED_PREFIX .. m.key, {}
        LIST[#LIST + 1] = m
        BY_KEY[m.key] = m
      end
    end
  end
  for _, d in ipairs(decls) do
    if d.entry == "MomentumGain" then
      local key = d.v.momentum:find(".", 1, true) and d.v.momentum or (tostring(d.mod) .. "." .. d.v.momentum)
      local m = BY_KEY[key]
      local to = d.v.to
      if not m then
        warn(string.format("%s: momentum %s is not declared: left out", d.where, key))
      elseif to ~= "actor" and to ~= "other" and to ~= "both" then
        warn(string.format("%s: to = %q is not actor, other or both: left out", d.where, tostring(to)))
      else
        GAINS[d.v.on] = GAINS[d.v.on] or {}
        table.insert(GAINS[d.v.on], { momentum = m, to = to, amount = d.v.amount })
        m.gain_count = m.gain_count + 1
      end
    end
  end
end

-- Its file's `switch` acts (docs/framework/hot-reload.md section 8b): read at load, then by follow_switches.
local function enabled(m)
  return m.on
end

local function follow_switches()
  for _, m in ipairs(LIST) do m.on = VRFW.mod_is_on_now(m.switch) end
end

local function side_of(team)
  return team == USER and "user" or "rival"
end

local function remember(ev)
  local a = ev and ev.actor
  if a and a.handle and a.handle ~= 0 and a.team ~= nil and a.team <= 1 then HANDLES[a.team] = a.handle end
end

-- A player of `team` who is in the match now: the last one seen, else the first on the pitch; nil without any.
local function player_of(team)
  local seen = HANDLES[team]
  if seen ~= nil then
    local actor = VRFW.actor(seen)
    if actor and actor.team == team then return seen end
  end
  local first = VRFW.ai.players(team)[1]
  HANDLES[team] = first and first.handle or nil
  return HANDLES[team]
end

-- the handle that addresses a team's gauge: 0 = the user's team, else a player of that team
local function handle_of(team)
  if USER ~= nil and team == USER then return 0 end
  return player_of(team)
end

local function gauge_add(m, team, amount)
  local h = handle_of(team)
  if h == nil then return false end
  local ok, done = pcall(VRFW.resource.add, m.resource, h, amount)
  return ok and done == true
end

local function gauge_get(m, team)
  local h = handle_of(team)
  if h == nil then return nil end
  local ok, v = pcall(VRFW.resource.get, m.resource, h)
  if ok and type(v) == "table" and type(v.cur) == "number" then return v end
  return nil
end

local function set_flag(m, name, on)
  local value = on and 1 or 0
  if m.flags[name] == value then return end
  m.flags[name] = value
  if on then pcall(VRFW.set_flag, name, 1) else pcall(VRFW.clear_flag, name) end
end

local function signal(m, what, team)
  pcall(VRFW.signal, m.key .. "." .. what, player_of(team) or 0)
end

local function clear_flags(m)
  for name, value in pairs(m.flags) do
    if value ~= 0 then pcall(VRFW.clear_flag, name) end
  end
  m.flags = {}
end

-- The other PC's team of a native online match, nil outside one: its phases start and end as its own PC says.
local function other_pcs_team()
  local state = VRFW.native_online.state()
  if (state == "host" or state == "guest") and USER ~= nil then return 1 - USER end
  return nil
end

-- Puts this PC's team's running phases into the match manifest (nothing outside a native online match).
local function send_phases(team)
  if team ~= USER or other_pcs_team() == nil then return end
  local keys = {}
  for _, m in ipairs(LIST) do
    if m.team[team].phase then keys[#keys + 1] = m.key end
  end
  VRFW.native_online.set_value(ONLINE_KEY, team, #keys > 0 and table.concat(keys, "\n") or nil)
end

local function end_phase(m, team, why)
  local t = m.team[team]
  if not t.phase then return end
  t.phase = false
  set_flag(m, m.key .. "." .. side_of(team) .. ".phase", false)
  signal(m, "phase_end", team)
  info(string.format("%s: T%d phase end (%s)", m.key, team, why))
  send_phases(team)
end

-- The phase of `team` begins: its flags, its signal and its log line.
local function begin_phase(m, team, why)
  local t = m.team[team]
  t.phase, t.full = true, false
  set_flag(m, m.key .. "." .. side_of(team) .. ".full", false)
  set_flag(m, m.key .. "." .. side_of(team) .. ".phase", true)
  signal(m, "phase", team)
  info(string.format("%s: T%d phase start (%s, %.1f/%.0f)", m.key, team, why, t.cur, t.max))
  send_phases(team)
end

local function start_phase(m, team, why)
  local t = m.team[team]
  if m.phase_seconds <= 0 or t.phase or not t.full or team == other_pcs_team() then return false end
  begin_phase(m, team, why)
  return true
end

-- The other PC's manifest came: the phases of its team are the ones it names.
local function take_phases()
  local team = other_pcs_team()
  if team == nil then return end
  local running = {}
  for key in (VRFW.native_online.value(ONLINE_KEY, team) or ""):gmatch("[^\n]+") do running[key] = true end
  for _, m in ipairs(LIST) do
    local phase = m.team[team].phase
    if running[m.key] and not phase and enabled(m) then
      begin_phase(m, team, "the other PC")
    elseif phase and not running[m.key] then
      end_phase(m, team, "the other PC")
    end
  end
end

-- Why start_phase refuses `team` now: a reason word and its log text.
local function start_refusal(m, team)
  local t = m.team[team]
  if m.phase_seconds <= 0 then return "no_phase", "the momentum has no phase (phase_seconds 0)" end
  if t.phase then return "running", "the phase is running" end
  return "not_full", string.format("the gauge is not full (%.1f/%.0f)", t.cur, t.max)
end

-- The start button of `team`'s person pressed in soccer state `state`: the phase starts, else the
-- reason is logged when it changes.
local function button_press(m, team, state)
  local why = string.format("button, soccer state %d", state)
  if start_phase(m, team, why) then
    m.refused[team] = nil
    return
  end
  local word, text = start_refusal(m, team)
  if word ~= m.refused[team] then
    m.refused[team] = word
    info(string.format("%s: T%d %s: no phase start: %s", m.key, team, why, text))
  end
end

-- The start button (the event input:action:<start_action>, read by the framework on the controller of the soccer
-- state): a press starts the phase of the side whose person pressed it (the user's, or a local multiplayer rival's).
-- (The time before the press fills the gauge it had: the phase starts on the gauges of now.)
local flush
local function button(m, ev)
  if ev.edge ~= "press" or USER == nil or ev.team == nil or not enabled(m) then return end
  flush(m)
  button_press(m, ev.team, STATE)
end

-- Every running phase ends with its <key>.phase_end signal (its rules take the effects off), then the match's state goes.
local function reset_match(phase_end, why)
  for _, m in ipairs(LIST) do
    for team = 0, 1 do end_phase(m, team, phase_end) end
    clear_flags(m)
    m.pending = { [0] = 0, [1] = 0 }
    for team = 0, 1 do
      local t = m.team[team]
      t.cur, t.max, t.phase, t.level, t.full, t.trend = 0, 0, false, 0, false, 0
    end
    m.refused, m.stepped = {}, true
    m.live_s, m.drain_s, m.since_s = 0, 0, 0
  end
  HANDLES, SCORE = {}, nil
  if why and #LIST > 0 then info(why) end
end

local function behind(team)
  if not SCORE then return false end
  local own, other = SCORE[team + 1], SCORE[2 - team]
  return own ~= nil and other ~= nil and own < other
end

-- The gauges move in steps of STEP_S of frame time (and at a change of the soccer state, a press of the start button):
-- the frames in between only add up their live and draining time. One step reads and writes each gauge once.
local STEP_S = 0.1

-- One frame of momentum `m`: its live time and its draining time add up until the next step.
local function step(m, match, dt)
  local state = tonumber(match.soccer_state) or -1
  local live = Live.live_time_step(match, m.live) > 0
  if live then
    m.live_s = (m.live_s or 0) + dt
    -- drain_only_in_play: the phase stands still outside open play (its gauge and its effects stay)
    if not m.drain_only_in_play or m.play[state] == true then m.drain_s = (m.drain_s or 0) + dt end
  end
  m.since_s = (m.since_s or 0) + dt
  if m.since_s >= STEP_S or state ~= m.step_state then
    m.step_state = state
    flush(m)
  end
end

-- The step of momentum `m`: the time added up since the last one fills or drains the gauges, then its feed.
flush = function(m)
  local live_s, drain_s = m.live_s or 0, m.drain_s or 0
  m.live_s, m.drain_s, m.since_s, m.stepped = 0, 0, 0, true
  for team = 0, 1 do
    local t = m.team[team]
    local add = m.pending[team] or 0
    if t.phase then
      add = add - (t.max > 0 and t.max or 0) / m.phase_seconds * drain_s
      if m.gains_in_phase then add = add + m.fill * live_s end
    else
      add = add + m.fill * live_s + (behind(team) and m.behind * live_s or 0)
    end
    if add ~= 0 then
      if gauge_add(m, team, add) then
        m.pending[team] = 0
      elseif not t.phase then
        m.pending[team] = add
      end
    end
    local v = gauge_get(m, team)
    if v then
      t.trend = v.cur < t.cur - EPS and -1 or (v.cur > t.cur + EPS and 1 or 0)
      t.cur, t.max = v.cur, v.max
    end
    local side = side_of(team)
    if t.phase and t.cur <= EPS and team ~= other_pcs_team() then end_phase(m, team, "empty") end
    local full = (not t.phase) and t.max > 0 and t.cur >= m.start_at * t.max - EPS
    if full ~= t.full then
      t.full = full
      set_flag(m, m.key .. "." .. side .. ".full", full)
      if full then signal(m, "full", team) end
    end
    if m.levels > 0 and t.max > 0 then
      local level = math.min(m.levels, math.floor(t.cur / t.max * m.levels + EPS))
      if level ~= t.level then
        for n = 1, m.levels do set_flag(m, m.key .. "." .. side .. ".level" .. n, level >= n) end
        if level > t.level then signal(m, "level", team) end
        info(string.format("%s: T%d level %d -> %d", m.key, team, t.level, level))
        t.level = level
      end
    end
  end
end

-- Publishes momentum `m`'s feed (on: it acts this frame) after a step, a reset or a switch; the list is kept per
-- momentum, no table per tick.
local function publish(m, on)
  local feed, n = m.feed, 0
  local order = USER ~= nil and SIDE_ORDER[USER] or nil
  if on and order ~= nil and VRFW.in_match() then         -- what TeamMomentum.Get answers for sides -1 / -2
    for _, team in ipairs(order) do
      local t = m.team[team]
      local ratio = t.max > 0 and math.max(0, math.min(1, t.cur / t.max)) or 0
      feed[n + 1] = math.floor(ratio * FEED_STEPS + 0.5) / FEED_STEPS
      feed[n + 2] = t.phase and 1 or 0
      feed[n + 3] = t.full and 1 or 0
      feed[n + 4] = t.trend
      n = n + FEED_FIELDS
    end
  end
  for i = #feed, n + 1, -1 do feed[i] = nil end
  pcall(VRFW.menu_feed.set, m.feed_key, feed)
end

VRFW.on("frame:tick", function(ev)
  if #LIST == 0 then return nil end
  local match = ev.match or {}
  if match.user_team ~= nil and match.user_team ~= USER then
    if USER ~= nil then reset_match("user team changed", "user team changed: gauges, flags and phases reset") end
    USER = match.user_team
  end
  local score = match.score
  if score and not (SCORE and SCORE[1] == score[1] and SCORE[2] == score[2]) then SCORE = { score[1], score[2] } end
  local dt = tonumber(match.dt) or 0
  STATE = tonumber(match.soccer_state) or -1
  for _, m in ipairs(LIST) do
    local on = enabled(m)
    if on ~= m.was_on then
      if m.was_on ~= nil then info(m.key, on and "switched on" or "switched off: no phase, no flags") end
      if not on then
        for team = 0, 1 do end_phase(m, team, "switched off") end
        clear_flags(m)
        for team = 0, 1 do m.team[team].level, m.team[team].full = 0, false end
      end
      m.was_on = on
      m.stepped = true
    end
    if on then
      step(m, match, dt)
    end
    if m.stepped then
      m.stepped = false
      publish(m, on)
    end
  end
  return nil
end)

VRFW.on("option:changed", function() follow_switches() return nil end)

VRFW.on("match:start", function()
  follow_switches()
  reset_match("match start", "match start: gauges, flags and phases reset")
  return nil
end)
VRFW.on("match:end", function()
  reset_match("match end")
  for _, m in ipairs(LIST) do publish(m, false) end
  return nil
end)
VRFW.on("native_online:manifest", function() take_phases() return nil end)
VRFW.on("match:possession", function(ev) remember(ev) return nil end)
VRFW.on("input:select", function(ev) remember(ev) return nil end)

local function event_team(ev)
  local team = ev.actor and ev.actor.team
  if ev.trigger == "match:goal" and ev.match and ev.match.score then
    if SCORE then
      for t = 0, 1 do
        if (ev.match.score[t + 1] or 0) > (SCORE[t + 1] or 0) then team = t end
      end
    end
    SCORE = { ev.match.score[1], ev.match.score[2] }
  end
  if team == nil or team > 1 then return nil end
  return team
end

local function gain_teams(team, to)
  if to == "other" then return { 1 - team } end
  if to == "both" then return { 0, 1 } end
  return { team }
end

local function on_gain(on)
  return function(ev)
    remember(ev)
    local team = event_team(ev)
    if team == nil then return nil end
    for _, g in ipairs(GAINS[on]) do
      local m = g.momentum
      if enabled(m) then
        for _, t in ipairs(gain_teams(team, g.to)) do
          if m.gains_in_phase or not m.team[t].phase then
            if not gauge_add(m, t, g.amount) then m.pending[t] = (m.pending[t] or 0) + g.amount end
          end
        end
      end
    end
    return nil
  end
end

local SUBSTITUTION_EVENT = 318

-- match:substitution post, once per player who comes on: args[1] = the effect event, args[2] = u32* his handle.
local function on_substitution(ev)
  local args = ev.args or {}
  if (tonumber(args[1]) or 0) % 4294967296 ~= SUBSTITUTION_EVENT then return nil end
  local ptr = (tonumber(args[2]) or 0) % 18446744073709551616
  if ptr < 0x10000 then return nil end
  local hdl = VRFW.memory.read("u32", ptr)
  local ok = hdl ~= nil
  hdl = ok and (tonumber(hdl) or 0) % 4294967296 or 0
  if hdl == 0 then return nil end
  local found, actor = pcall(VRFW.actor, hdl)
  local team = found and type(actor) == "table" and actor.team or nil
  if team == nil or team > 1 then return nil end
  HANDLES[team] = hdl
  for _, m in ipairs(LIST) do
    if m.team[team].phase and enabled(m) then
      pcall(VRFW.signal, m.key .. ".phase_join", hdl)
      info(string.format("%s: T%d player 0x%08X came on during the phase: joins it", m.key, team, hdl))
    end
  end
  return nil
end

local function team_of_side(side)
  side = tonumber(side) or -1
  if side == 0 or side == 1 then return side end
  if USER == nil then return nil end
  if side == -2 then return 1 - USER end
  return USER
end

function TeamMomentum.Get(key, side)
  local m = BY_KEY[tostring(key)]
  if not m or not enabled(m) or not VRFW.in_match() then return false end
  local team = team_of_side(side)
  if team == nil then return false end
  local t = m.team[team]
  local ratio = t.max > 0 and math.max(0, math.min(1, t.cur / t.max)) or 0
  return true, ratio, t.phase and 1 or 0, t.level, team, team == USER and 1 or 0, t.full and 1 or 0
end

-- TeamMomentum.PhaseDrain(key) -> what the phase of momentum `key` drains per live second (its gauge's max / phase_seconds),
-- nil for an unknown key or a momentum without a phase: other drains are tuned against it (an awakening's 1/11 of it).
function TeamMomentum.PhaseDrain(key)
  local m = BY_KEY[tostring(key)]
  if not m or m.phase_seconds <= 0 then return nil end
  local ok, max = pcall(VRFW.resource.max, m.resource)
  if not ok or type(max) ~= "number" or max <= 0 then return nil end
  return max / m.phase_seconds
end

-- CMND_VRFW_TEAM_MOMENTUM_START(key, side) -> started; the phase of that team when its gauge is full
function TeamMomentum.Start(key, side)
  local m = BY_KEY[tostring(key)]
  if not m or not enabled(m) or not VRFW.in_match() then return false end
  local team = team_of_side(side)
  if team == nil then return false end
  return start_phase(m, team, "command")
end

load_declarations()
for on in pairs(GAINS) do
  local ok, e = pcall(VRFW.on, on, on_gain(on))
  if not ok then warn(string.format("gain trigger %q: %s: left out", on, tostring(e))) end
end
for _, m in ipairs(LIST) do
  local ok, e = pcall(VRFW.on, "script:signal:" .. m.key .. ".start", function(ev)
    remember(ev)
    local team = ev.actor and ev.actor.team
    if team ~= nil and team <= 1 and enabled(m) then start_phase(m, team, "signal") end
    return nil
  end)
  if not ok then warn(m.key, "start signal:", tostring(e)) end
  if m.start_action ~= "" then
    local ok_button, e_button = pcall(VRFW.on, "input:action:" .. m.start_action, function(ev) button(m, ev) return nil end)
    if not ok_button then warn(m.key, "start button:", tostring(e_button)) end
  end
  -- <key>.start_user / <key>.start_rival: the phase of that side, whoever the signal's actor is (a rule with no actor,
  -- or one whose actor plays for the other side)
  for _, side in ipairs({ { "start_user", -1 }, { "start_rival", -2 } }) do
    local ok_side, e_side = pcall(VRFW.on, "script:signal:" .. m.key .. "." .. side[1], function(ev)
      remember(ev)
      local team = team_of_side(side[2])
      if team ~= nil and enabled(m) then start_phase(m, team, "signal") end
      return nil
    end)
    if not ok_side then warn(m.key, side[1] .. " signal:", tostring(e_side)) end
  end
  info(string.format("%s: gauge %s, %d gains, %d levels, %s, start action %s", m.key, m.resource, m.gain_count, m.levels,
    m.phase_seconds > 0 and string.format("phase from %.0f %% for %.0f s", m.start_at * 100, m.phase_seconds) or "no phase",
    m.start_action ~= "" and m.start_action or "none"))
end
local has_phase = false
for _, m in ipairs(LIST) do
  if m.phase_seconds > 0 then has_phase = true end
end
if has_phase then
  local ok, e = pcall(VRFW.on, "match:substitution:post", on_substitution)
  if not ok then warn("substitution event:", tostring(e)) end
end
