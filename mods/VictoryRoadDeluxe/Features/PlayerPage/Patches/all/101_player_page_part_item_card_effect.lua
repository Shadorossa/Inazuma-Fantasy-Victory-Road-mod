-- lua_patch.scope: lazy

-- The player page piece «item_card_effect» (item card).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_item_card_effect(E)
  local G, IC, C, Exists, Opened, Cmd = E.G, E.IC, E.C, E.Exists, E.Opened, E.Cmd
-- Player page block (player_page.lua): the item card's pages (stats, effect, set) as icon layer items, and its layout.
    -- The width of `text` in a text style, measured by the card's text node (an estimate when it gives none).
    local function EffWidth(text, style)
      local st = IC.effect.styles[style] or IC.effect.styles.white
      local w = tonumber((VRFW.host.menu_command(3549540977 --[[CMND_GET_MENU_TEXT_RECT_SIZE]], IC.layer, 0, st.node, text)))
      if w == nil or w <= 0 then
        w = #text * st.char_px
      end
      return w
    end

    -- A sprite of the item card atlas by name.
    local function Spr(name)
      return {IC.effect.atlas, CALC_CRC(name)}
    end

    -- The equip parameter index of a stat key (G.CHART_NUMBERS.stats.words), nil for an unknown key.
    local function StatIndex(key)
      for i, k in ipairs(G.CHART_NUMBERS.stats.words) do
        if k == key then
          return i - 1
        end
      end
      return nil
    end

    G.statNames = G.statNames or {}
    -- The game's name of stat `si` (equip parameter order), nil when the game has none.
    function G.item_card_stat_name(si)
      si = tonumber(si)
      local id = si ~= nil and IC.effect.stat_texts[si + 1] or nil
      if id == nil then
        return nil
      end
      if G.statNames[si] == nil then
        local name = string.match(VRFW.host.text(id), "^(.-)%s*%+")
        G.statNames[si] = (name ~= nil and name ~= "") and name or false
      end
      return G.statNames[si] or nil
    end

    G.elementNames = G.elementNames or {}
    -- The game's name of an element key, nil when the game has none.
    function G.item_card_element_name(element)
      local id = element ~= nil and IC.effect.element_texts[element] or nil
      if id == nil then
        return nil
      end
      if G.elementNames[element] == nil then
        local t = VRFW.host.text(id)
        G.elementNames[element] = t ~= "" and t or false
      end
      return G.elementNames[element] or nil
    end

    -- The technique ball of a chip as a piece: the game's element ball of the list rows for an element of the game's icon
    -- order (part.element as a word, part.ball as that order), else the card's own neutral ball.
    local function BallPiece(part)
      local E = IC.effect
      local order = part.element ~= nil and E.elements[part.element] or part.ball
      for _, known in pairs(E.elements) do
        if known == order then
          return {sprite = string.format(E.sprites.ball, order), atlas = E.ball_atlas}
        end
      end
      return {sprite = E.sprites.ball_neutral}
    end

    -- The pieces (sprites and texts) of a chip: a stat raise, a move power by element or family (its technique ball,
    -- the family's name, the value), or a text.
    local function EffPieces(part)
      local E = IC.effect
      local p = {}
      if part.stat ~= nil then
        local n = G.CHART_NUMBERS.stats.icons[part.stat]
        if n ~= nil then
          p[#p + 1] = {sprite = string.format(G.CHART_NUMBERS.stats.icon_sprite, n)}
        end
        p[#p + 1] = {text = tostring(G.item_card_stat_name(StatIndex(part.stat)) or part.stat_name or part.stat)}
        p[#p + 1] = {text = tostring(part.value)}
        return p
      end
      if part.element ~= nil or part.ball ~= nil then
        p[#p + 1] = BallPiece(part)
        if part.family ~= nil then
          p[#p + 1] = {text = tostring(part.family)}
        end
        p[#p + 1] = {text = tostring(part.value)}
        return p
      end
      p[#p + 1] = {text = tostring(part.text or "")}
      return p
    end

    local function PiecesWidth(pieces, style, sc)
      local E = IC.effect
      sc = sc or E.text_scale
      local w = 0
      for i, pc in ipairs(pieces) do
        if i > 1 then
          w = w + E.gap
        end
        if pc.sprite ~= nil then
          w = w + E.icon
        else
          w = w + EffWidth(pc.text, style) * sc
        end
      end
      return w
    end

    -- Adds the pieces drawn from x at centre y (text colour tag `tag`) to `out`; answers the x after them.
    local function DrawPieces(out, pieces, x, y, tag, style, sc)
      local E = IC.effect
      sc = sc or E.text_scale
      for i, pc in ipairs(pieces) do
        if i > 1 then
          x = x + E.gap
        end
        if pc.sprite ~= nil then
          local sp = pc.atlas ~= nil and {pc.atlas, CALC_CRC(pc.sprite)} or Spr(pc.sprite)
          out[#out + 1] = {kind = "sprite", x = x, y = y - E.icon / 2, value = {sp[1], sp[2], E.icon, E.icon}}
          x = x + E.icon
        else
          local t = pc.tag or tag
          out[#out + 1] = {kind = "text", x = x, y = y, value = {text = t .. pc.text .. (t ~= "" and "[C]" or ""),
            style = style, scale = sc}}
          x = x + EffWidth(pc.text, style) * sc
        end
      end
      return x
    end

    -- A section's icon and separator at x on row y; answers the x after them.
    local function Section(out, x, y, sprite)
      local E = IC.effect
      local sp = Spr(sprite)
      out[#out + 1] = {kind = "sprite", x = x, y = y - E.section / 2, value = {sp[1], sp[2], E.section, E.section}}
      x = x + E.section + E.sep_gap
      local sv = Spr(E.sprites.sep)
      out[#out + 1] = {kind = "sprite", x = x, y = y - E.sep[2] / 2, value = {sv[1], sv[2], E.sep[1], E.sep[2]}}
      return x + E.sep[1] + E.sep_gap
    end

    local function Chip(out, x, y, w, sprite, h)
      local E = IC.effect
      local sp = Spr(sprite)
      h = h or E.chip_h
      out[#out + 1] = {kind = "sprite", x = x, y = y - h / 2, value = {sp[1], sp[2], w, h, under = true}}
    end

    -- Row 1, left: the item's passive chip.
    local function PassiveRow(out, F, x0, r1)
      local E = IC.effect
      local x = Section(out, x0 + E.left, r1, E.sprites.bond)
      if type(F.passive) == "table" then
        local pieces = EffPieces(F.passive)
        local pw = PiecesWidth(pieces, "white")
        local w = math.max(pw + 2 * E.chip_pad, E.passive_w)
        Chip(out, x, r1, w, E.sprites.chip_on)
        DrawPieces(out, pieces, x + (w - pw) / 2, r1, "", "white")
      end
    end

    -- Row 1, right: the affinity (position badge, element icon, raised stats and the rate chip).
    local function AffinityRow(out, A, x0, r1)
      local E = IC.effect
      local check = Spr(E.sprites.check)
      local x = Section(out, x0 + E.split, r1, E.sprites.emblem)
      local pos = A.position ~= nil and E.positions[A.position] or nil
      if pos ~= nil then
        local own = type(E.position_own) == "table" and E.position_own[A.position] or nil
        local sp = (A.pos_ok or IC.no_player)
          and (own ~= nil and Spr(own) or {IC.badges.atlas, CALC_CRC(string.format(E.sprites.position, pos))})
          or Spr(string.format(E.sprites.position_off, pos))
        out[#out + 1] = {kind = "sprite", x = x, y = r1 - E.badge[2] / 2, value = {sp[1], sp[2], E.badge[1], E.badge[2]}}
        if A.pos_ok then
          out[#out + 1] = {kind = "sprite", x = x + E.badge[1] - E.check / 2, y = r1 - E.badge[2] / 2 - E.check / 2,
            value = {check[1], check[2], E.check, E.check}}
        end
        x = x + E.badge[1] + E.gap
      end
      local el = A.element ~= nil and E.elements[A.element] or nil
      if A.element ~= nil and pos ~= nil then
        x = DrawPieces(out, {{text = E.plus}}, x, r1, "", "ink") + E.gap
      end
      if el ~= nil then
        local sp = Spr(string.format((A.el_ok or IC.no_player) and E.sprites.element or E.sprites.element_off, el))
        out[#out + 1] = {kind = "sprite", x = x, y = r1 - E.icon / 2, value = {sp[1], sp[2], E.icon, E.icon}}
        if A.el_ok then
          out[#out + 1] = {kind = "sprite", x = x + E.icon - E.check / 2, y = r1 - E.icon / 2 - E.check / 2,
            value = {check[1], check[2], E.check, E.check}}
        end
        x = x + E.icon + E.gap
      elseif A.element ~= nil then
        x = DrawPieces(out, {{text = G.item_card_element_name(A.element) or A.element}}, x, r1, "", "ink") + E.gap
      end
      local pieces = {}
      for _, st in ipairs(type(A.stats) == "table" and A.stats or {}) do
        local n = G.CHART_NUMBERS.stats.icons[st]
        if n ~= nil then
          pieces[#pieces + 1] = {sprite = string.format(G.CHART_NUMBERS.stats.icon_sprite, n)}
        end
      end
      pieces[#pieces + 1] = {text = tostring(A.text or "")}
      -- Without a player the chip shows the requirement and both rates: the neutral (blue) chip.
      local rate = IC.no_player and "one" or (A.rate or "none")
      local chip = rate == "both" and E.sprites.chip_on or (rate == "one" and E.sprites.chip_blue or E.sprites.chip_off)
      local style = rate == "none" and "ink" or "white"   -- the off plate is light: the card's dark text
      local pw = PiecesWidth(pieces, style)
      local w = math.max(pw + 2 * E.chip_pad, E.affinity_w)
      local cx = math.max(x + E.gap, x0 + E.right - w)
      Chip(out, cx, r1, w, chip)
      DrawPieces(out, pieces, cx + (w - pw) / 2, r1, "", style)
    end

    -- Row 2: the set's slots, the worn count and one chip per tier with its reward and its piece bars.
    local function TierRow(out, F, S, x0, r2)
      local E, SI = IC.effect, IC.set_icons
      local x = Section(out, x0 + E.left, r2, E.sprites.equip)
      for slot = 1, #SI.slot_sprites do
        if S.rows[slot] ~= nil then
          local sp = S.worn[slot] == true and {SI.worn_atlas, SI.slot_worn_sprites[slot]} or {SI.slot_atlas, SI.slot_sprites[slot]}
          out[#out + 1] = {kind = "sprite", x = x, y = r2 - E.slot[2] / 2, value = {sp[1], sp[2], E.slot[1], E.slot[2]}}
          x = x + E.slot[1] + E.gap
        end
      end
      if not IC.no_player then
        x = DrawPieces(out, {{text = string.format("%d/%d", S.nworn or 0, S.nslots or 0)}}, x, r2, "", "ink")
      end
      x = x + E.tier_gap
      -- The tier chips reach the right edge; the room is split by their natural widths.
      local nat, total = {}, 0
      for i, t in ipairs(F.tiers) do
        local on = not IC.no_player and (S.nworn or 0) >= (tonumber(t.pieces) or math.huge)
        local pieces = EffPieces(t.reward or {})
        local style = (on or IC.no_player) and "white" or "ink"   -- the off plate is light: the card's dark text
        local w = math.max(PiecesWidth(pieces, style, E.tier_scale), E.tier_min) + 2 * E.chip_pad
        nat[i] = {pieces = pieces, w = w, on = on, style = style, need = tonumber(t.pieces) or 2}
        total = total + w
      end
      local room = (x0 + E.right) - x - (#nat - 1) * E.tier_gap
      for _, t in ipairs(nat) do
        local w = total > 0 and math.max(t.w, room * t.w / total) or t.w
        Chip(out, x, r2, w, t.on and E.sprites.chip_on or (IC.no_player and E.sprites.chip_blue or E.sprites.chip_off), E.tier_h)
        -- The reward centred, its text shrunk to fit the chip (down to tier_scale_min).
        local sc = E.tier_scale
        local pw = PiecesWidth(t.pieces, t.style, sc)
        if pw > w - 2 * E.chip_pad then
          sc = math.max(E.tier_scale_min, sc * (w - 2 * E.chip_pad) / pw)
          pw = PiecesWidth(t.pieces, t.style, sc)
        end
        DrawPieces(out, t.pieces, x + (w - pw) / 2, r2 + E.reward_dy, "", t.style, sc)
        local bx0, bx1 = x + E.bar_pad, x + w - E.bar_pad
        local bw = (bx1 - bx0 - E.bar_gap * (t.need - 1)) / t.need
        for i = 1, t.need do
          local name = i <= (S.nworn or 0) and (t.on and E.sprites.bar_white or E.sprites.bar_on) or E.sprites.bar_off
          local sp = Spr(name)
          out[#out + 1] = {kind = "sprite", x = bx0 + (i - 1) * (bw + E.bar_gap), y = r2 + E.bar_dy,
            value = {sp[1], sp[2], bw, E.bar_h}}
        end
        x = x + w + E.tier_gap
      end
    end

    -- The effect page's items: row 1 the passive and the affinity, row 2 the set tiers.
    function G.item_card_effect_items(rect)
      local E, F = IC.effect, G.icEffect
      local out = {}
      local x0, y0 = rect[1], rect[2]
      PassiveRow(out, F, x0, y0 + E.row1)
      if type(F.affinity) == "table" then
        AffinityRow(out, F.affinity, x0, y0 + E.row1)
      end
      if type(F.tiers) == "table" and #F.tiers > 0 and type(G.icSet) == "table" then
        TierRow(out, F, G.icSet, x0, y0 + E.row2)
      end
      return out
    end

    -- `text` with leading spaces that centre it in the card's text node.
    function G.item_card_centred(text)
      local w = G.item_card_text_width(text)
      local dots = G.item_card_text_width(string.rep(".", 10))
      local both = G.item_card_text_width(string.rep(".", 10) .. string.rep(" ", 10))
      local space = (dots ~= nil and both ~= nil and both > dots) and (both - dots) / 10 or IC.badges.space_px
      if w == nil then
        return text
      end
      local pad = ((IC.rect[3] - IC.rect[1]) / 2 - IC.text_x) - w / 2
      return string.rep(" ", math.max(0, math.floor(pad / space + 0.5))) .. text
    end

    -- The stat page's parts of a card without a player: each stat the item changes.
    function G.item_card_stat_parts(item)
      local E, parts = IC.effect, {}
      for si = 0, #G.CHART_NUMBERS.stats.words - 1 do
        local has, v = VRFW.host.command(2207870782 --[[CMND_GET_EQUIP_PARAM]], item, si)
        v = has ~= false and tonumber(v) or 0
        local name = v ~= 0 and G.item_card_stat_name(si) or nil
        if name ~= nil then
          local icon = G.CHART_NUMBERS.stats.icons[G.CHART_NUMBERS.stats.words[si + 1]]
          parts[#parts + 1] = {icon = icon ~= nil and string.format(G.CHART_NUMBERS.stats.icon_sprite, icon) or nil, name = name, value = v}
        end
      end
      return parts
    end

    -- The shown page's texts drawn on the icon layer (the stat page, the set page's title).
    function G.item_card_text_items(rect)
      local E, out = IC.effect, {}
      local width = rect[3] - rect[1] - 2 * (IC.set_icons.margin or 0)
      if G.icStatPage ~= nil and G.icPage == G.icStatPage then
        local sc, groups = E.stat_scale, {}
        for _, p in ipairs(G.icStats or {}) do
          local pieces = {}
          if p.icon ~= nil then
            pieces[#pieces + 1] = {sprite = p.icon}
          end
          pieces[#pieces + 1] = {text = p.name}
          pieces[#pieces + 1] = {text = (p.value > 0 and "+" or "-") .. tostring(math.abs(p.value)),
            tag = p.value > 0 and IC.plus_colour or IC.minus_colour}
          groups[#groups + 1] = pieces
        end
        local function Total(scale)
          local t = 0
          for _, g in ipairs(groups) do
            t = t + PiecesWidth(g, "ink", scale)
          end
          return t + math.max(0, #groups - 1) * E.stat_gap
        end
        local total = Total(sc)
        if total > width and total > 0 then
          sc = sc * width / total
          total = Total(sc)
        end
        local x = rect[1] + ((rect[3] - rect[1]) - total) / 2
        for _, g in ipairs(groups) do
          DrawPieces(out, g, x, rect[2] + E.stat_row, "", "ink", sc)
          x = x + PiecesWidth(g, "ink", sc) + E.stat_gap
        end
      elseif G.icSetPage ~= nil and G.icPage == G.icSetPage and type(G.icSetTitle) == "string" then
        local sc = E.title_scale
        local w = EffWidth(G.icSetTitle, "ink") * sc
        if w > width and w > 0 then
          sc = sc * width / w
          w = width
        end
        DrawPieces(out, {{text = G.icSetTitle}}, rect[1] + ((rect[3] - rect[1]) - w) / 2, rect[2] + E.title_y, "", "ink", sc)
      end
      return out
    end

    -- Adds a page to the card; answers its number.
    local function AddPage(body, name)
      G.icPages[#G.icPages + 1] = body
      G.icPageNames[#G.icPages] = name
      return #G.icPages
    end

    -- The pages of `item`: the stat page (item-only screens), the effect page and the set page.
    function G.item_card_pages(item)
      G.icPages, G.icSetPage, G.icStatPage, G.icPageNames, G.icSetTitle = {}, nil, nil, {}, nil
      if item == nil or item == 0 or not G.item_card_on() then
        return
      end
      G.icEffectPage, G.icEffect, G.icSet = nil, nil, nil
      local hdl = (not IC.no_player and type(G.hdl) == "number") and G.hdl or 0
      local okS, set = pcall(G.item_card_set_page, item)
      local effect = VRFW.host.command(IC.page_command, item, hdl)
      local names = type(effect) == "table" and type(effect.page_names) == "table" and effect.page_names or {}
      if IC.stat_page then
        G.icStats = G.item_card_stat_parts(item)
        if #G.icStats > 0 then
          G.icStatPage = AddPage("", names.stats)
        end
      end
      if type(effect) == "table" and (type(effect.passive) == "table" or type(effect.affinity) == "table"
          or (type(effect.tiers) == "table" and #effect.tiers > 0)) then
        G.icEffect = effect
        G.icEffectPage = AddPage("", names.effect)            -- drawn by G.item_card_effect_items, no text
      end
      if okS and type(set) == "string" and set ~= "" then
        G.icSetPage = AddPage(IC.text_on_icons and "" or set, names.set)
      end
      if #G.icPages == 0 and not IC.stat_page then
        G.icStats = G.item_card_stat_parts(item)
        if #G.icStats > 0 then
          G.icStatPage = AddPage("", names.stats)
        end
      end
      if G.icPage > #G.icPages then
        G.icPage = 1
      end
    end

    -- Lays the card's nodes out on its rect (hosts that relayout the game's card); pending until its layer is open.
    -- The layout is the same on every page (the rect has one height), and the game never moves these nodes
    -- (equip_menu_inc only shows the card and sets its icons), so it is sent once per layer instance: G.icLaidOut
    -- is cleared at the layer's setup (the instance comes back with the objbin's places), while the layer is not
    -- open, and back from the picker group. The card's layer is in equip_menu's «common» group, which has no script:
    -- its OnSetupLayer goes to equip_menu_select, whose retail OnSetupLayer handles the common status base too.
    function G.item_card()
      local L, i = IC.layer, 0
      if not Exists(L) or Opened(L, i) ~= true then
        G.itemCardPending = true
        G.icLaidOut = nil
        return
      end
      G.itemCardPending = false
      if IC.relayout == false or G.icLaidOut then
        return
      end
      G.icLaidOut = true
      local rect = G.item_card_rect()
      local h = rect[4] - rect[2]
      -- The base sits at the card's `anchor`.
      local ax, ay = IC.anchor[1], IC.anchor[2]
      Cmd(C.NODE_POS, L, i, IC.base, 0, rect[1] + ax - IC.root[1])
      Cmd(C.NODE_POS, L, i, IC.base, 1, IC.root[2] - (rect[2] + ay))
      for _, n in ipairs(IC.nodes) do
        Cmd(C.NODE_POS, L, i, n.node, 0, n.at[1] - ax)
        Cmd(C.NODE_POS, L, i, n.node, 1, ay - n.at[2])
        if n.size ~= nil then
          Cmd(C.NODE_SCALE, L, i, n.node, n.size[1], n.body and h or n.size[2])
        end
      end
      -- The game's body mesh (its drop shadow) stays hidden.
      Cmd(C.MESH, L, IC.body_mesh, false, i)
    end
end
