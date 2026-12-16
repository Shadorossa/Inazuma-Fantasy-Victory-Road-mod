-- lua_patch.scope: lazy
-- menu_engine: footer prompts, VRFW.FooterPrompts (VRFW base feature).
if VRFW.footer_prompts == nil then
  local F = {
    GUIDE = VRFW.name_ids.mainmenu01_06_base_button_guide,
    GUIDE_TEXTS = 2209673388,    -- (menu, guide, texts, glyphs, gaps, y offsets, grey, use_gaps, use_y, mirror, anchor, entry layer, keep, copy, align)
    GUIDE_KEYS = 452337289,      -- (menu, guide, commands[, copy])
    STEP = 18,                   -- the gap before an added entry (a gap, not a column: footer-prompts.md §6.3)
    MOUSE_COPY = 3,              -- the GUIDE_TEXTS / GUIDE_KEYS copy selector of the mouse row (§6.4)
    KEEP_ALIGN = 3,              -- the GUIDE_TEXTS alignment value that keeps the guide's own (§6.3)
    mouse_skips = {},            -- name -> a game entry the mouse row leaves out (mouse_skip)
    mouse_rows = {},             -- "menu:layer" -> the row a guide's click commands still wait for (send_mouse_row)
    decls = {},                  -- name -> declaration
    attached = {},
    wrapping = {},
  }
  --- Advanced: Namespace: the footer prompt helpers (hide and hold prompts) of the menu VM.
  VRFW.footer_prompts = F

  local logger
  --- Internal: Logs through the footer-prompts logger.
  function F.log(...)
    logger = logger or VRFW.logger.new("VRFW.FooterPrompts")
    logger(...)
  end

  --- Advanced: Adds a footer prompt; answers true, or false, why.
  function F.add(d)
    if type(d) ~= "table" or type(d.name) ~= "string" or type(d.menu) ~= "string" or type(d.text) ~= "number"
        or type(d.icon) ~= "number" then
      return false, "a prompt needs a name, a menu, a text and an icon"
    end
    F.decls[d.name] = d
    return true
  end

  local function shown(d)
    local w = d.when
    if w == nil then
      return true
    end
    local ok, on
    if type(w) == "function" then
      ok, on = pcall(w)
    else
      ok, on = pcall(funcLuaCommand, w)
    end
    if not ok then
      if not d.warned then
        d.warned = true
        F.log(d.name .. ": when failed: " .. tostring(on))
      end
      return false
    end
    return on == true
  end

  --- Internal: The shown entries of a menu, in order.
  function F.entries(menu)
    local list = {}
    for _, d in pairs(F.decls) do
      if d.menu == menu and shown(d) then
        list[#list + 1] = d
      end
    end
    table.sort(list, function(a, b)
      local oa, ob = a.order or 0, b.order or 0
      if oa ~= ob then
        return oa < ob
      end
      return a.name < b.name
    end)
    return list
  end

  --- Advanced: The glyph id (`icon`) of the first prompt of `menu` declared with role `role` that is shown now, or nil: a screen draws the key of a prompt another mod declares without naming that mod.
  function F.shown_role(menu, role)
    for _, d in ipairs(F.entries(menu)) do
      if d.role == role then
        return d.icon
      end
    end
    return nil
  end

  local function push(texts, glyphs, offs, s1, s2, cmds, d)
    texts[#texts + 1] = d.text
    glyphs[#glyphs + 1] = d.icon
    if type(offs) == "table" then
      -- the same small gap before every entry but a row's first (its distance from the anchor): gaps add up
      offs[#offs + 1] = #offs > 0 and F.STEP or 0
    end
    if type(s1) == "table" then
      s1[#s1 + 1] = 0
    end
    if type(s2) == "table" then
      s2[#s2 + 1] = 0
    end
    if type(cmds) == "table" then
      cmds[#cmds + 1] = d.command or 0
    end
  end

  -- the position of the script's entry a declaration replaces (its Replaces glyph), nil = none / not there
  local function replaced_position(glyphs, d)
    if type(d.replaces) ~= "number" then
      return nil
    end
    for i = 1, #glyphs do
      if glyphs[i] == d.replaces then
        return i
      end
    end
    return nil
  end

  -- whether the guide's texts hold text id `id`
  local function holds(texts, id)
    for i = 1, #texts do
      if texts[i] == id then
        return true
      end
    end
    return false
  end

  -- the entries of `list` this guide takes: a declaration with `only_with` goes only into a guide that holds that text
  local function for_guide(list, texts)
    local out = {}
    for _, d in ipairs(list) do
      if d.only_with == nil or holds(texts, d.only_with) then
        out[#out + 1] = d
      end
    end
    return out
  end

  -- adds the shown entries to the text tables (in place): a Replaces entry over the script's entry, the others appended.
  local function add_entries(list, texts, glyphs, offs, s1, s2, cmds)
    local replaced, appended = {}, {}
    for _, d in ipairs(for_guide(list, texts)) do
      local at = replaced_position(glyphs, d)
      if at ~= nil and replaced[at] == nil then
        texts[at], glyphs[at] = d.text, d.icon
        replaced[at] = d
        if type(cmds) == "table" then
          cmds[at] = d.command or cmds[at]
        end
      else
        push(texts, glyphs, offs, s1, s2, cmds, d)
        appended[#appended + 1] = d
      end
    end
    return replaced, appended
  end

  --- Advanced: Adds the shown entries of a menu to the guide tables (in place); returns how many.
  function F.apply(menu, texts, glyphs, offs, s1, s2, cmds)
    if type(texts) ~= "table" or type(glyphs) ~= "table" then
      return 0
    end
    local replaced, appended = add_entries(F.entries(menu), texts, glyphs, offs, s1, s2, cmds)
    local count = #appended
    for _ in pairs(replaced) do
      count = count + 1
    end
    return count
  end

  local function copy(t)
    local r = {}
    for i = 1, #t do
      r[i] = t[i]
    end
    return r
  end

  --- Advanced: Replaces the footer of `menu` with `entries`; answers how many it wrote.
  function F.set(stem, menu, entries, options)
    local o = type(options) == "table" and options or { guide = options }
    local texts, glyphs, offs, s1, s2, cmds = {}, {}, {}, {}, {}, {}
    for _, d in ipairs(type(entries) == "table" and entries or {}) do
      push(texts, glyphs, offs, s1, s2, cmds, d)
      if type(d.offset) == "number" then
        offs[#offs] = d.offset
      end
    end
    if o.declared ~= false and (F.wrapping[stem] or 0) == 0 then   -- inside an Attach wrap the wrap adds them
      F.apply(stem, texts, glyphs, offs, s1, s2, cmds)
    end
    local layer = o.guide or F.GUIDE
    local call = o.call or funcLuaMenuCommand
    pcall(call, F.GUIDE_TEXTS, menu, layer, texts, glyphs, offs, s1, s2)
    pcall(call, F.GUIDE_KEYS, menu, layer, cmds)
    -- entries with `mouse = false` (a thing the player clicks on screen) are left out of the mouse row (§6.5)
    local mouse, dropped = { {}, {}, {}, {}, {}, {} }, false
    for i = 1, #texts do
      local d = type(entries) == "table" and entries[i] or nil
      if type(d) == "table" and d.mouse == false then
        dropped = true
      else
        for k, list in ipairs({ texts, glyphs, offs, s1, s2, cmds }) do
          mouse[k][#mouse[k] + 1] = list[i]
        end
      end
    end
    if dropped then
      if #mouse[3] > 0 then
        mouse[3][1] = offs[1]
      end
      pcall(call, F.GUIDE_TEXTS, menu, layer, mouse[1], mouse[2], mouse[3], mouse[4], mouse[5], true, false, false, 0,
        0, false, F.MOUSE_COPY, F.KEEP_ALIGN)
      pcall(call, F.GUIDE_KEYS, menu, layer, mouse[6], F.MOUSE_COPY)
    end
    return #texts
  end

  --- Internal: hide declarations by name.
  F.hides = {}                   -- name -> hide declaration
  --- Internal: places of the footer hidden by the hide declarations.
  F.hidden_places = {}
  --- Internal: a guide's columns held until its input commands are known ("menu:layer" -> {send, args}), for the hide declarations by input (`keys`).
  F.held_columns = {}

  local function hide_place(d, texts, glyphs)
    local list = type(d.text) == "number" and texts or glyphs
    local id = type(d.text) == "number" and d.text or d.icon
    if type(list) ~= "table" then
      return nil
    end
    for i = 1, #list do
      if list[i] == id then
        return i
      end
    end
    return nil
  end

  local function without_place(list, place)
    local out = {}
    for i = 1, #list do
      if i ~= place then
        out[#out + 1] = list[i]
      end
    end
    return out
  end

  -- the input commands (set) the shown hide declarations by input remove from guide layer `layer`, or nil when none does
  local function hidden_keys(layer)
    local keys = nil
    for _, d in pairs(F.hides) do
      if type(d.keys) == "table" and (d.layer == nil or d.layer == layer) and shown(d) then
        keys = keys or {}
        for _, k in ipairs(d.keys) do
          keys[k] = true
        end
      end
    end
    return keys
  end

  -- list without the places `drop` marks (a value that is no list stays as it is)
  local function without_marked(list, drop)
    if type(list) ~= "table" then
      return list
    end
    local out = {}
    for i, v in ipairs(list) do
      if not drop[i] then
        out[#out + 1] = v
      end
    end
    return out
  end

  local function hide_texts(nxt, ...)
    local args = table.pack(...)
    local layer = args[3]
    local places = {}
    if type(args[4]) == "table" then
      local names = {}
      for name in pairs(F.hides) do
        names[#names + 1] = name
      end
      table.sort(names)
      for _, name in ipairs(names) do
        local d = F.hides[name]
        if (d.layer == nil or d.layer == layer) and shown(d) then
          local place = hide_place(d, args[4], args[5])
          if place ~= nil then
            local size = #args[4]
            for k = 4, args.n do
              if type(args[k]) == "table" and #args[k] == size then
                args[k] = without_place(args[k], place)
              end
            end
            places[#places + 1] = place
          end
        end
      end
    end
    local key = tostring(args[2]) .. ":" .. tostring(layer)
    F.hidden_places[key] = #places > 0 and places or nil
    -- a hide by input: the columns wait for the guide's input commands, which tell which column each input is
    if type(args[4]) == "table" and hidden_keys(layer) ~= nil then
      F.held_columns[key] = {send = nxt, args = args}
      return nil
    end
    return nxt(table.unpack(args, 1, args.n))
  end

  -- the held columns of guide `key` sent without the columns whose input `drop_keys` holds; answers the input list left
  local function send_held(key, inputs, drop_keys)
    local held = F.held_columns[key]
    F.held_columns[key] = nil
    local drop = {}
    for i, c in ipairs(inputs) do
      drop[i] = drop_keys[c] == true
    end
    for k = 4, held.args.n do
      held.args[k] = without_marked(held.args[k], drop)
    end
    held.send(table.unpack(held.args, 1, held.args.n))
    return without_marked(inputs, drop)
  end

  local function hide_keys(nxt, ...)
    local args = table.pack(...)
    local key = tostring(args[2]) .. ":" .. tostring(args[3])
    if F.held_columns[key] ~= nil then
      local inputs = args[4]
      if type(inputs) ~= "table" then
        inputs = {}
      end
      local places = F.hidden_places[key]
      F.hidden_places[key] = nil
      for _, place in ipairs(places or {}) do
        inputs = without_place(inputs, place)
      end
      args[4] = send_held(key, inputs, hidden_keys(args[3]) or {})
      return nxt(table.unpack(args, 1, args.n))
    end
    local places = F.hidden_places[key]
    if places ~= nil and type(args[4]) == "table" then
      F.hidden_places[key] = nil
      for _, place in ipairs(places) do
        args[4] = without_place(args[4], place)
      end
      return nxt(table.unpack(args, 1, args.n))
    end
    return nxt(...)
  end

  --- Advanced: Sends unchanged the guide columns a hide by input still holds (their input commands never came); call it after the guide function that set them.
  function F.flush_held()
    for key, held in pairs(F.held_columns) do
      F.held_columns[key] = nil
      held.send(table.unpack(held.args, 1, held.args.n))
    end
  end

  --- Advanced: Leaves a game entry of `menu`'s guide (by its glyph `icon`) out of the mouse row, for a thing the player
  --- clicks on the screen itself (a grid's tiles take a click as Accept); answers true, or false, why.
  function F.mouse_skip(d)
    if type(d) ~= "table" or type(d.name) ~= "string" or type(d.menu) ~= "string" or type(d.icon) ~= "number" then
      return false, "a mouse skip needs a name, a menu and an icon"
    end
    F.mouse_skips[d.name] = d
    return true
  end

  -- The places of a guide's final row the mouse row leaves out: a game entry `mouse_skip` names, an added or replacing
  -- declaration with `mouse = false`. Nil when it keeps every place.
  local function mouse_drops(stem, glyphs, replaced, appended, first_added)
    local drop, any = {}, false
    for _, d in pairs(F.mouse_skips) do
      if d.menu == stem and shown(d) then
        for i = 1, first_added - 1 do
          if glyphs[i] == d.icon and replaced[i] == nil then
            drop[i], any = true, true
          end
        end
      end
    end
    for at, d in pairs(replaced) do
      if d.mouse == false then
        drop[at], any = true, true
      end
    end
    for k, d in ipairs(appended) do
      if d.mouse == false then
        drop[first_added + k - 1], any = true, true
      end
    end
    return any and drop or nil
  end

  -- Writes the mouse row of a guide (copy MOUSE_COPY) once its click commands `keys` are known: the full row minus the
  -- places `row.drop` marks (footer-prompts.md §6.5: size a row for mouse mode). `send` is the command call to use.
  local function send_mouse_row(send, menu, layer, row, keys)
    local a, drop = row.args, row.drop
    send(F.GUIDE_TEXTS, menu, layer, without_marked(a[3], drop), without_marked(a[4], drop), without_marked(a[5], drop),
      without_marked(a[6], drop), without_marked(a[7], drop), a[8] ~= false, a[9] == true, a[10] == true, 0, 0, false,
      F.MOUSE_COPY, a[15] or F.KEEP_ALIGN)
    send(F.GUIDE_KEYS, menu, layer, without_marked(keys, drop), F.MOUSE_COPY)
  end

  --- Advanced: Hides a retail footer prompt (by its text, its icon or its input commands `keys`); answers true, or false, why.
  function F.hide(d)
    if type(d) ~= "table" or type(d.name) ~= "string"
        or (type(d.text) ~= "number" and type(d.icon) ~= "number" and type(d.keys) ~= "table") then
      return false, "a name and a text, an icon or keys expected"
    end
    F.hides[d.name] = d
    if not F.hide_hooked and VRFW.host ~= nil and VRFW.host.hook_command ~= nil then
      F.hide_hooked = true
      VRFW.host.hook_command(F.GUIDE_TEXTS, hide_texts, "VRFW.FooterPrompts.Hide", { menu = true })
      VRFW.host.hook_command(F.GUIDE_KEYS, hide_keys, "VRFW.FooterPrompts.HideKeys", { menu = true })
    end
    return true
  end

  -- a copy of the guide's click commands `keys` with the commands of the entries `add_entries` placed
  local function with_commands(keys, replaced, appended)
    local out = copy(keys)
    for at, x in pairs(replaced) do
      out[at] = x.command or out[at]
    end
    for _, x in ipairs(appended) do
      out[#out + 1] = x.command or 0
    end
    return out
  end

  -- whether any prompt or mouse skip is declared for `menu` (its `when` not asked)
  local function declares(menu)
    for _, list in ipairs({F.decls, F.mouse_skips}) do
      for _, d in pairs(list) do
        if d.menu == menu then
          return true
        end
      end
    end
    return false
  end

  -- the guide call of a script with the entries added: runs nxt(...) with the two guide commands rewritten; the
  -- entries' `when` is asked when the guide is written, so state the other around handlers of the same function set
  -- before it counts whatever their order
  local function call_with_entries(stem, layers, nxt, ...)
    if not declares(stem) or type(funcLuaMenuCommand) ~= "function" then
      return nxt(...)
    end
    F.wrapping[stem] = (F.wrapping[stem] or 0) + 1
    local replaced, appended = {}, {}
    local function rewrite(orig)
      return function(cmd, ...)
        local args = table.pack(...)
        local lay, a, b = args[2], args[3], args[4]
        if layers[lay] and cmd == F.GUIDE_TEXTS and type(a) == "table" and type(b) == "table" then
          for i = 3, 7 do
            if type(args[i]) == "table" then
              args[i] = copy(args[i])
            end
          end
          local first_added = #args[3] + 1
          replaced, appended = add_entries(F.entries(stem), args[3], args[4], args[5], args[6], args[7], nil)
          -- a call that names its own copy (arg 14) is left as it is
          local drop = (args[14] == nil or args[14] == 0) and mouse_drops(stem, args[4], replaced, appended, first_added) or nil
          F.mouse_rows[tostring(args[1]) .. ":" .. tostring(lay)] = drop and {args = args, drop = drop} or nil
          return orig(cmd, table.unpack(args, 1, args.n))
        elseif layers[lay] and cmd == F.GUIDE_KEYS and type(a) == "table" then
          local keys = with_commands(a, replaced, appended)
          local r = table.pack(VRFW.host.call_with_arg(orig, 4, keys, cmd, ...))
          local at = tostring(args[1]) .. ":" .. tostring(lay)
          local row = F.mouse_rows[at]
          F.mouse_rows[at] = nil
          if row ~= nil and args[4] == nil then   -- a call that names no copy wrote all three: the mouse row follows
            send_mouse_row(orig, args[1], lay, row, keys)
          end
          return table.unpack(r, 1, r.n)
        end
        return orig(cmd, ...)
      end
    end
    local r = table.pack(pcall(VRFW.host.with_function, "funcLuaMenuCommand", rewrite, nxt, ...))
    F.wrapping[stem] = F.wrapping[stem] - 1
    if not r[1] then
      error(r[2], 0)
    end
    return table.unpack(r, 2, r.n)
  end

  --- Advanced: Adds the shown entries to footer function `fn` of `stem`; answers true, or false, why.
  function F.attach(stem, fn, guide)
    local key = stem .. "/" .. fn
    if F.attached[key] then
      return false, "already attached"
    end
    local layer = {}
    for _, g in ipairs(type(guide) == "table" and guide or { guide or F.GUIDE }) do
      layer[g] = true
    end
    local host = VRFW.host ~= nil and type(VRFW.host.hosts) == "table" and VRFW.host.hosts[stem] ~= nil
    if host and VRFW.host.on ~= nil then
      F.attached[key] = true
      VRFW.host.on(stem, fn, {id = "VRFW.FooterPrompts", phase = "around", fn = function(nxt, ...)
        return call_with_entries(stem, layer, nxt, ...)
      end})
      return true
    end
    local current = rawget(_ENV, fn)
    if type(current) ~= "function" then
      return false, "no such function in this menu"
    end
    F.attached[key] = true
    _ENV[fn] = function(...)
      return call_with_entries(stem, layer, current, ...)
    end
    VRFW.host.record_wrapper(_ENV[fn], current)
    return true
  end

  --- Internal: the entries `attach_guide` placed in a guide, by "menu:layer", until that guide's click commands are set.
  F.guide_added = {}

  --- Advanced: Adds the shown entries of `stem` to every guide its script sets on layer `guide` (one id or a list,
  --- default F.GUIDE), wherever the script sets it (a guide set inline in a coroutine, not in one guide function);
  --- answers true, or false, why. A call inside an `attach`ed function is left to `attach`.
  function F.attach_guide(stem, guide)
    local key = stem .. "/guide"
    if F.attached[key] then
      return false, "already attached"
    end
    if VRFW.host == nil or VRFW.host.hook_command == nil then
      return false, "no command hooks in this menu"
    end
    local layers = {}
    for _, g in ipairs(type(guide) == "table" and guide or { guide or F.GUIDE }) do
      layers[g] = true
    end
    F.attached[key] = true
    local owner = "VRFW.FooterPrompts.Guide." .. stem
    VRFW.host.hook_command(F.GUIDE_TEXTS, function(nxt, cmd, menu, lay, texts, glyphs, offs, s1, s2, ...)
      if not layers[lay] or (F.wrapping[stem] or 0) > 0 or type(texts) ~= "table" or type(glyphs) ~= "table" then
        return nxt(cmd, menu, lay, texts, glyphs, offs, s1, s2, ...)
      end
      texts, glyphs = copy(texts), copy(glyphs)
      offs = type(offs) == "table" and copy(offs) or offs
      s1 = type(s1) == "table" and copy(s1) or s1
      s2 = type(s2) == "table" and copy(s2) or s2
      local replaced, appended = add_entries(F.entries(stem), texts, glyphs, offs, s1, s2, nil)
      F.guide_added[tostring(menu) .. ":" .. tostring(lay)] = { replaced = replaced, appended = appended }
      return nxt(cmd, menu, lay, texts, glyphs, offs, s1, s2, ...)
    end, owner, { menu = true })
    VRFW.host.hook_command(F.GUIDE_KEYS, function(nxt, cmd, menu, lay, keys, ...)
      local at = tostring(menu) .. ":" .. tostring(lay)
      local added = F.guide_added[at]
      if added == nil or type(keys) ~= "table" then
        return nxt(cmd, menu, lay, keys, ...)
      end
      F.guide_added[at] = nil
      return nxt(cmd, menu, lay, with_commands(keys, added.replaced, added.appended), ...)
    end, owner, { menu = true })
    return true
  end

  -- Internal: Hold prompts: a guide entry whose key acts when held.
  F.HOLD = {
    SECONDS = 2,
    SHOW_AFTER = 0.1,
    KEY_GRACE = 30,                -- frames without a Pressed repeat = released
    GUIDE_BUTTON = VRFW.name_ids.mainmenu01_07_button_guide,        -- mainmenu01_07_button_guide: one instance per guide entry
    GLYPH_NODE = VRFW.name_ids._text_btn01,        -- its _text_btn01 (50 x 50, top-left)
    RING_TEXT = VRFW.name_ids._text_btn01,         -- the ring's _text_btn01
    RING_RATE = 1996459178,        -- the ring's rate bar (0 empty .. 1 full)
    RING_SCALE = 50 / 68,          -- the ring's glyph box is 68 px, the guide's 50 px
    RING_DX = 25, RING_DY = -25,   -- glyph top-left -> centre (layout units, y up)
    PRIORITY = 700,
  }
  --- Internal: hold prompt declarations by name.
  F.holds = {}

  --- Internal: Declares a hold prompt; answers true, or false, why.
  function F.add_hold(d)
    if type(d) ~= "table" or type(d.name) ~= "string" or type(d.ring) ~= "number" or type(d.icon) ~= "number" then
      return false, "a hold needs a name, a ring and an icon"
    end
    F.holds[d.name] = d
    return true
  end

  local function glyph_position(menu, entry)
    local ok, x, y
    if menu == nil then
      ok, x, y = pcall(funcLuaMenuCommand, VRFW.commands.GET_MESH_GLOBAL_POSITION, F.HOLD.GUIDE_BUTTON, entry,
        F.HOLD.GLYPH_NODE)
    else
      ok, x, y = pcall(funcLuaMenuCommand, VRFW.commands.GET_MESH_GLOBAL_POSITION, F.HOLD.GUIDE_BUTTON, entry, F.HOLD.GLYPH_NODE, menu)
    end
    -- (0, 0) is what a missing node answers
    if ok and type(x) == "number" and type(y) == "number" and (x ~= 0 or y ~= 0) then
      return x, y
    end
    return nil
  end

  -- the ring's centre over the entry's glyph (the guide's menus first, then no menu); nil = not found
  local function ring_position(d)
    local entry = d.entry or 0
    if type(d.menus) == "function" then
      local ok, menus = pcall(d.menus)
      if ok and type(menus) == "table" then
        for _, m in ipairs(menus) do
          if type(m) == "number" and m ~= 0 then
            local x, y = glyph_position(m, entry)
            if x ~= nil then
              return x + F.HOLD.RING_DX, y + F.HOLD.RING_DY
            end
          end
        end
      end
    end
    local x, y = glyph_position(nil, entry)
    if x ~= nil then
      return x + F.HOLD.RING_DX, y + F.HOLD.RING_DY
    end
    return nil
  end

  --- Internal: One frame of the hold: the ring at `progress` over the entry's glyph; false = unknown hold / no ring layer.
  function F.hold_progress(name, progress)
    local d = F.holds[name]
    if d == nil then
      return false
    end
    local L = d.ring
    if funcLuaMenuCommand(VRFW.commands.IS_EXIST_LAYER, L) ~= true then
      return false
    end
    if funcLuaMenuCommand(VRFW.commands.IS_OPEN_LAYER, L, 0) ~= true then
      funcLuaMenuCommand(VRFW.commands.OPEN_LAYER, L, 0)
      d.ready, d.glyph_set = false, false
      return true
    end
    if funcLuaMenuCommand(VRFW.commands.IS_LOADING_LAYER, L) == true then
      return true
    end
    if not d.ready then
      d.ready = true
      funcLuaMenuCommand(VRFW.commands.SET_DRAW_PRIORITY, L, 0, F.HOLD.PRIORITY, true)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_SCALE, L, F.HOLD.RING_SCALE, F.HOLD.RING_SCALE, 1, 0)
      funcLuaMenuCommand(VRFW.commands.GROUP_RESET, L, F.HOLD.RING_RATE, 0, 0)
    end
    if not d.glyph_set then
      -- read at every hold, so the glyph follows the device in use
      d.glyph_set = true
      local ok, glyph = pcall(funcLuaCommand, VRFW.commands.TEXT_GET, d.icon)
      funcLuaMenuCommand(VRFW.commands.SET_MENU_TEXT_STRING, L, F.HOLD.RING_TEXT,
        (ok and type(glyph) == "string") and glyph or "", 0)
    end
    local x, y = ring_position(d)
    if x == nil then
      if not d.warned then
        d.warned = true
        F.log(d.name .. ": the guide glyph of entry " .. tostring(d.entry or 0) .. " was not found; ring hidden")
      end
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L, 0, false)
      return true
    end
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_LOCAL_POS, L, x, y, 0, 0)
    funcLuaMenuCommand(VRFW.commands.GROUP_RATE, L, F.HOLD.RING_RATE, 0, math.max(0, math.min(1, progress)), 0)
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L, 0, true)
    return true
  end

  --- Internal: Hides the ring of hold `name`.
  function F.hold_hide(name)
    local d = F.holds[name]
    if d == nil then
      return
    end
    d.glyph_set = false
    local L = d.ring
    if funcLuaMenuCommand(VRFW.commands.IS_EXIST_LAYER, L) == true and funcLuaMenuCommand(VRFW.commands.IS_OPEN_LAYER, L, 0) == true then
      funcLuaMenuCommand(VRFW.commands.GROUP_RATE, L, F.HOLD.RING_RATE, 0, 0, 0)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, L, 0, false)
    end
  end

  --- Internal: Waits for hold `name` to finish or be released; answers its result, nil for an unknown hold.
  function F.wait_hold(name)
    local d = F.holds[name]
    if d == nil then
      return nil
    end
    local H = F.HOLD
    local seconds = (type(d.seconds) == "number" and d.seconds > 0) and d.seconds or H.SECONDS
    local frames, last_press, timer_seen, result = 0, 0, false, nil
    d.glyph_set = false
    while true do
      local timer = nil
      if type(d.held_seconds) == "function" then
        local ok, s = pcall(d.held_seconds)
        if ok and type(s) == "number" then
          timer = s
        end
      end
      if timer ~= nil and timer > 0 then
        timer_seen = true
      end
      if type(d.pressed) == "function" then
        local ok, on = pcall(d.pressed)
        if ok and on == true then
          last_press = frames
        end
      end
      local held, time
      if timer_seen then
        held, time = timer ~= nil and timer > 0, timer or 0
      else
        held, time = frames - last_press <= H.KEY_GRACE, frames / 60
      end
      if result == nil then
        if not held then
          result = "tap"
          break
        end
        if time >= seconds then
          result = "held"
          pcall(F.hold_hide, name)
          if type(d.on_held) == "function" then
            pcall(d.on_held)
          end
        elseif time >= H.SHOW_AFTER then
          pcall(F.hold_progress, name, time / seconds)
        end
      elseif not held then
        break
      end
      coroutine.yield()
      frames = frames + 1
    end
    pcall(F.hold_hide, name)
    return result
  end
end
