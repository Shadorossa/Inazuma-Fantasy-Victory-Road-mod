-- lua_patch.scope: lazy
-- audio_engine (VRFW, sound type): the menu music swap, VRFW.menu_music.
if VRFW.menu_music == nil then
  local M = {
    EXEC = 3048355248,   -- CMND_EXEC_CRAFT_OBJ_ID (retail: plays a bgm_config id)
    ASK = 568638161,
    PLAYING = "vrfw_menu_song",   -- menu parameter: the menu song last started (it outlives the menu's VM)
  }
  --- Advanced: Namespace of the menu music helpers.
  VRFW.menu_music = M

  -- the arguments go on as the caller gave them (a C command counts them: no extra nil for a call without one)
  -- The song a menu that asks for BGM id `id` plays today.
  local function song_of(id)
    local picked = VRFW.host.command(M.ASK, id)
    return type(picked) == "number" and picked ~= 0 and picked or id
  end

  local function swap(nxt, ...)
    local cmd, a = ...
    if type(a) == "number" and a ~= 0 then
      local song = song_of(a)
      VRFW.param.set_u32(M.PLAYING, song)
      return nxt(cmd, song, select(3, ...))
    end
    return nxt(...)
  end

  -- The BGM id the next root menu asks for: `menu` (name or crc32), or the VS root with `vs`; nil for a menu that is
  -- not in options.toml [config.menu_music].
  local function asked_by(menu, vs)
    local listed = vs == true
    local wanted = type(menu) == "string" and VRFW.crc32(menu) or menu
    if not listed and wanted ~= nil then
      for _, name in ipairs({ VRFW.host.config("VRFW", "menu_music.menus", "string") }) do
        listed = listed or VRFW.crc32(name) == wanted
      end
    end
    return listed and VRFW.crc32(VRFW.host.config("VRFW", "menu_music.song", "string")) or nil
  end

  --- Advanced: True when the next root menu (`menu`, a name or crc32; the VS root with `vs`) plays the menu song that
  --- plays now: a way out does not stop it then, and the game goes on with it without a restart.
  function M.goes_on(menu, vs)
    local asked = asked_by(menu, vs)
    return asked ~= nil and song_of(asked) == VRFW.param.get_u32(M.PLAYING)
  end

  -- Advanced: the VM's funcLuaCommand with the swap (idempotent: one handler per VM)
  function M.install()
    return VRFW.host.hook_command(M.EXEC, swap, "VRFW.menu_music")
  end
end
