-- lua_patch.scope: lazy
-- VRFW.opened_menu: a menu opened over this one, from the moment it is asked to open until it has gone (the list panel,
-- the team warning window, the hidden bank and a mod's own screens). Defines functions only: no engine call at load time.
if VRFW.opened_menu == nil then
  local M = {}
  --- Advanced: Namespace of the menus opened over this one: shown(menu), open(menu, frames[, up]).
  VRFW.opened_menu = M

  --- VRFW.opened_menu.shown(menu): true while menu `menu` (its id) is up or on its way. Call only from OnInit, Step or another callback.
  function M.shown(menu)
    local Cmd = VRFW.commands
    return VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(Cmd.IS_OPENING_MENU_OBJECT, menu) == true
  end

  --- VRFW.opened_menu.open(menu, frames[, up]): opens menu `menu` (its id), waits at most `frames` frames for it to
  --- appear, runs up() once it has, and waits until it closes. Answers whether it appeared. Call only from a menu coroutine.
  function M.open(menu, frames, up)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local waited = 0
    while not M.shown(menu) and waited < frames do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = M.shown(menu)
    if opened and up ~= nil then
      up()
    end
    while M.shown(menu) do
      coroutine.yield()
    end
    return opened
  end
end
