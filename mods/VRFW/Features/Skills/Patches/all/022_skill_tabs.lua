-- lua_patch.scope: lazy
if VRFW.skill_tabs == nil then
  local ST = {
    CMD_TABS = VRFW.commands.VRFW_SKILL_TABS,
    CMD_WINDOW = VRFW.commands.VRFW_SKILL_TAB_WINDOW,
    CMD_INFO = VRFW.commands.VRFW_SKILL_TAB_INFO,
                               -- text id, text, filter, filter group, own row kind
    LIST_STATE = VRFW.commands.VRFW_ABILITY_LIST_STATE,   -- () -> rows, focused row, build of the list built last
    LIST_ITEMS = VRFW.commands.VRFW_ABILITY_LIST_ITEMS,   -- (first, count) -> the item ids of those rows
    ITEM_TO_SKILL = VRFW.commands.ITEM_TO_SKILL,          -- (item) -> the move it grants
    SKILL_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO,     -- (move, SKILL_NAME_FIELD) -> known, name text id
    SKILL_NAME_FIELD = VRFW.skill_info.NAME_FIELD,
    SKILL_CATEGORY_FIELD = VRFW.skill_info.CATEGORY_FIELD,   -- (move, SKILL_CATEGORY_FIELD) -> known, skill category
    FOCUSED = VRFW.commands.FOCUS_INDEX,             -- (layer) -> the instance that holds the control focus
    TEXT_GET = VRFW.commands.TEXT_GET,     -- CMND_TEXT_GET(text id) -> the text in the game's language
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,     -- CMND_SET_MENU_TEXT_STRING
    VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,       -- CMND_SET_LAYER_VISIBLE
    SET_SPRITE = 558735651,
    COLLISION = VRFW.commands.SET_MENU_COLLISION_HIT_ALL,     -- a layer instance's click zone on / off
    HOVER = VRFW.commands.SET_ON_CHANGE_FOCUS_MOUSE,        -- a layer instance's hover focus on / off
    TAB_ITEM = VRFW.name_ids.cmn06_20_list_tab_item,     -- cmn06_20_list_tab_item (one plate instance per tab)
    TAB_NEW = 2834115499,
    TAB_BAR = VRFW.name_ids.cmn06_01_list_tab_attach,      -- the tab bar layer (its title text)
    TAB_TEXT = VRFW.name_ids._text_list_tab01,
    DMY_ON = VRFW.name_ids.icon_list_tab_dmy01_on,
    DMY_OFF = VRFW.name_ids.icon_list_tab_dmy01_off,
    MARK = 1448280064,
    ROW_LAYER = VRFW.name_ids.team08_02_ability_list_item,   -- a move list row
    ROW_ICON_SLOT = VRFW.name_ids.icon_sp_area_dmy01,        -- the row's category icon slot
    ICON_ATLAS = VRFW.crc32(VRFW.atlases.ICON_COMMON),
    on = false,
    count = 0,                 -- tabs shown
    own = {},                  -- [plate index] = true: a tab the list view builds through an own row kind
    carded = nil,              -- "build:row" of the own tab's row the move card shows
    looks = {},
    list_icons = {},           -- [category] = the crc32 of its tab's list row icon sprite (0 = none), read once
    wrapped = false,
    logs = 0,
  }

  local logger
  --- Internal: Logs through the skill-tabs logger, at most 20 lines.
  function ST.log(...)
    if ST.logs >= 20 then
      return
    end
    --- Internal: count of log lines written by the skill tabs.
    ST.logs = ST.logs + 1
    logger = logger or VRFW.logger.new("VRFW skill_tabs")
    logger(...)
  end

  local function number_or(v, default)
    if type(v) == "number" then
      return v
    end
    return default
  end

  --- Internal: The engine's skill tabs, or nil when it has none.
  function ST.native_tabs()
    local r = table.pack(VRFW.host.try_command(ST.CMD_TABS))
    if not r[1] or type(r[2]) ~= "number" or r[2] <= 0 then
      return nil
    end
    local all = {}
    for i = 1, r[2] do
      all[#all + 1] = r[2 + i]
    end
    local ok, start, count = VRFW.host.try_command(ST.CMD_WINDOW)
    if not ok or type(start) ~= "number" or type(count) ~= "number" or count <= 0 or start + count > #all then
      start, count = 0, #all
    end
    local out = {}
    for i = start + 1, start + count do
      out[#out + 1] = all[i]
    end
    return out
  end

  --- VRFW.skill_tabs.focused_category(): the skill category of the move list tab that holds the focus, or nil (registry off, no tab focused). Call: in a handler.
  function ST.focused_category()
    local ok, tab = VRFW.host.try_menu_command(ST.FOCUSED, ST.TAB_ITEM)
    if not ok or type(tab) ~= "number" or tab < 0 then
      return nil
    end
    local cats = ST.native_tabs()
    return cats ~= nil and cats[tab + 1] or nil
  end

  --- Internal: Rebuild the screen's three tab tables in place (the functions of the script hold them as upvalues).
  function ST.apply(t, t4, t5)
    if ST.on or type(t) ~= "table" or type(t4) ~= "table" or type(t5) ~= "table" then
      return
    end
    local cats = ST.native_tabs()
    if cats == nil then
      return
    end
    local game_icon, game_filter, game_group = {}, {}, {}
    for i = 1, #t do
      game_icon[i], game_filter[i], game_group[i] = t[i], t4[i], t5[i]
    end
    local function kind_index(category)
      if category >= 100 and #t >= 5 then
        return 5
      end
      return 1
    end
    local nt, n4, n5, shown = {}, {}, {}, {}
    for _, category in ipairs(cats) do
      local r = table.pack(VRFW.host.try_command(ST.CMD_INFO, category))
      local gi = r[1] and number_or(r[2], 0) or 0
      local icon, atlas, sprite = number_or(r[3], 0), number_or(r[4], 0), number_or(r[5], 0)
      local sprite_off, text_id, text = number_or(r[6], 0), number_or(r[7], 0), r[8]
      local filter, group, own = number_or(r[9], 0), number_or(r[10], 0), number_or(r[11], 0)
      local base = (gi > 0 and gi <= #game_icon) and gi or kind_index(category)
      local icon_type = game_icon[base]
      if gi == 0 or icon ~= 0 or sprite ~= 0 or text_id ~= 0 then
        icon_type = ST.MARK + category
        ST.looks[icon_type] = {
          icon = icon ~= 0 and icon or game_icon[base], atlas = atlas, sprite = sprite,
          sprite_off = sprite_off ~= 0 and sprite_off or sprite, text_id = text_id,
          text = type(text) == "string" and text or "", category = category,
        }
      end
      nt[#nt + 1] = icon_type
      ST.own[#nt] = own == 1 or nil
      n4[#n4 + 1] = filter ~= 0 and filter or game_filter[base]
      n5[#n5 + 1] = group ~= 0 and group or game_group[base]
      shown[#shown + 1] = tostring(category)
    end
    for i = math.max(#t, #t4, #t5), 1, -1 do
      t[i], t4[i], t5[i] = nil, nil, nil
    end
    for i = 1, #nt do
      t[i], t4[i], t5[i] = nt[i], n4[i], n5[i]
    end
    ST.on, ST.count = true, #nt
    ST.log("tabs", #nt, table.concat(shown, " "))
  end

  --- Internal: Wraps the retail list-view icons for the skill tabs, once.
  function ST.wrap()
    if ST.wrapped or type(LISTVIEW) ~= "table" then
      return
    end
    --- Internal: true once LISTVIEW.SetupTabIcon is wrapped for the skill tabs.
    ST.wrapped = true
    local setup_icon = LISTVIEW.SetupTabIcon
    if type(setup_icon) == "function" then
      LISTVIEW.SetupTabIcon = function(layer, instance, icon_type, ...)
        local look = ST.looks[icon_type]
        if look == nil then
          return setup_icon(layer, instance, icon_type, ...)
        end
        local r = table.pack(setup_icon(layer, instance, look.icon, ...))
        if look.atlas ~= 0 and look.sprite ~= 0 then
          local target = layer or ST.TAB_ITEM
          VRFW.host.try_menu_command(ST.SET_SPRITE, target, look.atlas, look.sprite, ST.DMY_ON, 0, instance)
          VRFW.host.try_menu_command(ST.SET_SPRITE, target, look.atlas, look.sprite_off, ST.DMY_OFF, 0, instance)
        end
        return table.unpack(r, 1, r.n)
      end
    end
    local setup_text = LISTVIEW.SetupTabText
    if type(setup_text) == "function" then
      LISTVIEW.SetupTabText = function(icon_type, layer, ...)
        local look = ST.looks[icon_type]
        if look == nil then
          return setup_text(icon_type, layer, ...)
        end
        local name = nil
        if look.text_id ~= 0 then
          local ok, s = VRFW.host.try_command(ST.TEXT_GET, look.text_id)
          if ok and type(s) == "string" and s ~= "" then
            name = s
          end
        end
        if name == nil and look.text ~= "" then
          name = look.text
        end
        if name ~= nil then
          funcLuaMenuCommand(ST.SET_TEXT, layer or ST.TAB_BAR, ST.TAB_TEXT, name)
          return
        end
        return setup_text(look.icon, layer, ...)
      end
    end
  end

  --- Internal: Hides a spare tab instance of the skill bar; answers true when it did.
  function ST.hide_spare(layer, instance)
    if not ST.on or (layer ~= ST.TAB_ITEM and layer ~= ST.TAB_NEW) or type(instance) ~= "number"
        or instance < ST.count then
      return false
    end
    funcLuaMenuCommand(ST.VISIBLE, layer, instance, false)
    if layer == ST.TAB_ITEM then
      VRFW.host.try_menu_command(ST.COLLISION, layer, instance, false)
      VRFW.host.try_menu_command(ST.HOVER, layer, instance, false)
    end
    return true
  end

  --- Internal: The move of list row id `id`: the move its item grants, else the id itself when it names a move.
  function ST.row_move(id)
    local ids = VRFW.ids
    for _, form in ipairs({ ids.signed, ids.unsigned }) do
      local ok, move = VRFW.host.try_command(ST.ITEM_TO_SKILL, form(id))
      if ok and type(move) == "number" and move ~= 0 then
        return move
      end
    end
    for _, form in ipairs({ ids.signed, ids.unsigned }) do
      local ok, known = VRFW.host.try_command(ST.SKILL_INFO, form(id), ST.SKILL_NAME_FIELD)
      if ok and known == true then
        return form(id)
      end
    end
    return nil
  end

  --- Internal: The list view fills no move card for the rows of an own row-kind tab: the game's card is filled with
  --- the focused row's move, as the game fills it for its own tabs, once per row of each build.
  function ST.follow_own_tab()
    if not ST.on or next(ST.own) == nil or type(UpdateSkillDetailWindow) ~= "function" then
      return
    end
    -- the focused tab and row move only with input, a focus change or a list rebuild: a quiet frame asks nothing
    -- (owner log 2026-12-05: CMND_VRFW_ABILITY_LIST_STATE ~20,000 times in 10 minutes, every frame of the list)
    local news = VRFW.input_news.version()
    if news == ST.followed_news and not ST.list_changed then
      return
    end
    ST.followed_news, ST.list_changed = news, false
    local okt, tab = VRFW.host.try_menu_command(ST.FOCUSED, ST.TAB_ITEM)
    local okl, rows, focus, build = VRFW.host.try_command(ST.LIST_STATE)
    if not okt or type(tab) ~= "number" or not ST.own[tab + 1] or not okl or type(rows) ~= "number" or rows <= 0
        or type(focus) ~= "number" or focus < 0 then
      ST.carded = nil
      return
    end
    local shown = tostring(build) .. ":" .. tostring(focus)
    if shown == ST.carded then
      return
    end
    local oki, id = VRFW.host.try_command(ST.LIST_ITEMS, focus, 1)
    local move = oki and type(id) == "number" and id ~= 0 and ST.row_move(id) or nil
    if move == nil then
      return
    end
    --- Internal: "build:row" of the own tab's row whose move the card shows.
    ST.carded = shown
    UpdateSkillDetailWindow(move)
  end

  --- Internal: The crc32 of the list row icon sprite of skill category `category` (its tab's `list_icon`), 0 = none.
  function ST.list_icon(category)
    local known = ST.list_icons[category]
    if known ~= nil then
      return known
    end
    local r = table.pack(VRFW.host.try_command(ST.CMD_INFO, category))
    local sprite = r[1] and number_or(r[12], 0) or 0
    ST.list_icons[category] = sprite
    return sprite
  end

  --- Internal: Draws the list row icon of `move`'s category on row (layer, instance) when its tab declares one: the
  --- game's rows draw a category icon for categories 1-4, 6 and 8 only.
  function ST.dress_row_icon(layer, instance, move)
    if layer ~= ST.ROW_LAYER or type(move) ~= "number" or move == 0 then
      return
    end
    local ok, known, category = VRFW.host.try_command(ST.SKILL_INFO, move, ST.SKILL_CATEGORY_FIELD)
    if not ok or known ~= true or type(category) ~= "number" then
      return
    end
    local sprite = ST.list_icon(category)
    if sprite ~= 0 then
      VRFW.host.try_menu_command(ST.SET_SPRITE, layer, ST.ICON_ATLAS, sprite, ST.ROW_ICON_SLOT, 0, instance)
    end
  end

  --- Internal: Draws the declared list row icons on the move rows of menu `stem` (after the game's category icon).
  function ST.attach_row_icons(stem)
    if VRFW.host == nil then
      return
    end
    VRFW.host.on(stem, "SetupCommandActionSkillInfoCategoryIcon", {
      id = "menu_engine.skill_tab_row_icons", phase = "after",
      fn = function(r, layer, instance, move)
        local ok, err = pcall(ST.dress_row_icon, layer, instance, move)
        if not ok then
          ST.log(stem, "row icon:", err)
        end
      end,
    })
  end

  --- Internal: Installs the skill tabs on menu `stem` through VRFW.host.
  function ST.attach(stem)
    if VRFW.host == nil then
      return
    end
    local id = "menu_engine.skill_tabs"
    VRFW.host.on(stem, "@edit", {
      id = id,
      fn = function(L)
        local ok, t, t4, t5 = pcall(function() return L.t, L.t4, L.t5 end)
        if not ok then
          ST.log(stem, "tab tables not readable:", t)
          return
        end
        ST.apply(t, t4, t5)
        if ST.on then
          ST.wrap()
        end
      end,
    })
    VRFW.host.on(stem, "OnSetupLayer", {
      id = id, phase = "around",
      fn = function(nxt, layer, instance, ...)
        if ST.hide_spare(layer, instance) then
          return
        end
        return nxt(layer, instance, ...)
      end,
    })
    VRFW.host.on(stem, "OnOpenLayer", {
      id = id, phase = "after",
      fn = function(r, layer, instance)
        ST.hide_spare(layer, instance)
      end,
    })
    -- a focus change or the list's rebuild (OnSetupAllItems) can move the focused row: the next Step follows it
    for _, point in ipairs({"OnChangeFocus", "OnSetupAllItems"}) do
      if type(rawget(_ENV, point)) == "function" then
        VRFW.host.on(stem, point, {
          id = id .. "." .. point, phase = "after",
          fn = function()
            ST.list_changed = true
          end,
        })
      end
    end
    -- frame-calls: while an own row-kind tab exists, asks the focused tab and the list state only in a Step after input
    -- news, a focus change or a list rebuild (ST.follow_own_tab)
    VRFW.host.on(stem, "Step", {
      id = id, phase = "around", create = true,
      fn = function(nxt, ...)
        local ok, err = pcall(ST.follow_own_tab)
        if not ok then
          ST.log(stem, "own tab card:", err)
        end
        if nxt ~= nil then
          return nxt(...)
        end
      end,
    })
    VRFW.host.on(stem, "UpdateTabNewIcon", {
      id = id, phase = "around",
      fn = function(nxt, index, lit, ...)
        if ST.on and type(index) == "number" and index >= ST.count then
          lit = false
        end
        return nxt(index, lit, ...)
      end,
    })
    ST.attach_row_icons(stem)
  end

  --- Internal: Namespace of the skill tabs: extra tab icons and labels added to the skill list views.
  VRFW.skill_tabs = ST
end
