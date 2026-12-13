-- lua_patch.scope: lazy
-- VRFW showrooms, game Lua side (every menu VM that uses them; script side Features/Showroom/Scripts/showroom.lua;
-- docs/framework/showroom.md §4): the gates that arm a showroom for the screen vrfw_showroom_menu, and the screen's
-- top bar gate. Defines functions only: no engine call at load time.
if VRFW.showroom == nil then
  local S = {
    KEY = VRFW.name_ids.vrfw_showroom,               -- parameter in: the crc32 of the armed showroom's key
    KEY_SCENE = VRFW.name_ids.vrfw_showroom_scene,   -- parameter in: 1 = the root of its own menu scene, 2 = the title's top menu
  }
  --- Advanced: Namespace of the showrooms (menu VM): gate(key), scene_gate(key), top_gate(key), take() and top_bar_shown().
  VRFW.showroom = S

  -- The logger is made at the first line logged: the library load only defines (library_guard G20).
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.showroom")
    logger(...)
  end

  -- Arms showroom `key` (`<mod>.<id>`) for the screen that opens next.
  local function arm(key)
    VRFW.param.clear(S.KEY)
    VRFW.param.set(S.KEY, VRFW.crc32(tostring(key)))
  end

  -- The menu entry gates of vrfw_showroom_menu: gate(key) opens a child screen, scene_gate(key) a scene of its own,
  -- top_gate(key) the title's top menu (no reset).
  S.gate, S.scene_gate, S.top_gate = VRFW.param.screen_gates(S.KEY_SCENE, arm, log)

  --- Advanced: The showroom armed for the screen that opens, taken: the crc32 of its key (nil when none is armed),
  --- whether the screen is the root of its own scene and whether it is the title's top menu. Call only from OnInit,
  --- Step or another callback.
  function S.take()
    if VRFW.param.has(S.KEY) ~= true then
      return nil, false, false
    end
    local key = tonumber(VRFW.param.take(S.KEY))
    local how = tonumber(VRFW.param.take(S.KEY_SCENE))
    return key, how == 1, how == 2
  end

  --- Advanced: Whether the top bar shows over the showroom screen (the gate of its [[VRFW.ExtensionPoint]]): false until
  --- the screen's script replaces it while a declaration with `top_bar = true` is open.
  function S.top_bar_shown()
    return false
  end
end
