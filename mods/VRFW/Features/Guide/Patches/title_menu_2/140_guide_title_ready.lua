-- The main menu's moment for the new-player guide (docs/framework/guide.md): the title opens with its input off, shows
-- its first-time sheets and the news, and turns its input on last. This only listens to that: the command goes on as
-- the title sent it.
do
  local MENU = VRFW.crc32("title_menu_2")

  VRFW.host.hook_command(VRFW.commands.SET_INPUT_ENABLE_MENU_OBJECT, function(nxt, id, menu, on)
    local r = table.pack(nxt(id, menu, on))
    if on == true and menu == MENU then
      VRFW.guide.moment("VRFW.title_ready")
    end
    return table.unpack(r, 1, r.n)
  end, "VRFW.guide.title_ready", {menu = true})
end
