-- Totem levels: level points from live play and in-match actions, the level-ups and what a level gives the running totem.
-- With an SP bar running for the totem (the role key [config.totems] sp_resource) the bar's max is the totem's SP at its
-- level (a level-up adds the difference to the SP left); without one the summon gets the extra time of the level
-- (full time x (SP[level] - SP[1]) / SP[1] x time_scale).

local M = {}

local State = require "lib/totems/state"

local info = VRFW.logger("totems")
local hex = VRFW.ids.hex_text
local Auras = VRFW.auras
local Memory = VRFW.memory

-- The game's match actor record (bound to the game profile in Features/totems.toml).
local ACTOR = "TotemActor"
-- Two SP values closer than this are the same.
local SP_EPSILON = 0.01
local PERCENT = State.PERCENT

local C, data, options, on_level_up = nil, nil, nil, nil

-- Binds the tunables, the totem data, the rows read at kick-off and the level-up listener.
function M.setup(config, totem_data, rows, level_up_listener)
  C, data, options, on_level_up = config.levels, totem_data, rows, level_up_listener
end

-- Updates the rows read at kick-off.
function M.set_options(rows)
  options = rows
end

-- The totem of aura `aura`, nil when it has no declaration.
function M.totem_of(aura)
  return data.totems[aura]
end

