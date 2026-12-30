-- VRFW › locked shop rows, menu side: the row greyed with what unlocks it as its name, and Accept refused: a row locked
-- until its item is earned opens the window with the ways to get it (VRFW.how_to_get), any other one, or an item with no
-- known way, a notice.
-- The detail card, the preview and the kit models stay as the game shows them, so a locked row shows what it is
-- (owner 2026-12-14); only buying is refused.
if VRFW.host ~= nil then
  local STEM = "shop_menu_buy"
  local ID = "VRFW.shop_locks_"

  local CMD = {
    LOCK_ON = VRFW.commands.VRFW_SHOP_LOCK_ON,       -- CMND_VRFW_SHOP_LOCK_ON(shop) -> bool
    LOCKED = VRFW.commands.VRFW_SHOP_LOCKED,        -- CMND_VRFW_SHOP_LOCKED(instance, shop) -> locked, row, kind, a, b, item
    LOCKED_ITEM = VRFW.commands.VRFW_SHOP_LOCKED_ITEM,   -- CMND_VRFW_SHOP_LOCKED_ITEM(item, shop) -> locked, kind, a, b
    TEXT_GET = VRFW.commands.TEXT_GET,      -- CMND_TEXT_GET(text id) -> text
    PLAY_SE = VRFW.commands.SND_PLAY_SE,
    FOCUS_INSTANCE = VRFW.commands.FOCUS_INDEX,
    MATERIAL_COLOR = VRFW.commands.MATERIAL_COLOR,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    MESSAGE = VRFW.commands.MESSAGE_OPEN,
    MESSAGE_WAIT = VRFW.commands.MESSAGE_BUTTONS,
  }
  local SE_CANNOT = 2086672038  -- sy0003
  -- the locks whose window «How to get it» opens: a row lock ([[VRFW.Shop.RowLock]], until its item is earned) and a
  -- row that waits for a match rank
  local KIND_ROW_LOCK, KIND_RANK = 5, 6
  local LIST = 3747827324       -- shop01_02_list_item
  local LIST_BASE = 2569990914  -- shop01_01_list_base
  local GREY = 0.5              -- retail grey of a locked special move
  local MATERIAL = 2239373704
  local NAME_NODES = { VRFW.name_ids._text_list01_on, VRFW.name_ids._text_list01_off, VRFW.name_ids._text_coach01_on, VRFW.name_ids._text_coach01_off }
  local NOTICE = VRFW.crc32("vrfw_shop_lock_notice")

  local SL = {}
  --- Internal: Namespace: lock marks on shop rows (state, reasons, greying).
  VRFW.shop_locks = SL

  local function reset()
    --- Internal: rows listed as locked, by shop id.
    SL.on_by_shop = {}      -- shop id -> rows listed as locked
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
    local count, row = VRFW.host.layers.count(LIST), VRFW.shop_row.get()
    for inst = 0, count - 1 do
      if (SL.instance_info(inst)) == true then
        local x, y = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, LIST, inst)
        if type(x) == "number" and type(y) == "number" and -y > row.top and -y < row.bottom then
          local w, h = row.width * row.scale, row.height * row.scale
          return x + row.left * row.scale, -y - h / 2, w, h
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
      local s = VRFW.shop_lock_text.phrase(kind, pa, pb)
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

  -- Opens the window «How to get it» for the focused row's item; false when no way is known.
  local function open_ways()
    local ok, item = pcall(GetShopListItemInfo, 0)
    return ok and type(item) == "number" and VRFW.how_to_get.start(item, { shop = shop_id(), only_known = true })
  end

  on("OnEnter", "around", function(nxt, a1, a2)
    if VRFW.how_to_get.is_up() then return 1 end
    if a1 == LIST_BASE then
      local locked, kind, pa, pb = SL.focus_info()
      if locked and (kind == KIND_ROW_LOCK or kind == KIND_RANK) and open_ways() then return 1 end
      if locked then
        VRFW.host.command(CMD.PLAY_SE, SE_CANNOT)
        local phrase = VRFW.shop_lock_text.phrase(kind, pa, pb)
        local msg = text(NOTICE)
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
