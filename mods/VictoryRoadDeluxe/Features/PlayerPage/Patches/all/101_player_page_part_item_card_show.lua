-- lua_patch.scope: lazy

-- The player page piece «item_card_show» (item card).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_item_card_show(E)
  local G, IC, C, Exists, Opened, PlayerPageWrap, Cmd, Pack = E.G, E.IC, E.C, E.Exists, E.Opened, E.PlayerPageWrap, E.Cmd, E.Pack
-- Player page block (player_page.lua): when the item card shows, its page turns and the screen hooks that feed it.
    -- Writes the shown page into the card (its text, its icons).
    function G.item_card_text()
      if #G.icPages == 0 or not Exists(IC.layer) or Opened(IC.layer, 0) ~= true then
        return
      end
      if IC.text_on_icons then
        Cmd(C.TEXT_VIS, IC.layer, 3138144965 --[[_text_parameter01]], false, 0)
        G.try("item_card_page_icons")
        return
      end
      local body = G.icPages[G.icPage] or G.icBonus
      Cmd(C.SET_TEXT, IC.layer, 3138144965 --[[_text_parameter01]], body, 0)
      -- The text node only on a page that writes in it (the game's bonus line never shows under the effect page).
      Cmd(C.TEXT_VIS, IC.layer, 3138144965 --[[_text_parameter01]], body ~= "", 0)
      G.try("item_card_page_icons")
    end

    -- True while menu input `k` is on, on either menu controller (asked only in a frame with input news).
    local function Pressed(k)
      return VRFW.input_news.down(k)
    end

    -- Reads the frame's input while a paged card shows (the picker's script reads it while the picker is up).
    function G.item_card_input()
      if G.icPreviewing or not G.item_card_pageable() then
        return
      end
      local dir
      if IC.pager ~= nil and IC.pager.style == "ycycle" then
        dir = Pressed(3421673595 --[[CMD_FUNC3]]) and 1 or 0
      else
        dir = (Pressed(1970176280 --[[CMD_FUNCL2]]) and -1) or (Pressed(2704260807 --[[CMD_FUNCR2]]) and 1) or 0
      end
      if dir ~= 0 then
        G.item_card_turn_page(dir)
      end
    end

    function G.item_card_pageable()
      return G.item_card_paged() and G.item_card_on() and Exists(IC.layer)
        and Opened(IC.layer, 0) == true and Cmd(C.IS_VIS, IC.layer, 0) == true
    end

    -- One page back (-1) or forward (1), wrapping, with the game's page switch sound.
    function G.item_card_turn_page(dir)
      G.icPage = (G.icPage - 1 + dir) % #G.icPages + 1
      VRFW.host.command(1917805374 --[[CMND_SND_PLAY_SE]], 1228648509 --[[sy0027]])
      G.item_card()
      G.item_card_text()
    end

    -- Lays the card out once its layer opened after the last fill.
    function G.item_card_pending()
      if G.itemCardPending and G.item_card_on() then
        G.item_card()
        G.item_card_page_icons()
        if not G.itemCardPending and not IC.no_player and G.itemCardLast ~= nil
            and type(SetupEquipInfoWindow) == "function" then
          pcall(SetupEquipInfoWindow, G.itemCardLast)
        end
      end
    end

    if not IC.no_player then
      PlayerPageWrap("GetEquipParamTextOneLine", function(orig)
        return function(item, idx, ...)
          local ok, s = orig(item, idx, ...)
          if ok == true and type(s) == "string" then
            local okS, signed = pcall(G.signed_bonus, s)
            if okS and type(signed) == "string" then
              s = signed
            end
          end
          return ok, s
        end
      end)
      PlayerPageWrap("GetEquipParamText", function(orig)
        return function(item, ...)
          if not G.item_card_on() or type(GetEquipParamTextOneLine) ~= "function" then
            return orig(item, ...)
          end
          local parts = {}
          for k = 0, 7 do
            local ok, s = GetEquipParamTextOneLine(item, k)
            if ok == true and type(s) == "string" and s ~= "" then
              parts[#parts + 1] = s
            end
          end
          G.icBonus = table.concat(parts, IC.bonus_gap)
          return G.icBonus
        end
      end)
      PlayerPageWrap("SetVisibleEquipInfoWindow", function(orig)
        return function(on, ...)
          G.try("item_card_subscribe")
          local r = Pack(orig(on, ...))
          if on ~= true then
            G.item_card_hide()                    -- nothing focused: the rows' own look, no card
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end

    -- The equip slot 1..4 of an item by its category (nil: not equipment).
    function G.item_card_slot(item)
      local category = VRFW.host.command(1883585771 --[[CMND_GET_ITEM_PARAM]], item, IC.item_param_category)
      return IC.set_icons.slot_of_category[tonumber(category) or 0]
    end

    -- Shows the card of `item` after the game filled the card layer (name, icon, chips); base is the item it would
    -- replace (0 = an empty slot, nil = it is the worn one).
    function G.item_card_show(item, base)
      if item ~= G.icShown then
        G.icPage = 1                          -- another item: its first page
      end
      G.icShown = item
      G.icWornSwap = base ~= nil and {from = base ~= 0 and base or nil, to = item} or nil
      if IC.prio_above_card and Exists(IC.layer) then
        G.icPrioBase = tonumber((VRFW.host.menu_command(1018283794 --[[CMND_GET_DRAW_PRIORITY]], IC.layer, 0))) or G.icPrioBase
      end
      if G.item_card_on() then
        G.try("item_card_pages", item)          -- after the fill: G.icBonus is the item's bonus row
        G.try("item_card")
        G.try("item_card_text")
      end
      if IC.rows ~= false then
        G.try("item_card_rows", item, base)
      end
    end

    -- Hides the card (nothing focused or hovered).
    function G.item_card_hide()
      G.icPages, G.icShown, G.icWornSwap = {}, nil, nil
      if IC.text_on_icons and Exists(IC.layer) and Opened(IC.layer, 0) == true then
        Cmd(C.TEXT_VIS, IC.layer, 3138144965 --[[_text_parameter01]], true, 0)   -- another item: the game's own line
      end
      if IC.rows ~= false then
        G.try("item_card_rows", nil)
      end
      G.try("item_card_page_icons")
    end

    if not IC.no_player then
      -- Follows the item picker's hovered item and its page turns (item_card_list.lua).
      function G.item_card_subscribe()
        if G.icSubscribed or type(VRFW.menu_event) ~= "table" then
          return
        end
        G.icSubscribed = VRFW.menu_event.on(IC.picker_event, IC.menu, IC.picker_owner, function(item)
          item = tonumber(item)
          if item == nil then
            return
          end
          if item < 0 then
            G.icPreviewing = false
            G.item_card_preview_end()
          else
            G.icPreviewing = true
            G.item_card_preview(item)
          end
          G.try("bars")
        end)
        VRFW.menu_event.on(IC.picker_page_event, IC.menu, IC.picker_owner, function(dir)
          dir = tonumber(dir)
          if dir ~= nil and G.item_card_pageable() then
            G.item_card_turn_page(dir)
          end
        end)
      end
      PlayerPageWrap("OnInit", function(orig)
        return function(...)
          local r = Pack(orig(...))
          G.try("item_card_subscribe")
          return table.unpack(r, 1, r.n)
        end
      end)

      -- The item the hovered item would replace (0 = an empty slot).
      function G.item_card_replaced(item)
        local slot = G.item_card_slot(item)
        if slot == nil then
          return 0
        end
        if type(G.hdl) ~= "number" or type(GetCharaEquipmentIds) ~= "function" then
          return G.itemCardLast or 0
        end
        local okIds, ids = pcall(GetCharaEquipmentIds, G.hdl)
        return okIds and type(ids) == "table" and ids[slot] or 0
      end

      -- Back from the picker: an equip or remove there changed the player and the slot.
      PlayerPageWrap("OnChangeLayerGroup", function(orig)
        return function(group, ...)
          local r = Pack(orig(group, ...))
          if group == IC.select_group then
            G.icLaidOut = nil                       -- laid out again once after the picker (G.item_card)
          end
          if group == IC.select_group and type(UpdateEquipItemInfo) == "function" then
            G.icPreviewing = false
            pcall(UpdateEquipItemInfo)
          end
          return table.unpack(r, 1, r.n)
        end
      end)

      -- The card of the picker's hovered item, against the item it would replace.
      function G.item_card_preview(item)
        if item == nil or item == 0 then
          G.item_card_hide()
          return
        end
        if type(G.hdl) == "number" then
          local ok, v = pcall(G.values, G.hdl)
          if ok and type(v) == "table" then
            G.vals = v
          end
        end
        G.try("item_card")
        -- The picker's own script filled its card, not this screen's: the bonus row read again.
        if type(GetEquipParamText) == "function" then
          pcall(GetEquipParamText, item)
        end
        G.item_card_show(item, G.item_card_replaced(item))
      end
      -- The picker closed: the card of the focused slot's item again.
      function G.item_card_preview_end()
        if G.itemCardLast ~= nil and G.itemCardLast ~= 0 then
          G.try("item_card")
          G.item_card_show(G.itemCardLast, nil)
        else
          G.item_card_hide()
        end
      end

      PlayerPageWrap("SetupEquipInfoWindow", function(orig)
        return function(item, ...)
          G.try("item_card_subscribe")
          G.itemCardLast = item
          if G.item_card_on() then
            G.try("item_card")                   -- The nodes come first: the fill draws the texts and icons where they are.
          end
          local r = Pack(orig(item, ...))
          G.item_card_show(item, nil)
          return table.unpack(r, 1, r.n)
        end
      end)
    else
      -- A screen without a player (inventory, shop): the card follows the game's own show and hide of its layer.
      function G.item_card_watch()
        if G.icWatched then
          return
        end
        G.icWatched = true
        -- Every call goes on with exactly the arguments it got.
        VRFW.host.hook_command(C.VIS, function(nxt, cmd, layer, ...)
          local r = Pack(nxt(cmd, layer, ...))
          if IC.layers_set[layer] and layer == IC.layer and G.icShown ~= nil then
            G.try("item_card_page_icons")
          end
          return table.unpack(r, 1, r.n)
        end, "VictoryRoadDeluxe.item_card", { menu = true })
      end
      PlayerPageWrap("SetupItemPositionIcon", function(orig)
        return function(layer, k, item, ...)
          local r = Pack(orig(layer, k, item, ...))
          if IC.layers_set[layer] and type(item) == "number" and item ~= 0 then
            G.try("item_card_watch")
            IC.layer = layer
            G.item_card_layer = layer
            G.item_card_show(item, nil)
          end
          return table.unpack(r, 1, r.n)
        end
      end)
      PlayerPageWrap("ClearItemPositionIcon", function(orig)
        return function(layer, ...)
          local r = Pack(orig(layer, ...))
          if IC.layers_set[layer] and layer == IC.layer and G.icShown ~= nil then
            G.item_card_hide()
          end
          return table.unpack(r, 1, r.n)
        end
      end)
    end
end