-- The level state of player `p`'s totem `aura`: made at level 1 (or the top level with the row on).
function M.level_state(p, aura, T)
  local st = p.levels[aura]
  if st == nil then
    st = { level = options.top_level and #T.sp or 1, points = 0 }
    p.levels[aura] = st
  end
  return st
end

-- The SP bar of player `hdl` for totem `aura`; nil when no bar runs for it.
local function sp_bar(hdl, aura)
  local key = C.sp_resource
  if type(key) ~= "string" or key == "" then return nil end
  local ok, v = pcall(VRFW.resource.get, key, hdl, aura)
  if ok and type(v) == "table" then return v end
  return nil
end
M.sp_bar = sp_bar

-- The bar's max becomes SP[level] x the pool's bar multipliers (`mult`: another mod's ResourceMax); a level-up adds the
-- max's difference to the SP left (the first setting keeps the ratio).
function M.apply_sp_max(p, aura, st, T)
  local v = sp_bar(p.hdl, aura)
  if not v or not v.touched or not v.max or v.max <= 0 then return false end
  local target = T.sp[math.min(st.level, #T.sp)] * (tonumber(v.mult) or 1)
  if math.abs(v.max - target) < SP_EPSILON then
    st.bar_level = st.level
    return true
  end
  local old_cur, old_max = v.cur, v.max
  local ok = pcall(VRFW.resource.scale, C.sp_resource, p.hdl, aura, target / old_max)
  local after = sp_bar(p.hdl, aura)
  if not ok or not after then return false end
  if st.bar_level ~= nil then
    local want = math.max(0, math.min(target, old_cur + (target - old_max)))
    if math.abs(want - after.cur) > SP_EPSILON then pcall(VRFW.resource.add, C.sp_resource, p.hdl, want - after.cur, false, aura) end
  end
  local final = sp_bar(p.hdl, aura) or after
  info(string.format("actor %s T%d: totem %s Lv%d: SP max %.0f -> %.0f, SP %.0f -> %.0f", hex(p.hdl), p.team, Auras.key(aura),
    st.level, old_max, final.max, old_cur, final.cur))
  st.bar_level = st.level
  return true
end

-- Adds `seconds` to the running summon of player `p` (its time left and its full time).
local function add_time(p, seconds, why)
  if not p.actor or seconds <= 0 then return end
  local a = Memory.read_struct(ACTOR, p.actor)
  local left_at, kind = Memory.field_of(ACTOR, "SummonLeft")
  local full_at = Memory.field_of(ACTOR, "SummonFull")
  if not a or not left_at or not full_at then return end
  Memory.write(kind, p.actor + left_at, a.SummonLeft + seconds)
  Memory.write(kind, p.actor + full_at, a.SummonFull + seconds)
  info(string.format("actor %s T%d: totem time +%.1f s (%s): %.1f / %.1f -> %.1f / %.1f", hex(p.hdl), p.team, seconds, why,
    a.SummonLeft, a.SummonFull, a.SummonLeft + seconds, a.SummonFull + seconds))
end

-- The extra seconds of levels `from` -> `to` for a summon of full time `base`.
local function time_bonus(T, base, from, to)
  local sp1 = T.sp[1]
  if not sp1 or sp1 <= 0 or to <= from then return 0 end
  local a, b = T.sp[math.min(from, #T.sp)], T.sp[math.min(to, #T.sp)]
  return base * (b - a) / sp1 * C.time_scale
end

-- A totem just out runs on its SP bar when one runs for it, else on its own time with the time of its level.
function M.decide_mode(p, act, st, T)
  local v = sp_bar(p.hdl, act.aura)
  if v and v.touched then
    act.mode = "points"
    M.apply_sp_max(p, act.aura, st, T)
  else
    act.mode = "timer"
    if st.level > 1 then add_time(p, time_bonus(T, act.base, 1, st.level), string.format("summoned at Lv%d", st.level)) end
  end
  info(string.format("actor %s T%d: totem %s out at Lv%d (LP %.1f): %s", hex(p.hdl), p.team, Auras.key(act.aura), st.level,
    st.points, act.mode == "points" and "on its SP bar" or string.format("on its own time (%.1f s)", act.base)))
end

-- The level points multiplier of the reel results that run on player `p`.
local function points_multiplier(p)
  local m = 1
  for _, fx in pairs(p.effects) do
    if fx.effect == "level_points" then m = m * (1 + fx.value / PERCENT) end
  end
  return m
end

local function level_up(p, aura, st, T)
  local old = st.level
  st.level = st.level + 1
  info(string.format("actor %s T%d: totem %s Lv%d -> Lv%d (LP %.1f, costs %s)", hex(p.hdl), p.team, Auras.key(aura), old,
    st.level, st.points, T.cost_group))
  on_level_up(p, aura, st.level)
  local act = p.active
  if act and act.aura == aura then
    if act.mode == "points" then
      M.apply_sp_max(p, aura, st, T)
    elseif act.mode == "timer" then
      add_time(p, time_bonus(T, act.base, old, st.level), string.format("Lv%d", st.level))
    end
  end
end

-- Adds `amount` level points to the totem player `p` has out (x its lp_scale and the level points results).
function M.add_points(p, amount, why)
  local act = p.active
  if options.top_level or not act or amount <= 0 then return end
  local T = data.totems[act.aura]
  if not T then return end
  local st = p.levels[act.aura]
  local gain = amount * T.lp_scale * points_multiplier(p)
  st.points = st.points + gain
  local thresholds = T.thresholds
  while st.level < #T.sp and thresholds[st.level] and st.points >= thresholds[st.level] do level_up(p, act.aura, st, T) end
  if why then
    info(string.format("actor %s T%d: totem %s +%.1f LP (%s): %.1f, Lv%d", hex(p.hdl), p.team, Auras.key(act.aura), gain, why,
      st.points, st.level))
  end
end

-- Player `p`'s running totem: true, its level, its progress toward the next level (0..1) and 1 at the top level.
function M.progress(p)
  local act = p.active
  local st = act and p.levels[act.aura]
  local T = act and data.totems[act.aura]
  if not st or not T then return nil end
  local thresholds = T.thresholds
  local to = thresholds[st.level]
  if st.level >= #T.sp or not to then return st.level, 1, 1 end
  local from = thresholds[st.level - 1] or 0
  local share = to > from and math.max(0, math.min(1, (st.points - from) / (to - from))) or 1
  return st.level, share, 0
end

-- Logs the levels reached in a match that ends.
function M.log_end()
  for _, p in pairs(State.players) do
    for aura, st in pairs(p.levels) do
      if st.level > 1 then
        info(string.format("match end: actor %s T%d totem %s Lv%d (LP %.1f)", hex(p.hdl), p.team, Auras.key(aura), st.level, st.points))
      end
    end
  end
end

return M
