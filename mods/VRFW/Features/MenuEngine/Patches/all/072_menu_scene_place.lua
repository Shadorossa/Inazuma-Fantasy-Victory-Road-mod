-- lua_patch.scope: lazy
-- menu_scene (VRFW): the kept place of a walkable scene's walker (VRFW save of the slot, docs/framework/menu-scene.md).
if VRFW.menu_scene_place == nil then
  local P = {
    KEY = "menu_scene.place.",   -- VRFW save key prefix (per slot): <scene key> -> "map,x,y,z,rot,entry stamp"
  }
  --- Internal: Namespace: the kept place of a walkable scene's walker (read at the entry, kept when the field is left).
  VRFW.menu_scene_place = P

  -- The stamp of the scene's declared entry (map, x, y, z). A place kept under another stamp belongs to an older
  -- layout of the scene's maps (a mod that rebuilds its map moves the entry with it): it is dropped, the walker starts
  -- at the entry instead of in the air or inside a wall.
  local function stamp(sc)
    return VRFW.crc32(string.format("%.0f;%.2f;%.2f;%.2f", tonumber(sc.map_id) or 0, tonumber(sc.x) or 0,
      tonumber(sc.y) or 0, tonumber(sc.z) or 0))
  end

  --- Internal: The kept place of scene `sc` (CMND_VRFW_MENU_SCENE's table): map id, x, y, z, facing (degrees) or nil.
  function P.read(sc)
    if sc.remember_position ~= 1 then return nil end
    local save = VRFW.save.open(VRFW.save.FRAMEWORK)
    local text = save and save.get(P.KEY .. sc.key, "") or ""
    local n = "(%-?[%d%.]+)"
    local map, x, y, z, rot, kept = string.match(tostring(text),
      "^" .. n .. "," .. n .. "," .. n .. "," .. n .. "," .. n .. "," .. n .. "$")
    if not map or tonumber(kept) ~= stamp(sc) then return nil end
    return tonumber(map), tonumber(x), tonumber(y), tonumber(z), tonumber(rot)
  end

  --- Internal: Keeps the walker's place for scene `sc` (written to the save at once); answers true when kept.
  function P.keep(sc, map, x, y, z, rot)
    if sc.remember_position ~= 1 or type(map) ~= "number" or map == 0 or type(x) ~= "number" or type(y) ~= "number"
        or type(z) ~= "number" then
      return false
    end
    local save = VRFW.save.open(VRFW.save.FRAMEWORK)
    if not save then return false end
    save.set(P.KEY .. sc.key, string.format("%.0f,%.2f,%.2f,%.2f,%.1f,%.0f", map, x, y, z, rot or 0, stamp(sc)), true)
    return true
  end

  --- Internal: Forgets the kept place of scene `key`: the next entry starts at the scene's declared one.
  function P.forget(key)
    local save = VRFW.save.open(VRFW.save.FRAMEWORK)
    if save then save.set(P.KEY .. key, "", true) end
  end
end
