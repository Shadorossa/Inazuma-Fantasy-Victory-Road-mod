-- lua_patch.scope: lazy
-- VRFW.unit_probe (docs/framework/hud-quad.md «Unit probe»): measures how a layer's local position moves something on
-- screen, without assuming a sign or a unit. The engine computes a screen position when it draws, so a local position
-- set now reads back only some frames later: one probe step is called per frame, it places the local origin, reads
-- the screen position, places one probe move, reads again and puts the origin back. Used by the HUD quad placer, the
-- team dock's card box pill and the skill move prompt. Defines functions only: no engine call at load time.
if VRFW.unit_probe == nil then
  local Probe = {}
  --- Internal: metatable index of a probe.
  Probe.__index = Probe

  --- Advanced: Namespace of the local-to-screen unit probe: new(o), the default probe move (local units), the frames between a move and its read, the smallest unit taken as «it moved».
  VRFW.unit_probe = {
    --- Advanced: Local units of the probe move.
    STEP = 100,
    --- Advanced: Frames between setting a local position and reading the screen position it gives.
    WAIT = 2,
    --- Advanced: Screen units per local unit under which an axis counts as not following its local position.
    MIN_UNIT = 0.05,
  }

  --- Advanced: A probe. o.place(local_x, local_y) sets the measured thing's local position (offsets from the caller's
  --- own base), o.read() answers its screen x, y (nil when the game gives none), o.axes = "x" to measure x only
  --- (default x and y), o.read_frames = the frames a read may answer nil before the probe fails (default 1),
  --- o.step / o.wait override STEP / WAIT.
  function VRFW.unit_probe.new(o)
    return setmetatable({ o = o, stage = "origin", wait = 0, misses = 0 }, Probe)
  end

  -- The screen place now; nil while it is unreadable, false once it stayed unreadable for read_frames frames.
  function Probe:read_now()
    local x, y = self.o.read()
    if type(x) == "number" and (self.o.axes == "x" or type(y) == "number") then
      self.misses = 0
      return x, y
    end
    self.misses = self.misses + 1
    if self.misses >= (self.o.read_frames or 1) then
      return false
    end
    return nil
  end

  --- Advanced: One frame of the measure. Answers the result { unit_x, unit_y, x0, y0 } once known (screen units per
  --- local unit, the screen place at the local origin; unit_y and y0 nil with axes = "x"), nil while measuring,
  --- false and the reason when the place cannot be read or does not follow the local position.
  function Probe:step()
    if self.result ~= nil then
      return self.result, self.why
    end
    if self.wait > 0 then
      self.wait = self.wait - 1
      return nil
    end
    local step = self.o.step or VRFW.unit_probe.STEP
    local wait = self.o.wait or VRFW.unit_probe.WAIT
    if self.stage == "origin" then
      self.o.place(0, 0)
      self.stage, self.wait = "read_origin", wait
      return nil
    end
    local x, y = self:read_now()
    if x == nil then
      return nil
    end
    if x == false then
      if self.stage == "read_step" then
        self.o.place(0, 0)
      end
      self.result, self.why = false, "no screen place"
      return false, self.why
    end
    if self.stage == "read_origin" then
      self.x0, self.y0 = x, y
      self.o.place(step, step)
      self.stage, self.wait = "read_step", wait
      return nil
    end
    self.o.place(0, 0)
    local unit_x = (x - self.x0) / step
    local unit_y = self.o.axes ~= "x" and (y - self.y0) / step or nil
    local min = VRFW.unit_probe.MIN_UNIT
    if math.abs(unit_x) < min or (unit_y ~= nil and math.abs(unit_y) < min) then
      self.result, self.why = false, "the screen place does not follow the local position"
      return false, self.why
    end
    self.result = { unit_x = unit_x, unit_y = unit_y, x0 = self.x0, y0 = self.y0 }
    return self.result
  end
end
