-- lua_patch.scope: lazy

-- Watched flags (docs/framework/news-entry.md §3): VRFW.flag_watch.watch(states) keeps global bit flags equal to what the owning mod says, so what reads them (an «Información» banner, a free-match class gate) follows the mod's event. Defines functions only: no engine call at load time.
if VRFW.flag_watch == nil then
  local W = {
    SET_FLAG = VRFW.commands.SET_GLOBAL_BIT_FLAG,  -- CMND_SET_GLOBAL_BIT_FLAG (flag, on): sets the flag.
    GET_FLAG = VRFW.commands.GET_GLOBAL_BIT_FLAG,  -- CMND_GET_GLOBAL_BIT_FLAG (flag): answers whether the flag is on.
    OWNER = "VRFW.flag_watch",                     -- The owner of the first-frame task and of the day handler.
  }
  --- Advanced: Namespace: the watched global bit flags of this menu VM.
  VRFW.flag_watch = W

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW flag_watch")
    logger(...)
  end

  -- The registered state functions.
  local watchers = {}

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

  -- Sets the flags when this VM first knows the UTC day (the daily feed's first numbers, VRFW.daily.on `first`), then
  -- again only when the UTC day turns: the watched states are dates of the day (anniversary windows, scheduled days,
  -- start dates) and settings, so a settings change or a save loaded later is set right by the next menu that opens.
  -- In the title's first menus the feed comes only once the framework's commands answer, so the flags are not set from
  -- the empty answers before. (Until 2026-11-29 every 30 steps of every VM asked every state and flag again; until
  -- 2026-12-05 every 30 steps of a VM that hears no menu news asked the UTC day: about 9 commands a second at the title.)
  local function synced()
    local ok, err = pcall(sync)
    if not ok then
      log("error", err)
    end
  end

  local function start()
    local heard, why = VRFW.daily.on("day", synced, W.OWNER, true)
    if not heard then
      synced()
      log("error", "the flags follow no new UTC day in this script: " .. tostring(why))
    end
  end

  --- VRFW.flag_watch.watch(states): `states()` answers { [flag name] = on, ... }; each flag is set to its state when the first menu knows the UTC day, and again when it changes (VRFW.daily.on). Call at load.
  function W.watch(states)
    if #watchers == 0 then
      VRFW.host.once(W.OWNER, start)
    end
    watchers[#watchers + 1] = states
  end
end
