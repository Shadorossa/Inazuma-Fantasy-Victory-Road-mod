-- Advanced:
-- lua_patch.scope: lazy
-- Defines functions only: no engine call at load time.
VRFW.home_stadium = VRFW.home_stadium or { providers = {} }
do
  local M = VRFW.home_stadium
  --- Internal: registered home-stadium providers.
  M.providers = type(M.providers) == "table" and M.providers or {}

  --- Advanced: Registers a home-stadium provider; answers true, or false, why.
  function M.register(id, fn)
    if type(id) ~= "string" or type(fn) ~= "function" then
      return false, "an id and a function expected"
    end
    for _, e in ipairs(M.providers) do
      if e.id == id then
        e.fn = fn
        return true
      end
    end
    table.insert(M.providers, { id = id, fn = fn })
    return true
  end

  --- Advanced: The home stadium of dock `set`: map, provider id; 0 when there is none.
  function M.of(set)
    if type(set) ~= "number" or set < 0 then
      return 0
    end
    for _, e in ipairs(M.providers) do
      local ok, map = pcall(e.fn, set)
      if ok and type(map) == "number" and map ~= 0 then
        return map % 4294967296, e.id
      end
    end
    return 0
  end

  --- Advanced: The home stadium of the active team (the dock CMND_GET_VS_USE_TEAM_SET answers): map, provider id; 0 when there is none. Call: in a handler.
  function M.active()
    local ok, set = VRFW.host.try_command(VRFW.commands.GET_VS_USE_TEAM_SET)
    return M.of(ok and set or -1)
  end
end
