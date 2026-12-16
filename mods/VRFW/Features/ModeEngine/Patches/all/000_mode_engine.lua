-- lua_patch.scope: lazy
-- mode_engine (VRFW): the VRFW.mode helper, defined in every script VM (lua\_all runs after each retail chunk).
if VRFW.mode == nil then
  local OPEN_MENU = 433545986      -- CMND_OPEN_MENU_OBJECT

  --- Advanced: Table of the mode engine; holds the running mode, log and story provider.
  VRFW.mode = { run = nil, log = {}, story_provider = nil }

  local function note(...)
    if #VRFW.mode.log < 200 then
      VRFW.mode.log[#VRFW.mode.log + 1] = table.concat({...}, " ")
    end
  end

  -- Internal: The engine answers (VERSION); without the plugin every query is empty and every mode counts as on.
  function VRFW.mode.ready()
    local v = VRFW.host.command(VRFW.commands.VRFW_MODE_VERSION)
    return type(v) == "number"
  end

  --- Internal: answers whether the mode key is on.
  function VRFW.mode.on(key)
    local known, on = VRFW.host.command(VRFW.commands.VRFW_MODE_ON, key)
    if known ~= true then
      return true
    end
    return on == true
  end

  -- The answers of VRFW.mode.is per key and the menu presence key they were asked under: modes start and end across
  -- menus, so a key is asked again only after a menu change somewhere (page and HUD checks asked it every frame).
  local is_kept, is_under = {}, nil

  --- VRFW.mode.is(key): true while mode `key` runs (CMND_VRFW_MODE_IS: the current key, an entered mod mode, the
  --- game-detected key under it, or `match` during a match). The answer is kept until a menu changes. Call: in a handler.
  function VRFW.mode.is(key)
    local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
    local under = presence ~= nil and presence.version() or nil
    if under == nil or under ~= is_under then
      is_kept, is_under = {}, under
    end
    local on = is_kept[key]
    if on == nil then
      on = VRFW.host.command(VRFW.commands.VRFW_MODE_IS, key) == true
      if under ~= nil then
        is_kept[key] = on
      end
    end
    return on
  end

  --- Internal: text of a mode key field (default name).
  function VRFW.mode.text(key, field)
    local s = VRFW.host.command(VRFW.commands.VRFW_MODE_TEXT, key, field or "name", VRFW.host.command(VRFW.commands.GET_LANGUAGE_CODE) or 3)
    if type(s) ~= "string" or s == "" then
      return field == "description" and "" or key
    end
    return s
  end

  -- Internal: the Lua clauses of [mode.unlock] (the Rust ones come with UNLOCKED)
  function VRFW.mode.story_cleared()
    local p = VRFW.mode.story_provider or VRFW.story_provider
    if type(p) ~= "function" then
      return true -- no provider: the clause is not checked
    end
    local ok, cleared = pcall(p)
    if not ok or cleared == nil then
      return true
    end
    return cleared == true or cleared == 1
  end

  --- Internal: answers whether the mode key is unlocked.
  function VRFW.mode.unlocked(key)
    local ok, story, lua = VRFW.host.command(VRFW.commands.VRFW_MODE_UNLOCKED, key)
    if ok ~= true then
      return ok == nil -- nil = no plugin
    end
    if story == true and not VRFW.mode.story_cleared() then
      return false
    end
    if type(lua) == "string" and lua ~= "" then
      local f = VRFW.menu.lua_function(lua)
      if f == nil or f(key) ~= true then
        return false
      end
    end
    return true
  end

  -- the items of a comma-separated text, numbers when `numbers`
  local function Split(text, numbers)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,]+") do
      out[#out + 1] = numbers and tonumber(part) or part
    end
    return out
  end

  --- Internal: The row a `direct` entry presses ({item = its readable key, choice = its own question or nil}), or nil: the last values of CMND_VRFW_MODE_ENTRY.
  function VRFW.mode.direct_row(item, when, when_args, options, always)
    if type(item) ~= "string" or item == "" then
      return nil
    end
    local choice = nil
    if type(when) == "string" and when ~= "" then
      -- `when`, then the `or_when` commands: the row asks while any of them answers true; the `always` options are asked
      -- even while none does
      choice = {when = Split(when, false), when_args = Split(when_args, true), options = Split(options, false),
                always = Split(always, true)}
    end
    return {item = item, choice = choice}
  end

  --- Advanced: True when the row of `entry` (a row of `VRFW.mode.entries`) asks its own question now: one of its `when` / `or_when` commands (a menu command, else a game command such as a mod script's) answers true. Read at call time.
  function VRFW.mode.direct_row_asks(entry)
    local choice = type(entry) == "table" and entry.direct_row ~= nil and entry.direct_row.choice or nil
    if choice == nil then
      return false
    end
    for _, name in ipairs(choice.when) do
      local id = VRFW.crc32(name)
      local ok, yes = pcall(VRFW.host.menu_command, id, table.unpack(choice.when_args))
      if ok and yes == nil then
        -- not a menu command: a game command, such as one a mod's script answers
        ok, yes = pcall(VRFW.host.command, id, table.unpack(choice.when_args))
      end
      if ok and yes == true then
        return true
      end
    end
    return false
  end

  --- Advanced: The options the row of `entry` asks now, as {index = its 0-based option, key = its text key} in order: all of them while a `when` command holds, else its `always` options; nil when it asks nothing.
  function VRFW.mode.direct_row_options(entry)
    local choice = type(entry) == "table" and entry.direct_row ~= nil and entry.direct_row.choice or nil
    if choice == nil then
      return nil
    end
    local out = {}
    if VRFW.mode.direct_row_asks(entry) then
      for i, key in ipairs(choice.options) do
        out[#out + 1] = {index = i - 1, key = key}
      end
    else
      for _, index in ipairs(choice.always) do
        local key = choice.options[index + 1]
        if key ~= nil then
          out[#out + 1] = {index = index, key = key}
        end
      end
    end
    return #out > 0 and out or nil
  end

  --- Internal: mode entries of a menu host.
  function VRFW.mode.entries(host)
    local out = {}
    local n = VRFW.host.command(VRFW.commands.VRFW_MODE_ENTRIES, host)
    if type(n) ~= "number" then
      return out
    end
    for i = 0, n - 1 do
      local key, name_id, desc_id, icon, action, arg, unlocked, id, lock_reason, direct_vs, direct_title_mode,
        row_item, choice_when, choice_args, choice_options, row_mark, card_column, column_image, column_image_off,
        card_status, card_status_args, choice_always, wide_image, direct_screen, wide_image_locked, column_image_locked,
        column_image_off_locked = VRFW.host.command(VRFW.commands.VRFW_MODE_ENTRY, host, i)
      if type(key) == "string" then
        local direct_row = VRFW.mode.direct_row(row_item, choice_when, choice_args, choice_options, choice_always)
        -- the menu parameter the row's request sets for the menu's own script (docs/framework/modes-hub.md §17)
        if direct_row ~= nil and type(row_mark) == "string" and row_mark ~= "" then
          direct_row.mark = row_mark
        end
        out[#out + 1] = {key = key, name_id = name_id, desc_id = desc_id, icon = icon, action = action, arg = arg,
                         unlocked = unlocked == true and VRFW.mode.unlocked(key), id = id,
                         lock_reason = lock_reason or "",
                         card_column = type(card_column) == "string" and card_column or "",
                         card_column_image = type(column_image) == "string" and column_image or "",
                         card_column_image_off = type(column_image_off) == "string" and column_image_off or "",
                         card_wide_image = type(wide_image) == "string" and wide_image or "",
                         -- the grey twins of the pictures, drawn while the mode is locked ("" = it never is)
                         card_wide_image_locked = type(wide_image_locked) == "string" and wide_image_locked or "",
                         card_column_image_locked = type(column_image_locked) == "string" and column_image_locked or "",
                         card_column_image_off_locked = type(column_image_off_locked) == "string" and column_image_off_locked or "",
                         card_status = type(card_status) == "string" and card_status or "",
                         card_status_args = Split(card_status_args, true),
                         direct_vs = direct_vs == true,
                         direct_title_mode = (type(direct_title_mode) == "number" and direct_title_mode >= 0) and direct_title_mode or nil,
                         direct_row = direct_row,
                         -- the screen the card's game menu opens straight at its open (docs/framework/modes-hub.md §49)
                         direct_screen = (type(direct_screen) == "string" and direct_screen ~= "") and direct_screen or nil}
      end
    end
    return out
  end

  --- Advanced: True while a mode run is active.
  function VRFW.mode.busy()
    return VRFW.mode.run ~= nil
  end

  -- The host's screen (its menu crc32) steps aside while a mode that opens its menus in the host's scene runs
  -- (open_menu, command, lua): the mode's menu is a screen of its own, never drawn over the host's (owner 2026-11-19:
  -- the Karma Tower drawn inside «Game modes»). It comes back when the mode ends.
  local function HostScreen(run)
    local screen = run.cb and run.cb.return_menu
    if type(screen) ~= "string" or screen == "" or type(VRFW.menu_over) ~= "table" then
      return nil
    end
    return screen
  end

  local function HostAway(run, away)
    local screen = HostScreen(run)
    if screen == nil or away == (run.host_away == true) then
      return
    end
    run.host_away = away
    VRFW.menu_over.away(VRFW.ids.crc32(screen), away)
  end

  local function StopWaitingUp(run)
    if run.up_owner ~= nil then
      VRFW.menu_event.off(run.up_owner)
      run.up_owner = nil
    end
  end

  -- The host's screen steps aside once another menu is on screen (VRFW.menu.presence.UP_EVENT, sent at a menu's first
  -- OnOpenEndLayer), not at the start: the mode's menu takes some frames to run its scripts and draw its layers, and a
  -- host hidden at once left only the scene's map on screen meanwhile (owner 2026-12-14, «Competir contra mis equipos»:
  -- ~250 ms of bare stadium before soccer_vs_mydock_menu). The host takes no key while the mode runs (VRFW.mode.busy).
  -- A script that cannot hear menu events steps the host aside at once, as before.
  local function HostAwayWhenUp(run)
    local screen = HostScreen(run)
    if screen == nil then
      return
    end
    local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
    if VRFW.menu_event == nil or presence == nil or presence.UP_EVENT == nil then
      HostAway(run, true)
      return
    end
    local owner = "VRFW.mode.host_away@" .. tostring(run):gsub("^table: ", "")
    local ok, why = VRFW.menu_event.on(presence.UP_EVENT, 0, owner, function(stem)
      if VRFW.mode.run ~= run or stem == screen then
        return
      end
      StopWaitingUp(run)
      note("host away", run.key, screen, "for", tostring(stem))
      HostAway(run, true)
    end)
    if ok or why == VRFW.menu_event.LATER then
      run.up_owner = owner
    else
      note("host away at once (no menu events)", run.key, screen)
      HostAway(run, true)
    end
  end

  local function finish(run, cleared)
    StopWaitingUp(run)
    HostAway(run, false)
    local ok, ret, to, focus, send = VRFW.host.command(VRFW.commands.VRFW_MODE_EXIT, run.key, cleared and 1 or 0)
    if type(send) == "string" and send ~= "" then
      VRFW.host.command(VRFW.ids.crc32(send), 0)
    end
    --- Internal: the active mode run record, or nil.
    VRFW.mode.run = nil
    note("exit", run.key, tostring(ret), tostring(to), tostring(focus))
    if run.cb and run.cb.back then
      run.cb.back(ret or "host", to or run.host, focus or run.focus)
    end
    return ok == true
  end

  -- the host's root menu a root_menu mode or a direct row goes back to (its crc32) and the focus there; they outlive the reset
  local RETURN_MENU, RETURN_FOCUS = "vrfw_mode_return_menu", "vrfw_mode_return_focus"

  -- notes the host's root menu `menu` (its name) and the focus `focus` there for the way back
  local function NoteReturn(menu, focus)
    VRFW.param.clear(RETURN_MENU)
    VRFW.param.clear(RETURN_FOCUS)
    if type(menu) == "string" and menu ~= "" then
      VRFW.param.set(RETURN_MENU, VRFW.ids.crc32(menu))
      VRFW.param.set(RETURN_FOCUS, focus)
    end
  end

  --- Advanced: Goes back to the host's root menu noted for the way back (its focus kept for the host), or into the title when none is noted. `close` (optional) is the open root menu the caller runs in: it hands over to the host with no game reset (VRFW.reset.hand_over); without it the game resets straight into the host. Call it from a coroutine.
  function VRFW.mode.return_to_host(close)
    local menu = VRFW.param.get(RETURN_MENU)
    note("return to host", tostring(menu), close ~= nil and ("from root menu " .. tostring(close)) or "")
    if type(menu) == "number" and menu ~= 0 and VRFW.reset ~= nil and close ~= nil then
      if VRFW.reset.hand_over({ menu = menu, close = close, log = function(text) note("return to host", text) end }) == "handed" then
        return
      end
    end
    if type(menu) == "number" and menu ~= 0 and VRFW.reset ~= nil then
      -- black at once (a no-op after the caller's own fade-out): the reset and the kept game's load take a second or
      -- more, and the host's root fades itself in from its first page, so the bare scene of the reset never shows
      VRFW.reset.cover()
      VRFW.reset.straight({ menu = menu, bgm_stop = true })
    elseif VRFW.reset ~= nil then
      VRFW.param.clear(RETURN_MENU)
      VRFW.param.clear(RETURN_FOCUS)
      VRFW.reset.to_title()
    end
  end

  --- Opens the game menu of `entry` (a row of `VRFW.mode.entries` whose action is `direct`) as the game's own title
  --- button does. No mode is entered. With a row, that menu is passed through: the row opens its menu, and when that
  --- menu closes the game goes back to `back.menu` (the host's root menu) with the focus on `back.focus`. With a
  --- screen (`entry.direct_screen`) the menu is passed through the same way, but opens that screen straight at its own
  --- open, as after a match, and never draws its page (docs/framework/modes-hub.md §49). `option`
  --- (0-based, optional) answers the row's own question (its `choice`) with that option. With neither, a named game
  --- menu is the player's own screen, and its own Back to the title comes back to `back.menu` instead
  --- (VRFW.direct_row.ask_root, docs/framework/modes-hub.md §50). When the host is the open
  --- root menu (`back.root` = true) it hands over to that menu with no game reset (VRFW.reset.hand_over), and the way
  --- back does the same; else the game resets straight into it. Answers "handed" or "straight" (this script ends),
  --- "title" or "refused" (nothing happened). Call it from a coroutine.
  function VRFW.mode.open_direct(entry, log, back, option)
    if VRFW.reset == nil or type(entry) ~= "table" or entry.action ~= "direct" then
      return "refused"
    end
    if type(back) == "table" then
      NoteReturn(back.menu, back.focus)
    end
    local menu = nil
    if type(entry.arg) == "string" and entry.arg ~= "" then
      menu = VRFW.ids.crc32(entry.arg)
    end
    local hand = type(back) == "table" and back.root == true and type(back.menu) == "string"
    local row = (entry.direct_row ~= nil or entry.direct_screen ~= nil) and VRFW.direct_row or nil
    -- the menu that opens presses the row once it takes input, or opens the screen straight at its OnInit
    -- (menu/_all/093_direct_row.lua); a hand-over from the title's top menu over a menu scene goes through a straight
    -- reset too (VRFW.reset.hand_over_resets)
    local target = menu or VRFW.ids.crc32(VRFW.reset.VS_ROOT_MENU)
    local ahead = hand and VRFW.reset.hand_over_resets() or 1
    if row ~= nil then
      local asked
      if entry.direct_screen ~= nil then
        asked = row.ask_screen(target, entry.direct_screen, ahead)
      else
        asked = row.ask(target, entry.direct_row, option, ahead)
      end
      if not asked then
        row = nil
      end
    elseif menu ~= nil and type(back) == "table" then
      -- the game's menu itself is the card's screen: its own way back to the title leads back to the host
      if VRFW.direct_row.ask_root(target, ahead) then
        row = VRFW.direct_row
      end
    end
    -- the game's own menu is the card's way in even when a root redirect names another menu for it (a mod's redirect
    -- of the Competition menu: docs/framework/menu-redirect.md §4)
    local real = VRFW.menu_redirect ~= nil and VRFW.menu_redirect.real_root(target) or false
    local how
    if hand then
      how = VRFW.reset.hand_over({ menu = target, close = back.menu, vs = entry.direct_vs, title_mode = entry.direct_title_mode,
        log = log })
    else
      how = VRFW.reset.straight({ menu = menu, vs = entry.direct_vs, title_mode = entry.direct_title_mode, bgm_stop = true,
        need_carry = true, log = log })
    end
    if how ~= "straight" and how ~= "handed" then
      if row ~= nil then
        row.cancel()   -- no straight reset into that menu: no later open of it takes the row
        row.cancel_pass()
      end
      if real then VRFW.menu_redirect.real_root(target, false) end
    end
    return how
  end

  -- root_menu: the game resets straight into the mode's menu; the mode stays entered until that menu calls VRFW.mode.leave
  local function root_menu(run)
    if VRFW.reset == nil then
      note("root_menu without the reset helper", run.key)
      return finish(run, false)
    end
    NoteReturn(run.cb and run.cb.return_menu, run.focus)
    -- over a menu scene that declares this root menu, it opens over the kept map with no reset (menu-scene.md)
    if VRFW.menu_scene ~= nil and type(VRFW.menu_scene.open_root) == "function" and VRFW.menu_scene.open_root(run.arg) then
      note("root_menu", run.key, run.arg, "over the menu scene (no reset)")
      while true do
        coroutine.yield() -- the title ends; the root menu opens over the scene's map
      end
    end
    local how = VRFW.reset.straight({ menu = VRFW.ids.crc32(run.arg), bgm_stop = true, need_carry = true,
      log = function(text) note("root_menu", run.key, text) end })
    note("root_menu", run.key, run.arg, how)
    if how ~= "straight" then
      -- refused (nothing reset: the host goes on) or the title after the reset: the mode is not entered there
      return finish(run, false)
    end
    while true do
      coroutine.yield() -- the reset replaces this script VM
    end
  end

  -- save_slot: the mode lives in a reserved save slot (a [[VRFW.SaveSlot]] claim): its game is loaded and the slot's root
  -- menu opens; the mode stays entered until that menu calls VRFW.mode.leave, which loads the player's slot again
  local function save_slot(run)
    local slot = VRFW.host.command(VRFW.commands.VRFW_SLOT_CLAIMED, run.arg)
    if type(slot) ~= "number" or slot <= 0 or type(VRFW.slots) ~= "table" or type(VRFW.slots.load) ~= "function" then
      note("save_slot: no slot for the claim", run.key, tostring(run.arg))
      return finish(run, false)
    end
    NoteReturn(run.cb and run.cb.return_menu, run.focus)
    note("save_slot", run.key, run.arg, tostring(slot))
    local ok, why = VRFW.slots.load(slot, { log = function(...) note("save_slot", run.key, ...) end })
    -- a load that went ahead replaced this script VM; here it was refused
    note("save_slot refused", run.key, tostring(ok), tostring(why))
    return finish(run, false)
  end

  local function body(run)
    coroutine.yield()
    if run.action == "open_menu" or run.action == "command" or run.action == "lua" then
      HostAwayWhenUp(run)
    end
    if run.action == "open_menu" then
      local m = VRFW.ids.crc32(run.arg)
      VRFW.host.command(OPEN_MENU, m)
      coroutine.yield()
      while funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, m) do
        coroutine.yield()
      end
      return finish(run, false)
    elseif run.action == "root_menu" then
      return root_menu(run)
    elseif run.action == "save_slot" then
      return save_slot(run)
    elseif run.action == "command" then
      VRFW.host.command(VRFW.ids.crc32(run.arg))
    elseif run.action == "lua" then
      local f = VRFW.menu.lua_function(run.arg)
      if f ~= nil then
        f(run.key, run.host)
      else
        return finish(run, false)
      end
    end
    -- command / lua: the mode calls VRFW.mode.finish
    while VRFW.mode.run == run and not run.done do
      coroutine.yield()
    end
    if VRFW.mode.run == run then
      return finish(run, run.cleared)
    end
  end

  -- Internal: start mode `key` from `host` (focus = the host's entry index, given back at the end).
  function VRFW.mode.start(key, host, focus, cb)
    if VRFW.mode.run ~= nil then
      return false, 4
    end
    if not VRFW.mode.unlocked(key) then
      return false, 8
    end
    -- the host's root menu (cb.return_menu) is kept by the engine itself: it outlives the mode's resets (VRFW.mode.leave)
    local back = cb and type(cb.return_menu) == "string" and cb.return_menu or ""
    local ok, code, action, arg, save, slot, sbegin = VRFW.host.command(VRFW.commands.VRFW_MODE_ENTER, key, host, focus or -1,
      back)
    if ok ~= true then
      note("refused", key, tostring(code))
      return false, code
    end
    if type(sbegin) == "string" and sbegin ~= "" then
      local sok = VRFW.host.command(VRFW.ids.crc32(sbegin), 0)
      if sok ~= true then
        VRFW.host.command(VRFW.commands.VRFW_MODE_EXIT, key, 0)
        note("session refused", key)
        return false, 7
      end
    end
    local run = {key = key, host = host, focus = focus or -1, action = action, arg = arg, save = save, slot = slot, cb = cb}
    if cb and cb.before then
      cb.before(run)
    end
    --- Internal: coroutine of the active run.
    run.co = coroutine.create(body)
    VRFW.mode.run = run
    note("enter", key, host, tostring(action), tostring(arg), tostring(save))
    coroutine.resume(run.co, run)
    return true, 0
  end

  --- Internal: finishes the run of mode key; args key, cleared.
  function VRFW.mode.finish(key, cleared)
    local run = VRFW.mode.run
    if run == nil or run.key ~= key then
      return false
    end
    run.done, run.cleared = true, cleared == true
    return true
  end

  --- Advanced: The entered mode: key ("" = none), host, focus.
  function VRFW.mode.active()
    local key, host, focus = VRFW.host.command(VRFW.commands.VRFW_MODE_ACTIVE)
    return type(key) == "string" and key or "", host, focus
  end

  --- Advanced: Leaves root_menu mode `key` from its own menu (cleared = it was beaten): back to the host's scene, else the title.
  function VRFW.mode.leave(key, cleared)
    local ok, ret, _, focus, send, back = VRFW.host.command(VRFW.commands.VRFW_MODE_EXIT, key, cleared and 1 or 0)
    if ok ~= true then
      note("leave refused", tostring(key))
      return false
    end
    if type(send) == "string" and send ~= "" then
      VRFW.host.command(VRFW.ids.crc32(send), 0)
    end
    -- the way back is the engine's (noted at the start, kept over the mode's resets), never a menu parameter the
    -- mode's own menus may have lost on the way (owner 2026-12-10: Career's Back reached the title, not the hub)
    NoteReturn(back, focus)
    local menu = VRFW.param.get(RETURN_MENU)
    note("leave", key, tostring(ret), tostring(menu))
    -- a save_slot mode: back to the player's slot it was entered from (its host's menu, or its title)
    local active = VRFW.host.command(VRFW.commands.VRFW_SLOT_ACTIVE)
    if type(active) == "number" and type(VRFW.slots) == "table" and VRFW.slots.reserved(active) ~= nil then
      local _, back = VRFW.host.command(VRFW.commands.VRFW_SLOT_CLAIMED, "")
      local to_host = ret == "host" and type(menu) == "number" and menu ~= 0
      if type(back) == "number" and back > 0 then
        local ok, why = VRFW.slots.load(back, { menu = to_host and menu or nil })
        note("leave: back to slot", tostring(back), tostring(ok), tostring(why))
        return ok ~= false
      end
      note("leave: no player slot to go back to: the slot screen")
      VRFW.param.clear(RETURN_MENU)
      VRFW.param.clear(RETURN_FOCUS)
      return VRFW.slots.screen({}) ~= nil
    end
    if ret ~= "host" then
      VRFW.param.clear(RETURN_MENU)
      VRFW.param.clear(RETURN_FOCUS)
    end
    VRFW.mode.return_to_host()
    return true
  end

  --- Advanced: true while a mode is entered (a top bar host's `gate` for a screen shared with the game outside modes).
  function VRFW.mode.entered()
    return VRFW.mode.active() ~= ""
  end

  --- Advanced: Ends the entered mode where it is, going nowhere (the caller resets the game its own way: a top bar
  --- shortcut taken on a mode's screen); its end script runs. Answers the key of the mode ended, or nil when none was entered.
  function VRFW.mode.drop()
    local key = VRFW.mode.active()
    if key == "" then
      return nil
    end
    local ok, _, _, _, send = VRFW.host.command(VRFW.commands.VRFW_MODE_EXIT, key, 0)
    if ok ~= true then
      note("drop refused", key)
      return nil
    end
    if type(send) == "string" and send ~= "" then
      VRFW.host.command(VRFW.ids.crc32(send), 0)
    end
    VRFW.param.clear(RETURN_MENU)
    VRFW.param.clear(RETURN_FOCUS)
    note("drop", key)
    return key
  end

  --- Advanced: The host's focus a root_menu mode left with (taken once; nil = none): the host focuses that mode again.
  function VRFW.mode.take_return_focus()
    VRFW.param.clear(RETURN_MENU)
    local focus = VRFW.param.take(RETURN_FOCUS)
    return type(focus) == "number" and focus or nil
  end

  --- Internal: advances the active mode run one frame.
  function VRFW.mode.step()
    local run = VRFW.mode.run
    if run == nil or run.co == nil then
      return
    end
    if coroutine.status(run.co) == "dead" then
      VRFW.mode.run = nil
      return
    end
    local ok, err = coroutine.resume(run.co)
    if not ok then
      note("error", run.key, tostring(err))
      finish(run, false)
    end
  end

  --- Internal: answers the rules id of a mode key for ctx (default match).
  function VRFW.mode.rules(key, ctx)
    local id = VRFW.host.command(VRFW.commands.VRFW_MODE_RULES, key, ctx or "match")
    return type(id) == "string" and id or ""
  end

  local loggers = {}

  --- VRFW.mode.logger(name): the logger of mode `name` (VRFW.logger), made at its first line; `.warn` for a failure.
  function VRFW.mode.logger(name)
    loggers[name] = loggers[name] or VRFW.logger.new(name)
    return loggers[name]
  end

  --- VRFW.mode.start_board_match(board, tile, slot, spec, on_failed, report): marks tile `tile` of chain board `board`
  --- pending (opener slot `slot`) and starts match `spec` (VRFW.match_start.start); a refused or failed start clears the
  --- pending tile and tells `report(what, why)`, a failed one runs `on_failed(reason)` too. Answers ok, why.
  function VRFW.mode.start_board_match(board, tile, slot, spec, on_failed, report)
    VRFW.chain.set_pending(board, tile, slot)
    spec.on_failed = function(reason)
      VRFW.chain.clear_pending()
      report("launch failed", tostring(reason))
      if on_failed ~= nil then
        on_failed(reason)
      end
    end
    local ok, why = VRFW.match_start.start(spec)
    if not ok then
      VRFW.chain.clear_pending()
      report("launch refused", tostring(why))
    end
    return ok, why
  end
end
