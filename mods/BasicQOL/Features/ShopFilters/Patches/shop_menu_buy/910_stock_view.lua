-- Stock view of the shop: X on the item list steps the limited rows (a purchase limit, «Quedan N») through «every row»,
-- «sold-out rows hidden» and «only rows never bought»; rows without a limit always stay. X takes the place of the
-- game's usage balloon («Cómo se usa», owner 2026-12-10: not needed): its OnFunction and its guide entry. Every shop
-- of shop_menu_buy has it. Features/ShopFilters/Scripts/shop_filter.lua drops the rows in the tab build
-- (CMND_BASICQOL_SHOP_STOCK_VIEW), reading each row's limit and purchase count from the game (VRFW.shop.row_facts).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.stock_view == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.StockView."
  -- the views in key order: the command's mode and the button guide's label
  local VIEWS = {
    { mode = 0, text = "basicqol_shop_stock_view_all" },
    { mode = 1, text = "basicqol_shop_stock_view_sold_out" },
    { mode = 2, text = "basicqol_shop_stock_view_unbought" },
  }
  local SE_STEP = "sy0000"
  local USAGE_FUNCTION = 1456809643   -- OnFunction of X on the item list: the game's usage balloon («Cómo se usa»)
  local USAGE_GLYPH = 950905002       -- the key glyph of that guide entry (<CMD_FUNC4>)
  local FUNC4 = VRFW.crc32("CMD_FUNC4")

  local S = { view = 1, list_guide = false, list_guide_on = false }
  BasicQOL.stock_view = S

  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("BasicQOL stock_view")
    logger(...)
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
    BasicQOL.shop_list.rebuild()
    -- the guide's label names the view now in force
    if type(UpdateButtonGuide) == "function" then pcall(UpdateButtonGuide, true) end
    Log("view", VIEWS[S.view].text)
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  -- the shop filter's reset on OnShopInit / FinalizeMenu drops the script side's view too
  on("OnShopInit", function(nxt, ...)
    local r = table.pack(nxt(...))
    S.view = 1
    return table.unpack(r, 1, r.n)
  end)

  on("FinalizeMenu", function(nxt, ...)
    S.view = 1
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- X on the item list steps the view; the game's usage balloon is never opened from it
  on("OnFunction", function(nxt, fn, ...)
    if fn == USAGE_FUNCTION and S.list_guide_on then
      -- the buy list's busy answer (890_shop_list.lua)
      local busy, why = VRFW.menu.busy()
      if busy then
        Log("X ignored:", why)
      else
        Step()
      end
      return
    end
    return nxt(fn, ...)
  end)

  -- X works while the list's button guide is up (UpdateButtonGuide(true)), as the guide shows it
  on("UpdateButtonGuide", function(nxt, list_mode, ...)
    S.list_guide = list_mode and true or false
    S.list_guide_on = S.list_guide
    local r = table.pack(nxt(list_mode, ...))
    S.list_guide = false
    return table.unpack(r, 1, r.n)
  end)

  if VRFW.footer_prompts ~= nil then
    -- one X prompt per view, in place of the game's «Cómo se usa» entry (appended on a row without it); asked at every
    -- guide set, which the game redoes on each focus change
    for k, view in ipairs(VIEWS) do
      VRFW.footer_prompts.add({
        name = "BasicQOL.StockView." .. view.text,
        menu = STEM,
        text = VRFW.crc32(view.text),
        icon = USAGE_GLYPH,
        replaces = USAGE_GLYPH,
        command = FUNC4,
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
