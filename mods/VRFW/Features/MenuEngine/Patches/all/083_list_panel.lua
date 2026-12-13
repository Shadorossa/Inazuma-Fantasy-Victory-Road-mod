-- lua_patch.scope: lazy
-- VRFW.list_panel: opens the list panel screen (docs/framework/list-panel.md) over this menu from a menu coroutine and
-- waits for the pick. The rows go to the script side first (Features/MenuEngine/Scripts/list_panel.lua) and the screen reads them back
-- (Features/MenuEngine/Menus/list_panel). Defines functions only: no engine call at load time.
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
    if VRFW.host.command(Cmd.VRFW_LIST_PANEL_BEGIN, spec.focus or 1, spec.marked or 0, spec.layout or "") ~= true then
      log("show: the script side does not answer")
      return nil
    end
    for _, row in ipairs(spec.rows or {}) do
      VRFW.host.command(Cmd.VRFW_LIST_PANEL_ADD, tostring(row.label or ""), row.header == true, row.ticked == true,
        row.note ~= nil and tostring(row.note) or "", row.option ~= nil and tostring(row.option) or "")
    end
    local head = VRFW.host.command(Cmd.VRFW_LIST_PANEL, 0)
    if type(head) ~= "table" or type(head.layout) ~= "table" or (tonumber(head.count) or 0) <= 0 then
      log("show: no row was set")
      return nil
    end
    return head
  end

  -- The rows in the game's message window (spec.frame = "message", VRFW.question.choose): every row but the group
  -- headers, a note after its label, a ticked or marked row in the tick colour; answers the picked row's index in
  -- spec.rows.
  local function show_in_message(spec)
    local tick_open = VRFW.host.config("VRFW", "question_pick.list_tick_open", "string")
    local tick_close = VRFW.host.config("VRFW", "question_pick.list_tick_close", "string")
    local labels, index = {}, {}
    local focus = 1
    for i, row in ipairs(spec.rows or {}) do
      if row.header ~= true then
        local label = tostring(row.label or "")
        if row.note ~= nil and tostring(row.note) ~= "" then
          label = label .. "  " .. tostring(row.note)
        end
        if row.ticked == true or i == spec.marked then
          label = tick_open .. label .. tick_close
        end
        labels[#labels + 1], index[#labels + 1] = label, i
        if i == (spec.focus or 1) then focus = #labels end
      end
    end
    local pick = VRFW.question.choose(spec.title or "", labels, focus, {buttons = spec.buttons})
    log("show in the message window: rows", #labels, "pick", pick ~= nil and index[pick] or "none")
    return pick ~= nil and index[pick] or nil
  end

  --- Advanced: Opens the list panel over this menu and waits until it closes: `spec` = { rows = { { label, header,
  --- ticked, note, option } }, focus = the row focused at open, marked = the ticked row (0 = none), layout = the name of
  --- a table of [config.list_panel.layouts] }. Groups: a `header` row is a group's title (never focused nor picked),
  --- `ticked` ticks a row of its own (one per group) and `note` is a text at the row's right (a count). An `option` row
  --- (a settings row key) shows that row's value and changes it in place with Accept / Left / Right, the panel staying
  --- up; the focused one's help shows under the rows (VRFW.quick_settings). spec.frame = "message" shows the rows in the game's message window instead
  --- (VRFW.question.choose: spec.title above them, pages, group headers left out, a ticked row in the tick colour of
  --- [config.question_pick], spec.buttons as the window's buttons). While the panel is up this menu's bottom bars are
  --- hidden (spec.guides, default VRFW.bottom_bars.guides()): the panel's footer is the only one. Answers the picked row, or nil on Back or when the
  --- panel could not open. Call only from a menu coroutine.
  function M.show(spec)
    if not VRFW.host.in_coroutine() then
      log("show: not in a coroutine")
      return nil
    end
    if spec ~= nil and spec.frame == "message" then
      return show_in_message(spec)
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
    -- the panel's own footer replaces this menu's while it is up (docs/framework/footer-prompts.md §6.5)
    local bars = VRFW.bottom_bars.hide(spec.guides or VRFW.bottom_bars.guides())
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
    VRFW.bottom_bars.show(bars)
    local pick = math.floor(tonumber(VRFW.param.take(result)) or 0)
    log("show", opened and "shown" or "never shown", "rows", tostring(head.count), "pick", pick, "bars hidden", #bars)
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
