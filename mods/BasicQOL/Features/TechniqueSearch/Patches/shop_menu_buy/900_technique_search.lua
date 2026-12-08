-- Technique name search of the shop: the search key opens the game's text entry in the special move and aura tabs;
-- the tab then lists the moves whose name holds the text (Features/ShopFilters/Scripts/shop_filter.lua keeps the rows).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.technique_search == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.TechniqueSearch."
  local SEARCHABLE_TABS = { [16] = true, [17] = true } -- special moves, auras
  local BUSY_MENUS = { "sub_window", "general_window", "item_filter_menu", "personal_plate_menu" }

  local S = { query = "", co = nil, held = true, ids = nil }
  BasicQOL.technique_search = S

  local function hash(name)
    local v = S.ids and S.ids[name]
    if v == nil then
      S.ids = S.ids or {}
      v = VRFW.crc32(name)
      S.ids[name] = v
    end
    return v
  end

  local LOG_NAME = "BasicQOL technique_search"
  local function Log(...)
    BasicQOL.text_search.log(LOG_NAME, ...)
  end

  local function CurrentTab()
    local ok, s = pcall(GetCurrentSlotType)
    if ok and type(s) == "number" then
      return s
    end
    return -1
  end

  -- the shop filter's tab rebuild (graft basicqol_shop_filter), else the same three calls
  local function RebuildTab()
    if type(BasicQOL.shop_filter) == "table" and type(BasicQOL.shop_filter.refresh) == "function" then
      BasicQOL.shop_filter.refresh()
      return
    end
    funcLuaMenuCommand(VRFW.commands.LIST_BIND_TABS, hash("cmn06_20_list_tab_item"), hash("shop01_01_list_base"))
    funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_ROW, hash("shop01_01_list_base"), 0)
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, hash("shop01_02_list_item"), 0, true)
  end


  -- what a confirmed text does in the shop
  local function Apply(query, text)
    if query == "" then
      S.query = ""
      VRFW.host.command(VRFW.commands.BASICQOL_SHOP_NAME_SET)
      RebuildTab()
      return
    end
    local r = table.pack(VRFW.host.command(VRFW.commands.BASICQOL_SHOP_NAME_ITEMS))
    local total = type(r[1]) == "number" and r[1] or 0
    local keep = {}
    for i = 2, 1 + total do
      local id = r[i]
      if type(id) == "number" and BasicQOL.text_search.move_name(id):find(query, 1, true) ~= nil then
        keep[#keep + 1] = id
      end
    end
    Log("search", query, "moves", total, "found", #keep)
    if #keep == 0 then
      BasicQOL.text_search.refuse()
    else
      local live = VRFW.host.command(VRFW.commands.BASICQOL_SHOP_NAME_SET, table.unpack(keep))
      if live == true then
        S.query = text
        RebuildTab()
      else
        Log("search not applied: the shop tab hook is off")
        BasicQOL.text_search.refuse()
      end
    end
  end

  local function Search()
    BasicQOL.text_search.search(hash("shop_menu"), S.query, Apply, LOG_NAME)
  end


  local function CanOpen()
    if not SEARCHABLE_TABS[CurrentTab()] or (type(BasicQOL.shop_filter) == "table" and BasicQOL.shop_filter.CO ~= nil) then
      return false
    end
    if funcLuaCommand(VRFW.commands.BRIGHT_IS_FADE) == true then
      return false
    end
    for _, m in ipairs(BUSY_MENUS) do
      if funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, hash(m)) == true then
        return false
      end
    end
    return true
  end

  local function Resume()
    BasicQOL.text_search.resume(S, hash("shop_menu"), LOG_NAME)
  end

  local function Tick()
    if S.co ~= nil then
      Resume()
      return
    end
    local down = BasicQOL.menu_key.held(hash("CMD_BASICQOL_TECHNIQUE_SEARCH"))
    local press = down and not S.held
    S.held = down
    if press and CanOpen() then
      S.co = coroutine.create(Search)
      Resume()
    end
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  on("OnShopInit", function(nxt, ...)
    local r = table.pack(nxt(...))
    S.query, S.co, S.held = "", nil, true
    return table.unpack(r, 1, r.n)
  end)

  on("FinalizeMenu", function(nxt, ...)
    S.query, S.co = "", nil
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- frame-calls: the search key is asked of the game only on input news (BasicQOL.menu_key); the search itself runs
  -- only after a press
  on("Step", function(nxt, ...)
    local r = table.pack(nxt(...))
    local ok, err = pcall(Tick)
    if not ok then
      Log("tick error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end)

  -- "<key> Search" at the end of the list's button guide (UpdateButtonGuide(true)) in the searchable tabs
  on("UpdateButtonGuide", function(nxt, list_mode, ...)
    S.list_guide = list_mode and true or false
    local r = table.pack(nxt(list_mode, ...))
    S.list_guide = false
    return table.unpack(r, 1, r.n)
  end)

  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "BasicQOL.TechniqueSearch",
      menu = STEM,
      text = VRFW.crc32("basicqol_technique_search"),
      icon = VRFW.crc32("basicqol_technique_search_key"),
      command = VRFW.crc32("CMD_BASICQOL_TECHNIQUE_SEARCH"),
      order = 100,
      when = function()
        return S.list_guide == true and SEARCHABLE_TABS[CurrentTab()] == true
      end,
    })
    -- the same two guides as BasicQOL's technique preview (one attach per screen takes them all)
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide",
      { VRFW.crc32("mainmenu01_06_base_button_guide"), VRFW.crc32("shopmenu01_06_base_button_guide") })
  end
end
