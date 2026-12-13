-- lua_patch.scope: lazy
-- VRFW.game_menu: retail engine commands the game's own scripts never (or rarely) call, as named helpers.
if VRFW.game_menu == nil then
  local function run(dispatcher, name, ...)
    local f = _ENV[dispatcher]
    if type(f) ~= "function" then
      return nil
    end
    local r = table.pack(pcall(f, VRFW.commands[name], ...))
    if not r[1] then
      return nil
    end
    return table.unpack(r, 2, r.n)
  end

  local G = {}

  --- Internal: Runs a named command through funcLuaCommand; answers its results.
  function G.call(name, ...)
    return run("funcLuaCommand", name, ...)
  end

  --- Internal: Runs a named effect command; answers its results.
  function G.call_effect(name, ...)
    return run("funcLuaEffectCommand", name, ...)
  end

  --- Internal: The game mode.
  function G.game_mode()
    return G.call("GET_GAME_MODE")
  end

  --- Internal: The weather value of `field`.
  function G.weather(field)
    return G.call("GET_WEATHER", field or 0)
  end

  --- Internal: Fades the screen out in `seconds`.
  function G.fade_out(seconds)
    return G.call("START_SCREEN_FADE", 0, seconds or 0.5)
  end

  --- Internal: Fades the screen in in `seconds`.
  function G.fade_in(seconds)
    return G.call("START_SCREEN_FADE", 2, seconds or 0.5)
  end

  --- Internal: The position of object `handle`: x, y, z; nil when it cannot be read.
  function G.object_position(handle)
    local ok, x, y, z = G.call_effect("GET_TARGET_CHARA_POS", handle)
    if ok ~= true then
      return nil
    end
    return x, y, z
  end

  --- Internal: Adds an announce-log entry.
  function G.announce(kind, a, b)
    return G.call("REGIST_ANNOUNCE_LOG", kind or 0, a or 0, b or 0)
  end

  --- Internal: Namespace of the in-game menu helpers.
  VRFW.game_menu = G
end
