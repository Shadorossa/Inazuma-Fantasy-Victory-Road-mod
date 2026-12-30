-- Several rows of a shop bought at once (owner 2026-12-26). X on the item list chooses the focused row or lets it go;
-- while X stays down, every row the focus passes does the same. A chosen row keeps the menus' contrast colour over its
-- plate. Accept with rows chosen opens the amount window once: each item is bought that many times, or as many as it
-- allows when that is less (99 of a technique and 1 of an item with one left). Back lets every row go first.
-- X takes the place of the game's usage balloon («Cómo se usa», owner 2026-12-10: not needed) and its guide entry.
-- The purchase is the game's own, one row after another: the list focuses the row and gets the buy event. The tokens of
-- the whole purchase are added up first, so the amount offered is always one the bag pays for.
-- Nothing runs per frame but while X is held (the focused row is read) and while a purchase is under way.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.shop_multi_buy == nil and VRFW.host ~= nil then
  local C = VRFW.commands
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.MultiBuy."
  local MOD, SECTION = "BasicQOL", "shop_multi_buy."
  local N = VRFW.name_ids
  local LIST = VRFW.crc32("shop01_01_list_base")
  local ROW = VRFW.crc32("shop01_02_list_item")
  local TABS = VRFW.crc32("cmn06_20_list_tab_item")
  local MARK = VRFW.crc32("basicqol_shop_pick")
  local MARK_TRACE = VRFW.crc32("basicqol_shop_pick:_pos_select01")  -- shop_multi_buy.toml: a mark hangs on each row
  local FUNC4 = VRFW.crc32("CMD_FUNC4")
  local USAGE_FUNCTION = 1456809643      -- OnFunction of X on the item list: the game's usage balloon («Cómo se usa»)
  local USAGE_GLYPH = 950905002          -- the key glyph of that guide entry (<CMD_FUNC4>)
  local SHOP_EVENT, BUY = 2253672176, 2953169218  -- menu (event, amount, list): the shop buys the list's focused row
  local LIST_CURSOR = 1041863075         -- menu (list, 0, true): sent by the game after a purchase, before the redraw
  local CAN_ADD = 384180347              -- (item, amount) -> false when the bag cannot take that many
  -- GetShopListItemInfo(cell, row, …): the item, its stock, how many kinds of token it costs, one of them (-> there is
  -- one, token item, amount), the character of a spirit row
  local CELL = { ITEM = 0, STOCK = 2, TOKENS = 3, TOKEN = 4, SPIRIT = 5 }
  local SE = { PICK = N.sy0000, DROP = 202039849, REFUSED = N.sy0003, BOUGHT = 1044152491 }
  local TEXT = {
    AMOUNT = 662796646,                  -- the game's title of the amount window
    NOT_ENOUGH = 3041440128,             -- the game's «not enough collectables»
    CHOOSE = VRFW.crc32("basicqol_shop_multi_choose"),
    QUESTION = VRFW.crc32("basicqol_shop_multi_question"),
    BOUGHT = VRFW.crc32("basicqol_shop_multi_bought"),
  }
  local AMOUNT_WINDOW = N.num_window     -- the game's plain amount window
  local AMOUNT_DONE = "BasicQOL_MultiBuyAmount"  -- the global below: the amount window calls it by name

  -- chosen: row id -> { row = place in the list, item }; held: X still down since its press, `add` what it does to the
  -- rows passed; co: the purchase under way
  local M = { chosen = {}, count = 0, held = false, add = true, last_row = nil, list_mode = false, co = nil,
    built = false, amount = nil }
  BasicQOL.shop_multi_buy = M

  local Log = VRFW.logger.new("BasicQOL multi_buy")

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  local function sound(se)
    VRFW.host.command(C.SND_PLAY_SE, se)
  end

  local function cell(...)
    return GetShopListItemInfo(...)
  end

  -- ---------- the marks ----------

  -- the id of the shop row that row instance `inst` shows; nil when it shows none
  local function row_id(inst)
    local _, id = VRFW.host.command(C.VRFW_SHOP_LOCKED, inst, GetShopId())
    return type(id) == "number" and id ~= 0 and id or nil
  end

  local function mark(inst)
    local id = M.count > 0 and row_id(inst) or nil
    menu(C.SET_LAYER_VISIBLE, MARK, inst, id ~= nil and M.chosen[id] ~= nil)
  end

  -- the last mark that has a row
  local function last_mark()
    return math.min(VRFW.host.layers.count(MARK), VRFW.host.layers.count(ROW)) - 1
  end

  local function mark_all()
    if not M.built then return end
    for inst = 0, last_mark() do mark(inst) end
  end

  local function number(key)
    return VRFW.host.config_or_warn(MOD, SECTION .. key, "number") or 0
  end

  -- the square of one row: its size, place, colour and opacity (sent when the mark opened: before, it does not stick)
  local function dress(inst)
    local kit, row = VRFW.screen_kit, VRFW.shop_row.get()
    menu(C.SET_LAYER_ATTACH_LOCATOR_TRACE, ROW, inst, MARK_TRACE, true)
    menu(C.SET_LAYER_LOCAL_SCALE, MARK, row.width / kit.QUAD_SIDE, row.height / kit.QUAD_SIDE, 1, inst)
    menu(C.SET_LAYER_LOCAL_POS, MARK, row.left + row.width / 2, 0, 0, inst)
    menu(C.SET_SPRITE, MARK, VRFW.crc32(VRFW.ui_palette.ATLAS), VRFW.crc32("vrfw_ui_flat_square"), kit.QUAD_SLOT, 0, inst)
    local r, g, b = VRFW.ui_palette.contrast()
    if r ~= nil then kit.tint(MARK, inst, r, g, b) end
    menu(C.SET_LAYER_MODEL_ALPHA, MARK, inst, 0, number("mark_alpha"))
  end

  -- the marks open with the first row chosen
  local function build()
    if M.built then return end
    M.built = true
    for inst = 0, last_mark() do
      menu(C.OPEN_LAYER, MARK, inst)
      menu(C.SET_LAYER_VISIBLE, MARK, inst, false)
    end
  end

  -- ---------- the rows chosen ----------

  --- BasicQOL.shop_multi_buy.clear(): lets every chosen row go (another tab, a filter, a search, the shop closed).
  function M.clear()
    if M.count == 0 then return end
    M.chosen, M.count = {}, 0
    mark_all()
  end

  local function focused_row()
    local row = menu(C.FOCUSED_ROW, LIST)
    return type(row) == "number" and row >= 0 and row or nil
  end

  -- What row `row` costs and how many of it can be bought, by its stock and the bag's room:
  -- { item, most, costs = { { token, amount }, … } }; nil when it is not sold for tokens or none can be bought.
  local function facts(row)
    local item = cell(CELL.ITEM, row)
    local spirit = cell(CELL.SPIRIT, row)
    local kinds = tonumber((cell(CELL.TOKENS, row))) or 0
    if type(item) ~= "number" or item == 0 or (type(spirit) == "number" and spirit ~= 0) or kinds < 1 then return nil end
    local costs = {}
    for i = 0, kinds - 1 do
      local there, token, amount = cell(CELL.TOKEN, row, i)
      if there == true then
        if type(token) ~= "number" or type(amount) ~= "number" then return nil end
        costs[#costs + 1] = { token = token, amount = amount }
      end
    end
    if #costs == 0 then return nil end
    local low, high = 0, math.floor(tonumber((cell(CELL.STOCK, row))) or 0)
    -- the most the bag takes: it takes every amount under one it takes
    while low < high do
      local middle = math.floor((low + high + 1) / 2)
      if VRFW.host.command(CAN_ADD, item, middle) == false then high = middle - 1 else low = middle end
    end
    if low < 1 then return nil end
    return { item = item, most = low, costs = costs }
  end

  -- Chooses the focused row (`add`) or lets it go; nil `add` = the other of the two. Answers whether it is chosen now,
  -- nil when nothing changed.
  local function choose(add)
    local row, inst = focused_row(), menu(C.FOCUS_INDEX, ROW)
    local id = type(inst) == "number" and inst >= 0 and row_id(inst) or nil
    if row == nil or id == nil then return nil end
    local was = M.chosen[id] ~= nil
    if add == nil then add = not was end
    if add == was then return add end
    if add then
      local known = VRFW.shop_locks ~= nil and (VRFW.shop_locks.instance_info(inst)) == true and "locked" or facts(row)
      if known == nil or known == "locked" then
        sound(SE.REFUSED)
        return nil
      end
      build()
      M.chosen[id] = { row = row, item = known.item }
      M.count = M.count + 1
    else
      M.chosen[id] = nil
      M.count = M.count - 1
    end
    sound(add and SE.PICK or SE.DROP)
    mark(inst)
    return add
  end

  -- ---------- the purchase ----------

  -- The chosen rows with what they cost now, in the list's order; a row that can no longer be bought is left out.
  local function basket()
    local rows = {}
    for _, c in pairs(M.chosen) do
      local f = facts(c.row)
      if f ~= nil and f.item == c.item then
        f.row = c.row
        rows[#rows + 1] = f
      end
    end
    table.sort(rows, function(a, b) return a.row < b.row end)
    return rows
  end

  -- whether the bag pays for `amount` of each row (each at most its own most)
  local function pays(rows, amount)
    local total = {}
    for _, f in ipairs(rows) do
      for _, c in ipairs(f.costs) do
        total[c.token] = (total[c.token] or 0) + c.amount * math.min(amount, f.most)
      end
    end
    for token, sum in pairs(total) do
      if (tonumber((VRFW.host.command(C.GET_ITEM_NUM, token))) or 0) < sum then return false end
    end
    return true
  end

  -- the highest amount worth asking for that the bag pays for (0 = not even one of each)
  local function highest(rows)
    local low, high = 0, 0
    for _, f in ipairs(rows) do high = math.max(high, f.most) end
    while low < high do
      local middle = math.floor((low + high + 1) / 2)
      if pays(rows, middle) then low = middle else high = middle - 1 end
    end
    return low
  end

  -- buys `list` ({ row, item, amount }) with the game's own purchase of the focused row; answers what was bought
  local function buy(list, back_to)
    local bought = {}
    for _, x in ipairs(list) do
      menu(C.LIST_FOCUS_ROW, LIST, x.row)
      local item = cell(CELL.ITEM)
      if item == x.item and VRFW.host.command(CAN_ADD, x.item, x.amount) ~= false then
        menu(SHOP_EVENT, BUY, x.amount, LIST)
        bought[#bought + 1] = x
      else
        Log("not bought: row", x.row, "item", x.item, "the list focuses item", tostring(item))
      end
    end
    menu(C.LIST_FOCUS_ROW, LIST, back_to)
    menu(LIST_CURSOR, LIST, 0, true)
    menu(C.LIST_REFRESH, LIST, false, false)
    UpdateHaveTokenList()
    return bought
  end

  rawset(_ENV, AMOUNT_DONE, function(amount)
    M.amount = amount
    VRFW.host.command(C.CLOSE_MENU_OBJECT, AMOUNT_WINDOW)
  end)

  local function wait(done)
    while not done() do coroutine.yield() end
  end

  local function purchase()
    local rows = basket()
    if #rows == 0 then
      M.clear()
      return
    end
    local most = highest(rows)
    if most < 1 then
      sound(SE.REFUSED)
      VRFW.question.notice(VRFW.host.text(TEXT.NOT_ENOUGH))
      return
    end
    M.amount = nil
    MENU_DEF.OpenNumWindow(AMOUNT_DONE, "", 1, most, TEXT.AMOUNT, 1, AMOUNT_WINDOW)
    wait(function() return M.amount ~= nil end)
    wait(function() return VRFW.host.command(C.IS_CLOSE_MENU_OBJECT, AMOUNT_WINDOW) == true end)
    local amount = math.min(math.floor(tonumber(M.amount) or -1), most)
    if amount < 1 then return end
    local list = {}
    for _, f in ipairs(rows) do
      list[#list + 1] = { row = f.row, item = f.item, amount = math.min(amount, f.most) }
    end
    if not VRFW.question.ask_items(VRFW.host.text(TEXT.QUESTION), list) then return end
    local bought = buy(list, focused_row() or 0)
    M.clear()
    Log("bought", #bought, "of", #list, "rows, asked for", amount, "of each")
    if #bought == 0 then
      sound(SE.REFUSED)
      return
    end
    sound(SE.BOUGHT)
    VRFW.question.notice_items(VRFW.host.text(TEXT.BOUGHT), bought)
  end

  local function start_purchase()
    M.held = false
    SetupActiveCollisionMenuList(false)   -- the game's own: the list takes no input while a window is up
    UpdateButtonGuide(false)
    M.co = coroutine.create(purchase)
  end

  -- one step of the purchase; at its end, or if it fails, the list takes input again
  local function step_purchase()
    local ok, why = coroutine.resume(M.co)
    if ok and coroutine.status(M.co) ~= "dead" then return end
    if not ok then Log("the purchase stopped:", tostring(why)) end
    M.co = nil
    SetupActiveCollisionMenuList(true)
    UpdateButtonGuide(true)
  end

  -- ---------- the game's calls ----------

  local function on(point, phase, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = phase, create = create == true, fn = fn })
  end

  on("OnInit", "before", function()
    M.chosen, M.count, M.held, M.co, M.built, M.last_row = {}, 0, false, nil, false, nil
  end)

  on("OnShopInit", "before", function() M.clear() end)

  on("OnOpenEndLayer", "after", function(_, layer, inst)
    if layer ~= MARK then return end
    local one = type(inst) == "number" and inst or nil
    for i = one or 0, one or last_mark() do
      dress(i)
      mark(i)
    end
  end)

  -- a row drawn: its mark follows the item it shows now
  on("SetupGrayout", "after", function(_, layer, inst)
    if layer == ROW and M.built then mark(inst) end
  end)

  on("OnChangeFocus", "before", function(layer)
    if layer == TABS then M.clear() end
  end)

  on("OnFunction", "around", function(nxt, fn, ...)
    if fn ~= USAGE_FUNCTION or not M.list_mode then return nxt(fn, ...) end
    local busy, why = VRFW.menu.busy()
    if busy then
      Log("X ignored:", why)
      return
    end
    local now = choose(nil)
    M.held, M.add, M.last_row = now ~= nil, now, focused_row()
  end)

  on("Step", "before", function()
    if M.co ~= nil then
      step_purchase()
    elseif M.held then
      if not VRFW.key_repeat.held(FUNC4) then
        M.held = false
        return
      end
      local row = focused_row()
      if row ~= M.last_row then
        M.last_row = row
        choose(M.add)
      end
    end
  end)

  on("OnEnter", "around", function(nxt, layer, ...)
    if M.co ~= nil then return 1 end
    if layer == LIST and M.count > 0 then
      start_purchase()
      return 1
    end
    return nxt(layer, ...)
  end)

  on("OnBack", "around", function(nxt, ...)
    if M.co ~= nil then return 1 end
    if M.count > 0 then
      sound(SE.DROP)
      M.clear()
      return 1
    end
    return nxt(...)
  end)

  -- X works while the list's button guide is up (UpdateButtonGuide(true)), as the guide shows it
  on("UpdateButtonGuide", "before", function(list_mode)
    M.list_mode = list_mode and true or false
  end)

  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "BasicQOL.MultiBuy",
      menu = STEM,
      text = TEXT.CHOOSE,
      icon = USAGE_GLYPH,
      replaces = USAGE_GLYPH,
      command = FUNC4,
      order = 110,
      when = function() return M.list_mode end,
    })
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide",
      { VRFW.crc32("mainmenu01_06_base_button_guide"), VRFW.crc32("shopmenu01_06_base_button_guide") })
  end
end
