-- lua_patch.scope: menus (core library of the menu files; another VM loads it where a file uses it)

-- VRFW.menu.busy: the one answer to «is the game doing something with the menus», so no mod waits on another mod's keys or switches a menu off to hold input.
if VRFW.menu.busy == nil then
  local Menu = VRFW.menu
  local C = VRFW.commands
  local pack, unpack = table.pack, table.unpack

  local function command_is_true(id, ...)
    return VRFW.host.command(id, ...) == true
  end

  -- The busy sources, asked in this order; each answers true while its part of the game is busy.
  local sources = {
    { name = "menu opening", busy = function(menu) return menu ~= nil and command_is_true(C.IS_OPENING_MENU_OBJECT, menu) end },
    { name = "help window", busy = function() return VRFW.host.menu_command(C.IS_EXIST_HELP_WINDOW) == true end },
    { name = "message window", busy = function() return command_is_true(C.MESSAGE_BUSY) end },
    { name = "fade", busy = function() return command_is_true(C.FADE_BUSY) end },
    { name = "save", busy = function() return command_is_true(C.SAVE_WORKING) end },
    { name = "top bar shortcut", busy = function() return VRFW.top_bar ~= nil and VRFW.param.has(VRFW.top_bar.BUSY_KEY) end },
  }
  local waiting = {}   -- { fn, menu } entries of on_idle, oldest first

  --- VRFW.menu.busy([menu]): whether a menu transition, a window, a fade, a save or a top-bar shortcut is running; with `menu` (the crc of its name) also whether that menu still opens. Answers false, or true and the name of the busy source. Call only from OnInit, Step or another callback.
  function Menu.busy(menu)
    for _, source in ipairs(sources) do
      local ok, busy = pcall(source.busy, menu)
      if ok and busy == true then
        return true, source.name
      end
    end
    return false
  end

  --- VRFW.menu.add_busy_source(name, busy): adds busy(menu) -> true to what VRFW.menu.busy asks (a screen of a mod that must not be interrupted); the same name replaces it. Safe at load.
  function Menu.add_busy_source(name, busy)
    for _, source in ipairs(sources) do
      if source.name == name then
        source.busy = busy
        return
      end
    end
    sources[#sources + 1] = { name = name, busy = busy }
  end

  local function run_waiting()
    local index = 1
    while index <= #waiting do
      local entry = waiting[index]
      if Menu.busy(entry.menu) then
        index = index + 1
      else
        table.remove(waiting, index)
        local ok, err = pcall(entry.fn)
        if not ok then
          VRFW.host.command(C.VRFW_LOG, "VRFW.menu.on_idle", tostring(err))
        end
      end
    end
  end

  --- VRFW.menu.on_idle(fn[, menu]): runs fn() once VRFW.menu.busy(menu) is false, at this script's next Step at the earliest. Call only from OnInit, Step or another callback.
  function Menu.on_idle(fn, menu)
    waiting[#waiting + 1] = { fn = fn, menu = menu }
    -- frame-calls: asks the busy sources only while an on_idle entry waits; with none waiting it calls nothing
    return VRFW.host.wrap_once("Step", "VRFW.menu.on_idle", function(step, ...)
      local results = pack(step(...))
      run_waiting()
      return unpack(results, 1, results.n)
    end, { create = true })
  end

  --- VRFW.menu.wait_idle([menu[, max_steps]]): inside a coroutine, yields once per Step until VRFW.menu.busy(menu) is false; outside one it asks once. Answers true, or false and the busy source when max_steps Steps passed. Call only from OnInit, Step or another callback.
  function Menu.wait_idle(menu, max_steps)
    local _, is_main = coroutine.running()
    local steps = 0
    while true do
      local busy, source = Menu.busy(menu)
      if not busy then
        return true
      end
      if is_main or (max_steps ~= nil and steps >= max_steps) then
        return false, source
      end
      steps = steps + 1
      coroutine.yield()
    end
  end

  --- VRFW.menu.wait_closed(menu[, max_steps[, settle_steps]]): inside a coroutine, yields once per Step until the menu object `menu` (the crc of its name) is gone, then settle_steps more Steps; outside one it asks once. Answers whether it is gone (false after max_steps Steps; without max_steps it waits as long as the menu is there) and the Steps waited for it. Call only from OnInit, Step or another callback.
  function Menu.wait_closed(menu, max_steps, settle_steps)
    local _, is_main = coroutine.running()
    local steps = 0
    local closed = true
    while VRFW.host.menu_command(C.IS_EXIST_MENU_OBJECT, menu) == true do
      if is_main or (max_steps ~= nil and steps >= max_steps) then
        closed = false
        break
      end
      steps = steps + 1
      coroutine.yield()
    end
    if not is_main then
      for _ = 1, settle_steps or 0 do
        coroutine.yield()
      end
    end
    return closed, steps
  end
end
