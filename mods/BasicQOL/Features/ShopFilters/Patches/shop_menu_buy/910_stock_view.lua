-- Stock view of the shop: one key steps the limited rows (a purchase limit, «Quedan N») through «every row», «sold-out
-- rows hidden» and «only rows never bought»; rows without a limit always stay. Its keys: View (the input action) always,
-- and Y on the item list while the game's Y does nothing for the focused item (owner 2026-12-09). Features/ShopFilters/Scripts/shop_filter.lua drops the rows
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
  local Y_FUNCTION = VRFW.menu_keys.SHOP_ITEM_Y     -- the game's Y on the item list (OnFunction)
  local ITEM_PARAM = VRFW.commands.GET_ITEM_PARAM    -- (item, field)
  local CATEGORY_FIELD = 2
  local SYNERGY_CATEGORY = 230                       -- Y turns its members / effects page
  local QUIET_CATEGORY = 110                         -- the game's Y and its guide skip this category's balloon
  local HAS_BALLOON = VRFW.commands.CHECK_ITEM_BALLOON -- (kind, item) -> the item has that balloon
  local DESCRIPTION_BALLOON = 1
  local USAGE_BALLOON = 2

  local S = { view = 1, held = true, list_guide = false, list_guide_on = false }
  BasicQOL.stock_view = S

  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("BasicQOL stock_view")
    logger(...)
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

  -- the focused item of the list (the game's own local, read through the host)
  local function FocusedItem()
    local h = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local ok, item = pcall(function() return h.L.n8 end)
    return ok and type(item) == "number" and item or 0
  end

  -- What the game's Y does on the item list (retail OnFunction SHOP_ITEM_Y, the same test as its button guide): a
  -- synergy's page while no usage balloon shows, else the item's description balloon when it has one. Any other item
  -- leaves Y to the stock view.
  local function GameUsesY()
    local item = FocusedItem()
    if item == 0 then return false end
    local category = funcLuaCommand(ITEM_PARAM, item, CATEGORY_FIELD)
    local ok, balloon = pcall(function() return DETAIL_WINDOW.GetNowBalloonType() end)
    if category == SYNERGY_CATEGORY and not (ok and balloon == USAGE_BALLOON) then return true end
    return category ~= QUIET_CATEGORY and funcLuaMenuCommand(HAS_BALLOON, DESCRIPTION_BALLOON, item) == true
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
    local down = BasicQOL.menu_key.held(VRFW.crc32(KEY))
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

  -- frame-calls: reads the stock view key while the list's guide is up, asked of the game only on input news
  -- (BasicQOL.menu_key); a quiet frame calls nothing
  on("Step", function(nxt, ...)
    local r = table.pack(nxt(...))
    local ok, err = pcall(Tick)
    if not ok then Log("tick error", tostring(err)) end
    return table.unpack(r, 1, r.n)
  end)

  -- Y on the item list steps the view when the game's Y would do nothing for the focused item; else the game's own
  on("OnFunction", function(nxt, fn, ...)
    if fn == Y_FUNCTION and S.list_guide_on and not Busy() and not GameUsesY() then
      Step()
      return
    end
    return nxt(fn, ...)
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
    -- one prompt per view and key: Y while the game leaves Y free for the focused item, else View (the game's Y entry
    -- stays); asked at every guide set, which the game redoes on each focus change
    local KEYS = {
      { name = "Y", icon = VRFW.menu_keys.GLYPH_FUNC3, y_free = true },
      { name = "View", icon = VRFW.crc32("basicqol_shop_stock_view_key"), y_free = false },
    }
    for k, view in ipairs(VIEWS) do
      for _, key in ipairs(KEYS) do
        VRFW.footer_prompts.add({
          name = "BasicQOL.StockView." .. key.name .. "." .. view.text,
          menu = STEM,
          text = VRFW.crc32(view.text),
          icon = key.icon,
          command = VRFW.crc32(KEY),
          order = 110,
          when = function()
            return S.list_guide == true and S.view == k and (not GameUsesY()) == key.y_free
          end,
        })
      end
    end
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide",
      { VRFW.crc32("mainmenu01_06_base_button_guide"), VRFW.crc32("shopmenu01_06_base_button_guide") })
  end
end
