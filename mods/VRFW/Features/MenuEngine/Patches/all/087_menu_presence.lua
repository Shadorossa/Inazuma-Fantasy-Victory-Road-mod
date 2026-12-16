-- lua_patch.scope: menus (tells the other menus when this one opens, closes or is asked to close)

-- VRFW.menu.presence: answers about other menus (does menu X exist, is it closing) kept until a menu opens or closes
-- somewhere. Every menu script tells the others (menu event "VRFW.menus_changed") at its OnInit, at its FinalizeMenu
-- and when it asks a menu to open or close (CMND_OPEN_MENU_OBJECT / CMND_CLOSE_MENU_OBJECT); a script that reads
-- through VRFW.menu.presence.ask drops its answers on that event, and asks fresh for the next frame entries after it
-- (a finalized menu is gone some frames later). The player page asked up to seven such commands every
-- frame (host menu closing, the idle menus over it, the transfer office: audit 2026-11-29 P3).
if VRFW.menu.presence == nil then
  local P = {}
  --- Advanced: Answers about other menus, kept until a menu opens or closes anywhere (VRFW.menu.presence.ask).
  VRFW.menu.presence = P
  local C = VRFW.commands
  local EVENT = "VRFW.menus_changed"
  local OWNER = "VRFW.menu.presence"
  local SETTLE = 30                  -- frame entries after a change during which every answer is asked fresh (a
                                     -- finalized menu is destroyed some frames later)
  local HERE = VRFW.host.script()

  local answers = {}                 -- command id -> menu -> answer
  local tick, changed_tick = 0, 0    -- frame entries seen; the frame entry of the last change
  local changes = 0                  -- changes heard (VRFW.menu.presence.version)
  local started, deaf = false, false
  local waiting = false              -- subscribed only once the framework's commands answer (VRFW.menu_event.LATER)

  local listeners = {}               -- owner -> fn, run at every change (VRFW.menu.presence.on_change)

  --- Advanced: Menu event every menu script sends once, with its script name, when its first layer ended opening
  --- (OnOpenEndLayer): the menu is on screen.
  P.UP_EVENT = "VRFW.menu_up"

  local function changed()
    changed_tick = tick
    changes = changes + 1
    for _, fn in pairs(listeners) do
      pcall(fn)
    end
    for _, by_menu in pairs(answers) do
      for menu in pairs(by_menu) do
        by_menu[menu] = nil
      end
    end
  end

  -- this script's own news for the others (the sender never gets its own event, so it also drops its own answers)
  local function tell()
    changed()
    VRFW.host.command(C.VRFW_MENU_EVENT, EVENT)
  end

  local logger
  -- Says once why no news reaches this script (its answers are then asked fresh at every call, for good).
  local function went_deaf(why)
    deaf = true
    logger = logger or VRFW.logger.new("VRFW.menu.presence")
    logger.once(why, "no menu news reaches this script: " .. why .. "; every answer is asked fresh")
  end

  local function start()
    started = true
    if HERE == nil or VRFW.menu_event == nil then
      went_deaf("no script name or no VRFW.menu_event")
      return
    end
    -- the per-frame entry: Step, or PostStep in a script with no Step (VRFW.host remaps it); never created. A wrap, not
    -- VRFW.host.on: a stem without a framework host never runs host.on handlers, so the frames were never counted there
    -- and every answer was asked again on every call (equip_menu_select's player page, 2026-11-30 census)
    local counting = VRFW.host.wrap("Step", function(orig)
      return function(...)
        tick = tick + 1
        return orig(...)
      end
    end, { stem = HERE, id = OWNER .. ".tick" })
    if not counting then
      went_deaf("no per-frame entry to count settle frames with")
      return
    end
    -- the owner names this VM: a subscription replaces the one of the same owner in every VM (menu-event.md), so a shared
    -- owner left only the last script that started listening (every unnamed VM is "?": the address tells them apart).
    -- Bound to no menu (0): the subscription lasts as long as this script's Lua state. With crc32(HERE), a script whose
    -- stem names no open menu object (title_main, a layer group's script) lost it at the first event sent anywhere
    local owner = OWNER .. "@" .. HERE .. "@" .. tostring(P):gsub("^table: ", "")
    local ok, why = VRFW.menu_event.on(EVENT, 0, owner, changed, function()
      waiting = false
      changed()                      -- news missed before the subscription: every kept answer is dropped
    end)
    if ok then
      return
    end
    if why == VRFW.menu_event.LATER then
      -- the title's first menus run before the loader turns the framework's commands on: answers are asked fresh until
      -- the subscription is made at this script's first frame after that (VRFW_menu_event_ready)
      waiting = true
    else
      went_deaf("the menu event subscription was refused")
    end
  end

  --- VRFW.menu.presence.ask(id, menu): funcLuaCommand(id, menu) == true for a command about menu `menu` (CMND_IS_EXIST_MENU, CMND_IS_OPEN_MENU_OBJECT, CMND_IS_CLOSING_MENU_OBJECT, CMND_IS_CLOSE_MENU_OBJECT...: commands the game sends with funcLuaCommand; a menu command such as CMND_IS_EXIST_MENU_OBJECT never answers true here), asked again only after a menu opened or closed somewhere. Call only from OnInit, Step or another callback.
  function P.ask(id, menu)
    if not started then
      start()
    end
    if deaf or waiting or tick - changed_tick <= SETTLE then
      return VRFW.host.command(id, menu) == true
    end
    local by_menu = answers[id]
    if by_menu == nil then
      by_menu = {}
      answers[id] = by_menu
    end
    local v = by_menu[menu]
    if v == nil then
      v = VRFW.host.command(id, menu) == true
      by_menu[menu] = v
    end
    return v
  end

  --- VRFW.menu.presence.version(): a number that changes whenever a menu opens or closes somewhere and at each frame entry of the settle time after it (nil while no news reaches this script: for good when it cannot subscribe, which it logs once; for the first seconds of the game in the title's first menus, until the framework's commands answer), so a script can keep what it derives from other menus with the same key. Call only from OnInit, Step or another callback.
  function P.version()
    if not started then
      start()
    end
    if deaf or waiting then
      return nil
    end
    return changes * (SETTLE + 2) + math.min(tick - changed_tick, SETTLE + 1)
  end

  --- VRFW.menu.presence.on_change(owner, fn): runs fn() whenever a menu opens, closes or is asked to (in any script), and once when the subscription of a title's first menu is made late (VRFW.menu_event.LATER); the same owner replaces it. Answers false when no news can reach this script (then fn never runs: the caller keeps asking). Call only from OnInit, Step or another callback.
  function P.on_change(owner, fn)
    if not started then
      start()
    end
    listeners[owner] = fn
    return not deaf
  end

  if HERE ~= nil then
    VRFW.host.install_at_init(function()
      pcall(tell)
    end)
    -- whether this script has a framework host: its dispatcher then runs the FinalizeMenu handler below
    local function hosted()
      local menu_host = VRFW.host.hosts[HERE]
      return menu_host ~= nil and menu_host.active == true
    end
    VRFW.host.on(HERE, "FinalizeMenu", { hosted_only = true, id = OWNER .. ".finalize", phase = "before", create = true,
      fn = function() pcall(tell) end })
    -- a script with no host (every VRFW-made screen: card skin, list panel, question...) never runs host handlers, so
    -- its FinalizeMenu is wrapped instead: until 2026-12-07 such a menu told only its close request, a waiter whose
    -- settle frames ran out before the menu was gone kept «it exists» for good, and the skill board stayed without
    -- input after a card look pick (owner softlock)
    if not hosted() then
      VRFW.host.wrap_once("FinalizeMenu", OWNER .. ".finalize", function(previous, ...)
        if not hosted() then
          pcall(tell)
        end
        return previous(...)
      end, { create = true })
    end
    -- the first layer of this menu that ended opening (OnOpenEndLayer): the menu is drawn, the others hear
    -- VRFW.menu.presence.UP_EVENT with its name once (the mode engine hides the screen a mode started from only then)
    local up_told = false
    local function tell_up()
      if up_told then
        return
      end
      up_told = true
      VRFW.host.command(C.VRFW_MENU_EVENT, P.UP_EVENT, HERE)
      if VRFW.guide ~= nil then
        VRFW.guide.menu_up()
      end
    end
    VRFW.host.on(HERE, "OnOpenEndLayer", { hosted_only = true, id = OWNER .. ".up", phase = "before", create = true,
      fn = function() pcall(tell_up) end })
    if not hosted() then
      VRFW.host.wrap_once("OnOpenEndLayer", OWNER .. ".up", function(previous, ...)
        if not hosted() then
          pcall(tell_up)
        end
        return previous(...)
      end, { create = true })
    end
    -- a menu asked to open or close: the others hear of it when it is asked, not only at its OnInit / FinalizeMenu
    VRFW.host.hook_command({ C.OPEN_MENU_OBJECT, C.CLOSE_MENU_OBJECT }, function(nxt, ...)
      pcall(tell)
      return nxt(...)
    end, OWNER)
  end
end
