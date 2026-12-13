-- lua_patch.scope: lazy

-- The player page piece «item_card_stat_rows» (item card).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_item_card_stat_rows(E)
  local G, IC, C, Exists, Opened, Cmd = E.G, E.IC, E.C, E.Exists, E.Opened, E.Cmd
-- Player page block (player_page.lua): the stats panel under the focused item (row deltas, segments, labels, boxes).
    -- A stat change read from the game as a signed number (0 when it is out of any stat's range).
    function G.signed_stat(v)
      v = tonumber(v) or 0
      if v > 0x7FFFFFFF then
        v = v - 0x100000000
      end
      if v < -IC.stat_change_max or v > IC.stat_change_max then
        return 0
      end
      return v
    end

    -- The item's own stat `si` (the game's equip parameter).
    local function ItemStat(it, si)
      if it == nil or it == 0 then
        return 0
      end
      local has, v = VRFW.host.command(2207870782 --[[CMND_GET_EQUIP_PARAM]], it, si)
      return has ~= false and G.signed_stat(v) or 0
    end

    -- The stat points the page_stat_bonus host adds to the shown player (the equipment's affinity and sets, as the match
    -- adds them; equip parameter order), with `item` worn in `slot` when given; nil without a player.
    local function StatBonus(item, slot)
      local page = VictoryRoadDeluxe.page
      if type(G.hdl) ~= "number" or type(page) ~= "table" or page.stat_bonus == nil then
        return nil
      end
      return page.stat_bonus(G.hdl, item, slot)
    end

    -- The stats panel's row changes under the focused item: base is the item it replaces (nil = it is the worn one).
    function G.item_card_rows(item, base)
      local delta = nil
      if base ~= nil and base == item then
        base = nil
      end
      -- The bonus as worn now, then with the focused item worn (base nil: the focused item is the worn one, taken off).
      local now = StatBonus()
      local bonus = nil
      if now ~= nil then
        bonus = {}
        for g = 1, 8 do
          bonus[g] = G.signed_stat(now[G.STAT[g] + 1])
        end
      end
      -- The row label «+own / +bonus» adds up to what the focused item gives the row (owner 2026-12-04): its own stat
      -- (G.rowItemStat) and the bonus points it brings into its slot, its affinity and the set tiers it completes
      -- (G.rowEquip: the bonus with it worn minus the bonus with the slot empty).
      local itemStat, equip = nil, nil
      -- The item's total per stat is its stats plus the bonus points it brings into its slot, as the header boxes show.
      local total = nil
      if item ~= nil and item ~= 0 and G.item_card_on() and IC.rows ~= false then
        local slot = G.item_card_slot(item) or 0
        local empty = StatBonus(0, slot)
        local with = base == nil and now or StatBonus(item, slot)
        for si = 0, 7 do
          local brings = 0
          if empty ~= nil and with ~= nil then
            brings = G.signed_stat(with[si + 1]) - G.signed_stat(empty[si + 1])
          end
          local stat = ItemStat(item, si)
          local own = stat + brings
          local d = own
          if base ~= nil then
            local change = 0
            if now ~= nil and with ~= nil then
              change = G.signed_stat(with[si + 1]) - G.signed_stat(now[si + 1])
            end
            d = stat - ItemStat(base, si) + change
          end
          for g = 1, 8 do
            if G.STAT[g] == si then
              if d ~= 0 then
                delta = delta or {}
                delta[g] = d
              end
              if own ~= 0 then
                total = total or {}
                total[g] = own
              end
              if stat ~= 0 then
                itemStat = itemStat or {}
                itemStat[g] = stat
              end
              if brings ~= 0 then
                equip = equip or {}
                equip[g] = brings
              end
            end
          end
        end
      end
      G.rowTotal, G.rowItemStat, G.rowEquip = total, itemStat, equip
      -- A stat shown at the game's minimum 1 can be below it (a drained stat); G.vals hold the bonus points too.
      local raw = nil
      local page = VictoryRoadDeluxe.page
      if delta ~= nil and G.vals ~= nil and type(G.hdl) == "number" and type(page) == "table" and page.stat_sum ~= nil then
        for g in pairs(delta) do
          local b = bonus ~= nil and bonus[g] or 0
          if (G.vals[g] or 0) - b <= 1 then
            local sum = page.stat_sum(G.hdl, G.STAT[g])
            raw = raw or {}
            raw[g] = sum ~= nil and sum + b or nil
          end
        end
      end
      G.rowDelta, G.rowOwn, G.rowRaw = delta, base == nil, raw
    end

    -- A row's shown value before and after the focused item and the change; nil when it does not change (both kept at
    -- the game's minimum 1).
    function G.row_state(g, v)
      local d = G.rowDelta ~= nil and G.rowDelta[g] or nil
      if d == nil or d == 0 or type(v) ~= "number" then
        return nil
      end
      local sum = G.rowRaw ~= nil and G.rowRaw[g] or v
      local old, new = v, math.max(1, sum + d)
      if G.rowOwn then
        old, new = math.max(1, sum - d), v
      end
      if new == old then
        return nil
      end
      return old, new, new - old
    end

    -- Sets each row's number and its colour by its state, drawn only when the state changes.
    G.rowMarkKey = {}
    function G.item_card_row_marks(change, shown)
      local R = IC.row_mark
      G.numBase = G.numBase or {}
      for g = 1, 8 do
        local c = change ~= nil and change[g] or nil
        local value = shown ~= nil and shown[g] or (G.vals[g] or 0)
        local key = tostring(c) .. "/" .. tostring(value)
        if key ~= G.rowMarkKey[g] and Exists(G.NUM) and Opened(G.NUM, g - 1) == true then
          local k = G.GROUP_ROW[g]
          local gs, ga = G.gain_sprite(k)
          Cmd(VRFW.commands.SET_SPRITE, G.BAR, ga, gs, G.GG.SLOT_GAIN_QUAD, 0, k)
          -- The number's own colour, read once before its first tint (as the game's SetPrimitiveGrayout reads it).
          if G.numBase[g] == nil then
            local r, gg, b = VRFW.host.menu_command(IC.commands.prim_color_get, G.NUM, g - 1, G.CHART_NUMBERS.style)
            if type(r) == "number" and type(gg) == "number" and type(b) == "number" then
              G.numBase[g] = {r, gg, b}
            end
          end
          local tint = G.chart_ink_rgb ~= nil and G.chart_ink_rgb() or G.numBase[g]   -- unchanged rows: the theme's ink
          if c ~= nil then
            tint = R.colour[c > 0 and "raise" or "lower"]
          end
          if tint ~= nil then
            VRFW.host.menu_command(855211291 --[[CMND_SET_PRIM_COLOR]], G.NUM, g - 1, G.CHART_NUMBERS.style, tint[1], tint[2], tint[3])
          end
          local prim = Cmd(1927054058 --[[CMND_SEARCH_PRIM_INDEX]], G.NUM, g - 1, G.CHART_NUMBERS.style)
          Cmd(VRFW.commands.PRIM_VALUE, G.NUM, g - 1, prim, value)
          Cmd(VRFW.commands.PRIM_VISIBLE, G.NUM, g - 1, G.CHART_NUMBERS.style, true)
          G.rowMarkKey[g] = key
        end
      end
    end

    -- Hides the icon layer's instances first..last that no part uses; false while the layer loads.
    local function HideUnused(L, first, last)
      for i = first, last do
        if Opened(L, i) == true then
          Cmd(C.VIS, L, i, false)
        end
      end
      return Cmd(C.LOADING, L) ~= true
    end

    -- Draws the delta segments (G.bars hands their screen rects {x, y, w, h, raise} every frame).
    function G.delta_segment(segs)
      local R, S = IC.row_mark, IC.set_icons
      local parts = {}
      for _, sg in ipairs(segs or {}) do
        parts[#parts + 1] = string.format("%.0f %.0f %.0f %s", sg[1], sg[2], sg[3], tostring(sg[5]))
      end
      local key = table.concat(parts, "|")
      if key == G.segKey then
        return
      end
      local L = G.EQ_ICON
      if not Exists(L) then
        return
      end
      local B = R.delta.band
      local k, done = R.delta.first, true
      for _, sg in ipairs(segs or {}) do
        if sg[3] >= 1 and k < S.instances then
          local sp = {IC.effect.atlas, CALC_CRC(sg[5] and R.delta.raise or R.delta.lower), sg[3], sg[4] * B[2]}
          done = G.item_card_icon_slot(k, sg[1], sg[2] + sg[4] * B[1], "sprite", sp) and done
          k = k + 1
        end
      end
      done = HideUnused(L, k, R.delta.first + R.delta.count - 1) and done
      G.segKey = done and key or nil
      if not done then G.layoutWaits = true end   -- drawn again at the next layout pass while its layer loads
    end

    -- The text of a signed number: «+N» or «-N».
    local function Signed(n)
      return (n < 0 and "-" or "+") .. tostring(math.abs(n))
    end

    -- Draws each row's label «+own / +bonus» on the icon layer's instances after the page icons, as small texts: the
    -- focused item's own stat (G.rowItemStat) in green / red, then the bonus points it brings (G.rowEquip) in the served
    -- theme's contrast colour (label.equip_colour; without a theme the game's ink tag label.equip); a zero part is left
    -- out. `shown` nil hides them (no item preview).
    function G.item_card_delta_labels(shown)
      local L, S, R = G.EQ_ICON, IC.set_icons, IC.row_mark
      local own = shown ~= nil and G.rowItemStat or nil
      local bonus = shown ~= nil and G.rowEquip or nil
      local parts = {}
      for g = 1, 8 do
        parts[g] = tostring(own ~= nil and own[g] or "") .. "/" .. tostring(bonus ~= nil and bonus[g] or "")
      end
      local key = table.concat(parts, "|")
      if key == G.labelKey or not Exists(L) then
        return
      end
      local k = S.page_instances or S.instances
      local last = (R.delta.first or S.instances) - 1
      local done = true
      local rgb = G.item_card_theme_rgb(R.label.equip_colour)
      local st = IC.effect.styles.white
      for g = 1, 8 do
        local v = own ~= nil and own[g] or nil
        local n = bonus ~= nil and bonus[g] or nil
        if (v ~= nil or n ~= nil) and k <= last then
          local row = G.GROUP_ROW[g]
          local col, r = math.floor(row / 4), row % 4
          -- The bars' origin (the chart base at G.CHART_AT), as the delta segments.
          local x = G.CHART_AT[1] + G.ROW_X0[col] + R.label.dx
          local y = G.CHART_AT[2] - G.ROW_Y[r] + R.label.dy
          if v ~= nil then
            local text = Signed(v)
            local value = {text = (v > 0 and R.label.plus or R.label.minus) .. text .. "[C]", style = "white", scale = R.label.scale}
            done = G.item_card_icon_slot(k, x, y, "text", value) and done
            k = k + 1
          end
          if v ~= nil and n ~= nil then
            -- The bonus part starts right after the own part.
            local text = Signed(v)
            local w = tonumber((VRFW.host.menu_command(3549540977 --[[CMND_GET_MENU_TEXT_RECT_SIZE]], IC.layer, 0, st.node, text)))
            if w == nil or w <= 0 then
              w = #text * st.char_px
            end
            x = x + (w + R.label.equip_gap) * R.label.scale
          end
          if n ~= nil and k <= last then
            local add = (v ~= nil and "/ " or "") .. Signed(n)
            local value = {text = rgb ~= nil and add or (R.label.equip .. add .. "[C]"), style = "white", scale = R.label.scale, rgb = rgb}
            done = G.item_card_icon_slot(k, x, y, "text", value) and done
            k = k + 1
          end
        end
      end
      done = HideUnused(L, k, last) and done
      G.labelKey = done and key or nil
      if not done then G.layoutWaits = true end   -- drawn again at the next layout pass while its layer loads
    end

    -- One dark tab per stat the focused item changes, with its stat icon and its signed total.
    function G.item_card_stat_boxes(total)
      local B, P = IC.stat_boxes, IC.stat_box_plate
      local L = G.EQ_ICON
      if type(B) ~= "table" or type(P) ~= "table" or not Exists(L) then
        return
      end
      local parts = {}
      for g = 1, 8 do
        parts[g] = tostring(total ~= nil and total[g] or "")
      end
      local key = table.concat(parts, "|")
      if key == G.boxKey then
        return
      end
      local E = IC.effect
      local list, width = {}, 0
      for g = 1, 8 do
        local v = total ~= nil and total[g] or nil
        local stat = G.CHART_NUMBERS.stats.words[G.STAT[g] + 1]
        local icon = stat ~= nil and G.CHART_NUMBERS.stats.icons[stat] or nil
        if v ~= nil and v ~= 0 and icon ~= nil then
          -- the tab's own white text style (owner 2026-11-29: white, not the rows' green / red tags)
          local text = (v > 0 and "+" or "-") .. tostring(math.abs(v))
          local digits = #tostring(math.abs(v)) + 1
          local w = B.pad + B.icon + B.gap + digits * B.char_px + B.pad
          list[#list + 1] = {icon = icon, text = text, w = w}
          width = width + w + (#list > 1 and B.spacing or 0)
        end
      end
      local rect = IC.rect
      local x = B.align == "right" and rect[3] - B.margin - width or rect[1] + B.margin
      local top = rect[2] - B.h + B.overlap
      local k, done = B.first, true
      local Slot = G.item_card_icon_slot
      for _, b in ipairs(list) do
        if k + 2 < B.first + B.count then
          -- The plate draws under the icon and the number (the same layer: the draw priority orders them).
          done = Slot(k, x, top, "sprite", {P.atlas, P.sprite, b.w, B.h, under = true}) and done
          done = Slot(k + 1, x + B.pad, top + (B.h - B.overlap - B.icon) / 2, "sprite",
            {E.atlas, CALC_CRC(string.format(G.CHART_NUMBERS.stats.icon_sprite, b.icon)), B.icon, B.icon}) and done
          done = Slot(k + 2, x + B.pad + B.icon + B.gap, top + (B.h - B.overlap) / 2, "text",
            {text = b.text, style = "white", scale = B.text_scale}) and done
          k = k + 3
        end
        x = x + b.w + B.spacing
      end
      done = HideUnused(L, k, B.first + B.count - 1) and done
      G.boxKey = done and key or nil
      if not done then G.layoutWaits = true end   -- drawn again at the next layout pass while its layer loads
    end
end
