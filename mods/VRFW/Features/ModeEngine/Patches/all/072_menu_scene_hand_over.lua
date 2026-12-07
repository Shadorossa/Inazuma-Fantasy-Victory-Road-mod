-- lua_patch.scope: lazy
-- menu_scene (VRFW): a walkable scene's way from the walk to its main menu (docs/framework/menu-scene.md, Walkable
-- scenes): the walker's place kept, the fade to black, the hand-over asked. Start (setting_top_menu) and the walk's
-- pause menu row «Leave town» (kizuna_town_mainmenu) both go this way.
if VRFW.menu_scene_hand_over == nil then
  local H = {
    STATE = VRFW.commands.VRFW_MENU_SCENE_STATE,          -- () -> state, key, …
    SCENE = VRFW.commands.VRFW_MENU_SCENE,                -- (key) -> table | ""
    HAND_OVER = VRFW.commands.VRFW_MENU_SCENE_HAND_OVER,  -- (key) -> 1, map | 0, why
    CTRL_POS = VRFW.commands.GET_CTRL_CHARA_POS,          -- () -> x, y, z of the walker
    GAME_RESET = VRFW.commands.GAME_RESET,                -- the fail-safe: the game's title
    FADE = VRFW.commands.FADE,                            -- (1 to black | 0 in, seconds)
    HEADING = VRFW.crc32("vrfw_menu_scene_heading"),      -- param: the walker's facing, tenths of a degree + 1
    FRAMES_PER_SECOND = 60,                               -- the frames of the fade to black (walk_menu_fade_seconds)
    ASKS = 30,                                            -- frames a framework command is asked again before it counts as no answer
  }

  -- a framework command asked again for a few frames until it answers (inside a coroutine)
  local function ask(cmd, ...)
    for _ = 1, H.ASKS do
      local r = table.pack(VRFW.host.command(cmd, ...))
      if r.n > 0 and r[1] ~= nil then
        return table.unpack(r, 1, r.n)
      end
      coroutine.yield()
    end
    return nil
  end

  -- the walker's facing (degrees) the field HUD step last saw, or nil
  local function heading()
    if not VRFW.param.has(H.HEADING) then return nil end
    local v = tonumber(VRFW.param.get(H.HEADING)) or 0
    if v <= 0 then return nil end
    return (v - 1) / 10
  end

  --- Internal: Runs inside a coroutine of a menu over a walkable scene's field: keeps the walker's place, fades to black
  --- (walk_menu_fade_seconds), asks for the hand-over; `log` gets each line. Answers the scene table, or nil after a
  --- failure (then the game resets to its title, which reads the save).
  function VRFW.menu_scene_hand_over(log)
    local state, key = ask(H.STATE)
    local sc = state == "walking" and ask(H.SCENE, key) or nil
    if type(sc) ~= "table" then
      log("FAILED: the walk hands over, but the scene is at", tostring(state), "-> the game's title")
      VRFW.host.command(H.GAME_RESET)
      return nil
    end
    local x, y, z = funcLuaCommand(H.CTRL_POS)
    local rot = heading() or 0
    -- walk_menu_fade_seconds = 0: no black, the main menu comes over the live field (the hand-over keeps the map)
    local fade = tonumber(sc.walk_menu_fade_seconds) or 0.3
    if fade > 0 then
      VRFW.host.command(H.FADE, 1, fade)
      for _ = 1, math.ceil(fade * H.FRAMES_PER_SECOND) do coroutine.yield() end
    end
    local ok, map = ask(H.HAND_OVER, key)
    if ok ~= 1 then
      log("FAILED: the hand-over was refused (", tostring(map), ") -> the game's title")
      VRFW.host.command(H.GAME_RESET)
      return nil
    end
    if VRFW.menu_scene_place.keep(sc, map, x, y, z, rot) then
      log(string.format("walker's place kept for %s: map 0x%08X (%.2f, %.2f, %.2f) facing %.1f", sc.key, map, x, y, z, rot))
    end
    return sc
  end
end
