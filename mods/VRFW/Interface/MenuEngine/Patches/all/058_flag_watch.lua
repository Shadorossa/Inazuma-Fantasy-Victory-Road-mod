-- lua_patch.scope: lazy

-- Watched flags (docs/framework/news-entry.md §3): VRFW.flag_watch.watch(states) keeps global bit flags equal to what the owning mod says, so what reads them (an «Información» banner, a free-match class gate) follows the mod's event. Defines functions only: no engine call at load time.
if VRFW.flag_watch == nil then
  local W = {
    POLL_STEPS = 30,   -- The steps between two looks at the UTC day (only after a menu change).
    SET_FLAG = VRFW.commands.SET_GLOBAL_BIT_FLAG,  -- CMND_SET_GLOBAL_BIT_FLAG (flag, on): sets the flag.
    GET_FLAG = VRFW.commands.GET_GLOBAL_BIT_FLAG,  -- CMND_GET_GLOBAL_BIT_FLAG (flag): answers whether the flag is on.
  }
  --- Advanced: Namespace: the watched global bit flags of this menu VM.
  VRFW.flag_watch = W

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW flag_watch")
    logger(...)
  end

  -- The registered state functions and the UTC day the flags were last set for (nil: not yet in this VM).
  local watchers, synced_day = {}, nil

  -- Sets every watched flag that differs from its state.
  local function sync()
    for _, states in ipairs(watchers) do
      local ok, flags = pcall(states)
      if not ok then
        log("error", flags)
      elseif type(flags) == "table" then
        for name, on in pairs(flags) do
          local flag, wanted = VRFW.ids.crc32(name), on == true
          if (VRFW.host.command(W.GET_FLAG, flag) == true) ~= wanted then
            VRFW.host.command(W.SET_FLAG, flag, wanted)
            log("flag", name, wanted and "on" or "off")
          end
        end
      end
    end
  end

  -- Sets the flags when the UTC day differs from the one they were set for: the watched states are dates of the day
  -- (anniversary windows, scheduled days, start dates) and settings, so one VM sets them at its first Step and again
  -- only on a new day; a settings change reaches the next menu. (Until 2026-11-29 every POLL_STEPS steps of every VM
  -- asked every state and every flag again: about 1.6 M commands in a 43-minute session.)
  local function sync_for_today()
    local day = VRFW.daily.period("day")
    if synced_day ~= nil and day == synced_day then
      return
    end
    synced_day = day
    sync()
  end

  --- VRFW.flag_watch.watch(states): `states()` answers { [flag name] = on, ... }; the first menu Step sets each flag to its state, and again when the UTC day changes (looked at every POLL_STEPS steps). Call at load.
  function W.watch(states)
    if #watchers == 0 then
      -- the first step looks, then every POLL_STEPS steps (VRFW.host.every)
      -- frame-calls: reads the UTC day only after a menu change (presence.version), at most every POLL_STEPS steps
      VRFW.host.every("VRFW.flag_watch", W.POLL_STEPS, function()
        -- the UTC day is read again only after a menu opened or closed somewhere (no call loops)
        local version = VRFW.menu.presence.version()
        if version ~= nil and version == W.seen then
          return
        end
        W.seen = version
        local ok, err = pcall(sync_for_today)
        if not ok then
          log("error", err)
        end
      end, true)
    end
    watchers[#watchers + 1] = states
  end
end
