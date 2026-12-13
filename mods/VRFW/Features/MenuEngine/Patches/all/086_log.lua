-- lua_patch.scope: lazy

-- VRFW.logger: the one logger of the menu scripts (lines go to the loader's log through CMND_VRFW_LOG).
if VRFW.logger == nil then
  local NONE = {}                    -- the "no value yet" mark of log.changed

  local L = {}

  -- Runs log command `name` (a VRFW.commands key) with the arguments, looked up when a line is written so a logger
  -- made while its file loads works; answers pcall's status and the command's results (false before the registry is up).
  local function send(name, ...)
    local f = _ENV.funcLuaCommand
    local cmd = type(VRFW.commands) == "table" and VRFW.commands[name] or nil
    if type(f) ~= "function" or cmd == nil then
      return false
    end
    return pcall(f, cmd, ...)
  end

  --- The line cap of a logger whose block runs every frame: its first lines tell what happened. Safe at load.
  L.FEW_LINES = 20

  --- VRFW.logger.new(tag[, max_lines]): a log function whose lines start with tag; it also has debug, warn, once,
  --- once_in_session and changed. With max_lines, it writes that many info lines at most (debug and warn lines are never
  --- capped). Safe at load: a graft or patch file makes its logger once at its top level (not in a graft of an include,
  --- which runs before the menu's `_all` files).
  function L.new(tag, max_lines)
    tag = tostring(tag or "log")
    local written = 0
    local once_seen = {}
    local last_value = {}
    local logger = { tag = tag }

    local function write(...)
      if max_lines ~= nil then
        if written >= max_lines then
          return
        end
        written = written + 1
      end
      send("VRFW_LOG", tag, ...)
    end

    --- Logs the arguments at debug level.
    function logger.debug(...)
      send("VRFW_LOG_DEBUG", tag, ...)
    end

    --- Logs the arguments as a warning: the line is also tagged `[issues]`, for a failure the player sees.
    function logger.warn(...)
      send("VRFW_LOG_WARN", tag, ...)
    end

    --- Logs once per key; answers true when it logged.
    function logger.once(key, ...)
      if once_seen[key] then
        return false
      end
      once_seen[key] = true
      write(...)
      return true
    end

    --- Logs once per key in the whole session, whatever VM asks (CMND_VRFW_LOG_ONCE; a menu VM lives for one menu, so
    --- logger.once repeats on every menu); answers true when it logged. Never capped by max_lines.
    function logger.once_in_session(key, ...)
      local ok, wrote = send("VRFW_LOG_ONCE", tag .. ": " .. tostring(key), tag, ...)
      return ok and wrote == true
    end

    --- Logs when the value of `key` changed; answers true when it logged.
    function logger.changed(key, value, ...)
      local stored = last_value[key]
      local now = value
      if now == nil then
        now = NONE
      end
      if stored ~= nil and stored == now then
        return false
      end
      last_value[key] = now
      write(...)
      return true
    end

    return setmetatable(logger, { __call = function(_, ...) write(...) end })
  end

  --- Menu logging: VRFW.logger.new(tag). Safe at load.
  VRFW.logger = L
end
