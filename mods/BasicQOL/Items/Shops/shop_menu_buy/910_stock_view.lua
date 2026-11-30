-- Stock view of the shop: one key steps the limited rows (a purchase limit, «Quedan N») through «every row», «sold-out
-- rows hidden» and «only rows never bought»; rows without a limit always stay. Items/Shops/Scripts/shop_filter.lua drops the rows
-- in the tab build (CMND_BASICQOL_SHOP_STOCK_VIEW), reading each row's limit and purchase count from the game
-- (VRFW.shop.row_facts).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.stock_view == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.StockView."
  local BUSY_MENUS = { "sub_window", "general_window", "item_filter_menu", "personal_plate_menu" }
  -- the views in key order: the command's mode and the button guide's label
  local VIEWS = {
    { mode = 0, text = "basicqol_shop_stock_view_all" },
    { mode = 1, text = "basicqol_shop_stock_view_sold_out" },
    { mode = 2, text = "basicqol_shop_stock_view_unbought" },
  }
  local KEY = "CMD_BASICQOL_SHOP_STOCK_VIEW"
  local SE_STEP = "sy0000"

  local S = { view = 1, held = true, list_guide = false, list_guide_on = false }
  BasicQOL.stock_view = S

  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("BasicQOL stock_view")
    logger(...)
  end

  local function KeyPressed()
    local key = VRFW.crc32(KEY)
    for _, ctrl in ipairs({ "MENU_CTRL", "MENU_CTRL_WITH_ANALOG_MOVE_FOCUS" }) do
      if funcLuaCommand(VRFW.commands.CHECK_INPUT_CMD, VRFW.crc32(ctrl), key) == true then
        return true
      end
    end
    return false
  end

  local function Busy()
    if type(BasicQOL.shop_filter) == "table" and BasicQOL.shop_filter.CO ~= nil then return true end
    if type(BasicQOL.technique_search) == "table" and BasicQOL.technique_search.co ~= nil then return true end
    if funcLuaCommand(VRFW.commands.BRIGHT_IS_FADE) == true then return true end
    for _, m in ipairs(BUSY_MENUS) do
      if funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, VRFW.crc32(m)) == true then return true end
    end
    return false
  end

  -- the shop filter's tab rebuild (graft basicqol_shop_filter): the tab lists its rows anew
  local function RebuildTab()
    if type(BasicQOL.shop_filter) == "table" and type(BasicQOL.shop_filter.refresh) == "function" then
      BasicQOL.shop_filter.refresh()
      return true
    end
    return false
  end

  local function Step()
    local next_view = S.view % #VIEWS + 1
    local live = VRFW.host.command(VRFW.commands.BASICQOL_SHOP_STOCK_VIEW, VIEWS[next_view].mode)
    if live ~= true then
      Log("stock view not applied: the shop tab hook is off")
      return
    end
    S.view = next_view
    funcLuaCommand(VRFW.commands.SND_PLAY_SE, VRFW.crc32(SE_STEP))
    if not RebuildTab() then Log("no tab rebuild: the view shows from the next tab change") end
    -- the guide's label names the view now in force
    if type(UpdateButtonGuide) == "function" then pcall(UpdateButtonGuide, true) end
    Log("view", VIEWS[S.view].text)
  end

  -- The key is read only while the list's guide is up; outside it the key counts as held, so a press needs a release
  -- seen with the guide up first (as before, when it was read every frame).
  local function Tick()
    if not S.list_guide_on then
      S.held = true
      return
    end
    local down = KeyPressed()
    local press = down and not S.held
    S.held = down
    if press and not Busy() then Step() end
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  -- the shop filter's reset on OnShopInit / FinalizeMenu drops the script side's view too
  on("OnShopInit", function(nxt, ...)
    local r = table.pack(nxt(...))
    S.view, S.held = 1, true
    return table.unpack(r, 1, r.n)
  end)

  on("FinalizeMenu", function(nxt, ...)
    S.view = 1
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- frame-calls: polls the stock view key (CHECK_INPUT_CMD) each frame while the list's guide is up: no engine
  -- input event yet (native input event follow-up)
  on("Step", function(nxt, ...)
    local r = table.pack(nxt(...))
    local ok, err = pcall(Tick)
    if not ok then Log("tick error", tostring(err)) end
    return table.unpack(r, 1, r.n)
  end)

  -- the key works while the list's button guide is up (UpdateButtonGuide(true)), as the guide shows it
  on("UpdateButtonGuide", function(nxt, list_mode, ...)
    S.list_guide = list_mode and true or false
    S.list_guide_on = S.list_guide
    local r = table.pack(nxt(list_mode, ...))
    S.list_guide = false
    return table.unpack(r, 1, r.n)
  end)

  if VRFW.footer_prompts ~= nil then
    for k, view in ipairs(VIEWS) do
      VRFW.footer_prompts.add({
        name = "BasicQOL.StockView." .. view.text,
        menu = STEM,
        text = VRFW.crc32(view.text),
        icon = VRFW.crc32("basicqol_shop_stock_view_key"),
        command = VRFW.crc32(KEY),
        order = 110,
        when = function()
          return S.list_guide == true and S.view == k
        end,
      })
    end
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide",
      { VRFW.crc32("mainmenu01_06_base_button_guide"), VRFW.crc32("shopmenu01_06_base_button_guide") })
  end
end
