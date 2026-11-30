-- crossplay off (VRFW online guard, always on; docs/framework/online-guard.md section 5c): Kizuna's online city
-- without the «play with crossplay?» question. The game's ChangePlayModeOnline asks it only on a platform that allows
-- crossplay; on the platform whose crossplay is a privilege, without that privilege, it knows the answer: no question,
-- crossplay off, then its own login and network menu. While VRFW loads crossplay is always off (online/guard.rs), so
-- the answer is known on PC too: the function gets its own environment whose two queries answer «a platform without
-- the crossplay privilege». The retail code runs untouched; every other function keeps the real answers.
if type(VRFW.host) == "table" and type(ChangePlayModeOnline) == "function" then
  local FUNCTION = "ChangePlayModeOnline"
  -- The retail queries ChangePlayModeOnline checks: the platform, and (on the platform with a crossplay privilege)
  -- whether the privilege is granted. Their answers are VRFW's [config.online_guard], read at the first query.
  local PLATFORM_QUERY = VRFW.commands.GET_APP_PLATFORM
  local CONFIG = "online_guard."
  local log = VRFW.logger.new("online_guard, kizuna_town_mainmenu")
  local debug_library = VRFW.debug

  local answers = nil   -- { platform, query, privilege } of the config; false = missing (logged once)
  local function known()
    if answers == nil then
      local function number(key)
        local v = VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", CONFIG .. key)
        return type(v) == "number" and v or nil
      end
      local platform, query, privilege = number("crossplay_privilege_platform"), number("crossplay_privilege_query"), number("crossplay_privilege")
      if platform == nil or query == nil or privilege == nil then
        log("ERROR options.toml [config.online_guard] lacks crossplay_privilege_platform, crossplay_privilege_query or crossplay_privilege: Kizuna asks the crossplay question")
        answers = false
      else
        answers = { platform = platform, query = query, privilege = privilege }
      end
    end
    return answers or nil
  end

  local script_env = _ENV
  local function known_answer(cmd, ...)
    local a = known()
    if a ~= nil then
      if cmd == PLATFORM_QUERY then return a.platform end
      if cmd == a.query and select(1, ...) == a.privilege then return false end
    end
    return script_env.funcLuaCommand(cmd, ...)
  end
  local env = setmetatable({ funcLuaCommand = known_answer }, { __index = script_env, __newindex = script_env })

  -- The function's own _ENV upvalue (the chunk's globals table), joined to one that holds `env`.
  local function env_upvalue(f)
    for i = 1, math.huge do
      local name, value = debug_library.getupvalue(f, i)
      if name == nil then return nil end
      if rawequal(value, script_env) then return i end
    end
  end

  local f = ChangePlayModeOnline
  local index = debug_library ~= nil and type(debug_library.upvaluejoin) == "function" and env_upvalue(f) or nil
  if index == nil then
    log("ERROR " .. FUNCTION .. ": no debug library or no globals upvalue: Kizuna asks the crossplay question")
  else
    local function holder() return env end
    debug_library.upvaluejoin(f, index, holder, 1)
    log(FUNCTION .. " answers the crossplay question as known (off): no question before the online city")
  end
end
