-- lua_patch.scope: lazy
-- VRFW.colour_pick (docs/framework/colour-pick.md): the colour a screen's picker edits, as three sliders (hue,
-- saturation, brightness), a preset or a typed code. The numbers only: each screen draws it with its own pieces (the Mods
-- screen's `colour` rows, BasicQOL's kit colours). No engine call.
if VRFW.colour_pick == nil then
  local Pick = {}
  Pick.__index = Pick

  --- Advanced: The colour a screen's picker edits: new, SLIDERS, to_rgb, to_hsv, hex, parse.
  local M = {
    -- the sliders in their order: the channel and the range its value is shown in
    SLIDERS = {{key = "h", max = 360}, {key = "s", max = 100}, {key = "v", max = 100}},
  }
  VRFW.colour_pick = M

  -- Where a hue slider's end stands (degrees): 360 would be its start again.
  local LAST_HUE = 359

  --- Advanced: 0xRRGGBB of hue `h` (degrees), saturation `s` and brightness `v` (0..1).
  function M.to_rgb(h, s, v)
    local c = v * s
    local hp = (h % 360) / 60
    local x = c * (1 - math.abs(hp % 2 - 1))
    local r, g, b = 0, 0, 0
    if hp < 1 then
      r, g = c, x
    elseif hp < 2 then
      r, g = x, c
    elseif hp < 3 then
      g, b = c, x
    elseif hp < 4 then
      g, b = x, c
    elseif hp < 5 then
      r, b = x, c
    else
      r, b = c, x
    end
    local m = v - c
    local function byte(t)
      return math.floor((t + m) * 255 + 0.5)
    end
    return byte(r) * 65536 + byte(g) * 256 + byte(b)
  end

  --- Advanced: The red, green and blue of 0xRRGGBB `n`, each 0..1.
  function M.channels(n)
    return math.floor(n / 65536) % 256 / 255, math.floor(n / 256) % 256 / 255, math.floor(n) % 256 / 255
  end

  --- Advanced: Hue (degrees), saturation and brightness (0..1) of 0xRRGGBB `n`.
  function M.to_hsv(n)
    local r, g, b = M.channels(n)
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local d = hi - lo
    local h = 0
    if d > 0 then
      if hi == r then
        h = 60 * (((g - b) / d) % 6)
      elseif hi == g then
        h = 60 * ((b - r) / d + 2)
      else
        h = 60 * ((r - g) / d + 4)
      end
    end
    return h, hi > 0 and d / hi or 0, hi
  end

  --- Advanced: The code of 0xRRGGBB `n`: "#RRGGBB".
  function M.hex(n)
    return string.format("#%06X", math.floor(n))
  end

  --- Advanced: The colour of a typed code ("#1E6FD9" or "1E6FD9"); nil when it is not one.
  function M.parse(text)
    local hex = string.match(text, "^%s*#?(%x%x%x%x%x%x)%s*$")
    return hex ~= nil and tonumber(hex, 16) or nil
  end

  --- Advanced: A colour to edit, starting on 0xRRGGBB `n`. `steps` = { hue = degrees, percent = percent } of one
  --- arrow press.
  function M.new(n, steps)
    local p = setmetatable({steps = steps}, Pick)
    p:set(n)
    return p
  end

  --- Internal: The colour becomes 0xRRGGBB `n` (its channels follow).
  function Pick:set(n)
    self.rgb = math.floor(n)
    self.h, self.s, self.v = M.to_hsv(n)
  end

  --- Internal: The colour now: the one it was set to until a slider moves.
  function Pick:get()
    return self.rgb or M.to_rgb(self.h, self.s, self.v)
  end

  --- Internal: Slider `i` moves by `d` steps.
  function Pick:nudge(i, d)
    local key = M.SLIDERS[i].key
    self.rgb = nil
    if key == "h" then
      self.h = (self.h + d * self.steps.hue) % 360
    else
      self[key] = math.max(0, math.min(1, self[key] + d * self.steps.percent / 100))
    end
  end

  --- Internal: Slider `i` takes the place `f` (0..1) of its track.
  function Pick:place(i, f)
    local key = M.SLIDERS[i].key
    self.rgb = nil
    f = math.max(0, math.min(1, f))
    self[key] = key == "h" and f * LAST_HUE or f
  end

  --- Internal: Where slider `i` stands on its track (0..1).
  function Pick:fraction(i)
    local key = M.SLIDERS[i].key
    return key == "h" and self.h / 360 or self[key]
  end

  --- Internal: The number slider `i` shows (degrees or percent).
  function Pick:shown(i)
    local s = M.SLIDERS[i]
    return math.floor(self:fraction(i) * s.max + 0.5) % (s.key == "h" and s.max or s.max + 1)
  end

  --- Internal: The colour at place `f` (0..1) of slider `i`'s track: every hue at full colour, the other two with the
  --- colour's other channels.
  function Pick:track(i, f)
    local key = M.SLIDERS[i].key
    if key == "h" then
      return M.to_rgb(f * 360, 1, 1)
    elseif key == "s" then
      return M.to_rgb(self.h, f, self.v)
    end
    return M.to_rgb(self.h, self.s, f)
  end
end
