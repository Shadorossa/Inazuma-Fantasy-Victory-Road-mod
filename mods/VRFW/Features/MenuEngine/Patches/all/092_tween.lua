-- lua_patch.scope: lazy
-- VRFW tween: values that ease from where they are to a target over a number of frames, stepped once per frame by a
-- screen's Step. A screen keeps one tween for every look it animates (a card's size and grey, an arrow's press) under
-- a key of its own and reads the eased value back when it draws. Defines functions only: no engine call at load time.
if VRFW.tween == nil then
  local T = {}
  --- Internal: metatable index of the tween.
  T.__index = T
  --- Advanced: Class of the tween.
  VRFW.tween = T

  --- Advanced: The easing curves by name, each a function of the time 0..1 answering the progress 0..1.
  T.EASINGS = {
    linear = function(t) return t end,
    smoothstep = function(t) return t * t * (3 - 2 * t) end,
    out_quad = function(t) return 1 - (1 - t) * (1 - t) end,
    in_out_quad = function(t) return t < 0.5 and 2 * t * t or 1 - (-2 * t + 2) ^ 2 / 2 end,
    out_cubic = function(t) return 1 - (1 - t) ^ 3 end,
    in_out_cubic = function(t) return t < 0.5 and 4 * t * t * t or 1 - (-2 * t + 2) ^ 3 / 2 end,
    out_back = function(t) return 1 + 2.70158 * (t - 1) ^ 3 + 1.70158 * (t - 1) ^ 2 end,
  }

  --- Advanced: The progress at time `t` (0..1, clamped) on easing `name` (out_quad when the name is unknown).
  function T.ease(name, t)
    local curve = T.EASINGS[name] or T.EASINGS.out_quad
    return curve(math.max(0, math.min(1, t)))
  end

  --- Advanced: A tween whose values take `spec.frames` frames (at least 1) on easing `spec.easing` to reach a target.
  function T.new(spec)
    local self = setmetatable({}, T)
    self.frames = math.max(1, math.floor(tonumber(spec and spec.frames) or 1))
    self.easing = spec and spec.easing or "out_quad"
    self.values = {}
    return self
  end

  --- Advanced: The value of `key` as drawn now, or `default` when the key has none yet.
  function T:value(key, default)
    local v = self.values[key]
    if v == nil then
      return default
    end
    return v.from + (v.to - v.from) * T.ease(self.easing, v.frame / self.frames)
  end

  --- Advanced: Puts `key` at `value` at once, with no easing.
  function T:snap(key, value)
    self.values[key] = {from = value, to = value, frame = self.frames}
  end

  --- Advanced: Eases `key` from the value it shows now to `target`; a key with no value yet starts at `target`.
  function T:to(key, target)
    local now = self:value(key)
    if now == nil then
      return self:snap(key, target)
    end
    local v = self.values[key]
    if v.to ~= target then
      self.values[key] = {from = now, to = target, frame = 0}
    end
  end

  --- Advanced: Forgets every value.
  function T:clear()
    self.values = {}
  end

  --- Advanced: Advances every value one frame; answers true when a value changed (the screen draws again).
  function T:step()
    local changed = false
    for _, v in pairs(self.values) do
      if v.frame < self.frames then
        v.frame = v.frame + 1
        changed = true
      end
    end
    return changed
  end
end
