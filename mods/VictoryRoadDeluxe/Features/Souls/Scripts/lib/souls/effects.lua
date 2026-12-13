-- The reel results: what a skill family does for a player at a skill level (Content/Techniques/Hypertechniques/Soul/soul_skills.toml `effect`),
-- how long it runs, and the answer of the results that last (run speed of a knocked-down opponent). A result of effect
-- "passive" is granted through the passive engine's grant flag, with its reel card's icon as its match HUD icon.

local M = {}

local State = require "lib/souls/state"
local Data = require "lib/souls/data"

local hex = VRFW.ids.hex_text
local Passives = VRFW.passives

local PERCENT = State.PERCENT
local C, skills = nil, nil

-- The results with an end time, and the knocked-down players: the answers stay cheap while there is none.
local timed_count = 0
local knocked = {}   -- hdl -> { speed_multiplier, until_s }
-- The source of the knocked-down players' run speed in VRFW's speed multipliers (VRFW.speed.set_mult: the framework
-- answers match:move_speed natively, no Lua per frame).
local SPEED_SOURCE = "VictoryRoadDeluxe.souls.knockdown"

-- Binds the tunables and the skill families.
function M.setup(config, totem_data)
  C, skills = config.levels, totem_data.skills
end

-- Forgets every result (a new match, or none).
function M.reset()
  timed_count, knocked = 0, {}
  VRFW.speed.clear(SPEED_SOURCE)
end

