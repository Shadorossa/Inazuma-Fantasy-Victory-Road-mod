-- lua_patch.scope: lazy
-- VRFW.list_panel: opens the list panel screen (docs/framework/list-panel.md) over this menu from a menu coroutine and
-- waits for the pick. The rows go to the script side first (Interface/MenuEngine/Scripts/list_panel.lua) and the screen reads them back
-- (Interface/Menus/list_panel). Defines functions only: no engine call at load time.
if VRFW.list_panel == nil then
  local M = {}
  --- Advanced: Namespace of the list panel: show(spec) opens it and answers the picked row, close() closes it.
  VRFW.list_panel = M

  -- The logger is made at the first line logged: the library load only defines (library_guard G20).
  local logger = nil
  -- The screen of the panel this menu opened last (its menu id), nil before the first one.
  local open_screen = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW list panel")
    logger(...)
  end

  local function shown(menu)
    local Cmd = VRFW.commands
    return VRFW.host.menu_command(Cmd.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(Cmd.IS_OPENING_MENU_OBJECT, menu) == true
  end

  -- Sends the panel to the script side; answers its header (with the layout), or nil when it was refused.
  local function send(spec)
    local Cmd = VRFW.commands
    if VRFW.host.command(Cmd.VRFW_LIST_PANEL_BEGIN, spec.focus or 1, spec.marked or 0) ~= true then
      log("show: the script side does not answer")
      return nil
    end
    for _, row in ipairs(spec.rows or {}) do
      VRFW.host.command(Cmd.VRFW_LIST_PANEL_ADD, tostring(row.label or ""), row.header == true, row.ticked == true,
        row.note ~= nil and tostring(row.note) or "")
    end
    local head = VRFW.host.command(Cmd.VRFW_LIST_PANEL, 0)
    if type(head) ~= "table" or type(head.layout) ~= "table" or (tonumber(head.count) or 0) <= 0 then
      log("show: no row was set")
      return nil
    end
    return head
  end

  --- Advanced: Opens the list panel over this menu and waits until it closes: `spec` = { rows = { { label, header,
  --- ticked, note } }, focus = the row focused at open, marked = the ticked row (0 = none) }. Groups: a `header` row is a
  --- group's title (never focused nor picked), `ticked` ticks a row of its own (one per group) and `note` is a text at
  --- the row's right (a count). Answers the picked row, or nil on Back or when the panel could not open. Call only from
  --- a menu coroutine.
  function M.show(spec)
    if coroutine.running() == nil then
      log("show: not in a coroutine")
      return nil
    end
    local head = send(spec or {})
    if head == nil then
      return nil
    end
    local L = head.layout
    local menu, result = VRFW.crc32(tostring(L.menu)), VRFW.crc32(tostring(L.result))
    if shown(menu) then
      log("show: the panel is already up")
      return nil
    end
    VRFW.param.clear(result)
    open_screen = menu
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local waited = 0
    while not shown(menu) and waited < (tonumber(L.open_wait) or 0) do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = shown(menu)
    while shown(menu) do
      coroutine.yield()
    end
    local pick = math.floor(tonumber(VRFW.param.take(result)) or 0)
    log("show", opened and "shown" or "never shown", "rows", tostring(head.count), "pick", pick)
    if not opened or pick < 1 or pick > head.count then
      return nil
    end
    return pick
  end

  --- Advanced: Closes the list panel this menu opened while it is up (its show then answers nil, as on Back); answers true when it closed one. Call only from OnInit, Step or another callback.
  function M.close()
    if open_screen == nil or not shown(open_screen) then
      return false
    end
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, open_screen)
    log("close: closed by the menu that opened it")
    return true
  end
end
