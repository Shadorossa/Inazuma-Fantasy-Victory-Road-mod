-- The match reward page in four lists (Features/ResultLists; docs/framework/result-lists.md): «Objetos» and
-- «Espíritus» (the game's lists) over «Supertécnicas» and «Divisas» (copies of «Objetos», Menus/result_lists.toml),
-- one row of 5 each. This file drives them as the game drives «Objetos»: the headers, the reveal, the focused item's
-- cursor, name pop and panel, the d-pad between the four lists (left / right walk a row and step to the list beside,
-- up / down step to the list above or below), the page counter of a list of more than one page (L1 / R1, the list's
-- own line move), and the panel's category line (owner variant C, Menus/item_detail.toml).
if VRFW.host ~= nil then
  local STEM = "soccer_result_menu_item"
  local N, C = VRFW.name_ids, VRFW.commands
  local M, G = VRFW.host.menu_command, VRFW.host.command
  local PREFIX = "victoryroaddeluxe_result_"

  -- retail menu commands without a CMND_ name (the game's soccer_result_menu_item script)
  local FOCUSED_ENTRY = 867557157     -- (list) -> the focused entry
  local ENTRY_ITEM = 4094477899       -- (list, entry) -> the entry's item
  local LIST_SHOWN = 278672210        -- (list, count): how many entries the list shows (the reveal)
  local ENTRY_CELL = 3497892782       -- (list, entry) -> the entry's cell instance
  local NAME_POP_REFRESH = 588955388  -- (name pop, instance, false): redraws the name pop
  local CURSOR_TRACE, NAME_POP_TRACE = 4078507330, 3123740017   -- the cell's two cursor locators (cursor, name pop)
  local OPEN_ANIME_GROUP = VRFW.name_ids.pack -- the anime group of the cell's «Open»

  -- the own atlases (Images/result_lists.toml): the lettered headers, a file for each language; the icons, one for all
  local ATLAS_PATH = "#/menu/00_soccer/soccer22/victoryroaddeluxe_result_lists/<LG>/victoryroaddeluxe_result_lists.g4tx"
  local ATLAS = N[ATLAS_PATH]
  local ICON_ATLAS_PATH = "#/menu/00_soccer/soccer22/victoryroaddeluxe_result_lists/victoryroaddeluxe_result_icons.g4tx"
  local ICON_ATLAS = N[ICON_ATLAS_PATH]
  local HEADER_SLOT, ICON_SLOT = N.gtxt_token01, N.icon_token01
  local DETAIL = N.team00_21_item_detail
  local TEXT_DETAIL, BALLOON_USAGE, BALLOON_FLAVOUR = N._text_detail01, N.flavor_balloon02, N.flavor_balloon01
  local CATEGORY_NODE = N._text_cate01
  local POP_TEXT, POP_RARITY, POP_OFFSET, POP_BASE = N._text_name01, N._gtxt_rarity01_dmy01, N._pos_item_base_offset01, N._pos_base02
  local PAGE = N[PREFIX .. "page"]
  local PAGE_TEXT, PAGE_KEY = N._text_guide01, N._text_btn01
  local BUTTON_GUIDE = N.cmn03_01_result_button_guide
  local ITEM_BASE = N.soccer22_15_result_item_base
  local FOCUS_SOUND = N.sy0005
  local PAGE_TEXT_ID, CATEGORY_TEXT_PREFIX = "VictoryRoadDeluxe.ResultPage", "VictoryRoadDeluxe.ResultCategory"
  local LINE = 5                      -- entries per line of the lists (mLineNum): one line is one page
  local REVEAL_STEP = 0.25            -- seconds between two revealed entries (the game's reveal)
  local NAME_POP_SHIFT = 3            -- an edge cell's name pop moves by its text width / this (the game's rule)
  local BALLOON_TYPES = { 1, 2 }      -- the item text balloons (DETAIL_WINDOW: flavour, usage)

  -- The four lists in grid order (left column, right column; top row, bottom row).
  local function retail(key, list, cell, count)
    return { key = key, list = N[list], cell = N[cell], header = N[PREFIX .. "gtxt_" .. key], retail = true, count = count }
  end
  local function own(key, plural)
    return {
      key = plural, list = N[PREFIX .. key .. "_list"], cell = N[PREFIX .. key], add_info = N[PREFIX .. key .. "_add_info"],
      effect = N[PREFIX .. "get_" .. key .. "_effect"], pop = N[PREFIX .. key .. "_name_pop"], cursor = N[PREFIX .. key .. "_cursor"],
      header = N[PREFIX .. "gtxt_" .. plural], icon = N[PREFIX .. "icon_" .. plural],
    }
  end
  local LISTS = {
    retail("items", "soccer22_16_result_token_list", "soccer22_17_result_token", function(L) return L.n3 end),
    retail("spirits", "soccer22_16_result_spirit_list", "soccer22_17_result_spirit", function(L) return L.n4 end),
    own("technique", "techniques"),
    own("currency", "currencies"),
  }
  local TOKEN = LISTS[1]
  local by_list, by_cell, by_layer = {}, {}, {}
  for i, def in ipairs(LISTS) do
    def.index, def.column, def.row = i, (i - 1) % 2, math.floor((i - 1) / 2)
    by_list[def.list], by_cell[def.cell] = def, def
    if not def.retail then
      by_layer[def.pop], by_layer[def.cursor] = def, def
    end
  end
  local DIRECTIONS = { [N[PREFIX .. "left"]] = "left", [N[PREFIX .. "right"]] = "right", [N[PREFIX .. "up"]] = "up", [N[PREFIX .. "down"]] = "down" }

  local active = TOKEN        -- the list that holds the control focus
  local filling = nil         -- the own list whose cell the game is filling (UpdateItem)
  local pending_pop = nil     -- the own name pop to show on the next frame (as the game shows its own)
  local pending_focus = nil   -- the own list given the focus this frame: the engine answers it as focused from the next one

  local function locals()
    return VRFW.host.locals(STEM)
  end

  local function count(def)
    local n
    if def.retail then
      local L = locals()
      n = L ~= nil and def.count(L) or 0
    else
      n = G(C.VRFW_RESULT_LIST_COUNT, def.list)
    end
    return math.max(0, math.floor(tonumber(n) or 0))
  end

  local function focused(def)
    return math.max(0, math.floor(tonumber(M(FOCUSED_ENTRY, def.list)) or 0))
  end

  local function at(row, column)
    return LISTS[row * 2 + column + 1]
  end

  -- The page counter of a list: «<L1> page/pages <R1>» on its header row while it holds more than one page.
  local function update_page(def)
    local pages = math.ceil(count(def) / LINE)
    local instance = def.index - 1
    if pages <= 1 then
      M(C.SET_LAYER_VISIBLE, PAGE, instance, false)
      return
    end
    local text = VRFW.text_fold.fill_template(VRFW.host.text(PAGE_TEXT_ID), math.floor(focused(def) / LINE) + 1, pages)
    M(C.SET_MENU_TEXT_STRING, PAGE, PAGE_KEY, "", instance)
    M(C.SET_MENU_TEXT_STRING, PAGE, PAGE_TEXT, text, instance)
    M(C.UPDATE_TEXT_PLATE, PAGE, instance, PAGE_TEXT)
    M(C.SET_LAYER_VISIBLE, PAGE, instance, true)
  end

  -- The item's category for the panel's grey zone: this mod's text of the category, else the game's category name.
  local function category_text(item)
    local category = tonumber(G(C.GET_ITEM_PARAM, item, 2))
    if category == nil then
      return ""
    end
    local text = VRFW.host.text(CATEGORY_TEXT_PREFIX .. math.floor(category))
    if text ~= "" then
      return text
    end
    if type(MENU_DEF) == "table" and type(MENU_DEF.GetItemCategoryTextAndTexture) == "function" then
      local text_id = MENU_DEF.GetItemCategoryTextAndTexture(category)
      -- the game's helper answers the bond items' tab for a category it does not name
      if text_id ~= nil and text_id ~= TEXT_ID_TAB_KIZUNA_ITEM then
        return G(C.TEXT_GET, text_id) or ""
      end
    end
    return ""
  end

  local function show_category(item)
    M(C.SET_MENU_TEXT_STRING, DETAIL, CATEGORY_NODE, item ~= nil and category_text(item) or "")
  end

  -- The grey zone always shows a description: the shown balloon kind when the item has it, else the other one.
  local function pick_balloon(item)
    local now = DETAIL_WINDOW.GetNowBalloonType()
    if CheckItemBalloonInSoccerResult(now, item) == true then
      return
    end
    for _, kind in ipairs(BALLOON_TYPES) do
      if kind ~= now and CheckItemBalloonInSoccerResult(kind, item) == true then
        DETAIL_WINDOW.SetNowBalloonType(kind)
        return
      end
    end
  end

  -- An own list's name pop over its focused cell (the game's «Objetos» name pop rule).
  local function name_pop(def, item, entry)
    local name = G(C.GET_ITEM_PARAM, item, 0) or ""
    M(C.SET_MESH_VISIBLE, def.pop, POP_RARITY, false)
    M(C.SET_MENU_TEXT_STRING, def.pop, POP_TEXT, name)
    M(C.UPDATE_TEXT_PLATE, def.pop, 0, POP_TEXT)
    local shift, column = 0, entry % LINE
    if (def.column == 0 and column == 0) or (def.column == 1 and column == LINE - 1) then
      local width = VRFW.text_fold.measure(def.pop, 0, POP_TEXT, name) or 0
      shift = (def.column == 0 and 1 or -1) * width / NAME_POP_SHIFT
    end
    M(C.NODE_POSITION, def.pop, 0, POP_OFFSET, 0, shift)
    M(NAME_POP_REFRESH, def.pop, 0, false)
    M(C.SET_LAYER_VISIBLE, def.pop, 0, false)
    pending_pop = def.pop
  end

  -- The focused entry of an own list: its cursor, name pop and the item panel (the game's UpdateFocusItemInfo).
  local function show_focus(def, entry, item)
    if M(C.IS_CTRL_FOCUS_ACTIVE, def.list) == false then
      return false
    end
    item = item or M(ENTRY_ITEM, def.list, entry)
    if item == nil or item == 0 then
      return false
    end
    InvisibleInfoLayerAll()
    M(C.SET_LAYER_VISIBLE, DETAIL, 0, true)
    M(C.SET_LAYER_VISIBLE, def.cursor, 0, true)
    local cells = M(C.GET_CREATE_LAYER_NUM, def.cell)
    M(C.SET_CURSOR_LOCATOR, def.cell, CURSOR_TRACE, entry, cells)
    M(C.SET_CURSOR_LOCATOR, def.cell, NAME_POP_TRACE, entry, cells)
    local L = locals()
    if L ~= nil and L.n7 ~= item then
      UpdateItemDetail(item)
      if IsEquipItem(item) then
        SetupItemPositionIcon(DETAIL, 0, item, nil, true)
      else
        ClearItemPositionIcon(DETAIL, 0)
      end
      L.n7 = item
      pick_balloon(item)
      DETAIL_WINDOW.CheckItemBalloon(DETAIL, 0, TEXT_DETAIL, item, BALLOON_USAGE, BALLOON_FLAVOUR)
      UpdateButtonGuide(true, item)
    end
    name_pop(def, item, entry)
    show_category(item)
    return true
  end

  -- Moves the control focus from list `from` to entry `entry` of list `to` (the game's list switch).
  local function switch(from, to, entry)
    local L = locals()
    local from_entry = focused(from)
    if from ~= to then
      M(C.SET_ENABLE_CTRL_FOCUS, from.list, false)
      M(C.PLAY_ANIME_TYPE, from.cell, from_entry, N.Focus, 2, N.button)
    end
    M(C.SET_ENABLE_CTRL_FOCUS, to.list, true)
    M(C.FOCUS_SET, to.list, entry, true, true)
    G(C.SND_PLAY_SE, FOCUS_SOUND)
    active = to
    if L ~= nil then
      L.n8, L.n11 = to.list, to.list
    end
    if to.retail then
      -- the game's list takes it from its focus event (OnListCtrlEvent), as after its own switch
      if L ~= nil then
        L.flag9, L.n7 = true, 0
      end
    else
      pending_focus = to
    end
    update_page(to)
  end

  -- The list `to` takes the focus at `column` of its shown line (clamped to its last entry); false when it is empty.
  local function enter(to, column)
    local n = count(to)
    if n == 0 then
      return false
    end
    local first = math.floor(focused(to) / LINE) * LINE
    switch(active, to, math.min(first + column, n - 1))
    return true
  end

  local function move(direction)
    local from = active
    local entry, n = focused(from), count(from)
    local column = entry % LINE
    if direction == "left" or direction == "right" then
      local step = direction == "left" and -1 or 1
      local next_entry = entry + step
      if column + step >= 0 and column + step < LINE and next_entry < n then
        M(C.FOCUS_SET, from.list, next_entry, true, true)
        G(C.SND_PLAY_SE, FOCUS_SOUND)
        return
      end
      local side = from.column + step
      if side < 0 or side > 1 then
        return
      end
      local target_column = direction == "left" and LINE - 1 or 0
      if not enter(at(from.row, side), target_column) then
        enter(at(1 - from.row, side), target_column)
      end
    else
      local row = direction == "up" and from.row - 1 or from.row + 1
      if row < 0 or row > 1 then
        return
      end
      if not enter(at(row, from.column), column) then
        enter(at(row, 1 - from.column), column)
      end
    end
  end

  -- the own name pops and cursors join the game's info layers (hidden at setup and on every focus change)
  VRFW.host.on(STEM, "@edit", {
    id = "VictoryRoadDeluxe.result_lists_info_layers",
    fn = function(L)
      if type(L.t2) ~= "table" then
        return
      end
      for _, def in ipairs(LISTS) do
        if not def.retail then
          L.t2[#L.t2 + 1] = def.pop
          L.t2[#L.t2 + 1] = def.cursor
        end
      end
    end,
  })

  -- A list's header (and an own list's icon) from its own atlas, once that atlas is in: a sprite set before it is in is
  -- dropped by the game and the list keeps the retail «Objetos» header it was copied from (docs/framework/paint.md §3).
  local function paint_header(def)
    VRFW.paint.texture(ATLAS_PATH, "VictoryRoadDeluxe.result_lists_header_" .. def.key, function()
      M(C.SET_SPRITE, def.list, ATLAS, def.header, HEADER_SLOT, 0)
    end)
    if not def.retail then
      VRFW.paint.texture(ICON_ATLAS_PATH, "VictoryRoadDeluxe.result_lists_icon_" .. def.key, function()
        M(C.SET_SPRITE, def.list, ICON_ATLAS, def.icon, ICON_SLOT, 0)
      end)
    end
  end

  VRFW.host.on(STEM, "OnSetupLayer", {
    id = "VictoryRoadDeluxe.result_lists_setup", phase = "after",
    fn = function(_, layer, instance)
      local def = by_list[layer]
      if def ~= nil then
        paint_header(def)
      elseif layer == PAGE or (by_cell[layer] ~= nil and not by_cell[layer].retail) or by_layer[layer] ~= nil then
        M(C.SET_LAYER_VISIBLE, layer, instance, false)
      end
    end,
  })

  -- an own name pop opens as the game's: its plate group reset, its base node hidden
  VRFW.host.on(STEM, "OnOpenLayer", {
    id = "VictoryRoadDeluxe.result_lists_name_pop", phase = "after",
    fn = function(_, layer)
      local def = by_layer[layer]
      if def == nil or layer ~= def.pop then
        return
      end
      local group = M(C.GET_GROUP_INDEX, layer, 0, N.scl)
      M(C.GROUP_RESET, layer, N.plate_size, group)
      M(C.NODE_VISIBLE, layer, POP_BASE, false, 0)
      M(C.TEXT_VISIBLE, layer, POP_BASE, false, 0)
    end,
  })

  VRFW.host.on(STEM, "UpdateItem", {
    id = "VictoryRoadDeluxe.result_lists_cells", phase = "around",
    fn = function(nxt, cell, ...)
      local def = by_cell[cell]
      filling = def ~= nil and not def.retail and def or nil
      local results = table.pack(nxt(cell, ...))
      filling = nil
      return table.unpack(results, 1, results.n)
    end,
  })

  -- an own cell's count plate is its list's own add_info layer (the game names «Objetos»' one)
  VRFW.host.on(STEM, "SetupAddInfoLayer", {
    id = "VictoryRoadDeluxe.result_lists_add_info", phase = "around",
    fn = function(nxt, layer, ...)
      return nxt(filling ~= nil and filling.add_info or layer, ...)
    end,
  })

  VRFW.host.on(STEM, "UpdateFocusItemInfo", {
    id = "VictoryRoadDeluxe.result_lists_focus", phase = "around",
    fn = function(nxt, a1, item, a3, a4, is_spirit, a6, entry, ...)
      if filling ~= nil then
        return show_focus(filling, entry, item)
      end
      local L = locals()
      if is_spirit ~= true and L ~= nil and L.n7 ~= item then
        pick_balloon(item)
      end
      local shown = nxt(a1, item, a3, a4, is_spirit, a6, entry, ...)
      if shown == true then
        show_category(is_spirit ~= true and item or nil)
      end
      return shown
    end,
  })

  -- frame-calls: one frame after an own list took the focus shows its focused item, and one frame after that its name
  -- pop, as the game's PreStep does for its own; idle frames only test the pending flags and call nothing
  VRFW.host.on(STEM, "PreStep", {
    id = "VictoryRoadDeluxe.result_lists_name_pop_show", phase = "before",
    fn = function()
      if pending_pop ~= nil then
        M(C.SET_LAYER_VISIBLE, pending_pop, 0, true)
        pending_pop = nil
      end
      if pending_focus ~= nil then
        local def = pending_focus
        pending_focus = nil
        show_focus(def, focused(def))
      end
    end,
  })

  VRFW.host.on(STEM, "OnFunction", {
    id = "VictoryRoadDeluxe.result_lists_dpad", phase = "around",
    fn = function(nxt, id, ...)
      local direction = DIRECTIONS[id]
      if direction == nil then
        return nxt(id, ...)
      end
      if not IsRunningManageCoroutine(2) then
        move(direction)
      end
    end,
  })

  VRFW.host.on(STEM, "OnMouseMove", {
    id = "VictoryRoadDeluxe.result_lists_pointer", phase = "around",
    fn = function(nxt, layer, ...)
      local def = by_list[layer]
      if def == nil then
        return nxt(layer, ...)
      end
      local L = locals()
      if IsRunningManageCoroutine(2) or (def == active and (L == nil or L.n11 ~= BUTTON_GUIDE)) then
        return
      end
      switch(active, def, focused(def))
    end,
  })

  -- an own list's press goes to the «next» button as on «Objetos»
  VRFW.host.on(STEM, "OnEnter", {
    id = "VictoryRoadDeluxe.result_lists_enter", phase = "around",
    fn = function(nxt, layer, ...)
      local def = by_list[layer]
      return nxt(def ~= nil and not def.retail and TOKEN.list or layer, ...)
    end,
  })

  VRFW.host.on(STEM, "OnListCtrlEvent", {
    id = "VictoryRoadDeluxe.result_lists_pages", phase = "after",
    fn = function(_, layer)
      local def = by_list[layer]
      if def ~= nil and not IsRunningManageCoroutine(2) then
        if not def.retail then
          show_focus(def, focused(def))
        end
        update_page(def)
      end
    end,
  })

  -- The reward effect: the game reveals its two lists, then the own lists reveal theirs the same way, and the first
  -- list that holds an entry takes the focus. As in the game's own effect the «next» button has no control focus until
  -- that list has it: the only focusable layer takes the focus and keeps it, and no list could be entered again.
  local function reveal(def, skipped)
    local n = count(def)
    for i = 1, n do
      M(LIST_SHOWN, def.list, i)
      local cell = M(ENTRY_CELL, def.list, i - 1)
      M(C.LIST_FOCUS_ROW, def.list, i - 1)
      coroutine.yield()
      M(C.SET_LAYER_VISIBLE, def.cell, cell, true)
      M(C.OPEN_LAYER, def.cell, cell)
      M(C.OPEN_LAYER, def.effect, cell)
      M(C.PLAY_ANIME_TYPE, def.cell, cell, N.Open, 0, OPEN_ANIME_GROUP)
      if not skipped() then
        WaitForSeconds(REVEAL_STEP - (tonumber(G(C.FRAME_SECONDS)) or 0))
      end
    end
    M(LIST_SHOWN, def.list, n + 1)
  end

  VRFW.host.on(STEM, "PlayGetItemEffectCoroutine", {
    id = "VictoryRoadDeluxe.result_lists_reveal", phase = "around",
    fn = function(nxt, ...)
      for _, def in ipairs(LISTS) do
        if not def.retail then
          M(LIST_SHOWN, def.list, 0)
        end
      end
      active = TOKEN
      local results = table.pack(nxt(...))
      local function skipped()
        local L = locals()
        return L ~= nil and L.flag8 == true
      end
      M(C.SET_ENABLE_CTRL_FOCUS, ITEM_BASE, true)
      M(C.SET_ENABLE_CTRL_FOCUS, BUTTON_GUIDE, false)
      for _, def in ipairs(LISTS) do
        M(C.SET_ENABLE_CTRL_FOCUS, def.list, false)
      end
      for _, def in ipairs(LISTS) do
        if not def.retail then
          reveal(def, skipped)
        end
      end
      M(C.SET_ENABLE_CTRL_FOCUS, ITEM_BASE, false)
      local first = TOKEN
      for _, def in ipairs(LISTS) do
        if count(def) > 0 then
          first = def
          break
        end
      end
      active = first
      M(C.SET_ENABLE_CTRL_FOCUS, first.list, true)
      M(C.SET_ENABLE_CTRL_FOCUS, BUTTON_GUIDE, true)
      local L = locals()
      if L ~= nil then
        L.n8 = first.list
      end
      if not first.retail then
        pending_focus = first
      end
      for _, def in ipairs(LISTS) do
        update_page(def)
      end
      return table.unpack(results, 1, results.n)
    end,
  })
end
