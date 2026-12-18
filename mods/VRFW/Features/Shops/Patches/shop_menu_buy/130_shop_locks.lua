-- VRFW › locked shop rows, menu side: the row greyed with what unlocks it as its name, and Accept refused: a row locked
-- until its item is earned opens the window of the places that give it (VRFW.item_places), any other one, or an item with
-- no known place, a notice.
-- The detail card, the preview and the kit models stay as the game shows them, so a locked row shows what it is
-- (owner 2026-12-14); only buying is refused.
if VRFW.host ~= nil then
  local STEM = "shop_menu_buy"
  local ID = "VRFW.shop_locks_"

  local CMD = {
    LOCK_ON = VRFW.commands.VRFW_SHOP_LOCK_ON,       -- CMND_VRFW_SHOP_LOCK_ON(shop) -> bool
    LOCKED = VRFW.commands.VRFW_SHOP_LOCKED,        -- CMND_VRFW_SHOP_LOCKED(instance, shop) -> locked, row, kind, a, b
    LOCKED_ITEM = VRFW.commands.VRFW_SHOP_LOCKED_ITEM,   -- CMND_VRFW_SHOP_LOCKED_ITEM(item, shop) -> locked, kind, a, b
    SOURCE = VRFW.commands.VRFW_SHOP_LOCK_SOURCE,
    TEXT_GET = VRFW.commands.TEXT_GET,      -- CMND_TEXT_GET(text id) -> text
    LANGUAGE = VRFW.commands.GET_LANGUAGE_CODE,       -- CMND_GET_LANGUAGE_CODE
    PLAY_SE = VRFW.commands.SND_PLAY_SE,
    FOCUS_INSTANCE = VRFW.commands.FOCUS_INDEX,
    MATERIAL_COLOR = VRFW.commands.MATERIAL_COLOR,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    MESSAGE = VRFW.commands.MESSAGE_OPEN,
    MESSAGE_WAIT = VRFW.commands.MESSAGE_BUTTONS,
  }
  local SE_CANNOT = 2086672038  -- sy0003
  local KIND_ROW_LOCK = 5       -- a row lock ([[VRFW.Shop.RowLock]]): locked until its item is earned
  local LIST = 3747827324       -- shop01_02_list_item
  local LIST_BASE = 2569990914  -- shop01_01_list_base
  -- a list row's plate (_list_base_m01_on: its left edge from the row's origin, its size) and the list's part of the
  -- screen, px
  local ROW = { left = -120, w = 1018, h = 104, top = 170, bottom = 980 }
  local GREY = 0.5              -- retail grey of a locked special move
  local MATERIAL = 2239373704
  local NAME_NODES = { VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off, VRFW.name_ids._text_coach01_on, VRFW.name_ids._text_coach01_off }
  local TX = {
    chapter_title = 1791082148,   -- vrfw_shop_lock_chapter_title
    chapter = 1264032831,         -- vrfw_shop_lock_chapter
    match = 859015253,            -- vrfw_shop_lock_match
    beat_chronicle = 1889241075,  -- vrfw_shop_lock_beat_chronicle
    beat = 3572702074,            -- vrfw_shop_lock_beat
    chronicle = 3455767110,       -- vrfw_shop_lock_chronicle
    later = 2775318297,           -- vrfw_shop_lock_later
    notice = 590314619,           -- vrfw_shop_lock_notice
  }

  local SL = {}
  --- Internal: Namespace: lock marks on shop rows (state, reasons, greying).
  VRFW.shop_locks = SL

  local function reset()
    --- Internal: rows listed as locked, by shop id.
    SL.on_by_shop = {}      -- shop id -> rows listed as locked
    --- Internal: lock reason sentences by 'kind:a:b'.
    SL.phrases = {}         -- "kind:a:b" -> sentence
    --- Internal: focused shop row instance, -1 when none.
    SL.focus = -1
    --- Internal: instances greyed, by instance.
    SL.tint = {}            -- instance -> greyed
  end
  reset()

  local Log = VRFW.logger.new("VRFW.ShopLocks")



  -- the open shop's id, or nil
  local function shop_id()
    local ok, id = pcall(GetShopId)
    if ok and type(id) == "number" then return id end
    return nil
  end

  -- Internal: rows of the open shop are listed as locked
  function SL.on()
    local id = shop_id()
    if id == nil then return false end
    local on = SL.on_by_shop[id]
    if on == nil then
      local r = VRFW.host.command(CMD.LOCK_ON, id)
      on = r == true
      SL.on_by_shop[id] = on
      if on then Log("shop", id, "lists locked rows") end
    end
    return on
  end

  local function text(id)
    local s = VRFW.host.command(CMD.TEXT_GET, id)
    if type(s) == "string" and s ~= "" then return s end
    return nil
  end

  local function fill(id, num, name)
    local s = text(id)
    if s == nil then return nil end
    return VRFW.text_fold.fill_template(s, num or "", name or "")
  end

  -- Internal: what a locked row waits for, as a sentence in the game's language
  function SL.phrase(kind, a, b)
    local key = tostring(kind) .. ":" .. tostring(a) .. ":" .. tostring(b)
    local s = SL.phrases[key]
    if s ~= nil then return s end
    local code = VRFW.host.command(CMD.LANGUAGE)
    local form, name, num, tid = VRFW.host.command(CMD.SOURCE, kind or 0, a or 0, b or 0, code or -1)
    if form ~= nil then
      local named = type(name) == "string" and name ~= ""
      if form == "text" then
        s = text(tid)
      elseif form == "chapter" then
        s = named and fill(TX.chapter_title, num, name) or fill(TX.chapter, num)
      elseif (form == "match" or form == "beat_chronicle" or form == "beat") and named then
        s = fill(TX[form], num, name)
      elseif form == "chronicle" then
        s = text(TX.chronicle)
      end
    end
    s = s or text(TX.later) or "???"
    SL.phrases[key] = s
    return s
  end

  --- Internal: lock state of a shop row instance (inst); answers locked, kind, a, b, row, or false.
  function SL.instance_info(inst)
    if type(inst) ~= "number" or inst < 0 or not SL.on() then return false end
    -- the shop id: a row lock ([[VRFW.Shop.RowLock]]) is read for this shop at each call (an item earned, a cheat row)
    local locked, row, kind, a, b = VRFW.host.command(CMD.LOCKED, inst, shop_id() or 0)
    if locked == nil then return false end
    return locked == true, kind, a, b, row
  end

  --- Advanced: Where the first locked row in sight stands on screen: left, top, width, height (px of the 1920x1080 screen,
  --- y down); nothing when no row in sight is locked. Call only from a callback.
  function SL.first_locked_place()
    local count = VRFW.host.layers.count(LIST)
    for inst = 0, count - 1 do
      if (SL.instance_info(inst)) == true then
        local x, y = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, LIST, inst)
        if type(x) == "number" and type(y) == "number" and -y > ROW.top and -y < ROW.bottom then
          return x + ROW.left, -y - ROW.h / 2, ROW.w, ROW.h
        end
      end
    end
    return nil
  end

  --- Internal: lock state of an item (item); answers true, kind, a, b when locked, else false.
  function SL.item_info(item)
    if type(item) ~= "number" or item == 0 or not SL.on() then return false end
    local locked, kind, a, b = VRFW.host.command(CMD.LOCKED_ITEM, item, shop_id() or 0)
    if locked == true then return true, kind, a, b end
    return false
  end

  local function focus_instance()
    local inst = VRFW.host.menu_command(CMD.FOCUS_INSTANCE, LIST)
    if type(inst) == "number" and inst >= 0 then return inst end
    return SL.focus
  end

  --- Internal: lock state of the focused row or of item; answers locked, kind, a, b, or false.
  function SL.focus_info(item)
    if not SL.on() then return false end
    local l, kind, a, b, row = SL.instance_info(focus_instance())
    if type(row) == "number" and row ~= 0 then return l, kind, a, b end
    if type(item) ~= "number" then
      local ok, it = pcall(GetShopListItemInfo, 0)
      item = ok and it or nil
    end
    return SL.item_info(item)
  end

  --- Internal: greys or restores the material colour of a shop row (layer, inst, on).
  function SL.grey_row(layer, inst, on)
    local f = on and GREY or 1
    VRFW.host.menu_command(CMD.MATERIAL_COLOR, layer, inst, MATERIAL, f, f, f)
    SL.tint[inst] = on or nil
  end

  local function on(point, phase, fn)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = phase, fn = fn })
  end

  on("OnShopInit", "before", function(...)
    reset()
  end)

  on("SetupGrayout", "around", function(nxt, a1, a2, a3)
    if a1 ~= LIST then return nxt(a1, a2, a3) end
    local locked, kind, pa, pb = SL.instance_info(a2)
    if locked then
      nxt(a1, a2, GREY)
      SL.grey_row(a1, a2, true)
      local s = SL.phrase(kind, pa, pb)
      for _, node in ipairs(NAME_NODES) do VRFW.host.menu_command(CMD.SET_TEXT, a1, node, s, a2) end
      return
    end
    if SL.tint[a2] then SL.grey_row(a1, a2, false) end
    return nxt(a1, a2, a3)
  end)

  on("OnChangeFocus", "before", function(a1, a2)
    if a1 == LIST then
      local inst = VRFW.host.menu_command(CMD.FOCUS_INSTANCE, a1)
      if type(inst) == "number" then SL.focus = inst end
    end
  end)

  -- the window of the places that give an item, while it is up (a coroutine stepped with the menu)
  local window = nil

  -- Opens that window for the focused row's item; false when no place is known to give it.
  local function open_places()
    local ok, item = pcall(GetShopListItemInfo, 0)
    if not ok or type(item) ~= "number" or (VRFW.item_places.find(item) or 0) == 0 then return false end
    window = coroutine.create(VRFW.item_places.show)
    return true
  end

  on("Step", "before", function()
    if window == nil then return end
    local ok, why = coroutine.resume(window)
    if not ok then Log("the window of the item's places failed:", tostring(why)) end
    if coroutine.status(window) == "dead" then window = nil end
  end)

  on("OnEnter", "around", function(nxt, a1, a2)
    if window ~= nil then return 1 end
    if a1 == LIST_BASE then
      local locked, kind, pa, pb = SL.focus_info()
      if locked and kind == KIND_ROW_LOCK and open_places() then return 1 end
      if locked then
        VRFW.host.command(CMD.PLAY_SE, SE_CANNOT)
        local phrase = SL.phrase(kind, pa, pb)
        local msg = text(TX.notice)
        msg = msg and VRFW.text_fold.fill_template(msg, phrase) or phrase
        local okw = type(GENERAL_WINDOW) == "table" and type(GENERAL_WINDOW.ReserveGeneralWindow) == "function"
          and pcall(GENERAL_WINDOW.ReserveGeneralWindow, "", "", "", msg, 0)
        if not okw then
          VRFW.host.command(CMD.MESSAGE, msg, 0, 0, 0, 0, 0, false)
          VRFW.host.command(CMD.MESSAGE_WAIT, 1, 0)
        end
        return 1
      end
    end
    return nxt(a1, a2)
  end)

  on("CheckSufficientFunds", "around", function(nxt, a1, ...)
    if SL.on() and (SL.focus_info()) == true then return false end
    return nxt(a1, ...)
  end)
end
