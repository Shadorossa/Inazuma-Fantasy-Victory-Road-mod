-- lua_patch.scope: lazy
-- VRFW.key_hosts: extension points whose entries run when a rebindable menu key is pressed (docs/framework/key-hosts.md).
-- The mod that owns the key attaches its host; every mod plugs entries (`host`, `menus`, `action`) into it and asks
-- VRFW.key_hosts.glyph_for for the key that runs its entry here. The key reaches the game as a menu input row of the
-- screens it acts on (input = the key's command -> CMD_FUNCTION <host id>), never polled: a press no row takes switched
-- the engine's free cursor to key mode and put the mouse pointer at the top-left corner (owner bug 2026-12-05).
if VRFW.key_hosts == nil then
  local K = {
    EVENT = "VRFW.key_hosts",               -- menu event (payload: the host id) to the VMs whose entries run elsewhere
    hosts = {},                             -- host id -> record, in this VM
    by_function = {},                       -- crc32(host id) -> record: the function id its input rows send
    stem = nil,                             -- this VM's script name (false: none)
  }
  VRFW.key_hosts = K

  local log
  local function Log(...)
    log = log or VRFW.logger.new("VRFW.key_hosts")
    log(...)
  end

  -- This VM's script name, without its version suffix; nil when the VM has none.
  local function this_stem()
    if K.stem == nil then
      local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
      K.stem = type(script) == "string" and (script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "")) or false
    end
    return K.stem or nil
  end

  -- The host's entries that name this VM's menu (read once per VM, inside a callback).
  local function entries(h)
    if h.entries == nil then
      h.entries = {}
      local stem = this_stem()
      for _, e in ipairs(stem ~= nil and VRFW.menu.entries(h.host) or {}) do
        for menu in tostring(e.menus or ""):gmatch("[^,]+") do
          if menu == stem then
            h.entries[#h.entries + 1] = e
            break
          end
        end
      end
    end
    return h.entries
  end

  -- Runs this VM's entries of host `h` once.
  local function run(h)
    for _, e in ipairs(entries(h)) do
      local ok, err = pcall(VRFW.menu.run, e)
      if not ok then Log(h.host, "entry failed", tostring(e.key), tostring(err)) end
    end
  end

  -- The game frame a press arrives in (CMND_VRFW_FRAME_NUMBER); nil when the loader answers none.
  local function frame_number()
    local ok, n = pcall(VRFW.host.real_command, VRFW.commands.VRFW_FRAME_NUMBER)
    return ok and type(n) == "number" and n > 0 and n or nil
  end

  -- A press of host `h`'s key sent to this VM's OnFunction: this VM's entries run and the other VMs hear it. One press
  -- runs once even when two of the screen's rows send it: both arrive in the same game frame. Not by input news: the
  -- loader sends no news for a mod key's command, so every press after the first waited for news from another key
  -- (owner 2026-12-10, «Cambiar forma» G on the team dock only after R3). The key's rows are press rows (type 0): a
  -- held key sends one press.
  local function press(h)
    local frame = frame_number()
    if frame ~= nil and frame == h.pressed then return end
    h.pressed = frame
    run(h)
    local heard = VRFW.menu_event.emit(K.EVENT, h.host)
    Log(h.host, "press", tostring(this_stem()), "entries here " .. #entries(h), "heard by " .. tostring(heard))
  end

  -- Takes the key's function in the screen's function handler `name` (before the screen's own code).
  local function take_in(name)
    VRFW.host.wrap(name, function(orig)
      return function(a1, ...)
        local h = K.by_function[a1]
        if h ~= nil then
          local ok, err = pcall(press, h)
          if not ok then Log(h.host, "press failed", tostring(err)) end
          return 1
        end
        return orig(a1, ...)
      end
    end, {id = "VRFW.key_hosts." .. name})
  end

  -- This VM's part, once at its OnInit: hear the presses other VMs take (when it has entries) and take the key's
  -- function in its own OnFunction, and in OnFunctionCommon on the screens that have one: the formation screens send
  -- the CMD_FUNCTION rows of their formation layers there, never to OnFunction (the retail R3 row of
  -- team02_01_attach_formation_frame / soccer11_01_formation_bg reaches OnFunctionCommon the same way).
  local function install_vm()
    if K.installed then return end
    K.installed = true
    local stem = this_stem()
    local mine = false
    for _, h in pairs(K.hosts) do
      if #entries(h) > 0 then mine = true end
    end
    if mine and stem ~= nil then
      VRFW.menu_event.on(K.EVENT, VRFW.crc32(stem), "VRFW.key_hosts@" .. stem, function(host)
        local h = K.hosts[host]
        if h ~= nil then run(h) end
      end)
    end
    take_in("OnFunction")
    if type(OnFunctionCommon) == "function" then
      take_in("OnFunctionCommon")
    end
  end

  --- VRFW.key_hosts.attach(host, key): the entries of extension point `host` run on a press of the key `key` =
  --- { command = "CMD_<NAME>" } (its [[VRFW.Menu.InputAction]]'s command, for the glyph). The press arrives as the
  --- function crc32(host) from the input rows (`add_commands`, input = the command, command = "CMD_FUNCTION",
  --- arg = the host id) that the entries' mods put on the screens where the key acts. Call: at the load of the key
  --- owner's patch file; a second attach of the host keeps the first.
  function K.attach(host, key)
    if K.hosts[host] ~= nil then return end
    local h = {host = host, glyph = "<" .. key.command .. ">"}
    K.hosts[host] = h
    K.by_function[VRFW.crc32(host)] = h
    if not K.init_hooked then
      K.init_hooked = true
      VRFW.host.install_at_init(function()
        local ok, err = pcall(install_vm)
        if not ok then Log("install failed", tostring(err)) end
      end)
    end
  end

  --- VRFW.key_hosts.glyph_for(action): the glyph ("<CMD_NAME>") of the attached key whose host has an entry for this
  --- VM's menu with `action = { lua = action }`; nil when no attached key runs it here. Call: in a callback.
  function K.glyph_for(action)
    for _, h in pairs(K.hosts) do
      for _, e in ipairs(entries(h)) do
        if e.kind == "lua" and e.value == action then return h.glyph end
      end
    end
    return nil
  end
end
