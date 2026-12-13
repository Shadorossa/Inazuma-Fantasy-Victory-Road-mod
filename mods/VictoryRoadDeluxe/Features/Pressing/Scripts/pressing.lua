-- vrfw: switch = "pressing"

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Pressing = VictoryRoadDeluxe.Pressing or {}
local P = VictoryRoadDeluxe.Pressing
local info = VRFW.logger("pressing")
local function press_debug(line) VRFW.debug("pressing: " .. line) end

local clamp = VRFW.value.clamp   -- a config number with a default, kept inside its range

local function text_setting(t, k, default)
  local v = t and t[k]
  if type(v) == "string" and v ~= "" then return v end
  return default
end

local function list_setting(t, k, default)
  local v = t and t[k]
  if type(v) ~= "table" then return default end
  local out = {}
  for _, x in ipairs(v) do
    if type(x) == "string" and x ~= "" then out[#out + 1] = x end
  end
  if #out == 0 then return default end
  return out
end

local RAW = VRFW.config("pressing", {})
local SETTINGS = {
  min_players = math.floor(clamp(RAW.min_players, 2, 1, 10)),
  max_players = math.floor(clamp(RAW.max_players, 2, 1, 10)),
  band_m = clamp(RAW.band_m, 14, 0, 200),
  range_m = clamp(RAW.range_m, 32, 1, 200),
  sprint = RAW.sprint ~= false,
  sprint_speed = clamp(RAW.sprint_speed, 0.9, 0.1, 3),
  sprint_drain = clamp(RAW.sprint_drain, 0.9, 0, 5),
  order_ms = math.floor(clamp(RAW.order_ms, 300, 50, 5000)),
  chase = RAW.chase ~= false,
  sprint_resource = text_setting(RAW, "sprint_resource", "VRFW.sprint"),
  winded_state = text_setting(RAW, "winded_state", "winded"),
  min_sprint = clamp(RAW.min_sprint, 0, 0, 1),
  focus_field_gate = text_setting(RAW, "focus_field_gate", "off_ball"),
  hold_commands = list_setting(RAW, "hold_commands", { "CMD_GO_AHEAD_HOLD", "CMD_GO_AHEAD", "CMD_CATCH_BOMB" }),
  double_tap_ms = math.floor(clamp(RAW.double_tap_ms, 300, 0, 2000)),
  hold_ms = math.floor(clamp(RAW.hold_ms, 200, 0, 2000)),
  press_gesture = text_setting(RAW, "press_gesture", "hold"),
  focus_field_gesture = text_setting(RAW, "focus_field_gesture", "double_tap"),
  gate_refresh_ms = math.floor(clamp(RAW.gate_refresh_ms, 1000, 100, 60000)),
  cpu = RAW.cpu ~= false,
  decide_ms = math.floor(clamp(RAW.decide_ms, 500, 50, 10000)),
  press_ms = math.floor(clamp(RAW.press_ms, 2500, 100, 30000)),
  rest_ms = math.floor(clamp(RAW.rest_ms, 1500, 0, 60000)),
  hud_sprite = text_setting(RAW, "hud_sprite", ""),
  arrows = text_setting(RAW, "arrows", "user"),
  cpu_rules = {},
}
-- the AI's own press, per defender ([pressing.ai])
local RAW_AI = type(RAW.ai) == "table" and RAW.ai or {}
SETTINGS.ai = {
  enabled = RAW_AI.enabled ~= false,
  radius_m = clamp(RAW_AI.radius_m, 10, 0, 100),
  ranks = math.floor(clamp(RAW_AI.ranks, 2, 1, 10)),
  chance = clamp(RAW_AI.chance, 0.3, 0, 1),
  cooldown_ms = math.floor(clamp(RAW_AI.cooldown_ms, 6000, 0, 120000)),
  press_ms = math.floor(clamp(RAW_AI.press_ms, 2000, 100, 5000)),
  decide_ms = math.floor(clamp(RAW_AI.decide_ms, 600, 100, 10000)),
}
if SETTINGS.max_players < SETTINGS.min_players then SETTINGS.max_players = SETTINGS.min_players end
if SETTINGS.arrows ~= "both" and SETTINGS.arrows ~= "off" then SETTINGS.arrows = "user" end
if SETTINGS.focus_field_gate ~= "off_ball" and SETTINGS.focus_field_gate ~= "always" then SETTINGS.focus_field_gate = "off" end
-- the gesture phases of your button in which each binding is on: the press runs, or your focus field gate stands open
local PRESS_PHASES = {
  hold = { holding = true },
  double_tap = { second = true },
  press = { down = true, holding = true, second = true },
}
local FOCUS_FIELD_PHASES = {
  hold = { holding = true },
  double_tap = { armed = true, second = true },
  press = { idle = true, down = true, holding = true, armed = true, second = true },
}
if SETTINGS.press_gesture ~= "off" and not PRESS_PHASES[SETTINGS.press_gesture] then SETTINGS.press_gesture = "hold" end
if SETTINGS.focus_field_gesture ~= "off" and not FOCUS_FIELD_PHASES[SETTINGS.focus_field_gesture] then
  SETTINGS.focus_field_gesture = "double_tap"
end
if SETTINGS.press_gesture ~= "off" and SETTINGS.press_gesture == SETTINGS.focus_field_gesture then
  info(string.format("press_gesture and focus_field_gesture are both %q: back to hold and double_tap", SETTINGS.press_gesture))
  SETTINGS.press_gesture, SETTINGS.focus_field_gesture = "hold", "double_tap"
end
if type(RAW.cpu_rule) == "table" then
  for _, r in ipairs(RAW.cpu_rule) do
    if type(r) == "table" then
      SETTINGS.cpu_rules[#SETTINGS.cpu_rules + 1] = {
        carrier_to_own_goal_max_m = tonumber(r.carrier_to_own_goal_max_m),
        carrier_in_own_half = r.carrier_in_own_half == true,
        nearest_within_m = tonumber(r.nearest_within_m),
        ready_within_m = tonumber(r.ready_within_m),
        ready_count = math.floor(clamp(r.ready_count, 1, 1, 10)),
        chance = clamp(r.chance, 1, 0, 1),
      }
    end
  end
end
P.settings = SETTINGS

-- The use meter of the press (owner 2026-12-05): each team spends at most max_use_s seconds of pressing in a row, gets
-- regen_per_s back per second it does not press, and after emptying it presses again only from restart_min_s
-- ([config.pressing] max_use_s / regen_per_s / restart_min_s; the framework's use meter checks and keeps the values,
-- VRFW.meter, docs/framework/use-meter.md). Shown as the line on the L2 guide plate.
local METER = "VictoryRoadDeluxe.pressing"
local metered, meter_why = VRFW.meter.define(METER, {
  max_s = RAW.max_use_s, regen_per_s = RAW.regen_per_s, restart_min_s = RAW.restart_min_s,
})
if not metered then
  info("no use meter, the press has no time limit: " .. tostring(meter_why))
end

-- the soccer states (the press runs only in plain open play)
local Live = VRFW.match.live

local State = {
  team = {
    [0] = { pressers = {}, count = 0, cpu_until = 0, cpu_rest = 0, cpu_next = 0, ai = {}, ai_next = 0 },
    [1] = { pressers = {}, count = 0, cpu_until = 0, cpu_rest = 0, cpu_next = 0, ai = {}, ai_next = 0 },
  },
  gate = {},
  gate_at = 0,
  button = nil,
  phase = "idle",
  carrier = nil,
  ready_at = {},
  owner = nil,
  last_owner = nil,
  hud = false,
  hud_team = nil,
}

local hex = VRFW.ids.hex_text

local function order(ms)
  return { sprint = SETTINGS.sprint, sprint_speed = SETTINGS.sprint_speed, sprint_drain = SETTINGS.sprint_drain, ms = ms }
end

-- The press runs at the ball: its holder while one holds it, otherwise the live ball model where it is now, never a
-- predicted or landing point (the framework reads it again at every AI decision). Without `chase` the pressers run to
-- where it is now.
local BALL_TARGET = { ball = true }

local function target_at(bx, bz)
  if SETTINGS.chase then return BALL_TARGET end
  return { x = bx, z = bz }
end

-- The ball's press point now (x, z): the holder, or the live position of a loose ball; nil = no ball.
local function ball_point()
  local ok, x, z = pcall(VRFW.ai.ball_point)
  if ok and x and z then return x, z end
  return nil
end

local function chance_roll() return VRFW.random.float() end

local function dist(ax, az, bx, bz)
  local dx, dz = ax - bx, az - bz
  return math.sqrt(dx * dx + dz * dz)
end

local function winded(hdl)
  local key = SETTINGS.sprint_resource
  if not key or not VRFW.resource then return false end
  local ok, v = pcall(VRFW.resource.get, key, hdl)
  if not ok or type(v) ~= "table" then return false end
  local okw, w = pcall(VRFW.resource.state, key, hdl, SETTINGS.winded_state)
  if okw and w == true then return true end
  return SETTINGS.min_sprint > 0 and (tonumber(v.ratio) or 1) < SETTINGS.min_sprint
end

local function candidates(team, cx, cz)
  local ok, players = pcall(VRFW.ai.players, team)
  if not ok or type(players) ~= "table" then return {} end
  local list = {}
  for _, p in ipairs(players) do
    if not p.keeper and not p.controlled and not p.ball then
      local d = dist(p.x, p.z, cx, cz)
      if d <= SETTINGS.range_m and not winded(p.handle) then list[#list + 1] = { hdl = p.handle, d = d } end
    end
  end
  table.sort(list, function(a, b) return a.d < b.d end)
  return list
end

local function pick(list)
  local out = {}
  for _, c in ipairs(list) do
    if #out >= SETTINGS.max_players then break end
    if c.d <= SETTINGS.band_m or #out < SETTINGS.min_players then out[#out + 1] = c end
  end
  return out
end

local function arrows_for(team, user)
  return SETTINGS.arrows == "both" or (SETTINGS.arrows == "user" and team == user)
end

local function arrows_off(hdl, mark)
  if mark ~= true then pcall(VRFW.ai.hide_arrow, hdl) end
end

-- The L2 guide shows the press, with the use bar of `team` (your team) under it.
local function set_hud(on, team)
  if SETTINGS.hud_sprite == "" or not VRFW.hud then return end
  if on == State.hud and (not on or team == State.hud_team) then return end
  local opts = (on and metered) and { meter = METER, team = team } or nil
  local ok = pcall(VRFW.hud.go_ahead_guide, on and SETTINGS.hud_sprite or nil, opts)
  if ok then
    State.hud, State.hud_team = on, on and team or nil
    press_debug(on and "the L2 guide shows the press" or "the L2 guide is the game's")
  end
end

-- What a team's press may do now: `want` while its use meter allows it. The meter hears a use when it starts, every
-- frame it is wanted (the meter answers whether it is still allowed) and once when it ends.
local function meter_use(team, want)
  if not metered then return want end
  local t = State.team[team]
  if not want and not t.metering then return false end
  t.metering = want
  local m = VRFW.meter.use(METER, team, want)
  local using = want and m ~= nil and m.using == true
  if want and not using and not t.meter_empty then
    press_debug(string.format("T%d: the press meter is empty (%.1f s left)", team, m and m.level_s or 0))
  end
  t.meter_empty = want and not using
  return using
end

-- The framework hears who presses (the other side's match AI reads it: PressEscape `press`); empty = the press ended.
local function declare(team, list)
  local ok, err = pcall(VRFW.ai.pressing, team, list)
  if not ok then info("the press is not declared to the match AI: " .. tostring(err)) end
end

local function stop(team, why)
  local t = State.team[team]
  t.empty, t.refused = nil, nil
  if t.count == 0 then return end
  for hdl, mark in pairs(t.pressers) do
    pcall(VRFW.ai.release, hdl)
    arrows_off(hdl, mark)
  end
  t.pressers, t.count = {}, 0
  declare(team, {})
  press_debug(string.format("T%d stops pressing (%s)", team, why))
end

-- `carrier` = the rival holding the ball, nil while it is loose or travelling; (cx, cz) = the ball's press point.
local function press(team, carrier, cx, cz, who, user)
  local t = State.team[team]
  local chosen = pick(candidates(team, cx, cz))
  local now_set, n, names = {}, 0, {}
  local target = target_at(cx, cz)
  -- the arrows follow the ball target live; a fixed point is aimed again when the carrier changes
  local aim = SETTINGS.chase and "ball" or (carrier or "loose")
  local arrows = arrows_for(team, user)
  local refused = nil
  for _, c in ipairs(chosen) do
    local ok, done, why = pcall(VRFW.ai.move, c.hdl, target, order(SETTINGS.order_ms))
    if not (ok and done) then
      refused = refused or string.format("%s: %s", hex(c.hdl), tostring(ok and why or done))
    end
    if ok and done then
      -- his arrows when he starts pressing, and a new target for them when the carrier changes
      local mark = t.pressers[c.hdl]
      if arrows and mark ~= nil and mark ~= true and mark ~= aim then
        pcall(VRFW.ai.arrow, c.hdl, target)
        mark = aim
      elseif arrows and mark == nil then
        local oka, shown, why_not = pcall(VRFW.ai.arrow, c.hdl, target)
        mark = (oka and shown) and aim or true
        if mark == true then
          press_debug(string.format("T%d: no arrows on %s (%s)", team, hex(c.hdl), tostring(oka and why_not or shown)))
        end
      elseif mark == nil then
        mark = true
      end
      now_set[c.hdl] = mark
      n = n + 1
      names[#names + 1] = string.format("%s (%.1f m)", hex(c.hdl), c.d)
    end
  end
  local changed = n ~= t.count
  for hdl, mark in pairs(t.pressers) do
    if not now_set[hdl] then
      pcall(VRFW.ai.release, hdl)
      arrows_off(hdl, mark)
      changed = true
    end
  end
  for hdl in pairs(now_set) do
    if not t.pressers[hdl] then changed = true end
  end
  t.pressers, t.count = now_set, n
  if changed then
    local list = {}
    for hdl in pairs(now_set) do list[#list + 1] = hdl end
    declare(team, list)
  end
  -- a refused move order and an empty press are logged when they start (no per-frame line)
  if refused ~= t.refused then
    t.refused = refused
    if refused then info(string.format("T%d: a press order was refused (%s)", team, refused)) end
  end
  local empty = n == 0
  if empty ~= t.empty then
    t.empty = empty
    changed = changed or empty
  end
  if changed then
    local what = carrier and ("the carrier " .. hex(carrier)) or "the loose ball"
    if n > 0 then
      press_debug(string.format("T%d presses %s (%s): %s", team, what, who, table.concat(names, ", ")))
    else
      press_debug(string.format("T%d: nobody can press %s (%s: none in range / all winded)", team, what, who))
    end
  end
end

local function ai_stop(team, why)
  local t = State.team[team]
  local n = 0
  for hdl in pairs(t.ai) do
    pcall(VRFW.ai.release, hdl)
    n = n + 1
  end
  if n > 0 then
    t.ai = {}
    press_debug(string.format("T%d: %d AI press(es) end (%s)", team, n, why))
  end
end

-- A loose or travelling ball: each running AI press of `team` goes on at the ball (the team press's target) until its
-- own end; the next carrier is aimed again by ai_decide.
local function ai_follow(team, bx, bz, now)
  local t = State.team[team]
  for hdl, o in pairs(t.ai) do
    o.carrier = nil
    if now >= o.ends then
      pcall(VRFW.ai.release, hdl)
      t.ai[hdl] = nil
      press_debug(string.format("T%d: AI press of %s ends (time over)", team, hex(hdl)))
    elseif not SETTINGS.chase then
      local ok, done = pcall(VRFW.ai.move, hdl, target_at(bx, bz), order(math.max(math.floor(o.ends - now), 50)))
      if not (ok and done) then t.ai[hdl] = nil end
    end
  end
end

local function ai_decide(team, carrier, cx, cz, now, force)
  local A = SETTINGS.ai
  local t = State.team[team]
  if not force and now < t.ai_next then return end
  t.ai_next = now + A.decide_ms
  local list = candidates(team, cx, cz)
  local eligible = {}
  for _, c in ipairs(list) do eligible[c.hdl] = true end
  for hdl, o in pairs(t.ai) do
    local why = nil
    if now >= o.ends then
      why = "time over"
    elseif not eligible[hdl] then
      why = "winded, out of range or no longer the AI's"
    end
    if why then
      pcall(VRFW.ai.release, hdl)
      t.ai[hdl] = nil
      press_debug(string.format("T%d: AI press of %s ends (%s)", team, hex(hdl), why))
    elseif o.carrier ~= carrier then
      local ok, done = pcall(VRFW.ai.move, hdl, target_at(cx, cz), order(math.max(math.floor(o.ends - now), 50)))
      if ok and done then o.carrier = carrier else t.ai[hdl] = nil end
    end
  end
  for rank = 1, math.min(A.ranks, #list) do
    local c = list[rank]
    if c.d > A.radius_m then break end
    if not t.ai[c.hdl] and now >= (State.ready_at[c.hdl] or 0) and chance_roll() < A.chance then
      local ok, done, why = pcall(VRFW.ai.move, c.hdl, target_at(cx, cz), order(A.press_ms))
      if ok and done then
        t.ai[c.hdl] = { ends = now + A.press_ms, carrier = carrier }
        State.ready_at[c.hdl] = now + A.press_ms + A.cooldown_ms
        press_debug(string.format("T%d: AI press: %s (rank %d, %.1f m) on the carrier %s, %d ms", team, hex(c.hdl), rank, c.d,
          hex(carrier), A.press_ms))
      elseif not t.ai_refused then
        t.ai_refused = true
        info(string.format("T%d: an AI press order was refused (%s: %s)", team, hex(c.hdl), tostring(ok and why or done)))
      end
    end
  end
end

-- Your press button as a tap / double tap / hold reader (made at the first frame; false = not available).
local function button()
  if State.button == nil then
    local make = VRFW.ai.input and VRFW.ai.input.gesture
    local ok, reader = pcall(make, {
      commands = SETTINGS.hold_commands, double_tap_ms = SETTINGS.double_tap_ms, hold_ms = SETTINGS.hold_ms,
    })
    State.button = ok and reader or false
    if not ok then info("your press button reader is not available: " .. tostring(reader)) end
  end
  return State.button or nil
end

local function read_button()
  local reader = button()
  if not reader then
    State.phase = "idle"
    return
  end
  local ok, event = pcall(reader.update, reader)
  if ok and event ~= "none" then press_debug("your press button: " .. tostring(event)) end
  local ok2, phase = pcall(reader.phase, reader)
  State.phase = ok2 and phase or "idle"
end

local function user_holds()
  local phases = PRESS_PHASES[SETTINGS.press_gesture]
  return phases ~= nil and phases[State.phase] == true
end

local function focus_field_open()
  local phases = FOCUS_FIELD_PHASES[SETTINGS.focus_field_gesture]
  return phases ~= nil and phases[State.phase] == true
end

local function rule_holds(r, team, cx, cz, list)
  if r.carrier_to_own_goal_max_m or r.carrier_in_own_half then
    local ok, gx, gz = pcall(VRFW.ai.own_goal, team)
    if not ok or not gx then return false end
    local own = dist(cx, cz, gx, gz)
    if r.carrier_to_own_goal_max_m and own > r.carrier_to_own_goal_max_m then return false end
    if r.carrier_in_own_half then
      local ok2, ox, oz = pcall(VRFW.ai.own_goal, 1 - team)
      if not ok2 or not ox or own >= dist(cx, cz, ox, oz) then return false end
    end
  end
  if r.nearest_within_m and not (list[1] and list[1].d <= r.nearest_within_m) then return false end
  if r.ready_within_m then
    local n = 0
    for _, c in ipairs(list) do
      if c.d <= r.ready_within_m then n = n + 1 end
    end
    if n < r.ready_count then return false end
  end
  return chance_roll() < r.chance
end

local function cpu_wants(team, cx, cz, now)
  local t = State.team[team]
  if now < t.cpu_until then return true end
  if t.cpu_until ~= 0 then
    t.cpu_until = 0
    stop(team, "the CPU's press time is over")
  end
  if now < t.cpu_rest or now < t.cpu_next then return false end
  t.cpu_next = now + SETTINGS.decide_ms
  local list = candidates(team, cx, cz)
  if #list == 0 then return false end
  for i, r in ipairs(SETTINGS.cpu_rules) do
    if rule_holds(r, team, cx, cz, list) then
      t.cpu_until = now + SETTINGS.press_ms
      t.cpu_rest = t.cpu_until + SETTINGS.rest_ms
      press_debug(string.format("T%d (CPU) starts a press: rule %d, %d ms", team, i, SETTINGS.press_ms))
      return true
    end
  end
  return false
end

local function note_button(on, context)
  if on == State.user_held then return end
  State.user_held = on
  press_debug(string.format("your press button %s (%s)", on and "on" or "off", context))
end

-- The cover of a defending team's pressers (pressing_cover.lua): its team press and its AI presses together.
local NOBODY = {}   -- the pressers of a team that presses with nobody (read only)
local function cover(team, bx, bz, now)
  if not P.Cover then return end
  local t = State.team[team]
  if t.count == 0 and next(t.ai) == nil then
    P.Cover.frame(team, bx, bz, NOBODY, now)
    return
  end
  local pressing = {}
  for hdl in pairs(t.pressers) do pressing[hdl] = true end
  for hdl in pairs(t.ai) do pressing[hdl] = true end
  P.Cover.frame(team, bx, bz, pressing, now)
end

local function cover_stop(team, why)
  if P.Cover then P.Cover.stop(team, why) end
end

local function stop_all(why)
  meter_use(0, false)
  meter_use(1, false)
  stop(0, why)
  stop(1, why)
  ai_stop(0, why)
  ai_stop(1, why)
  cover_stop(0, why)
  cover_stop(1, why)
end

-- A loose or travelling ball (a pass, a clearance, a rebound): a press that runs goes on at the ball, for every
-- team but the one that played it last (its own pass is not chased); nobody starts a CPU press on it. A running AI
-- press goes on at the ball the same way until its own end.
local function loose_frame(user, now)
  local bx, bz = ball_point()
  for team = 0, 1 do
    local want, who = false, nil
    if bx and State.last_owner ~= team then
      if user == team then
        want, who = user_holds(), "your press button"
        note_button(want, "loose ball")
      elseif not VRFW.ai.human(team) then
        want, who = SETTINGS.cpu and now < State.team[team].cpu_until, "CPU"
      end
    elseif user == team then
      note_button(user_holds(), "loose ball")
    end
    want = meter_use(team, want)
    if want then
      ai_stop(team, "a team press")
      press(team, nil, bx, bz, who, user)
    else
      stop(team, bx and "loose ball" or "no ball")
    end
    if bx and State.last_owner ~= team then
      if not want then ai_follow(team, bx, bz, now) end
      cover(team, bx, bz, now)
    else
      ai_stop(team, bx and "his team played the ball" or "no ball")
      cover_stop(team, bx and "his team played the ball" or "no ball")
    end
  end
end

-- Each team's focus field gate: the configured one, open for your team while your focus field binding is on.
-- Set on a change and again every gate_refresh_ms (a new match scene starts with no gate).
local function set_gates(user, now)
  if now - State.gate_at >= SETTINGS.gate_refresh_ms then State.gate, State.gate_at = {}, now end
  for team = 0, 1 do
    local mode = (team == user and focus_field_open()) and "off" or SETTINGS.focus_field_gate
    if State.gate[team] ~= mode then
      State.gate[team] = mode
      local ok, done, why = pcall(VRFW.ai.focus_field_gate, team, mode)
      if not (ok and done) and not State.gate_warned then
        State.gate_warned = true
        info("focus field gate not set: " .. tostring(ok and why or done))
      end
    end
  end
end

-- The press step runs every half press order (owner 2026-12-11: «cada 0,15 s» with order_ms 300): each order is renewed
-- before it runs out, and the ball, the pressers and the cover are not read every frame.
local STEP_MS = SETTINGS.order_ms / 2
local step_at = nil

local function reset_match()
  step_at = nil
  State.gate, State.gate_at, State.ready_at, State.carrier = {}, 0, {}, nil
  if metered then VRFW.meter.reset(METER) end
  for team = 0, 1 do State.team[team].metering, State.team[team].meter_empty = nil, nil end
  if P.Cover then P.Cover.reset() end
  if State.button then pcall(State.button.reset, State.button) end
  State.phase = "idle"
end

VRFW.on("match:start", function() reset_match() return nil end)
VRFW.on("match:end", function() reset_match() return nil end)

-- The ball goes free (a pass, a clearance, a shot, a lost duel): the team that had it last played it, even when it held
-- it between two steps, and the press step runs at the next frame, not at its next beat.
VRFW.on("match:ball_free", function(ev)
  local a = ev.args or ev
  local team = a.last_owner_team
  if team == 0 or team == 1 then State.last_owner = team end
  step_at = nil
  return nil
end)

-- Each frame: your press button (its hold and double tap need every frame) and the focus field gates it opens; every
-- STEP_MS the press step: the ball, who presses, the orders, the cover.
VRFW.on("frame:tick", function(ev)
  local m = ev.match or VRFW.match()
  local now = VRFW.now_ms()
  read_button()
  set_gates(m and m.user_team, now)
  if step_at ~= nil and now - step_at < STEP_MS and now >= step_at then return nil end
  step_at = now
  if not m or not Live.in_play(m) then
    stop_all("play stopped")
    State.owner, State.last_owner, State.carrier = nil, nil, nil
    set_hud(false, nil)
    return nil
  end
  local user = m.user_team
  local ok, carrier, cteam, cx, cz = pcall(VRFW.ai.ball)
  if not ok or not carrier or (cteam ~= 0 and cteam ~= 1) then
    State.owner, State.carrier = nil, nil
    loose_frame(user, now)
    return nil
  end
  if State.owner ~= cteam then
    State.owner, State.last_owner = cteam, cteam
    set_hud((user == 0 or user == 1) and cteam ~= user, user)
    for team = 0, 1 do
      local t = State.team[team]
      t.cpu_until, t.cpu_next = 0, 0
    end
  end
  meter_use(cteam, false)
  stop(cteam, "his team has the ball")
  ai_stop(cteam, "his team has the ball")
  cover_stop(cteam, "his team has the ball")
  local team = 1 - cteam
  local new_carrier = State.carrier ~= carrier
  State.carrier = carrier
  local want, who
  local human = VRFW.ai.human(team)
  if user == team then
    want, who = user_holds(), "your press button"
    note_button(want, "the rival's carrier " .. hex(carrier))
  elseif human then
    want, who = false, "a human"
  else
    want, who = SETTINGS.cpu and cpu_wants(team, cx, cz, now), "CPU"
  end
  local wanted = want
  want = meter_use(team, want)
  if want then
    ai_stop(team, "a team press")
    press(team, carrier, cx, cz, who, user)
  else
    local why = user == team and "press button released" or (human and "a human drives the team" or "the CPU does not press")
    stop(team, wanted and "the press meter is empty" or why)
    if SETTINGS.ai.enabled then ai_decide(team, carrier, cx, cz, now, new_carrier) end
  end
  cover(team, cx, cz, now)
  return nil
end)

info(string.format("active: %d-%d pressers within %.0f m (range %.0f m), sprint %s, focus field %s, your button %s, CPU %s (%d rules)",
  SETTINGS.min_players, SETTINGS.max_players, SETTINGS.band_m, SETTINGS.range_m,
  string.format("%s (speed x%.2f, drain x%.2f)", tostring(SETTINGS.sprint), SETTINGS.sprint_speed, SETTINGS.sprint_drain),
  SETTINGS.focus_field_gate, table.concat(SETTINGS.hold_commands, " / "), tostring(SETTINGS.cpu), #SETTINGS.cpu_rules))
info(string.format("AI press: %s, the nearest %d within %.0f m, chance %.2f every %d ms, %d ms then %d ms cooldown",
  SETTINGS.ai.enabled and "on" or "off", SETTINGS.ai.ranks, SETTINGS.ai.radius_m, SETTINGS.ai.chance,
  SETTINGS.ai.decide_ms, SETTINGS.ai.press_ms, SETTINGS.ai.cooldown_ms))
info(string.format("your button: press on %s, the game's focus field on %s (double tap within %d ms, hold from %d ms)",
  SETTINGS.press_gesture, SETTINGS.focus_field_gesture, SETTINGS.double_tap_ms, SETTINGS.hold_ms))
info(string.format("HUD: L2 press guide %s, arrows %s", SETTINGS.hud_sprite ~= "" and SETTINGS.hud_sprite or "off",
  SETTINGS.arrows))
