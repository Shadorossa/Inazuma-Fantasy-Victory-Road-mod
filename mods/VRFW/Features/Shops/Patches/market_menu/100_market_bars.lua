if VRFW.host ~= nil then
  local LIST = 536841765                   -- shop01_21_market_list_item
  local ENTRY_TABLES = {"t", "t2", "t3", "t4", "t5", "t8"}
  -- the entry tables of a row's sprites in shop01_21: t4 the background (mesh list_base_l01), t8 the icon (icon_list_l01)
  local BACKGROUND, ICON = "t4", "t8"
  local ROW_CURSOR_LOCATORS = {3313461902, 993201699}   -- cursor (shop with tokens), the other cursor locator of a row
  local SOUND_REFUSE = VRFW.crc32("sy0003")              -- the retail «not possible» sound
  local state = {bars = nil, extra = {}, locks = {}}

  local function unsigned(id)
    return VRFW.ids.unsigned_or(id, nil)
  end

  local log = VRFW.logger.new("VRFW market bars")

  -- the shops the mods created or changed, in registry order:
  -- { key, id, new, hidden, total, name_text, market_art (0 = no Market bar), market_order, market_lock ("" = the bar
  -- opens the shop, else the text key a press shows), market_background / market_icon (the bar's own sprite crc, 0 = the
  -- art shop's) } each
  local function registry_shops()
    local out = {}
    local count = VRFW.host.command(VRFW.commands.VRFW_REG_COUNT, "shop")
    if type(count) ~= "number" then return out end
    for i = 0, count - 1 do
      local key, id, _, new, _, _, hidden, total, name_text, market_art, market_order, market_lock, background, icon =
        VRFW.host.command(VRFW.commands.VRFW_REG_GET, "shop", i)
      if type(id) == "number" then
        out[#out + 1] = {key = key, id = unsigned(id), new = new, hidden = hidden, total = total,
          name_text = unsigned(name_text), market_art = unsigned(market_art) or 0, market_order = market_order or 0,
          market_lock = type(market_lock) == "string" and market_lock or "",
          market_background = unsigned(background) or 0, market_icon = unsigned(icon) or 0, seq = i}
      end
    end
    return out
  end

  -- shop id -> key of the shops whose every row a mod hides
  local function emptied_shops(shops)
    local out = {}
    for _, s in ipairs(shops) do
      if not s.new and type(s.total) == "number" and type(s.hidden) == "number" and s.total > 0 and s.hidden >= s.total then
        out[s.id] = s.key
      end
    end
    return out
  end

  local function contact_set_shops()
    local out = {}
    local r = table.pack(VRFW.host.command(VRFW.commands.VRFW_SHOP_SCREENS))
    if type(r[1]) ~= "number" then return out end
    for i = 1, r[1] do
      local shop = r[2 * i]
      if type(shop) == "number" then out[unsigned(shop)] = true end
    end
    return out
  end

  -- Answers the set (shop id -> true) of the shops that have a bar in the list.
  local function listed_shops(L)
    local out = {}
    for _, shop in ipairs(L.t) do
      local id = unsigned(shop)
      if id ~= nil then out[id] = true end
    end
    return out
  end

  -- A game bar leaves the list when a mod emptied its shop, or when its shop is redirected to a shop that has its own
  -- bar (it would be a second bar of that shop); a shop that opens a contact set keeps its bar.
  local function leave_replaced_shops(L, shops)
    local emptied, kept = emptied_shops(shops), contact_set_shops()
    local redirected = VRFW.shop_redirect ~= nil and VRFW.shop_redirect.targets(VRFW.host.command) or {}
    local listed = listed_shops(L)
    for k = #L.t, 1, -1 do
      local shop = unsigned(L.t[k])
      local target = redirected[shop]
      local reason = nil
      if not kept[shop] then
        if target ~= nil and listed[target] then
          reason = string.format("shop 0x%08X opens 0x%08X, which has its own bar: its bar leaves the list", shop, target)
        elseif emptied[shop] ~= nil then
          reason = "shop has no row left, its bar leaves the list: " .. tostring(emptied[shop])
        end
      end
      if reason ~= nil then
        log(reason)
        for _, name in ipairs(ENTRY_TABLES) do
          table.remove(L[name], k)
        end
      end
    end
  end

  -- the index of shop `id` in the list, nil when the Market does not list it
  local function entry_of(L, id)
    for k, shop in ipairs(L.t) do
      if unsigned(shop) == id then return k end
    end
    return nil
  end

  -- the shops with a Market bar (VRFW.Shop.MarketBar, resolved by the item build) in bar order
  local function bar_shops(shops)
    local out = {}
    for _, s in ipairs(shops) do
      if s.market_art ~= 0 then out[#out + 1] = s end
    end
    table.sort(out, function(a, b)
      if a.market_order ~= b.market_order then return a.market_order < b.market_order end
      return a.seq < b.seq
    end)
    return out
  end

  -- the declared bars at the top of the list, in bar order: each a copy of the bar of its art shop, opening the new
  -- shop under the new shop's name; a bar already in the list (the list kept from an earlier open) is not added again
  local function add_declared_bars(L, shops)
    local bars = {}
    for _, s in ipairs(bar_shops(shops)) do
      local art = entry_of(L, s.market_art)
      if entry_of(L, s.id) ~= nil then
        art = nil
      elseif art == nil then
        log("market bar: the Market lists no bar of the art shop of", tostring(s.key), ": no bar")
      end
      if art ~= nil then
        local entry = {}
        for _, name in ipairs(ENTRY_TABLES) do entry[name] = L[name][art] end
        entry.t, entry.t5 = s.id, s.name_text
        if s.market_background ~= 0 then entry[BACKGROUND] = s.market_background end
        if s.market_icon ~= 0 then entry[ICON] = s.market_icon end
        bars[#bars + 1] = entry
      end
    end
    for k = #bars, 1, -1 do
      for _, name in ipairs(ENTRY_TABLES) do
        table.insert(L[name], 1, bars[k][name])
      end
    end
    if #bars > 0 then log("market bars added:", #bars) end
  end

  -- shop id -> the text key a press on its locked bar shows (VRFW.Shop.MarketBar `[add.lock]`, resolved by the build)
  local function locked_bars(shops)
    local out = {}
    for _, s in ipairs(shops) do
      if s.market_art ~= 0 and s.market_lock ~= "" then out[s.id] = s.market_lock end
    end
    return out
  end

  -- a press on a locked bar: the refuse sound and the bar's message in an OK window, the shop stays closed
  local function refuse_locked(shop, text_key)
    log("market bar: shop", string.format("0x%08X", shop), "is locked:", text_key)
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, SOUND_REFUSE)
    local text = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.crc32(text_key))
    if type(text) == "string" and text ~= "" then
      VRFW.question.notice(text)
    else
      log("market bar: no text row for", text_key)
    end
  end

  local function hide_extra()
    for index in pairs(state.extra) do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, LIST, index, false)
    end
  end

  VRFW.host.on("market_menu", "OnInit", {id = "VRFW.market_bars", phase = "before", fn = function()
    local L, shops = VRFW.host.hosts.market_menu.L, registry_shops()
    state.locks = locked_bars(shops)
    -- the bars first: their art is read from game bars that may leave next
    add_declared_bars(L, shops)
    leave_replaced_shops(L, shops)
  end})

  -- after what is under the host made its own entries (a mod's bars)
  VRFW.host.on("market_menu", "OnInit", {id = "VRFW.market_bars", phase = "after", fn = function()
    state.bars = #VRFW.host.hosts.market_menu.L.t
  end})

  VRFW.host.on("market_menu", "OnSetupLayer", {id = "VRFW.market_bars", fn = function(nxt, layer, index, ...)
    if layer == LIST and state.bars ~= nil and index >= state.bars then
      state.extra[index] = true
      -- retail setup switches these off per row; CMND_SET_CURSOR_LOCATOR only clears the first GET_CREATE_LAYER_NUM rows
      for _, locator in ipairs(ROW_CURSOR_LOCATORS) do
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_ATTACH_LOCATOR_TRACE, LIST, index, locator, false)
      end
      hide_extra()
      return
    end
    return nxt(layer, index, ...)
  end})

  VRFW.host.on("market_menu", "OnChangeFocus", {id = "VRFW.market_bars", phase = "after", fn = function(_, layer)
    if layer == LIST then hide_extra() end
  end})

  VRFW.host.on("market_menu", "OnDecideFocus", {id = "VRFW.market_bars", fn = function(nxt, layer, index, ...)
    if layer == LIST and state.bars ~= nil and index >= state.bars then return end
    if layer == LIST and type(index) == "number" then
      local shop = unsigned(VRFW.host.hosts.market_menu.L.t[index + 1])
      local text_key = shop ~= nil and state.locks[shop] or nil
      if text_key ~= nil then
        refuse_locked(shop, text_key)
        return
      end
    end
    return nxt(layer, index, ...)
  end})

  VRFW.host.hook_command(VRFW.commands.GET_CREATE_LAYER_NUM, function(nxt, ...)
    local _, layer = ...
    local count = nxt(...)
    if layer == LIST and select("#", ...) == 2 and state.bars ~= nil and type(count) == "number" then
      return math.min(count, state.bars)
    end
    return count
  end, "VRFW.market_bars", {menu = true})
end
