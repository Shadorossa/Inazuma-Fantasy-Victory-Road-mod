-- lua_patch.scope: lazy

-- VRFW.event_scene: plays a game event (an evNN_NNNNN scene, a bust-up talk) from the menus, full screen over them.
-- A reserved event does not start by itself under a menu: the live event player pushes it as the SceneEvent over the
-- menus (crates/vrfw/gameplay/animation/src/types/techniques/animation/live_rt.rs) and ticks it to its end. One loop
-- for every caller: the story talks (088_story_sequence.lua), the Career's scenes, the miximax scene, the technique
-- preview. Nothing runs at chunk load: it only defines functions.
if VRFW.event_scene == nil then
  local E = {
    RESERVE = VRFW.commands.RESERVE_EVENT,             -- (event crc) -> reservation
    EVENT_TEXT = 734285930,   -- (reservation, text name): the event's lines read from that text (RunEvent_TextOverWrite)
    EVENT_PLAIN = 759236289,  -- (reservation, 1 = a plain bust-up talk)
    LIVE_RUN = VRFW.commands.VRFW_ANIM_LIVE_RUN,       -- (reservation, name, note, kind) -> true, slot | false, why
    LIVE_TICK = VRFW.commands.VRFW_ANIM_LIVE_TICK,     -- () -> phase (starting, running, done; idle: none), frame, total
    LIVE_CTL = VRFW.commands.VRFW_ANIM_LIVE_CTL,       -- ("end", 0): the playing event ends; ("hold", 0): never held
                                                       -- on its last frame; ("release", 0): the pause given back
    LIVE_WINDOW = VRFW.commands.VRFW_ANIM_LIVE_WINDOW, -- (0, 0, 0, 0, muted 0): the whole screen, with its sounds
    LIVE_VIEW = VRFW.commands.VRFW_ANIM_LIVE_VIEW,     -- (1, 0, 0): the event's own framing
    LIVE_CAST = VRFW.commands.VRFW_ANIM_LIVE_CAST,     -- (actor, card, kit, number, keeper 1 / 0): who plays an actor of the
                                                       -- next scene -> true | false, why; (): every actor its own again
    FADE = VRFW.commands.FADE,                         -- (1 covers | 0 uncovers, seconds)
    FADE_IN_ALL = VRFW.commands.FADE_IN_ALL,           -- (seconds): every fade off, an event's own closing one too
    -- the skip by holding the button (`hold_skip`): the game's event skip key, on the controllers its events turn on
    SKIP_KEY = VRFW.name_ids.CMD_EVENT_SKIP_HOLD,
    SKIP_CONTROLS = { VRFW.name_ids.EVENT_CTRL_VISUAL, VRFW.name_ids.EVENT_CTRL_TALK },
    SKIP_SOUND = VRFW.commands.EVENT_SKIP_SOUND,
    SKIP_FADE = 0.3,      -- real seconds of the fade to black once the hold is complete
    SKIP_MENU = VRFW.name_ids.vrfw_event_skip_menu,    -- the guide on screen (Menus/event_skip)
    HOLD = "VRFW.event_scene.hold",                    -- menu event to the guide: the share of the hold, 0 to 1
    FPS = 60,             -- timeline frames a second (LIVE_TICK's frame and total)
    START_WAIT = 10,      -- real seconds the event may take to start (its scene loads)
    END_WAIT = 10,        -- real seconds an ended event may take to close before the caller goes on
    GUARD = 900,          -- real seconds (15 min) after which an event that never ends is ended, once
  }
  --- Advanced: Namespace: game events played over the menus.
  VRFW.event_scene = E

  local logger
  local function log(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[i] = tostring((select(i, ...)))
    end
    logger = logger or VRFW.logger.new("event_scene")
    return logger, table.concat(parts, " ")
  end
  local function info(...)
    local l, text = log(...)
    l(text)
  end
  local function warn(...)
    local l, text = log(...)
    l.warn(text)
  end

  local function call(cmd, ...)
    return VRFW.host.command(cmd, ...)
  end

  -- The skip by holding the button ([config.event_scene] skip_hold seconds), as the game's event_menu does it (that menu is open only on the
  -- field and in a match): the guide is on screen while the event runs. Once the hold is complete the event goes black
  -- and silent; step() answers true when the screen is black and the button is up again, so the press never reaches the
  -- menu behind. A button already down when the event starts counts only after its release.
  local function hold_skip()
    local seconds = VRFW.host.config("VRFW", "event_scene.skip_hold", "number")
    local H = { covered = false }
    local armed, timer, black, open = false, nil, nil, true
    call(VRFW.commands.OPEN_MENU_OBJECT, E.SKIP_MENU)
    function H.down()
      return VRFW.input_news.down(E.SKIP_KEY, E.SKIP_CONTROLS)
    end
    function H.close()
      if open then
        open = false
        call(VRFW.commands.CLOSE_MENU_OBJECT, E.SKIP_MENU)
      end
    end
    function H.step()
      local down = H.down()
      if H.covered then return black:over() and not down end
      if not down then
        armed = true
        if timer ~= nil then
          timer = nil
          VRFW.menu_event.emit(E.HOLD, 0)
        end
      elseif armed then
        if timer == nil then
          timer = VRFW.key_repeat.wait_seconds(seconds)
          timer:start()
        end
        VRFW.menu_event.emit(E.HOLD, timer:progress())
        if timer:over() then
          H.covered = true
          H.close()
          call(E.SKIP_SOUND)
          call(E.FADE, 1, E.SKIP_FADE)
          call(E.LIVE_WINDOW, 0, 0, 0, 0, 1)   -- its sounds stop here, and none starts until it ends
          black = VRFW.key_repeat.wait_seconds(E.SKIP_FADE)
          black:start()
        end
      end
      return false
    end
    return H
  end

  --- Advanced: Plays event `event` (its name, "ev72_04010", or its crc) full screen over the menus; answers ran (true
  --- when it ran), its last phase, the frames waited, the frames it ran and skipped (true when `skip` ended it). Call it
  --- from a coroutine: it yields every frame until the event ends. `opts` (all optional):
  --- * `name`: the name the live player logs (default: the event's name);
  --- * `text`: the text the event's lines are read from (the game's RunEvent_TextOverWrite); `plain`: a plain talk;
  --- * `kind`: "talk" = a bust-up talk (its lines end it), else an event;
  --- * `cast`: the characters that play actors of the event, a list of { actor, card, kit, number, keeper }: the actor's
  ---   name in the event ("c11010020"), the character card (0 = nobody, the place stays empty), the kit id (0 or nil =
  ---   his own clothes), the shirt number (0 or nil = none), true = the goalkeeper's kit. The others stay the event's own;
  --- * `note`: a note the live player logs;
  --- * `on_cover(on)`: runs before the event shows (true) and after it ended (false): the caller hides its screen;
  --- * `black`: false = the screen is not turned black while the event loads (the caller has covered it); else the
  ---   black is this function's: every fade is off again once the event ended, also the one the event closes with;
  --- * `fade_in`: seconds of the fade in when the event runs (false = none; default VRFW.reset.FADE_SECONDS);
  --- * `end_black`, `end_fade`: the screen fades to black (in `end_fade` seconds) `end_black` seconds before the end,
  ---   black at once at the end when it did not;
  --- * `on_running(frames)`: runs once when the event runs; `skip()`: asked each running frame, true ends the event;
  --- * `hold_skip`: true = the player skips it by holding the game's event skip button ([config.event_scene] skip_hold
  ---   seconds), with the game's guide on screen: black and silence, then the event ends and this function goes on once the
  ---   button is up;
  --- * `start_wait`, `guard`, `end_wait`: real seconds (defaults E.START_WAIT, E.GUARD, E.END_WAIT);
  --- * `label`: the caller's words in the log lines.
  function E.play(event, opts)
    opts = opts or {}
    local name = opts.name or (type(event) == "string" and event or VRFW.ids.hex_text(event))
    local label = opts.label or name
    local crc = type(event) == "string" and VRFW.crc32(event) or event
    local black = opts.black ~= false
    local h, nowait = call(E.RESERVE, crc)
    local note = opts.note or ""
    if type(h) ~= "number" or h <= 0 then
      note = note .. (note == "" and "" or "; ") .. "CMND_RESERVE_EVENT answered " .. tostring(h) .. " " .. tostring(nowait)
      h = 0
    else
      if opts.text ~= nil then call(E.EVENT_TEXT, h, opts.text) end
      if opts.plain then call(E.EVENT_PLAIN, h, 1) end
    end
    info(label, "reserved:", h ~= 0 and string.format("0x%08X", h) or note)
    if opts.on_cover ~= nil then opts.on_cover(true) end
    if black then call(E.FADE, 1, 0) end   -- black at once while the scene loads: it fades in when it runs
    -- a preview played before may have left a window or a lens on the viewer
    call(E.LIVE_WINDOW, 0, 0, 0, 0, 0)
    call(E.LIVE_VIEW, 1, 0, 0)
    if opts.cast ~= nil then
      call(E.LIVE_CAST)
      for _, who in ipairs(opts.cast) do
        local set, why = call(E.LIVE_CAST, who.actor, who.card or 0, who.kit or 0, who.number or 0, who.keeper and 1 or 0)
        if set ~= true then
          warn(label, "plays with its own characters:", tostring(why))
          break
        end
      end
    end
    local ok, slot = call(E.LIVE_RUN, h, name, note, opts.kind)
    if ok ~= true then
      -- the live player frees the reservation and logs why
      warn(label, "not played over the menus:", tostring(slot))
      if black then call(E.FADE, 0, 0) end
      if opts.on_cover ~= nil then opts.on_cover(false) end
      return false, "refused", 0, 0, false
    end
    -- it ends when its timeline (or a talk's lines) is done, never held on its last frame
    call(E.LIVE_CTL, "hold", 0)
    info(label, "pushed over the menus in scene slot", tostring(slot))
    local fade_in = opts.fade_in
    if fade_in == nil then fade_in = VRFW.reset.FADE_SECONDS end
    local seconds = VRFW.key_repeat.wait_seconds
    local start_wait, guard = seconds(opts.start_wait or E.START_WAIT), seconds(opts.guard or E.GUARD)
    local end_wait = seconds(opts.end_wait or E.END_WAIT)
    start_wait:start()
    guard:start()
    local phase, t, ran_at, ended, skipped, blacked = "starting", 0, nil, false, false, false
    local hold
    while phase == "starting" or phase == "running" do
      coroutine.yield()
      t = t + 1
      local got, frame, total = call(E.LIVE_TICK)
      phase = type(got) == "string" and got or "error"
      if phase == "running" and ran_at == nil then
        ran_at = t
        if fade_in then call(E.FADE, 0, fade_in) end
        info(label, "running after", t, "frames")
        if opts.on_running ~= nil then opts.on_running(t) end
        if opts.hold_skip then hold = hold_skip() end
      end
      if phase == "running" and opts.end_black ~= nil and not blacked and type(frame) == "number"
          and type(total) == "number" and total > 0 and frame / E.FPS >= total / E.FPS - opts.end_black then
        blacked = true
        call(E.FADE, 1, opts.end_fade or 0)
      end
      local live = not ended and (phase == "starting" or phase == "running")
      if live and (opts.skip ~= nil and opts.skip() or hold ~= nil and hold.step()) then
        -- a still starting event ends as soon as its timeline plays
        ended, skipped = true, true
        end_wait:start()
        info(label, "skipped at frame", t)
        call(E.LIVE_CTL, "end", 0)
      end
      local late = (phase == "starting" and start_wait:over()) or guard:over()
      if late and not ended then
        ended = true
        end_wait:start()
        warn(label, "still", phase, "after", t, "frames: ended")
        call(E.LIVE_CTL, "end", 0)
      elseif ended and end_wait:over() then
        warn(label, "did not close", end_wait.seconds, "s after its end: the caller goes on")
        break
      end
    end
    call(E.LIVE_CTL, "release", 0)
    if hold ~= nil then
      hold.close()
      if hold.covered then
        -- an event that ended by itself under the black: the button's release is awaited here
        skipped = true
        local release = seconds(E.END_WAIT)
        release:start()
        while hold.down() and not release:over() do coroutine.yield() end
        call(E.LIVE_WINDOW, 0, 0, 0, 0, 0)
      end
    end
    if opts.end_black ~= nil and not blacked then call(E.FADE, 1, 0) end
    if ran_at == nil and black then call(E.FADE, 0, 0) end
    if opts.on_cover ~= nil then opts.on_cover(false) end
    if ran_at ~= nil and opts.end_black == nil and (black or skipped and hold ~= nil) then
      call(E.FADE_IN_ALL, VRFW.reset.FADE_SECONDS)
    end
    if ran_at == nil then
      warn(label, "did not start:", phase, "after", t, "frames")
      return false, phase, t, 0, skipped
    end
    info(label, "played:", phase, "after", t - ran_at, "running frames")
    return true, phase, t, t - ran_at, skipped
  end
end
