-- lua_patch.scope: lazy
-- menu_engine: LIST ROWS, the engine (VRFW.list_rows_engine): applies the rules of VRFW.list_rows (067_list_rows.lua,
-- every menu: the rule registry) to the declared lists. Loaded where a declared list is: the team COMANDOS window (the
-- registry asks for it where the retail chunk has the window's callback or opener), a local-list menu that declares
-- itself, a menu script that reads the rules.
if VRFW.list_rows_engine == nil then
  local R = VRFW.list_rows
  local E = {}
  --- Internal: Namespace: the list rows' engine (the rules of VRFW.list_rows applied to the declared lists).
  VRFW.list_rows_engine = E
  local rules_of = R.rules_of


  --- Internal: True when `spec` applies in `context`.
  function E.applies(spec, context)
    if spec.when == nil then
      return true
    end
    local ok, result = pcall(spec.when, context)
    if not ok then
      if not spec.logged then
        spec.logged = true
        R.log(spec.id, "when failed", tostring(result))
      end
      return false
    end
    return result == true
  end

  --- Internal: The added rule of a row id (nil = a retail row).
  function E.added_row(menu, row)
    for _, spec in ipairs(rules_of(menu).add) do
      if spec.row == row then
        return spec
      end
    end
    return nil
  end

  --- Internal: The rule that takes `row` in `context`; nil when there is none.
  function E.taker(menu, row, context)
    local added = E.added_row(menu, row)
    if added ~= nil then
      return added
    end
    local taker
    for _, spec in ipairs(rules_of(menu).handle) do
      if spec.row == row and E.applies(spec, context) then
        if taker == nil then
          taker = spec
        elseif not spec.clash_logged then
          spec.clash_logged = true
          R.log(menu, "row", row, "claimed by", taker.id, "and", spec.id, "(the first registered runs)")
        end
      end
    end
    return taker
  end

  --- Internal: The order rule in force for `context`; nil when there is none.
  function E.order_rule(menu, context)
    local rules = rules_of(menu)
    local winner
    for i = #rules.order, 1, -1 do
      local spec = rules.order[i]
      if winner == nil then
        if E.applies(spec, context) then
          winner = spec
        end
      elseif not spec.overridden_logged and E.applies(spec, context) then
        spec.overridden_logged = true
        R.log(menu, "order", spec.id, "ignored:", winner.id, "registered later wins")
      end
    end
    return winner
  end

  -- The row ids of an Order rule's `rows` / `last`: the table, or what its function answers (asked at each sort, so a
  -- list read from a mod's config needs no engine call while the chunk loads); an error or a non-table is logged once.
  local function listed(order_rule, key)
    local value = order_rule[key]
    if type(value) ~= "function" then
      return value or {}
    end
    local ok, rows = pcall(value)
    if ok and type(rows) == "table" then
      return rows
    end
    if not order_rule.listed_logged then
      order_rule.listed_logged = true
      R.log("order", tostring(order_rule.id), key, "failed:", ok and "no table answered" or tostring(rows))
    end
    return {}
  end

  --- Internal: Sorts `rows` by order_rule: its `rows` first, its `last` at the end, the others between in their order.
  function E.sort(rows, order_rule)
    local rank, tail = {}, {}
    for i, row in ipairs(listed(order_rule, "rows")) do
      if rank[row] == nil then
        rank[row] = i
      end
    end
    for i, row in ipairs(listed(order_rule, "last")) do
      if rank[row] == nil and tail[row] == nil then
        tail[row] = i
      end
    end
    local first, rest, final = {}, {}, {}
    for _, row in ipairs(rows) do
      if rank[row] ~= nil then
        first[#first + 1] = row
      elseif tail[row] ~= nil then
        final[#final + 1] = row
      else
        rest[#rest + 1] = row
      end
    end
    table.sort(first, function(a, b) return rank[a] < rank[b] end)
    table.sort(final, function(a, b) return tail[a] < tail[b] end)
    for _, row in ipairs(rest) do
      first[#first + 1] = row
    end
    for _, row in ipairs(final) do
      first[#first + 1] = row
    end
    return first
  end

  -- The declared hidden rows (VRFW.Menu.HiddenListRow, docs/framework/hidden-list-rows.md), asked from the script host
  -- once, the first time a list is filled (no command at load): each declaration names its list and the row's name in
  -- that list's row table.
  local declared_read = false
  local function hide_declared_rows()
    if declared_read then return end
    declared_read = true
    local tables = { [R.PLAYER_COMMANDS] = R.PLAYER_COMMAND, [R.TEAM_COMMANDS] = R.TEAM_COMMAND,
      [R.INFORMATION] = R.INFORMATION_ROW }
    local ok, rows = pcall(VRFW.host.command, VRFW.commands.VRFW_HIDDEN_LIST_ROWS)
    if not ok then
      R.log("hidden list rows not read", tostring(rows))
      return
    end
    for _, d in ipairs(type(rows) == "table" and rows or {}) do
      local names = tables[d.list]
      local row = names and type(d.row) == "string" and names[d.row:upper()] or nil
      if row == nil then
        R.log("hidden list row", tostring(d.key), "names no row of its list:", tostring(d.list), tostring(d.row))
      else
        local rule, why = R.hide(d.list, { id = d.key, row = row })
        if not rule then
          R.log("hidden list row", tostring(d.key), "refused:", tostring(why))
        end
      end
    end
  end

  --- Internal: The rules of `menu` ({hide, add, handle, order}, nil when it has none), the declared hidden rows read
  --- first: a list whose only rule is a declared one is still filled through its rules.
  function E.menu_rules(menu)
    hide_declared_rows()
    return R.rules[menu]
  end

  --- Internal: The rows of `menu` after its rules; answers the list.
  function E.apply(menu, retail_rows, context)
    hide_declared_rows()
    local rules = rules_of(menu)
    local hidden = {}
    for _, spec in ipairs(rules.hide) do
      if hidden[spec.row] == nil and E.applies(spec, context) then
        hidden[spec.row] = true
      end
    end
    local out = {}
    for _, row in ipairs(retail_rows) do
      if not hidden[row] then
        out[#out + 1] = row
      end
    end
    for _, spec in ipairs(rules.add) do
      if not hidden[spec.row] and E.applies(spec, context) then
        local at = #out + 1
        if spec.after ~= nil then
          for i, row in ipairs(out) do
            if row == spec.after then
              at = i + 1
              break
            end
          end
        end
        table.insert(out, at, spec.row)
      end
    end
    local order_rule = E.order_rule(menu, context)
    if order_rule ~= nil then
      out = E.sort(out, order_rule)
    end
    return out
  end

  --- Internal: True when `spec` is enabled in `context`.
  function E.enabled(spec, context)
    if spec.enabled == nil then
      return true
    end
    local ok, result = pcall(spec.enabled, context)
    return ok and result ~= false
  end

  --- Internal: Declares a sub-window menu; answers the declaration.
  function E.declare_sub_window(menu, declaration)
    declaration.name = menu
    declaration.sub_window = true
    R.menus[menu] = declaration
    --- Internal: lookup of declarations by callback name, rebuilt on demand.
    E.by_callback = nil
    E.install_sub_window_callbacks(declaration)
    E.wrap_sub_window()
    E.wrap_opener(declaration)
    return declaration
  end

  -- Internal: argument positions of MENU_DEF.OpenSubWindow (after the two callbacks) that hold one value per row
  E.PER_ROW_ARGUMENTS = {2, 5, 11, 13, 14, 16}   -- texts, grey, icons, t15, t16, checks (positions in `...`)
  E.COUNT_ARGUMENT, E.SIZE_ARGUMENT, E.FOCUS_ARGUMENT, E.KIND_ARGUMENT = 1, 3, 6, 9

  local function declaration_of_callback(callback, kind)
    if E.by_callback == nil then
      E.by_callback = {}
      for _, d in pairs(R.menus) do
        if d.sub_window and d.callback ~= nil then
          E.by_callback[d.callback] = d
        end
      end
    end
    local d = E.by_callback[callback]
    if d ~= nil and (d.kind == nil or d.kind == kind) then
      return d
    end
    return nil
  end

  local function has_rules(menu)
    local r = E.menu_rules(menu)
    return r ~= nil and (#r.hide > 0 or #r.add > 0 or #r.handle > 0 or #r.order > 0)
  end

  -- the window of a declared menu: rows filtered / added, per-row tables rebuilt, the mod's callbacks.
  local function rebuild_sub_window(d, callback, focus_callback, arguments)
    local count = arguments[E.COUNT_ARGUMENT]
    if type(count) ~= "number" or count < 1 then
      return nil
    end
    local context = {menu = d.name}
    local retail_rows = {}
    for i = 0, count - 1 do
      retail_rows[#retail_rows + 1] = i
    end
    local rows = E.apply(d.name, retail_rows, context)
    local position_of = {}
    for position, row in ipairs(rows) do
      position_of[row] = position - 1
    end
    local out = {}
    for k = 1, arguments.n do
      out[k] = arguments[k]
    end
    out.n = arguments.n
    for _, k in ipairs(E.PER_ROW_ARGUMENTS) do
      local source = arguments[k]
      if type(source) == "table" and #source > 0 then
        local rebuilt = {}
        for position, row in ipairs(rows) do
          local added = E.added_row(d.name, row)
          if added == nil then
            rebuilt[position] = source[row + 1]
          elseif k == 2 then
            rebuilt[position] = added.text
          elseif k == 5 then
            local enabled = E.enabled(added, {menu = d.name, row = row})
            -- a window whose retail rows are all grey (an empty team) greys the added rows too
            local any_enabled = false
            for i = 1, #source do
              any_enabled = any_enabled or source[i] ~= 0
            end
            if not any_enabled then
              enabled = false
            end
            rebuilt[position] = enabled and 1 or 0
          else
            rebuilt[position] = 0
          end
        end
        out[k] = rebuilt
      end
    end
    out[E.COUNT_ARGUMENT] = #rows
    if #rows ~= count then
      out[E.SIZE_ARGUMENT] = R.size_code(#rows, d.kind)
    end
    local retail_focus = arguments[E.FOCUS_ARGUMENT]
    local focus_row = retail_focus
    if d.last_added ~= nil and d.forwarded_to == retail_focus and position_of[d.last_added] ~= nil then
      focus_row = d.last_added
    end
    out[E.FOCUS_ARGUMENT] = position_of[focus_row] or 0
    d.open = {rows = rows, position_of = position_of, callback = callback, focus_callback = focus_callback,
      focus_row = focus_row}
    return out
  end

  --- Internal: Wraps the opener so checkbox rows start with their state.
  function E.fix_checkboxes(d)
    local open = d.open
    if open == nil or d.checkbox_rows == nil then
      return
    end
    for row, checked in pairs(d.checkbox_rows) do
      local shown_there = open.rows[row + 1]
      if shown_there ~= nil and shown_there ~= row then
        pcall(funcLuaCommand, VRFW.commands.LIST_CHECK, row, false)
      end
    end
    for row, checked in pairs(d.checkbox_rows) do
      local position = open.position_of[row]
      if position ~= nil and position ~= row then
        local ok, value = pcall(checked)
        pcall(funcLuaCommand, VRFW.commands.LIST_CHECK, position, ok and value == true)
      end
    end
  end

  --- Internal: After the declared opener ran: the list focus (set by retail position) and the checkbox states.
  function E.fix_sub_window_positions(d)
    local open = d.open
    if open == nil then
      return
    end
    if d.list_locator ~= nil and open.position_of[open.focus_row] ~= nil then
      pcall(funcLuaCommand, VRFW.commands.LIST_FOCUS, open.position_of[open.focus_row], d.list_locator)
    end
    E.fix_checkboxes(d)
  end

  --- Internal: The window's pick: the position -> the retail row id; an added row / a taken-over row runs its rule.
  function E.pick_sub_window(menu, position, ...)
    local d = R.menus[menu]
    local open = d and d.open
    if open == nil then
      return nil
    end
    local retail_callback = _ENV[open.callback]
    local function retail(row, ...)
      d.forwarded_to = row
      if type(retail_callback) == "function" then
        return retail_callback(row, ...)
      end
    end
    if type(position) ~= "number" or position < 0 then
      return retail(position, ...)
    end
    local row = open.rows[position + 1]
    if row == nil then
      return retail(-1)
    end
    local context = {menu = menu, row = row, retail = retail}
    local taker = E.taker(menu, row, context)
    local result
    if taker ~= nil then
      d.last_added = E.added_row(menu, row) ~= nil and row or nil
      d.forwarded_to = nil
      R.log(menu, "row", row, "->", taker.id)
      result = table.pack(taker.run(context))
    else
      d.last_added, d.forwarded_to = nil, nil
      result = table.pack(retail(row, ...))
    end
    -- a checkbox row toggled in place (the window stays open): its state again at its position
    if d.checkbox_rows ~= nil and d.checkbox_rows[row] ~= nil and open.position_of[row] ~= row then
      E.fix_checkboxes(d)
    end
    return table.unpack(result, 1, result.n)
  end

  --- Internal: The window's focus callback with row ids; nil when there is none.
  function E.focus_sub_window(menu, position, ...)
    local d = R.menus[menu]
    local open = d and d.open
    local callback = open and _ENV[open.focus_callback]
    if type(callback) ~= "function" then
      return nil
    end
    local row = position
    if type(position) == "number" and position >= 0 then
      row = open.rows[position + 1] or -1
    end
    if E.added_row(menu, row) ~= nil then
      return nil
    end
    return callback(row, ...)
  end

  --- Internal: Wraps MENU_DEF.OpenSubWindow once.
  function E.wrap_sub_window()
    if MENU_DEF == nil or type(MENU_DEF.OpenSubWindow) ~= "function" or E.retail_open_sub_window ~= nil then
      return
    end
    --- Internal: the retail MENU_DEF.OpenSubWindow saved before the wrap.
    E.retail_open_sub_window = MENU_DEF.OpenSubWindow
    MENU_DEF.OpenSubWindow = function(callback, focus_callback, ...)
      local d = declaration_of_callback(callback, (select(E.KIND_ARGUMENT, ...)))
      if d ~= nil and has_rules(d.name) then
        local out = rebuild_sub_window(d, callback, focus_callback, table.pack(...))
        if out ~= nil then
          local our_focus = focus_callback
          if type(focus_callback) == "string" and focus_callback ~= "" then
            our_focus = R.SUBWINDOW_FOCUS_PREFIX .. d.global
          end
          return E.retail_open_sub_window(R.SUBWINDOW_CALLBACK_PREFIX .. d.global, our_focus,
            table.unpack(out, 1, out.n))
        end
      elseif d ~= nil then
        d.open = nil
      end
      return E.retail_open_sub_window(callback, focus_callback, ...)
    end
  end

  --- Internal: The declared opener: after it ran (the window is open and the retail code addressed it by position), fix that.
  function E.wrap_opener(d)
    local name = d.opener
    if type(name) ~= "string" or type(_ENV[name]) ~= "function" or d.wrappedOpener ~= nil then
      return
    end
    d.wrappedOpener = _ENV[name]
    _ENV[name] = function(...)
      d.open = nil
      local result = table.pack(d.wrappedOpener(...))
      if d.open ~= nil and d.open.callback ~= nil and has_rules(d.name) then
        E.fix_sub_window_positions(d)
      end
      return table.unpack(result, 1, result.n)
    end
    VRFW.host.record_wrapper(_ENV[name], d.wrappedOpener)
  end

  --- Internal: Global callback names of a declared sub-window menu (the window calls its callbacks by name).
  function E.install_sub_window_callbacks(d)
    d.global = d.global or (d.name:gsub("[^%w]", "_"))
    _ENV[R.SUBWINDOW_CALLBACK_PREFIX .. d.global] = function(...)
      return E.pick_sub_window(d.name, ...)
    end
    _ENV[R.SUBWINDOW_FOCUS_PREFIX .. d.global] = function(...)
      return E.focus_sub_window(d.name, ...)
    end
  end

  -- The row list local of a declared local-list menu (VRFW.host locals), or nil.
  local function local_list(d)
    local host = VRFW.host ~= nil and VRFW.host.hosts ~= nil and VRFW.host.hosts[d.stem] or nil
    local list = host ~= nil and host.L ~= nil and host.L[d.list] or nil
    if type(list) ~= "table" then
      if not d.missing_logged then
        d.missing_logged = true
        R.log(d.name, "the row list local", d.list, "of", d.stem, "is not served: its rules do not run")
      end
      return nil
    end
    return list
  end

  -- Writes `rows` into the retail list table in place (the retail code holds that table).
  local function write_rows(list, rows)
    for i = #list, #rows + 1, -1 do
      list[i] = nil
    end
    for i, row in ipairs(rows) do
      list[i] = row
    end
  end

  -- The retail rows of `list`: the rows of the menu's Add rules taken out (each setup adds them again by its rules).
  local function without_added(menu, list)
    local out = {}
    for _, row in ipairs(list) do
      if E.added_row(menu, row) == nil then
        out[#out + 1] = row
      end
    end
    return out
  end

  -- Writes the column values of the Add rules that apply into the retail per-row tables (host locals, read by row id).
  local function fill_columns(d, context)
    if d.columns == nil then
      return
    end
    for _, spec in ipairs(rules_of(d.name).add) do
      if E.applies(spec, context) then
        for key, local_name in pairs(d.columns) do
          local column = VRFW.host.local_value(d.stem, local_name)
          if type(column) == "table" then
            column[spec.row + 1] = spec[key]
          elseif not d.columns_logged then
            d.columns_logged = true
            R.log(d.name, "the column local", local_name, "of", d.stem, "is not served: added rows show no", key)
          end
        end
      end
    end
  end

  -- The row the list was asked to open on (R.focus_next): the chunk's `decided` local gets its place in `list`.
  local function take_focus(d, list)
    local name = R.FOCUS_PREFIX .. d.name
    local asked = d.decided ~= nil and VRFW.param.get_u32(name) or nil
    if asked == nil then
      return
    end
    VRFW.param.clear_u32(name)
    for position, row in ipairs(list) do
      if row == asked then
        VRFW.host.set_local(d.stem, d.decided, position - 1)
      end
    end
  end

  -- The alpha of a row that cannot be picked, and the refusal's sound: the game's.
  local LOCKED_ALPHA, SOUND_REFUSED = 0.5, VRFW.crc32("sy0003")

  --- Internal: Declares a menu whose rows are a list local of its retail chunk; answers the declaration.
  -- declaration: stem, list (the local's name in the host locals map), setup = {point, layer, instance} (where the
  -- rules are applied); hide and order rules.
  -- With columns = {<Add spec key> = <host local>} (the retail per-row tables, read by row id + 1) and
  -- decide = <function (layer, index)> (where a row is picked), Add and Handle rules too. decided = <host local> (where
  -- the chunk keeps the picked instance, to focus it when it comes back): written before an own row runs, and by
  -- R.focus_next. labels = {<text node crc>} (the row's label): an Add rule whose `enabled(context)` answers false is
  -- drawn faint and refuses the pick.
  function E.declare_local_list(menu, declaration)
    declaration.name = menu
    R.menus[menu] = declaration
    if VRFW.host == nil or declaration.attached then
      return declaration
    end
    declaration.attached = true
    local setup = declaration.setup
    VRFW.host.on(declaration.stem, setup.point, {id = "menu_engine.list_rows." .. menu .. ".rows", phase = "before",
      fn = function(layer, instance)
        if layer ~= setup.layer or (setup.instance ~= nil and instance ~= setup.instance) or not has_rules(menu) then
          return
        end
        local list = local_list(declaration)
        if list == nil then
          return
        end
        local context = {menu = menu}
        fill_columns(declaration, context)
        write_rows(list, E.apply(menu, without_added(menu, list), context))
        take_focus(declaration, list)
        if not declaration.logged then
          declaration.logged = true
          R.log(menu, "rows", table.concat(list, ","))
        end
      end})
    if declaration.labels ~= nil then
      VRFW.host.on(declaration.stem, setup.point, {id = "menu_engine.list_rows." .. menu .. ".locked", phase = "after",
        fn = function(_, layer, instance)
          local list = layer == setup.layer and has_rules(menu) and local_list(declaration) or nil
          local row = list ~= nil and list[instance + 1] or nil
          local added = row ~= nil and E.added_row(menu, row) or nil
          if added == nil or E.enabled(added, {menu = menu, row = row}) then
            return
          end
          VRFW.host.menu_command(VRFW.commands.SET_LAYER_MODEL_ALPHA, layer, instance, 0, LOCKED_ALPHA)
          for _, node in ipairs(declaration.labels) do
            VRFW.host.menu_command(1126837159 --[[CMND_SET_MENU_TEXT_ALPHA]], layer, instance, node, LOCKED_ALPHA)
          end
        end})
    end
    if declaration.decide ~= nil then
      VRFW.host.on(declaration.stem, declaration.decide, {id = "menu_engine.list_rows." .. menu .. ".decide",
        phase = "around", fn = function(next_handler, layer, index, ...)
          local list = layer == setup.layer and type(index) == "number" and has_rules(menu)
            and local_list(declaration) or nil
          local row = list ~= nil and list[index + 1] or nil
          local context = {menu = menu, row = row}
          local taker = row ~= nil and E.taker(menu, row, context) or nil
          if taker == nil then
            return next_handler(layer, index, ...)
          end
          if not E.enabled(taker, context) then
            VRFW.host.command(VRFW.commands.SND_PLAY_SE, SOUND_REFUSED)
            return
          end
          R.log(menu, "row", row, "->", taker.id)
          if declaration.decided ~= nil then
            VRFW.host.set_local(declaration.stem, declaration.decided, index)
          end
          return taker.run(context)
        end})
    end
    return declaration
  end

  --- Internal: Declares the formation's team COMANDOS window (soccer_formation_menu_inc
  --- OpenSelectTeamMemberControlSubWindowCore); 067_list_rows.lua calls it where the retail chunk has the window.
  function E.declare_team_commands()
    -- the formation's team COMANDOS window (soccer_formation_menu_inc OpenSelectTeamMemberControlSubWindowCore)
    E.declare_sub_window(R.TEAM_COMMANDS, {
      callback = "CallbackCloseCondTeamCommandSubWin",
      kind = R.WINDOW_KIND.LIST_VIEW,
      rows = 6,
      list_locator = 118161610,         -- win05_11_sub_list_locator_15
      opener = "OpenSelectTeamMemberControlSubWindowCore",
      checkbox_rows = {
        [5] = function() return funcLuaCommand(545705220) == true end,
      },
    })
  end
end