local function value_at(s, level, list)
  local values = s[list]
  return values[math.min(level, #values)] or 0
end

--- The effects whose result lasts (M.apply): for its `seconds` at the skill level, or while the totem is out when the
--- family has none; the others act once.
M.LASTING = { passive = true, level_points = true, knockdown = true }

--- What skill family `s` gives at skill level `level`, as M.apply reads it: { percent = its percent or nil, units = its
--- tension units or nil, seconds = how long it lasts or nil (nil with `lasting` = while the totem is out), lasting }.
function M.terms(s, level)
  local lasting = M.LASTING[s.effect] == true
  local seconds = value_at(s, level, "seconds")
  local units = value_at(s, level, "units")
  return { percent = #s.values > 0 and value_at(s, level, "values") or nil, units = units > 0 and units or nil,
    seconds = (lasting and #s.seconds > 0 and seconds > 0) and seconds or nil, lasting = lasting }
end

-- The whole seconds a timed passive result has left, as its HUD flag shows them (at least 1 while it runs).
local function seconds_left(fx, now)
  return math.max(1, math.ceil(fx.until_s - now))
end

-- Writes the HUD seconds flag of a timed passive result when the whole seconds it has left changed.
local function show_seconds(fx, now)
  if not (fx.seconds_flag and fx.until_s) then return end
  local left = seconds_left(fx, now)
  if left ~= fx.shown_seconds then
    fx.shown_seconds = left
    pcall(VRFW.set_flag, fx.seconds_flag, left)
  end
end

-- Clears the rule flags of a passive result (its grant, its HUD seconds and its HUD icon).
local function clear_flags(fx)
  if fx.flag then pcall(VRFW.clear_flag, fx.flag) end
  if fx.seconds_flag then pcall(VRFW.clear_flag, fx.seconds_flag) end
  if fx.icon_flag then pcall(VRFW.clear_flag, fx.icon_flag) end
end

local function set_effect(p, s, level, fx)
  local old = p.effects[s.name]
  if old and old.flag and old.flag ~= fx.flag then
    clear_flags(old)
  elseif old and old.seconds_flag and not fx.seconds_flag then
    pcall(VRFW.clear_flag, old.seconds_flag)   -- the same passive again, now without a timer
  end
  if old and old.timed then timed_count = timed_count - 1 end
  fx.name, fx.effect, fx.level = s.name, s.effect, level
  p.effects[s.name] = fx
  if fx.timed then timed_count = timed_count + 1 end
end

local function drop_effect(p, name)
  local fx = p.effects[name]
  if not fx then return end
  clear_flags(fx)
  if fx.timed then timed_count = timed_count - 1 end
  p.effects[name] = nil
end

-- Adds `percent` of each max to the stamina of every player of `p`'s team on the pitch; false without a stamina resource.
local function team_stamina(p, percent)
  local key = C.stamina_resource
  if type(key) ~= "string" or key == "" then return false end
  local done = 0
  for _, q in ipairs(State.on_pitch(p.team)) do
    local ok, v = pcall(VRFW.resource.get, key, q.hdl)
    if ok and type(v) == "table" and v.max and v.max > 0 then
      pcall(VRFW.resource.add, key, q.hdl, v.max * percent / PERCENT)
      done = done + 1
    end
  end
  return done > 0
end

-- The opponent on the pitch nearest to player `p`, nil when none.
local function nearest_opponent(p)
  local me = VRFW.actor(p.hdl)
  if not me or not me.x then return nil end
  local best, best_distance = nil, nil
  for _, q in ipairs(State.pitch()) do
    if q.team ~= p.team then
      local a = VRFW.actor(q.hdl)
      if a and a.x then
        local d = (a.x - me.x) ^ 2 + (a.z - me.z) ^ 2
        if not best_distance or d < best_distance then best, best_distance = q.hdl, d end
      end
    end
  end
  return best
end

-- One result lands: what skill family `s` does for player `p` at skill level `level`; answers a line for the log.
function M.apply(p, s, level, depth)
  local e, v = s.effect, value_at(s, level, "values")
  local seconds = value_at(s, level, "seconds")
  local until_s = (#s.seconds > 0 and seconds > 0) and (State.now() + seconds) or nil
  if e == "none" then
    return "miss"
  elseif e == "passive" then
    local flag = s.passive ~= "" and Passives.grant_flag(s.passive, p.hdl) or nil
    if not flag then return "passive: no grant flag or no passive" end
    pcall(VRFW.set_flag, flag, level)
    local icon_flag = s.icon ~= "" and Passives.grant_icon_flag(s.passive, p.hdl) or nil
    if icon_flag then pcall(VRFW.set_flag, icon_flag, VRFW.crc32(s.icon)) end
    local fx = { flag = flag, until_s = until_s, timed = until_s ~= nil, icon_flag = icon_flag,
      seconds_flag = until_s and Passives.grant_seconds_flag(s.passive, p.hdl) or nil }
    set_effect(p, s, level, fx)
    show_seconds(fx, State.now())
    return string.format("passive %s Lv%d%s", s.passive, level, until_s and string.format(" for %.0f s", seconds) or " while out")
  elseif e == "level_points" then
    set_effect(p, s, level, { value = v, until_s = until_s, timed = until_s ~= nil })
    return string.format("%s %+.0f %%%s", e, v, until_s and string.format(" for %.0f s", seconds) or " while out")
  elseif e == "team_stamina" then
    if team_stamina(p, v) then return string.format("team stamina +%.0f %%", v) end
    local fallback = s.fallback ~= "" and skills[s.fallback]
    if fallback and (depth or 0) < 1 then return "no stamina: " .. M.apply(p, fallback, math.min(level, Data.level_count(fallback)), (depth or 0) + 1) end
    return "no stamina resource"
  elseif e == "team_tension" or e == "team_stamina_tension" then
    local units = value_at(s, level, "units")
    local parts = {}
    if e == "team_stamina_tension" and team_stamina(p, v) then parts[#parts + 1] = string.format("stamina +%.0f %%", v) end
    if units > 0 then
      pcall(VRFW.add_tension, units, State.is_user(p) and "user" or "rival")
      parts[#parts + 1] = string.format("tension +%d", units)
    end
    return "team " .. table.concat(parts, ", ")
  elseif e == "knockdown" then
    local h = nearest_opponent(p)
    if not h then return "knock-down: no opponent" end
    if not knocked[h] then timed_count = timed_count + 1 end
    knocked[h] = { speed_multiplier = math.max(0, 1 + v / PERCENT), until_s = State.now() + seconds }
    VRFW.speed.set_mult(SPEED_SOURCE, h, knocked[h].speed_multiplier)
    return string.format("knock-down on %s: speed x%.2f for %.0f s", hex(h), knocked[h].speed_multiplier, seconds)
  end
  return "unknown effect " .. tostring(e)
end

-- The results that last while the totem is out end with it.
function M.totem_over(p)
  for name, fx in pairs(p.effects) do
    if not fx.until_s then drop_effect(p, name) end
  end
end

-- Ends the results whose time is over.
function M.expire()
  if timed_count <= 0 then return end
  local now = State.now()
  for _, p in pairs(State.players) do
    for name, fx in pairs(p.effects) do
      if fx.until_s and now >= fx.until_s then
        drop_effect(p, name)
      else
        show_seconds(fx, now)
      end
    end
  end
  for h, k in pairs(knocked) do
    if now >= k.until_s then
      knocked[h] = nil
      VRFW.speed.set_mult(SPEED_SOURCE, h, nil)
      timed_count = timed_count - 1
    end
  end
end

-- Clears every grant flag (the match ends).
function M.clear_all()
  for _, p in pairs(State.players) do
    for name in pairs(p.effects) do drop_effect(p, name) end
  end
  M.reset()
end

return M
