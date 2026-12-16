-- lua_patch.scope: lazy
-- VRFW.key_repeat (docs/framework/grid.md «Auto-repeat»): the beat of a held key in real time. A menu reads a held
-- key as a level (true every frame while it is down), so a reader that acts every frame, or counts frames between
-- repeats, runs at the frame rate (owner shot at 140 fps, 2026-12-07). A beat answers the press, then a repeat after
-- FIRST_MS and every EVERY_MS of the framework clock (CMND_VRFW_CLOCK_MS): the same pace at any frame rate. The clock is
-- read only on a press and while a repeating key is held: a quiet frame asks the game nothing. A wait (an opening
-- guard that ignores input for a while) is timed the same way: the clock is read only while it runs. A beat needs a
-- level: read a menu input through VRFW.key_repeat.held, which reads a key the game repeats by itself (CMD_UP / DOWN /
-- LEFT / RIGHT) through its held twin; on the game's repeat frames alone every repeat looks like a new press (owner
-- 2026-12-09: a held d-pad never sped up).
-- Defines functions only: no engine call at load time.
if VRFW.key_repeat == nil then
  local Beat = {}
  --- Internal: metatable index of a beat.
  Beat.__index = Beat
  local Wait = {}
  --- Internal: metatable index of a wait.
  Wait.__index = Wait

  --- Advanced: Namespace of the held key's beat: new([first_ms, every_ms]), held(command[, controls]), wait(frames), the default repeat timing (ms).
  VRFW.key_repeat = {
    --- Advanced: Milliseconds a held key waits before its first repeat (18 frames at 60 fps).
    FIRST_MS = 300,
    --- Advanced: Milliseconds between two repeats of a held key (5 frames at 60 fps).
    EVERY_MS = 83,
  }

  local function now()
    local ms = VRFW.host.command(VRFW.commands.VRFW_CLOCK_MS)
    return type(ms) == "number" and ms or 0
  end

  -- Repeating menu input hash -> the hash of its held level, read from VRFW's [config.key_repeat] at the first held().
  local twins = nil

  local function held_twins()
    if twins ~= nil then
      return twins
    end
    twins = {}
    local repeating = { VRFW.host.config("VRFW", "key_repeat.repeating_inputs", "string") }
    local held = { VRFW.host.config("VRFW", "key_repeat.held_inputs", "string") }
    for i, name in ipairs(repeating) do
      if type(name) == "string" and type(held[i]) == "string" then
        twins[VRFW.crc32(name)] = VRFW.crc32(held[i])
      end
    end
    if next(twins) == nil or #repeating ~= #held then
      VRFW.logger.new("VRFW.key_repeat").once_in_session("twins", "options.toml [config.key_repeat]: "
        .. "repeating_inputs and held_inputs must be two lists of input names of the same length; read "
        .. #repeating .. " and " .. #held .. ": a held repeating key repeats at the game's pace")
    end
    return twins
  end

  --- Advanced: True while menu input `command` (a CMD_* hash) is down on any of `controls` (default both menu
  --- controls), as a level a beat can time: a command the game repeats by itself (input_ctrl binding type 5: true on
  --- the press, then only on the game's own repeat frames) is read through its held twin ([config.key_repeat],
  --- CMD_LEFT -> CMD_LEFT_ON). Read through VRFW.input_news.down: a quiet frame asks the game nothing.
  function VRFW.key_repeat.held(command, controls)
    return VRFW.input_news.down(held_twins()[command] or command, controls) == true
  end

  --- Advanced: A beat for one key (or one group of keys, such as a direction): nothing held yet; it repeats after
  --- `first_ms` and every `every_ms` (default FIRST_MS, EVERY_MS).
  function VRFW.key_repeat.new(first_ms, every_ms)
    return setmetatable({ key = nil, count = 0, next = nil, first = first_ms or VRFW.key_repeat.FIRST_MS,
      every = every_ms or VRFW.key_repeat.EVERY_MS }, Beat)
  end

  --- Advanced: Milliseconds of `frames` frames at 60 fps (a pace written in frames, kept at any frame rate).
  function VRFW.key_repeat.frames_ms(frames)
    return math.floor(frames * 1000 / 60 + 0.5)
  end

  --- Advanced: This frame's beat. `key` is what is held now (any value: true, a direction, a key name; nil = nothing).
  --- Answers 0 on its press (a different key held counts as a press), n on its n-th repeat when `repeats` is true,
  --- nil otherwise.
  function Beat:beat(key, repeats)
    if key == nil then
      self.key, self.count, self.next = nil, 0, nil
      return nil
    end
    if key ~= self.key then
      self.key, self.count = key, 0
      self.next = repeats and now() + self.first or nil
      return 0
    end
    if not repeats then
      return nil
    end
    local t = now()
    if self.next == nil then
      self.next = t + self.first
      return nil
    end
    if t < self.next then
      return nil
    end
    self.count, self.next = self.count + 1, t + self.every
    return self.count
  end

  --- Advanced: Takes `key` (held now; nil = nothing) as already pressed: no press until it is let go, its repeats
  --- starting one first wait after the next beat that asks for them.
  function Beat:hold(key)
    self.key, self.count, self.next = key, 0, nil
  end

  --- Advanced: A wait as long as `frames` frames at 60 fps (an opening guard that ignores input), not started: it is
  --- not over until start() and then that time of the framework clock.
  function VRFW.key_repeat.wait(frames)
    return setmetatable({ ms = VRFW.key_repeat.frames_ms(frames), deadline = nil, done = false }, Wait)
  end

  --- Advanced: A wait of `seconds` real seconds (the most a menu waits for something the game does, such as a menu that
  --- should open or close), not started; `.seconds` holds its length. An error when `seconds` is not a number from 0 (a
  --- missing setting).
  function VRFW.key_repeat.wait_seconds(seconds)
    if type(seconds) ~= "number" or seconds < 0 then
      error("VRFW.key_repeat.wait_seconds: seconds must be a number from 0, got " .. tostring(seconds), 2)
    end
    return setmetatable({ ms = math.floor(seconds * 1000 + 0.5), seconds = seconds, deadline = nil, done = false }, Wait)
  end

  --- Advanced: Starts the wait (a second call keeps the first start).
  function Wait:start()
    if self.deadline == nil then
      self.deadline = now() + self.ms
    end
  end

  --- Advanced: True once the started wait has run its time; the clock is read only while it runs.
  function Wait:over()
    if not self.done and self.deadline ~= nil then
      self.done = now() >= self.deadline
    end
    return self.done
  end

  --- Advanced: The share of the wait that has run, 0 (not started) to 1 (over): how far an animation timed by it is.
  function Wait:progress()
    if self.done then
      return 1
    end
    if self.deadline == nil then
      return 0
    end
    local left = self.deadline - now()
    if left <= 0 then
      self.done = true
      return 1
    end
    return 1 - left / self.ms
  end
end
