-- lua_patch.scope: lazy

-- Watched flags (docs/framework/news-entry.md §3): VRFW.flag_watch.watch(states) keeps global bit flags equal to what the owning mod says, so what reads them (an «Información» banner, a free-match class gate) follows the mod's event. Defines functions only: no engine call at load time.
if VRFW.flag_watch == nil then
  local W = {
    SET_FLAG = VRFW.commands.SET_GLOBAL_BIT_FLAG,  -- CMND_SET_GLOBAL_BIT_FLAG (flag, on): sets the flag.
    GET_FLAG = VRFW.commands.GET_GLOBAL_BIT_FLAG,  -- CMND_GET_GLOBAL_BIT_FLAG (flag): answers whether the flag is on.
    OWNER = "VRFW.flag_watch",                     -- The owner of the first-frame task and of the day handler.
    GAME_FEED = "VRFW.feed:VRFW.game_loaded",      -- The games put in memory (Rust menu_feed GAME_LOADED): a count.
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

  -- Sets the flags at each number of the game feed (VRFW.game_loaded: its first delivery in this VM, then each time the
  -- game in memory is replaced: a save applied, a new game, a game reset, a carried game) and when the UTC day turns.
  -- The flags are save data: a save the game applies after a menu set them brings back its own values (at the title the
  -- slot loads right after the first menus set them, so a Passion Day banner stayed off all day). The watched states
  -- are dates of the day and settings. The feed comes only once the framework's commands answer, so the flags are not
  -- set from the empty answers before. (Until 2026-11-29 every 30 steps of every VM asked every state and flag again;
  -- until 2026-12-05 every 30 steps of a VM that hears no menu news asked the UTC day; until 2026-12-09 a VM set them
  -- only at its first known UTC day, so a save applied later kept its stale flags.)
  local function synced()
    local ok, err = pcall(sync)
    if not ok then
      log("error", err)
    end
  end

  local function start()
    local owner = "VRFW.flag_watch@" .. tostring(VRFW.host.script()) .. "@" .. (tostring(W):gsub("^table: ", ""))
    local events = VRFW.menu_event
    local ok, why = false, "no menu events in this script"
    if events ~= nil then
      ok, why = events.on(W.GAME_FEED, 0, owner, synced)
    end
    if not ok and (events == nil or why ~= events.LATER) then
      synced()
      log("error", "the flags follow no game load in this script: " .. tostring(why))
    end
    local heard, deaf = VRFW.daily.on("day", synced, W.OWNER, false)
    if not heard then
      log("error", "the flags follow no new UTC day in this script: " .. tostring(deaf))
    end
  end

  --- VRFW.flag_watch.watch(states): `states()` answers { [flag name] = on, ... }; each flag is set to its state at this VM's first game feed, again after each save the game applies (VRFW.game_loaded) and when the UTC day changes (VRFW.daily.on). Call at load.
  function W.watch(states)
    if #watchers == 0 then
      VRFW.host.once(W.OWNER, start)
    end
    watchers[#watchers + 1] = states
  end
end
