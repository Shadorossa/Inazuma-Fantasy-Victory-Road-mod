-- lua_patch.scope: every (core framework library that the every-VM files use)

-- VRFW: the one online check of the game's menu scripts: an online match or lobby, or an observed match.
if VRFW.native_online == nil then
  --- Namespace: the game's own online match as VRFW reads it (docs/plans/native-online-modded.md N1).
  VRFW.native_online = {}

  --- VRFW.native_online.state(): the online-match state ("offline", "observer", "host", "guest" or "unknown") and the local team (0 or 1, -1 = unknown). Call: in a handler (not while the script loads).
  function VRFW.native_online.state()
    local state, team = funcLuaCommand(VRFW.commands.VRFW_NATIVE_ONLINE_STATE)
    if type(state) ~= "string" then
      return "unknown", -1
    end
    return state, type(team) == "number" and team or -1
  end

  --- VRFW.native_online.mods(): the content handshake with the other player of a native online room: "none" (not in a room), "pending", "match", "mismatch" or "unknown", then the host setting rows this guest plays with. Call: in a handler (not while the script loads).
  function VRFW.native_online.mods()
    local result, rows = funcLuaCommand(VRFW.commands.VRFW_NATIVE_ONLINE_HANDSHAKE)
    if type(result) ~= "string" then
      return "none", 0
    end
    return result, type(rows) == "number" and rows or 0
  end

  --- VRFW.native_online.set_value(key, actor, value): puts a value of this PC's player (actor handle) into the match manifest the other PC receives; nil removes it. Call: in a handler, during a native online match.
  function VRFW.native_online.set_value(key, actor, value)
    funcLuaCommand(VRFW.commands.VRFW_NATIVE_ONLINE_VALUE_SET, key, actor, value)
  end

  --- VRFW.native_online.value(key, actor): the other PC's value for its player (actor handle) from its match manifest, nil when it sent none. Call: in a handler, after the event native_online:manifest.
  function VRFW.native_online.value(key, actor)
    local found, value = funcLuaCommand(VRFW.commands.VRFW_NATIVE_ONLINE_VALUE_GET, key, actor)
    if found ~= true then
      return nil
    end
    return value
  end
end

if VRFW.online_play == nil then
  -- The framework command whose answer the mod scripts' VRFW.online_play() gives too.
  local ONLINE_PLAY = VRFW.commands.VRFW_ONLINE_PLAY
  -- The last answer and the menu presence key it was asked under: the online state changes only across menus (a
  -- session or an observed match starts with menus opening), so it is asked again only after a menu change somewhere
  -- (the match HUD's grafts asked it ~100 times a second).
  local kept, kept_under = false, nil

  --- VRFW.online_play(): true while the game plays online or shows an observed match. Call: in a handler (not while the script loads).
  function VRFW.online_play()
    local presence = VRFW.menu ~= nil and VRFW.menu.presence or nil
    local key = presence ~= nil and presence.version() or nil
    if key == nil or key ~= kept_under then
      kept, kept_under = funcLuaCommand(ONLINE_PLAY) == true, key
    end
    return kept
  end
end
