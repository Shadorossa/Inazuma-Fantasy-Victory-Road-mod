-- Advanced:
-- lua_patch.scope: lazy
VRFW.reset = VRFW.reset or {}
do
  local R = VRFW.reset
  local C = {
    SAVE_WORKING = VRFW.commands.SAVE_WORKING,   -- a save / load job runs
    AUTO_SAVE = VRFW.commands.SYSTEM_AUTO_SAVE,        -- CMND_SYSTEM_AUTO_SAVE
    CARRY = VRFW.commands.VRFW_SLOT_CARRY,
    STRAIGHT = VRFW.commands.VRFW_MENU_TOPBAR_DIRECT,
    GAME_RESET = VRFW.commands.GAME_RESET,             -- CMND_GAME_RESET
    BGM_STOP = VRFW.commands.BGM_STOP,                 -- CMND_BGM_STOP
    NEXT_MENU = VRFW.commands.NEXT_ROOT_MENU,      -- (funcLuaMenuCommand) the root menu of the next state
    NO_PRESS_START = VRFW.commands.SKIP_PRESS_START,
    VS_NEXT = VRFW.commands.VS_MENU_STATE, VS_NEXT2 = VRFW.commands.VS_MENU_STATE_2,
    TITLE_MODE = VRFW.commands.SET_TITLE_MODE,     -- the title's mode value
    FADE = VRFW.commands.FADE,                       -- (1 to black | 0 back in, seconds) the screen fade
    SCREEN_BLACK = VRFW.commands.BRIGHT_IS_CLOSED,   -- () -> true while the screen fade holds black
    FADING = VRFW.commands.BRIGHT_IS_FADE,           -- () -> true while a screen fade runs, in either direction
    CLOCK_MS = VRFW.commands.VRFW_CLOCK_MS,          -- () -> the framework's monotonic real-time milliseconds
    UNSAVED = VRFW.commands.VRFW_SAVE_UNSAVED,       -- () -> count, names of the active slot's staged blobs the game has not saved
    FIELD_LEAVE = VRFW.commands.VRFW_FIELD_LEAVE,    -- () -> true: the field mode on is left (its stand-ins undone)
  }

  --- Advanced: The root menu that loads a menu scene's map (the retail Options, docs/framework/menu-scene.md §2): a scene's root menu entry without the title opens it first.
  R.SCENE_LOADER_MENU = "setting_top_menu"

  -- the ways CMND_VRFW_MENU_SCENE_ROOT_ENTER opens the scene loader without the title (its third argument)
  local SCENE_WAY = { hand_over = "hand_over", reset = "reset" }

  -- Selects the scene that declares root menu `menu` for its entry `way` (SCENE_WAY, nil = through the title) and holds
  -- the black cover; answers its key, or nil and why when no scene declares the menu or a scene is not idle. `asked` =
  -- true: the menu itself asks for its scene (a root menu declared with `on_request` loads none otherwise); a scene's
  -- key (<mod>.<id>): for that one of its scenes.
  local function scene_entry(menu, way, asked)
    local key, why = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_ROOT_ENTER, menu, (VRFW.home_stadium.active()), way, asked or false)
    if type(key) ~= "string" or key == "" then
      return nil, why
    end
    return key
  end

  --- Advanced: Seconds of a menu hand-off's screen fade as the game's own menus ask for it; PC pacing scales it at the fade (docs/framework/pc-pacing.md).
  R.FADE_SECONDS = 0.3
  --- Advanced: The game's VS root (Competition), the menu a reset with `vs` opens.
  R.VS_ROOT_MENU = "soccer_top_menu"
  --- Advanced: The Chronicle top menu, the menu a reset into Chronicle opens (the pending `chronicle_map` action skips it to the board).
  R.CHRONICLE_TOP_MENU = "chronicle_mode_top_menu"

  --- Advanced: Sets the menu that opens after a reset (`vs` = the VS root) and skips the press-start screen.
  function R.next_state(menu, vs, title_mode)
    if type(menu) == "string" then menu = VRFW.crc32(menu) end
    VRFW.host.menu_command(C.NEXT_MENU, vs and 0 or (menu or 0))
    VRFW.host.command(C.NO_PRESS_START, true)
    R.vs_state(vs == true)
    R.title_mode(title_mode)
  end

  --- Advanced: Sets or clears the game's VS menu state as the title's SetupNextStateVsMenu sets it (`[g_gameState]+0x2722` and `+0x2723`): the next reset opens the VS root, and a match that ends in play mode 1 reopens the VS root instead of the empty field (docs/framework/modes-hub.md §32).
  function R.vs_state(on)
    VRFW.host.command(C.VS_NEXT, on == true)
    VRFW.host.command(C.VS_NEXT2, on == true)
  end

  --- Advanced: Sets the game's mode value (the one the title's mode buttons set, read by the match setup: 1 = Competition, 2 = Battle Bay) without a reset (docs/framework/modes-hub.md §26).
  function R.title_mode(value)
    if type(value) == "number" then VRFW.host.command(C.TITLE_MODE, value) end
  end

  --- Advanced: The longest a menu scene's way back into its root menu waits for the game's save job (milliseconds of real time) before it keeps the game in memory (R.scene_root); past it the title reads the save instead (docs/framework/menu-scene.md «The way back waits for the autosave»).
  R.SCENE_SAVE_WAIT_MS = 2000

  --- Internal: Waits, inside a coroutine, at most `limit_ms` milliseconds of real time for the game's save / load job to end; answers whether no job runs any more and the milliseconds waited. Without the framework clock it does not wait.
  function R.wait_save_ms(limit_ms)
    local function clock()
      local ms = VRFW.host.command(C.CLOCK_MS)
      return type(ms) == "number" and ms or nil
    end
    local t0, waited = clock(), 0
    while VRFW.host.command(C.SAVE_WORKING) == true do
      local t = clock()
      if t0 == nil or t == nil then return false, 0 end
      waited = t - t0
      if waited >= limit_ms then return false, waited end
      coroutine.yield()
    end
    local t = clock()
    return true, (t0 ~= nil and t ~= nil) and (t - t0) or waited
  end

  --- Internal: Waits at most 300 frames for the game to finish saving; answers true when it had to wait.
  function R.wait_save()
    local waited = false
    for _ = 1, 300 do
      local busy = VRFW.host.command(C.SAVE_WORKING)
      if busy ~= true then break end
      waited = true
      coroutine.yield()
    end
    return waited
  end

  -- the menu parameter that says a save the game asked for was left out and is still owed (it outlives the resets)
  local OWED_SAVE = "vrfw_owed_save"
  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("VRFW reset")
    logger(...)
  end
  local function Warn(...)
    logger = logger or VRFW.logger.new("VRFW reset")
    logger.warn(...)
  end

  --- Advanced: Starts the game's autosave and answers true when its write job runs. The game copies the whole save into its own buffer inside the call and writes that copy in the background; `wait` = true also waits for the write (for a caller whose next step reads the save file).
  --- Advanced: It also pays an owed save (R.owe_save): the copy holds the whole game.
  function R.save(wait)
    VRFW.param.clear(OWED_SAVE)
    VRFW.host.command(C.AUTO_SAVE)
    local running = VRFW.host.command(C.SAVE_WORKING) == true
    if wait then R.wait_save() end
    return running
  end

  --- Advanced: Notes that a save the game asked for was left out (docs/framework/modes-hub.md §29): the next way to the title or to another save slot saves first.
  function R.owe_save()
    VRFW.param.replace(OWED_SAVE, 1)
  end

  --- Advanced: True while a left-out save is still owed.
  function R.save_owed()
    return VRFW.param.has(OWED_SAVE)
  end

  -- Starts an owed save (waited for with `wait`) and logs it with `why`.
  local function start_owed_save(wait, why)
    local running = R.save(wait)
    Log("the owed save starts " .. why .. ": " .. (running and (wait and "its write ended" or "its write runs") or "no save job after the request"))
  end

  --- Advanced: Starts the owed save, if one is owed, and answers true when it did; `wait` = true also waits for its write (call it from a coroutine then).
  --- Advanced: Without `wait` the write runs in the background: the game copies the save inside the call and its save manager runs a later read (the title's) after that write.
  function R.pay_owed_save(wait, why)
    if not R.save_owed() then
      return false
    end
    start_owed_save(wait, tostring(why or ""))
    return true
  end

  --- Advanced: What a way out of the session (the title, another slot) owes before the game in memory is dropped: the left-out game save (R.owe_save) or mod data staged and not saved yet (any mod's `stage = true` document, CMND_VRFW_SAVE_UNSAVED), which only the game's save of the slot writes (docs/framework/save-slots.md §2.3). Answers whether a save is owed and the unsaved documents' names (nil when none).
  function R.session_save_owed()
    local count, names = VRFW.host.command(C.UNSAVED)
    local mod_data = type(count) == "number" and count > 0 and tostring(names) or nil
    return R.save_owed() or mod_data ~= nil, mod_data
  end

  --- Advanced: Saves before a way out of the session when one is owed (R.session_save_owed); answers true when it saved. The field mode on is left first: its stand-ins never reach the save and its autosave block does not refuse it (the reset leaves it anyway). Staged mod data reaches its files only with the game's write, and the reset drops what is still staged, so the write is waited for: call it from a coroutine (outside one the write runs in the background and the staged documents are lost, logged as a warning).
  function R.pay_session_save(why)
    local owed, mod_data = R.session_save_owed()
    if not owed then
      return false
    end
    VRFW.host.command(C.FIELD_LEAVE)
    local wait = VRFW.host.in_coroutine()
    if mod_data ~= nil and not wait then
      Warn("the save " .. tostring(why or "") .. " cannot be waited for (no coroutine): the reset drops the unsaved mod data " .. mod_data)
    end
    start_owed_save(wait, tostring(why or "") .. (mod_data and (" (unsaved mod data: " .. mod_data .. ")") or ""))
    return true
  end

  --- Internal: The save of a straight reset (`spec.save`): in the background when the game is kept in memory, waited for when the title will read the file.
  local function save_for_reset(kept, log)
    local running = R.save(not kept)
    if not kept then
      log("saved before the reset: the title reads the file")
    elseif running then
      log("save running in the background: the reset does not wait for its write")
    else
      log("no save job after the save request (this mode does not save here)")
    end
  end

  --- Advanced: Restarts the game into a menu without the title screen; answers "straight", or "title" when it fell back to the title. `spec.save` = true also saves the game, without waiting for the write when the game is kept in memory. `spec.cover` = true keeps the screen black from here until the menu lifts it (R.fade(false) or R.uncover): for a menu that does, since a fade to black alone does not outlive the reset.
  function R.straight(spec)
    spec = spec or {}
    local log = type(spec.log) == "function" and spec.log or function() end
    R.wait_save()
    -- a menu scene's root menu is reached through its scene, never bare (the title loads it: "title")
    if spec.menu ~= nil and not spec.vs and R.scene_root(spec.menu, log) then
      return "title"
    end
    local kept, kib, play, players, why = VRFW.host.command(C.CARRY, 1)
    kept = kept == true
    if kept then
      log("game kept in memory: " .. tostring(kib) .. " KiB, play " .. tostring(play) .. " s, " .. tostring(players) .. " players")
    else
      log("no carry (" .. tostring(why or kept) .. ")")
      if spec.need_carry then return "refused" end
    end
    -- after the carry (it refuses while a job runs) and in the same step: the file and the kept game hold the same game
    if spec.save then save_for_reset(kept, log) end
    if spec.bgm_stop and not VRFW.menu_music.goes_on(spec.menu, spec.vs) then VRFW.host.command(C.BGM_STOP, 2) end
    if spec.menu ~= nil or spec.vs then
      R.next_state(spec.menu, spec.vs, spec.title_mode)
    elseif not kept then
      VRFW.host.command(C.NO_PRESS_START, true)
    end
    if spec.cover then VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_SET, "cover_reset") end
    VRFW.host.command(C.GAME_RESET)
    if not kept then
      R.uncover("no straight reset: the title opens")
      return "title"
    end
    local r = VRFW.host.command(C.STRAIGHT)
    if r == true then
      VRFW.host.command(VRFW.commands.VRFW_RESET_STRAIGHT, tostring(spec.menu or (spec.vs and "the VS menu") or "the next state"))
      log("straight reset: the new rpg scene opens the next state (no title)")
      return "straight"
    end
    VRFW.host.command(C.CARRY, 0)
    R.uncover("the straight reset was refused: the title opens")
    log("straight reset refused (" .. tostring(r) .. "): the title after the reset")
    return "title"
  end

  -- the hand-over in flight (menu parameters: they outlive the closing menu's VM): the target root menu (crc32) and
  -- whether the VS menu state is set again once it opens (docs/framework/modes-hub.md §46)
  local HAND = {menu = "vrfw_hand_over_menu", vs = "vrfw_hand_over_vs"}
  R.HAND_OVER = HAND

  --- Advanced: The scene loader (R.SCENE_LOADER_MENU) opened as the root menu in place of a root-redirected menu whose target `menu` (crc32) is a menu scene's root menu (docs/framework/menu-redirect.md §4): `menu`'s scene is selected for the hand-over way (the loader loads its map in this rpg scene, the title over the map opens `menu`) and the game's VS menu state is cleared, as a hand-over into the scene leaves it (the loader's close must not end in InitState, the field must not reserve the VS root again). `save` = true also starts the game's autosave, not waited for. Answers the scene's key, or nil and why. Call it at the loader's OnInit.
  function R.scene_landing(menu, save)
    local key, why = scene_entry(menu, SCENE_WAY.hand_over)
    if key == nil then return nil, why end
    R.vs_state(false)
    VRFW.host.command(C.NO_PRESS_START, true)
    if save then R.save(false) end
    return key
  end

  --- Advanced: Hands the open root menu `spec.close` (its registry name) over to the root menu `spec.menu` (name or crc32) with no game reset, the retail way between two root menus (docs/framework/modes-hub.md §46): the next root menu written (`[g_gameState]+0x2730`), the first VS menu flag set alone (`+0x2722`: `MenuState::Update` then ends in `InitState`, which reserves that menu, and clears the flag), the screen faded to black and `spec.close` closed. No save is read or written and the game is not reloaded.
  --- Advanced: `spec.vs` = true sets the VS menu state again once the target opens (a match from it comes back to the VS root, as after the title's Competition button); `spec.title_mode` sets the game's mode value; `spec.scene` = true hands over only into the target's menu scene (refused, the screen faded back in, when no idle scene declares it), a scene's key (<mod>.<id>) = only into that one of its scenes; `spec.log(text)` gets the steps. With VRFW's `[config.hand_over] probe_lines` above 0 the rpg state probe logs what `InitState` does (its steps, the flags, the loaded-game guard). Answers "handed" (the caller's VM ends with its menu: keep yielding) or "refused". Call it from a coroutine of `spec.close`.
  function R.hand_over(spec)
    spec = type(spec) == "table" and spec or {}
    local log = type(spec.log) == "function" and spec.log or function() end
    local menu = type(spec.menu) == "string" and VRFW.crc32(spec.menu) or spec.menu
    if type(menu) ~= "number" or menu == 0 or type(spec.close) ~= "string" or spec.close == "" or not VRFW.host.in_coroutine() then
      log("hand-over refused: no target, no closing root menu or no coroutine")
      return "refused"
    end
    R.wait_save()
    -- the fade to black first: a scene's black cover, held by the scene entry below, turns the screen black at the next
    -- fade of any bright-fade layer (Flow.ExitCover), which would cut this fade short
    R.fade(true)
    R.wait_fade()
    -- the game drops the close of a menu that still opens (docs/internal/hook-catalog.md «Menu close / open state»): the
    -- menu would stay under the black for good, so its open ends first
    local closing, frames = VRFW.crc32(spec.close), 0
    while VRFW.host.command(VRFW.commands.IS_OPENING_MENU_OBJECT, closing) == true do
      frames = frames + 1
      coroutine.yield()
    end
    if frames > 0 then log("hand-over: " .. spec.close .. " was still opening: waited " .. frames .. " frame(s) under the black") end
    -- a menu scene's root menu (the «Game modes» hub over its stadium) is reached through its scene, never bare: the
    -- open root menu hands over to the scene loader instead, which loads the scene's map in this rpg scene (no reset,
    -- no title, no save read); the title state the field hands over to opens the root menu over the map
    local vs = spec.vs
    local key, why = scene_entry(menu, SCENE_WAY.hand_over, spec.scene)
    if key == nil and spec.scene then
      R.fade(false)
      log("hand-over refused: root menu " .. VRFW.ids.hex_text(menu) .. " has no scene to load (" .. tostring(why) .. ")")
      return "refused"
    end
    if key ~= nil then
      log("hand-over: root menu " .. VRFW.ids.hex_text(menu) .. " is a scene's: " .. R.SCENE_LOADER_MENU .. " loads " .. key .. " first")
      R.pay_owed_save(false, "on the hand-over to the scene")
      menu, vs = VRFW.crc32(R.SCENE_LOADER_MENU), false
    end
    local lines = VRFW.host.config("VRFW", "hand_over.probe_lines", "number")
    if lines > 0 then
      local hooked = VRFW.host.command(VRFW.commands.VRFW_RPG_STATE_PROBE, lines)
      log("hand-over: rpg state probe armed (" .. tostring(lines) .. " lines, InitState hook " .. (hooked == true and "in place" or "MISSING") .. ")")
    end
    R.next_state(menu, false, spec.title_mode)
    VRFW.host.command(C.VS_NEXT, true)
    VRFW.param.set_u32(HAND.menu, VRFW.ids.unsigned(menu))
    if vs then VRFW.param.replace(HAND.vs, 1) else VRFW.param.clear(HAND.vs) end
    log("hand-over: " .. spec.close .. " closes into root menu " .. VRFW.ids.hex_text(menu) .. " (no reset" .. (key and ", the owed save paid)" or ", no save)"))
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, closing)
    return "handed"
  end

  --- Advanced: The game resets a hand-over from the open root menu goes through: 1 while that menu is the title's top menu over a menu scene (the title state never ends in InitState by a menu's close: title_main resets straight into the target, docs/framework/menu-scene.md «A root menu over the kept map»), else 0. For a request that counts the resets before its menu opens (VRFW.direct_row.ask).
  function R.hand_over_resets()
    return VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_STATE) == "up" and 1 or 0
  end

  --- Advanced: Fades the screen to black (on = true) or back in, in `seconds` (default R.FADE_SECONDS): a root menu fades itself in after a straight reset. A root menu over a photo of scene actors fades in with its room once its people stand (VRFW.menu_scene.hold_screen_fade).
  function R.fade(on, seconds)
    local ms = VRFW.menu_scene
    if not on and ms and type(ms.hold_screen_fade) == "function" and ms.hold_screen_fade() then return end
    if not on then R.uncover("the menu fades in") end
    VRFW.host.command(C.FADE, on and 1 or 0, seconds or R.FADE_SECONDS)
  end

  --- Advanced: Covers the screen at once (a 0-second fade to black): the frames up to the next scene's first page are black, never the bare scene of a reset.
  function R.cover()
    VRFW.host.command(C.FADE, 1, 0)
  end

  --- Advanced: Lifts the black cover of a straight reset (`spec.cover`), if one is held: the menu it opened shows its own screen or its own black from here. `why` goes to the log.
  function R.uncover(why)
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_SET, "uncover_reset", why)
  end

  --- Advanced: True once R.fade(true) has covered the screen: it holds black (for a menu's Step; a coroutine waits with R.wait_fade).
  function R.fade_done()
    return funcLuaCommand(C.SCREEN_BLACK) == true
  end

  --- Advanced: Waits, inside a coroutine, until the screen fade of R.fade is over, to black or back in, as the game's top menus wait for it (waitFalse(BrightIsFade)).
  function R.wait_fade()
    coroutine.yield()
    while funcLuaCommand(C.FADING) == true do
      coroutine.yield()
    end
  end

  --- Advanced: The way into a menu scene's root menu `menu` (its registry name) that the game itself opened as its root menu (MenuState: the way back after a match, the VS root reserved): the screen covered black at once, the game's save job of that open waited for, then the menu hands over to the scene loader in the same rpg scene (R.hand_over with `spec.scene`): no reset, no carry, no reload of the game. Call it from a coroutine of `menu` resumed once per frame. Answers true when the menu handed over (it closes), false when it was refused (the menu stays, faded back in). `log(text)` gets the steps.
  function R.scene_hand_over(menu, log)
    R.cover()
    return R.hand_over({ menu = menu, close = menu, scene = true, log = log }) == "handed"
  end

  --- Advanced: The way into root menu `menu` (registry name or crc32) when it is a menu scene's root menu and no scene is up: the screen covered black at once and the menu opened over the scene's map, never bare. The game is kept in memory (CMND_VRFW_SLOT_CARRY) and reset straight into the scene loader (R.SCENE_LOADER_MENU: no title, no save read), the owed save written in the background; with no carry, or the straight reset refused, the title loads the scene instead (R.to_title, the save read from its file). Answers true when that way was taken (the game resets), else false (the caller's own way). `log(text)` gets the steps.
  --- Advanced: `wait` = true (the caller resumes it as a coroutine once per frame): a save job of the game still being written (the autosave of the menu that just opened) is waited for under the black, at most R.SCENE_SAVE_WAIT_MS, before the carry, which refuses while a job runs; past that the title reads the save.
  function R.scene_root(menu, log, wait)
    log = type(log) == "function" and log or function() end
    local key, why = scene_entry(menu, SCENE_WAY.reset)
    if key == nil then
      return false, why
    end
    R.cover()
    if wait == true and VRFW.host.command(C.SAVE_WORKING) == true then
      local ended, ms = R.wait_save_ms(R.SCENE_SAVE_WAIT_MS)
      log("root menu " .. tostring(menu) .. " is a scene's: the game's save job " .. (ended
        and ("ended after " .. tostring(ms) .. " ms under the black: the game is kept in memory now")
        or ("still runs after " .. tostring(ms) .. " ms (limit " .. tostring(R.SCENE_SAVE_WAIT_MS) .. " ms): no carry, the title reads the save")))
    end
    local kept, kib, _, _, refused = VRFW.host.command(C.CARRY, 1)
    if kept ~= true then
      VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_TRAVEL, "cancel")
      log("root menu " .. tostring(menu) .. " is a scene's: no carry (" .. tostring(refused) .. "): the title loads " .. key .. " and opens it over the map")
      R.to_title()
      return true
    end
    -- after the carry (it refuses while a job runs): the save copies the kept game and writes it in the background
    R.pay_owed_save(false, "before the scene's straight reset")
    R.next_state(R.SCENE_LOADER_MENU, false)
    VRFW.host.command(C.GAME_RESET)
    if VRFW.host.command(C.STRAIGHT) == true then
      VRFW.host.command(VRFW.commands.VRFW_RESET_STRAIGHT, R.SCENE_LOADER_MENU)
      log("root menu " .. tostring(menu) .. " is a scene's: the game kept in memory (" .. tostring(kib) .. " KiB), the straight reset opens " .. R.SCENE_LOADER_MENU .. ", which loads " .. key .. " (no title)")
      return true
    end
    VRFW.host.command(C.CARRY, 0)
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_TRAVEL, "cancel")
    log("root menu " .. tostring(menu) .. " is a scene's: straight reset refused: the title loads " .. key .. " and opens it over the map")
    return true
  end

  --- Advanced: Resets the game to the title screen; a save owed to the way out of the session (R.pay_session_save: a left-out game save, unsaved mod data) is written first and the title reads the file after its write.
  function R.to_title()
    R.pay_session_save("before the title")
    R.next_state(0, false)
    VRFW.host.command(C.GAME_RESET)
  end
end
