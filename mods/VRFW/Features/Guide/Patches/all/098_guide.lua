-- lua_patch.scope: menus (the guide for new players asks once per menu opening whether it has something to show)
-- VRFW.guide: the new-player guide inside a menu (docs/framework/guide.md). When the menu is on screen
-- (VRFW.menu.presence), or its script tells a moment (VRFW.guide.moment), it asks the script side once what to show
-- (CMND_VRFW_GUIDE_NEXT), waits until the game is idle (VRFW.menu.on_idle), finds the place the stop points at and
-- opens the window (Features/Guide/Menus/guide) over the menu. When the window has closed it asks again: the next stop
-- of the visit. Nothing runs per frame: with no stop to show, a menu pays one command per opening.
if VRFW.guide == nil then
  local M = {}
  --- Advanced: Namespace of the new-player guide: moment(name) tells it that a stop's moment came.
  VRFW.guide = M

  local HERE = VRFW.host.script()
  local OWNER = "VRFW.guide"
  --- Internal: menu event the guide's window sends when it closes.
  M.CLOSED_EVENT = "VRFW.guide_closed"

  local up = false                   -- the menu is on screen
  local asking = false               -- an answer waits for the game to be idle, or the window is up
  local heard = {}                   -- moment name -> told in this menu
  local moments, passed = {}, {}     -- the moments not answered yet; the stops whose place was not on screen
  local window = nil                 -- the window's menu id while it may be up
  local opening = nil                -- the time a window asked to open has to appear (VRFW.key_repeat.wait_seconds)
  local following = false            -- subscribed to the window's close

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new(OWNER)
    logger(...)
  end

  -- True from the moment the window is asked to open until it is gone; a window that never appears counts as gone once
  -- its time to appear has run, so this menu always gets its keys back.
  local function window_up()
    if window == nil then
      return false
    end
    if VRFW.opened_menu.shown(window) then
      opening = nil
      return true
    end
    return opening ~= nil and not opening:over()
  end

  -- What function `path` of this menu answers; nothing when it is missing or fails (logged).
  local function answer_of(path, ...)
    local fn = VRFW.menu.lua_function(path)
    if fn == nil then
      log("no function", path)
      return nil
    end
    local r = table.pack(pcall(fn, ...))
    if not r[1] then
      log(path, "failed:", tostring(r[2]))
      return nil
    end
    return table.unpack(r, 2, r.n)
  end

  local ask

  -- Opens the window; the menu's own key readers stay quiet until it is gone (VRFW.input_news.hold).
  local function open(stop, left, top, width, height, slant)
    local C = VRFW.commands
    local name = VRFW.host.command(C.VRFW_GUIDE_SHOW, HERE, stop, left, top, width, height, slant)
    if type(name) ~= "string" then
      log("the script side refused", stop)
      return false
    end
    window = VRFW.crc32(name)
    opening = VRFW.key_repeat.wait_seconds(VRFW.host.config("VRFW", "guide.open_seconds", "number"))
    opening:start()
    if not following then
      following = true
      VRFW.menu.add_busy_source(OWNER, window_up)
      -- the owner names this Lua state: a shared one would leave only the last menu subscribed (menu-event.md)
      VRFW.menu_event.on(M.CLOSED_EVENT, 0, OWNER .. "@" .. HERE .. "@" .. tostring(M):gsub("^table: ", ""), function()
        if asking then
          VRFW.menu.on_idle(function()
            window, asking = nil, false
            ask(false)
          end)
        end
      end)
    end
    VRFW.input_news.hold(window_up)
    VRFW.host.command(C.OPEN_MENU_OBJECT, window)
    return true
  end

  -- Shows what the script side answered; false when there is nothing to open (the place is not on screen, a player who
  -- already knows the mods).
  local function show(spec)
    if spec.ask then
      if spec.skip ~= "" and answer_of(spec.skip) == true then
        VRFW.host.command(VRFW.commands.VRFW_GUIDE_SET, 0)
        return false
      end
      return open("")
    end
    if spec.find ~= "" then
      local left, top, width, height, slant = answer_of(spec.find, spec.arg)
      if type(left) ~= "number" then
        passed[#passed + 1] = spec.stop
        return false
      end
      return open(spec.stop, left, top, width, height, slant)
    end
    return open(spec.stop)
  end

  -- Asks what to show; `opened` = the menu has just come up.
  function ask(opened)
    if asking then
      return
    end
    local spec = VRFW.host.command(VRFW.commands.VRFW_GUIDE_NEXT, HERE, opened, table.concat(moments, ","),
      table.concat(passed, ","))
    if type(spec) ~= "table" then
      moments = {}
      return
    end
    asking = true
    VRFW.menu.on_idle(function()
      if not show(spec) then
        asking = false
        -- a place off screen: the next stop of the menu; a refused window or a known player ends it here
        if #passed > 0 and passed[#passed] == spec.stop then
          ask(false)
        end
      end
    end)
  end

  --- Advanced: Tells the guide that moment `name` of this menu came (the `on` of a VRFW.Menu.Guide stop), such as a page
  --- shown or a key that became usable. Only the first time of each name in an opening asks anything. Call where it
  --- happens, never per frame.
  function M.moment(name)
    if heard[name] then
      return
    end
    heard[name] = true
    moments[#moments + 1] = name
    if up then
      ask(false)
    end
  end

  --- Internal: The menu is on screen (VRFW.menu.presence, its first layer ended opening).
  function M.menu_up()
    up = true
    ask(true)
  end
end
