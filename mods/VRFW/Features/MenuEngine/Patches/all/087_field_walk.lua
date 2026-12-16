-- lua_patch.scope: lazy
-- VRFW.field_walk: a walk on a map while a field mode is on, for the field's menu scripts (docs/framework/map-walk.md).
if VRFW.field_walk == nil then
  local W = {}

  -- The menu presence version the field mode was last seen off at (nil = not off, or no menu news here): a mode is
  -- entered only from a menu, so once off it is asked again only after a menu opened or closed, not at every frame.
  local off_at = nil

  local function presence_version()
    local presence = VRFW.menu and VRFW.menu.presence
    return presence ~= nil and type(presence.version) == "function" and presence.version() or nil
  end

  --- Advanced: The key of the field mode that is on (`VRFW.route_walk`) and the number of this walk, nil when none is. Call: at any frame of a field menu.
  function W.mode()
    local version = presence_version()
    if version ~= nil and version == off_at then return nil end
    local on, key, _, _, _, number = VRFW.host.command(VRFW.commands.VRFW_FIELD_STATE)
    if on == true and type(key) == "string" and key ~= "" then
      off_at = nil
      return key, number
    end
    off_at = version
    return nil
  end

  --- Advanced: The walker goes to (x, y, z) of map `map` (its id), facing `facing` degrees, through a map jump; the place
  --- of a map is what CMND_VRFW_MAP_WALK_ENTRY answers. True, or false and why. Call: in a handler or a frame of a field menu.
  function W.go(map, x, y, z, facing)
    if W.mode() == nil then return false, "no field mode is on" end
    if not (map and x and y and z) then return false, "no map or place" end
    VRFW.host.command(VRFW.commands.RESERVE_MAP_JUMP, map, x, y, z, facing or 0, false, true, false, false, false, true)
    return true
  end

  VRFW.field_walk = W
end
