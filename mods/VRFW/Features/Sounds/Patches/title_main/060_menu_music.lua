-- The title script has no OnInit: the swap goes in when a title starts, before the title asks for its song (once per
-- title, and one handler per VM).
-- The title stops its song once the next root menu is set: not when that menu goes on with the same one.
if VRFW.menu_music ~= nil then
  local OWNER = "VRFW.menu_music"
  local next_menu, next_vs = nil, false

  local function install()
    VRFW.menu_music.install()
    VRFW.host.hook_command(VRFW.commands.NEXT_ROOT_MENU, function(nxt, id, menu, ...)
      next_menu = menu
      return nxt(id, menu, ...)
    end, OWNER, { menu = true })
    VRFW.host.hook_command(VRFW.commands.VS_MENU_STATE, function(nxt, id, on, ...)
      next_vs = on == true
      return nxt(id, on, ...)
    end, OWNER)
    VRFW.host.hook_command(VRFW.commands.BGM_STOP, function(nxt, ...)
      if VRFW.menu_music.goes_on(next_menu, next_vs) then return end
      return nxt(...)
    end, OWNER)
  end

  VRFW.host.on("title_main", "TitleStart", { id = OWNER, phase = "before", fn = function()
    next_menu, next_vs = nil, false
    install()
  end })
end
