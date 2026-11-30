-- lua_patch.scope: lazy

-- VRFW.menu_input: the one helper that turns a menu's input on or off, so no mod sends the retail input switch itself.
if VRFW.menu_input == nil then
  local M = {}
  -- The functions told of every switch of this VM: fn(menu, on), keyed by their owner's name.
  local listeners = {}

  --- VRFW.menu_input.set(menu, on): turns the input of menu `menu` (the crc of its name) on or off and tells the listeners of this VM (VRFW.menu_input.on_change). Call only from OnInit, Step or another callback.
  function M.set(menu, on)
    local done = VRFW.host.menu_command(VRFW.commands.SET_INPUT_ENABLE_MENU_OBJECT, menu, on == true)
    for name, fn in pairs(listeners) do
      local ok, err = pcall(fn, menu, on == true)
      if not ok then
        VRFW.host.command(VRFW.commands.VRFW_LOG, "VRFW.menu_input", name, tostring(err))
      end
    end
    return done
  end

  --- VRFW.menu_input.on_change(name, fn): fn(menu, on) runs at every VRFW.menu_input.set of this VM (a key a screen owns follows its input); the same name replaces it, a nil fn removes it. Call only from OnInit, Step or another callback.
  function M.on_change(name, fn)
    listeners[name] = fn
  end

  --- VRFW.menu_input.while_off(menu, fn, ...): runs fn(...) with the input of menu `menu` off and turns it on again, also after an error; answers fn's results. Call only from OnInit, Step or another callback.
  function M.while_off(menu, fn, ...)
    M.set(menu, false)
    local results = table.pack(pcall(fn, ...))
    M.set(menu, true)
    if not results[1] then
      error(results[2], 0)
    end
    return table.unpack(results, 2, results.n)
  end

  --- Menu input: VRFW.menu_input.set, VRFW.menu_input.on_change and VRFW.menu_input.while_off. Safe at load.
  VRFW.menu_input = M
end
