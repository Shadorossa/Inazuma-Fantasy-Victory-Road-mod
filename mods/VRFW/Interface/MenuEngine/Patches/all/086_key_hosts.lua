-- lua_patch.scope: lazy
-- VRFW.key_hosts: extension points whose entries run when a rebindable menu key is pressed (docs/framework/key-hosts.md).
-- The mod that owns the key attaches its host; every mod plugs entries (`host`, `menus`, `action`) into it and asks
-- VRFW.key_hosts.glyph_for for the key that runs its entry here.
if VRFW.key_hosts == nil then
  local K = {
    CHECK = VRFW.commands.CHECK_INPUT_CMD,  -- (controller, command) -> true while the command is down
    GUARD = 8,                              -- frames between two runs of one host
    hosts = {},                             -- host id -> record, in this VM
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

  local function pressed(h)
    for _, ctrl in ipairs(h.ctrls) do
      if VRFW.host.command(K.CHECK, ctrl, h.command) == true then return true end
    end
    return false
  end

  -- One frame of host `h`: its entries run once on the press edge, at most once per K.GUARD frames.
  local function step(h)
    h.tick = h.tick + 1
    if #entries(h) == 0 then return end
    local down = pressed(h)
    local edge = down and not h.was
    h.was = down
    if not edge or h.tick - h.last < K.GUARD then return end
    h.last = h.tick
    for _, e in ipairs(h.entries) do
      local ok, err = pcall(VRFW.menu.run, e)
      if not ok then Log(h.host, "entry failed", tostring(e.key), tostring(err)) end
    end
  end

  --- VRFW.key_hosts.attach(host, key): the entries of extension point `host` that name this VM's menu run on a press of
  --- the key `key` = { command = "CMD_<NAME>", ctrls = { "MENU_CTRL", ... } } (its [[VRFW.Menu.InputAction]]'s command
  --- and controllers). Call: at the load of the key owner's patch file; a second attach of the host keeps the first.
  function K.attach(host, key)
    if K.hosts[host] ~= nil then return end
    local h = {host = host, glyph = "<" .. key.command .. ">", command = VRFW.crc32(key.command), ctrls = {},
      tick = 0, was = false, last = -K.GUARD}
    for i, ctrl in ipairs(key.ctrls) do h.ctrls[i] = VRFW.crc32(ctrl) end
    K.hosts[host] = h
    local stem = this_stem()
    if stem == nil then return end
    local point = type(rawget(_G, "PostStep")) == "function" and "PostStep" or "Step"
    VRFW.host.on(stem, point, {id = "VRFW.key_hosts." .. host, phase = "after", fn = function()
      local ok, err = pcall(step, h)
      if not ok then Log(host, "step failed", tostring(err)) end
    end})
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
