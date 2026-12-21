-- BasicQOL title Deluxe badge: the «Deluxe Edition» button of the title becomes a badge the focus and the mouse skip,
-- shown only when the edition is owned.
BasicQOL = BasicQOL or {}
if BasicQOL.deluxe_badge == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local D = {
    LAYER = crc32("title02_21_dlc_buy_btn"),
    -- The button's plates, its check and its cart: the badge keeps only the edition's picture.
    MESHES = { crc32("_buy_btn_base01"), crc32("_buy_btn_ok01"), crc32("_buy_btn_ol01"), crc32("_icon_check_buy01"),
               crc32("_icon_buy01") },
    -- Where the focus goes when it lands on the badge and no other row was focused.
    LOWER_ROW = crc32("title00_07_item_button_lower"),
    -- () -> true when the Deluxe Edition is owned.
    OWNED = 2127863466,
  }
  BasicQOL.deluxe_badge = D

  -- The logger is made at the first line (VRFW.logger.new runs only in a callback).
  local logger = nil
  local logged = 0
  local function log(...)
    logger = logger or VRFW.logger.new("BasicQOL deluxe_badge")
    logger(...)
  end

  -- Turns the button into the badge. Retail draws the button's plates only in SetupDlcBuyBtn_Coroutine and resets the
  -- layer only when one of its instances opens (title_menu_2 OnOpenLayer): those two events, and a focus that lands on
  -- the badge, re-apply; the title's other focus changes and layer openings leave the plates as they were.
  local function apply(trigger)
    local n = VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, D.LAYER)
    if type(n) ~= "number" or n < 1 then
      if logged < 12 then
        logged = logged + 1
        log("badge layer not created yet", trigger)
      end
      return
    end
    -- ownership is asked at the retail set-up of the button, not again at every focus change
    if D.owned == nil or trigger == "SetupDlcBuyBtn" then D.owned = VRFW.host.command(D.OWNED) == true end
    local owned = D.owned
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, D.LAYER, false)
    for i = 0, n - 1 do
      VRFW.host.menu_command(C.SET_MENU_COLLISION_HIT_ALL, D.LAYER, i, false)
      VRFW.host.menu_command(C.SET_ON_CHANGE_FOCUS_MOUSE, D.LAYER, i, false)
      for _, mesh in ipairs(D.MESHES) do
        VRFW.host.menu_command(C.SET_MESH_VISIBLE, D.LAYER, mesh, false, i)
      end
      -- the edition's picture is never shown (owner 2026-12-19: no Deluxe Edition logo in the main menu)
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, D.LAYER, i, false)
    end
    -- one line per screen and per change of the badge's instance count
    if D.said ~= n then
      D.said = n
      log("pill and tick hidden", trigger, "instances", n, "owned", tostring(owned))
    end
  end

  -- Sends a focus that reached the badge back to the focused row, or to the lower row.
  local function bounce()
    local layer, idx = D.LOWER_ROW, 0
    if type(GetSelectItemLayerName) == "function" and type(GetSelectItemIdx) == "function" then
      local l, i = GetSelectItemLayerName(), GetSelectItemIdx()
      if type(l) == "number" and l ~= 0 and l ~= D.LAYER and type(i) == "number" then
        layer, idx = l, i
      end
    end
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, D.LAYER, false)
    VRFW.host.menu_command(C.SET_ENABLE_CTRL_FOCUS, layer, true)
    VRFW.host.menu_command(C.FOCUS_SET, layer, idx, true)
  end

  VRFW.host.wrap("SetupDlcBuyBtn_Coroutine", function(setup)
    return function(...)
      setup(...)
      apply("SetupDlcBuyBtn")
    end
  end, { id = "BasicQOL.deluxe_badge.SetupDlcBuyBtn_Coroutine" })

  VRFW.host.wrap("OnChangeFocus", function(change)
    return function(a1, ...)
      if a1 == D.LAYER then
        bounce()
        apply("OnChangeFocus badge")
        return
      end
      return change(a1, ...)
    end
  end, { id = "BasicQOL.deluxe_badge.OnChangeFocus" })

  VRFW.host.wrap("OnEnter", function(enter)
    return function(a1, ...)
      if a1 == D.LAYER then
        return
      end
      return enter(a1, ...)
    end
  end, { id = "BasicQOL.deluxe_badge.OnEnter" })

  VRFW.host.wrap("OnOpenLayer", function(open)
    return function(a1, ...)
      local r = table.pack(open(a1, ...))
      if a1 == D.LAYER then
        apply("OnOpenLayer")
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.deluxe_badge.OnOpenLayer" })
end
