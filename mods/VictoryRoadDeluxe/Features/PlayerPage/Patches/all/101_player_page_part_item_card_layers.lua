-- lua_patch.scope: lazy

-- The player page piece «item_card_layers» (item card).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_item_card_layers(E)
  local G, IC, C, Exists, Opened, Ready, PlayerPageWrap, Cmd, Pack = E.G, E.IC, E.C, E.Exists, E.Opened, E.Ready, E.PlayerPageWrap, E.Cmd, E.Pack
-- Player page block (player_page.lua): the item card's added layers, the body, the icon instances and the pager.
    G.EQ_ICON = VRFW.name_ids.victoryroaddeluxe_item_card_icons
    table.insert(G.HOST_LAYERS, G.EQ_ICON)
    G.icReady = {}
    G.icLook = {}                                          -- layer:instance -> the look IconSlot last sent (LookKey)
    G.icRgb = {}                                           -- layer:instance:node -> the forced text colour (nil = none)

    -- The served theme's palette colour `key` as 0xRRGGBB, nil without a served theme.
    function G.item_card_theme_rgb(key)
      if key == nil then
        return nil
      end
      local r, g, b = VRFW.host.command(VRFW.commands.VRFW_THEME_COLOR, key)
      if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
        return nil
      end
      return r * 65536 + g * 256 + b
    end
    -- The ready-key of a layer instance.
    local function ReadyKey(l, k)
      return l .. ":" .. k
    end

    G.EQ_ICON_MESHES = {VRFW.name_ids._win_item01, VRFW.name_ids._win_item_base01, VRFW.name_ids._icon_item_dmy01, VRFW.name_ids._icon_item_dmy02,
      VRFW.name_ids._icon_position_dmy01, VRFW.name_ids._icon_position_dmy02, VRFW.name_ids._base_equip01, VRFW.name_ids._gtxt_equip01,
      VRFW.name_ids._num_equip_dmy01, VRFW.name_ids._base_have01, VRFW.name_ids._icon_have01, VRFW.name_ids._num_have_dmy01, VRFW.name_ids._item_chr_base01,
      VRFW.name_ids._item_chr_dmy01}
    G.EQ_ICON_TEXTS = {VRFW.name_ids._text_item01, VRFW.name_ids._text_parameter01}
    G.EQ_ICON_PRIMS = {VRFW.name_ids.num_equip01, VRFW.name_ids.num_have01}           -- the card's E / stock numbers
    local M_SLOT, M_ITEM = VRFW.name_ids._win_item_base01, VRFW.name_ids._icon_item_dmy01

    -- One text for what IconSlot sends: the same text means the instance already wears that look.
    local function LookKey(x, y, kind, value, worn, scale, prio)
      local v = value
      if type(value) == "table" then
        local parts = {}
        for i = 1, 4 do
          parts[i] = tostring(value[i])
        end
        v = table.concat(parts, ",") .. "," .. tostring(value.text) .. "," .. tostring(value.style) .. ","
          .. tostring(value.scale) .. "," .. tostring(value.rgb)
      end
      return string.format("%s|%.2f|%.2f|%s|%s|%s|%s", kind, x, y, tostring(v), tostring(worn), tostring(scale),
        tostring(prio))
    end

    -- Shows icon instance `k` at (x, y) as a text, a sprite, a position badge, a slot icon or an item icon. A call with
    -- the look the shown instance already wears sends nothing (every card redraw sent each instance's 15-20 commands
    -- again, up to 1,000 in one frame: owner log 2026-12-09).
    local function IconSlot(k, x, y, kind, value, worn, scale)
      scale = scale or 1
      local L, S = G.EQ_ICON, IC.set_icons
      local rk = ReadyKey(L, k)
      if not Ready(L, k) then
        G.icReady[rk] = nil
        G.icLook[rk] = nil
        return false
      end
      local look = LookKey(x, y, kind, value, worn, scale, G.icPrioBase)
      if G.icReady[rk] and G.icLook[rk] == look and Cmd(C.IS_VIS, L, k) == true then
        return true
      end
      G.icLook[rk] = look
      if not G.icReady[ReadyKey(L, k)] then
        G.icReady[ReadyKey(L, k)] = true
        for _, m in ipairs(G.EQ_ICON_MESHES) do
          Cmd(C.MESH, L, m, false, k)
        end
        for _, t in ipairs(G.EQ_ICON_TEXTS) do
          Cmd(C.TEXT_VIS, L, t, false, k)
          G.icRgb[ReadyKey(L, k) .. ":" .. t] = nil        -- a fresh instance wears its style's own colour
        end
        for _, p in ipairs(G.EQ_ICON_PRIMS) do
          Cmd(VRFW.commands.PRIM_VISIBLE, L, k, p, false)
        end
        Cmd(C.NODE_POS, L, k, IC.base, 0, 0)
        Cmd(C.NODE_POS, L, k, IC.base, 1, 0)
      end
      Cmd(C.MESH, L, M_SLOT, false, k)
      Cmd(C.MESH, L, M_ITEM, false, k)
      for _, t in ipairs(G.EQ_ICON_TEXTS) do
        Cmd(C.TEXT_VIS, L, t, false, k)
      end
      local FX = IC.effect
      local under, over = FX.prio_under, FX.prio_over
      if G.icPrioBase ~= nil then
        under, over = G.icPrioBase + 2, G.icPrioBase + 4
      end
      Cmd(VRFW.commands.SET_DRAW_PRIORITY, L, k, (type(value) == "table" and value.under) and under or over, true)
      if kind == "text" then
        -- The text centred vertically on y.
        local st = FX.styles[value.style] or FX.styles.white
        local sc = value.scale or 1
        Cmd(C.SCALE, L, sc, sc, 1, k)
        local top = y - st.box_h * sc / 2 + (st.dy or 0) * sc
        Cmd(C.POS, L, x - st.at[1] * sc, -top - st.at[2] * sc, 0, k)
        Cmd(C.SET_TEXT, L, st.node, value.text, k)
        -- value.rgb (0xRRGGBB): the whole text's colour; nil = the style's own (set again only when it changes)
        local ck = ReadyKey(L, k) .. ":" .. st.node
        if G.icRgb[ck] ~= value.rgb then
          G.icRgb[ck] = value.rgb
          Cmd(VRFW.commands.TEXT_COLOUR, L, k, st.node, value.rgb ~= nil,
            value.rgb ~= nil and VRFW.text_colour(value.rgb) or 0)
        end
        Cmd(C.TEXT_VIS, L, st.node, true, k)
        Cmd(C.VIS, L, k, true)
        return true
      end
      Cmd(C.SCALE, L, 1, 1, 1, k)
      Cmd(C.POS, L, x, -y, 0, k)
      if kind == "sprite" then
        Cmd(VRFW.commands.SET_SPRITE, L, value[1], value[2], S.slot_swap, 0, k)
        Cmd(C.NODE_POS, L, k, M_SLOT, 0, 0)
        Cmd(C.NODE_POS, L, k, M_SLOT, 1, 0)
        Cmd(C.NODE_SCALE, L, k, M_SLOT, value[3], value[4])
        Cmd(C.MESH, L, M_SLOT, true, k)
        Cmd(C.VIS, L, k, true)
        return true
      end
      if kind == "slot" then
        local atlas, sprite = S.slot_atlas, S.slot_sprites[value]
        if worn then
          atlas, sprite = S.worn_atlas, S.slot_worn_sprites[value]
        end
        Cmd(VRFW.commands.SET_SPRITE, L, atlas, sprite, S.slot_swap, 0, k)
        Cmd(C.NODE_POS, L, k, M_SLOT, 0, 0)
        Cmd(C.NODE_POS, L, k, M_SLOT, 1, 0)
        Cmd(C.NODE_SCALE, L, k, M_SLOT, S.slot_size[1] * scale, S.slot_size[2] * scale)
        Cmd(C.MESH, L, M_SLOT, true, k)
      else
        local n = S.size * scale
        VRFW.host.menu_command(IC.commands.item_icon, L, k, M_ITEM, VRFW.name_ids.icon_item_dmy01, value)
        Cmd(C.NODE_POS, L, k, M_ITEM, 0, 0)
        Cmd(C.NODE_POS, L, k, M_ITEM, 1, 0)
        Cmd(C.NODE_SCALE, L, k, M_ITEM, n, n)
        Cmd(C.MESH, L, M_ITEM, true, k)
      end
      Cmd(C.VIS, L, k, true)
      return true
    end
    G.item_card_icon_slot = IconSlot

    -- The layers of a paged card: the page dots and, on the received item lists, the page guide pill.
    if IC.pager ~= nil then
      G.EQ_DOTS = VRFW.name_ids.victoryroaddeluxe_item_card_dots
      table.insert(G.HOST_LAYERS, G.EQ_DOTS)
      G.EQ_YPAGE = VRFW.name_ids.victoryroaddeluxe_item_card_page_guide
      if IC.pager.style == "ycycle" then
        table.insert(G.HOST_LAYERS, G.EQ_YPAGE)
      end
    end
    PlayerPageWrap("OnSetupLayer", function(orig)
      return function(a1, a2, ...)
        local r = Pack(orig(a1, a2, ...))
        if a1 == G.EQ_ICON or a1 == G.EQ_DOTS or a1 == G.EQ_YPAGE then
          Cmd(C.VIS, a1, a2 or 0, false)
          G.icReady[ReadyKey(a1, a2 or 0)] = nil   -- a new instance (a group opened again): its meshes set up again
          G.icLook[ReadyKey(a1, a2 or 0)] = nil
        end
        if (a2 or 0) == 0 then
          if IC.stack ~= nil and IC.layers_set[a1] then
            Cmd(C.POS, a1, 0, 0, 0, 0)              -- the layer keeps a tall card's place when it opens again
          end
          G.icTall[a1] = nil                        -- the card's nodes are back at the objbin's places (G.item_card)
          if a1 == IC.layer then
            G.icLaidOut = nil
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end)

    -- Shows the pager for `n` pages (hidden below two); false while its layers load.
    function G.item_card_pager(n)
      if IC.pager == nil then
        return true
      end
      if G.icPager == nil and type(VRFW.pager) == "table" and type(VRFW.pager.new) == "function" then
        G.icPager = VRFW.pager.new({layer = G.EQ_DOTS, name = "item card", style = IC.pager.style, guide = G.EQ_YPAGE,
          prio = G.icPrioBase ~= nil and G.icPrioBase + 6 or nil})
      end
      local R = G.icPager
      if R == nil then
        return true
      end
      if n == nil or n < 2 then
        R:hide()
        return true
      end
      local nextPage = G.icPage % n + 1
      local placed = R:show(n, G.icPage, IC.pager.at[1], -IC.pager.at[2], G.icPageNames ~= nil and G.icPageNames[nextPage] or nil)
      -- A card placed elsewhere than the object's layout moves the guide pill with it.
      if placed and IC.pager.pill_shift ~= nil then
        Cmd(C.POS, G.EQ_YPAGE, IC.pager.pill_shift[1], IC.pager.pill_shift[2], 0, 0)
        if G.icPrioBase ~= nil then
          Cmd(VRFW.commands.SET_DRAW_PRIORITY, G.EQ_YPAGE, 0, G.icPrioBase + 6, true)
        end
      end
      return placed
    end

    -- The set's slot icons and pieces in `rect`, left to right and centred, from icon instance `used` on.
    local function SetIcons(used, done, rect)
      local S = IC.set_icons
      local groups, width = {}, 0
      for slot = 1, #S.slot_sprites do
        local pieces = G.icSet.rows[slot]
        if pieces ~= nil and #pieces > 0 then
          groups[#groups + 1] = {slot = slot, pieces = pieces}
          width = width + S.slot_size[1] + #pieces * (S.gap + S.size)
        end
      end
      width = width + math.max(0, #groups - 1) * S.group_gap
      local room = (rect[3] - rect[1]) - 2 * S.margin
      local f = width > 0 and math.min(1, room / width) or 1
      local x = rect[1] + ((rect[3] - rect[1]) - width * f) / 2
      local top = rect[2] + S.row_cy - S.size * f / 2
      local limit = S.page_instances
      for _, grp in ipairs(groups) do
        if used < limit then
          done = IconSlot(used, x, top, "slot", grp.slot, G.icSet.worn[grp.slot] == true, f) and done
          used = used + 1
        end
        x = x + S.slot_size[1] * f
        for _, it in ipairs(grp.pieces) do
          x = x + S.gap * f
          if used < limit then
            done = IconSlot(used, x, top, "item", it[1], it[2], f) and done
            used = used + 1
          end
          x = x + S.size * f
        end
        x = x + S.group_gap * f
      end
      return used, done
    end

    -- Draws the card's sections (texts, the effect chips, the set grid) and the pager; false while a layer loads.
    function G.item_card_page_icons()
      if G.hostShut then
        return true                            -- the host menu closes: nothing of ours opens again
      end
      G.item_card_body()
      local L, limit = G.EQ_ICON, IC.set_icons.page_instances
      if not Exists(L) then
        return true
      end
      local used, done = 0, true
      local shown = G.item_card_on() and #G.icPages > 0 and Exists(IC.layer) and Cmd(C.IS_VIS, IC.layer, 0) == true
      local function Draw(make, rect)
        local ok, items = pcall(make, rect)
        for _, it in ipairs(ok and items or {}) do
          if used < limit then
            done = IconSlot(used, it.x, it.y, it.kind, it.value) and done
            used = used + 1
          end
        end
      end
      for _, section in ipairs(shown and G.item_card_sections() or {}) do
        if section.line ~= nil then
          Draw(G.item_card_line_items, section)
        end
        if section.kind == "stats" then
          Draw(G.item_card_stat_items, section.rect)
        elseif section.kind == "effect" and G.icEffect ~= nil then
          Draw(G.item_card_effect_items, section.rect)
        elseif section.kind == "set" then
          if IC.text_on_icons then
            Draw(G.item_card_title_items, section.rect)
          end
          if type(G.icSet) == "table" then
            used, done = SetIcons(used, done, section.rect)
          end
        end
      end
      for k = used, limit - 1 do
        if Opened(L, k) == true then
          Cmd(C.VIS, L, k, false)
        end
      end
      if not G.item_card_pager(shown and #G.icPages or nil) then
        done = false
      end
      if not done then
        G.itemCardPending = true
      end
      return done
    end

    -- The width in px of `text` in the card's bonus box (VRFW.text_fold.measure), nil without an answer.
    function G.item_card_text_width(text)
      local w = VRFW.text_fold.measure(IC.layer, 0, VRFW.name_ids._text_parameter01, text)
      return (w ~= nil and w > 0) and w or nil
    end
end
