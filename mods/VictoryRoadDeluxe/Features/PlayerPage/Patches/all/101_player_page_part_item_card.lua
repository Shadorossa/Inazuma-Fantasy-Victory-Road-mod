-- lua_patch.scope: lazy

-- The player page piece «item_card» (item card).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_item_card(E)
  local G, IC, C, On, Exists, Opened, Cmd = E.G, E.IC, E.C, E.On, E.Exists, E.Opened, E.Cmd
-- Player page block (player_page.lua): the item card's spec, its pages and its set page.
    for k, v in pairs(type(VictoryRoadDeluxe.PLAYER_PAGE_ITEM_SPEC) == "table" and VictoryRoadDeluxe.PLAYER_PAGE_ITEM_SPEC or {}) do
      if IC[k] == nil then
        IC[k] = v
      end
    end
    -- A host's `effect_at` / `set_icons_at` override the shared spec's `effect` / `set_icons` key by key.
    for _, part in ipairs({{"effect", "effect_at"}, {"set_icons", "set_icons_at"}}) do
      local over = IC[part[2]]
      if type(over) == "table" and type(IC[part[1]]) == "table" then
        local merged = {}
        for k, v in pairs(IC[part[1]]) do
          merged[k] = v
        end
        for k, v in pairs(over) do
          merged[k] = v
        end
        IC[part[1]] = merged
      end
    end
    if IC.light_text then
      IC.effect.styles.ink = IC.effect.styles.white
      local sprites = {}
      for name, sprite in pairs(IC.effect.sprites) do
        sprites[name] = sprite
      end
      for name, sprite in pairs(IC.effect.sprites_on_dark) do
        sprites[name] = sprite
      end
      IC.effect.sprites = sprites
    end
    IC.layers_set = {}
    for _, l in ipairs(IC.layers or {IC.layer}) do
      IC.layers_set[l] = true
    end
    G.item_card_layer = IC.layer
    local HostHide = G.host_hide
    G.host_hide = function(...)
      if HostHide ~= nil then
        HostHide(...)
      end
      for _, l in ipairs({G.EQ_ICON, G.EQ_DOTS, G.EQ_YPAGE}) do
        if Exists(l) then
          for k = 0, IC.icon_instances_max - 1 do
            if Opened(l, k) == true then
              Cmd(C.VIS, l, k, false)
            end
          end
        end
      end
    end

    function G.item_card_on()
      return On() and IC.on ~= false
    end

    -- The game's bonus line "name +N" coloured: green for a raise, red for a lowering.
    function G.signed_bonus(s)
      local head, minus, num, tail = string.match(s, "^(.-)%+(%-?)(%d+)(.*)$")
      if head == nil then
        return (string.gsub(s, "%+%-", "-"))
      end
      if minus == "-" then
        return head .. IC.minus_colour .. "-" .. num .. "[C]" .. tail
      end
      return head .. IC.plus_colour .. "+" .. num .. "[C]" .. tail
    end

    G.icPage, G.icPages, G.icBonus = 1, {}, ""
    function G.item_card_paged()
      return IC.pager ~= nil and #G.icPages > 1
    end

    -- The card's rect and its row count.
    function G.item_card_rect()
      local P = IC.paged
      if IC.card_h ~= nil then
        return {IC.rect[1], IC.rect[4] - IC.card_h, IC.rect[3], IC.rect[4]}, P.max_rows
      end
      local h = P.first_row + (P.max_rows - 1) * P.row_pitch + P.bottom
      return {IC.rect[1], IC.rect[2], IC.rect[3], IC.rect[2] + h}, P.max_rows
    end

    -- The height of each section of a stacked card (`stack`), nil for a section the item does not have.
    local function SectionHeights()
      local S = IC.stack
      local tiers = G.icEffect ~= nil and type(G.icEffect.tiers) == "table" and #G.icEffect.tiers > 0
        and type(G.icSet) == "table"
      return {
        stats = G.icStatPage ~= nil and S.stats or nil,
        effect = G.icEffectPage ~= nil and (tiers and S.effect or S.effect_one) or nil,
        set = G.icSetPage ~= nil and S.set or nil,
      }
    end

    -- What the card draws, top to bottom: { kind = "stats" | "effect" | "set", rect, line = the y of the line over it }.
    -- A stacked card shows every section of the item, spread over the body, which grows upwards by stack.extra when they
    -- need it (second answer); any other card the shown page alone.
    function G.item_card_sections()
      local rect = G.item_card_rect()
      if IC.stack == nil then
        local kind = G.icPage == G.icStatPage and "stats" or G.icPage == G.icEffectPage and "effect"
          or G.icPage == G.icSetPage and "set" or nil
        return {{kind = kind, rect = rect}}, false
      end
      local heights, out, total = SectionHeights(), {}, 0
      for _, kind in ipairs({"stats", "effect", "set"}) do
        if heights[kind] ~= nil then
          out[#out + 1] = {kind = kind}
          total = total + heights[kind]
        end
      end
      local tall = total > rect[4] - rect[2]
      local y = rect[2] - (tall and IC.stack.extra or 0)
      local air = #out > 0 and (rect[4] - y - total) / #out or 0
      for i, section in ipairs(out) do
        section.line = i > 1 and y or nil
        section.rect = {rect[1], y + air / 2, rect[3], y + air / 2 + heights[section.kind]}
        y = y + air + heights[section.kind]
      end
      return out, tall
    end

    -- The items the shown player wears (none on a card without a player), the hovered item in its slot's place.
    local function WornItems()
      local worn = {}
      if not IC.no_player and type(G.hdl) == "number" and type(GetCharaEquipmentIds) == "function" then
        local ok, ids = pcall(GetCharaEquipmentIds, G.hdl)
        for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
          worn[id] = true
        end
      end
      if type(G.icWornSwap) == "table" then
        if G.icWornSwap.from ~= nil then
          worn[G.icWornSwap.from] = nil
        end
        worn[G.icWornSwap.to] = true
      end
      return worn
    end

    -- The set page of `item`: its title, and in G.icSet its pieces by equip slot and the slots worn.
    function G.item_card_set_page(item)
      local set = VRFW.host.command(IC.set_command, item, (not IC.no_player and type(G.hdl) == "number") and G.hdl or 0)
      if type(set) ~= "table" or type(set.members) ~= "table" then
        return nil
      end
      local worn = WornItems()
      local rows, wornSlot, nworn, nslots = {}, {}, 0, 0
      local count = tonumber(set.count) or #set.members
      for k = 1, count do
        local id = set.members[k]
        local slot = id ~= nil and G.item_card_slot(id) or nil
        if slot ~= nil then
          if rows[slot] == nil then
            rows[slot] = {}
            nslots = nslots + 1
          end
          table.insert(rows[slot], {id, worn[id] == true})
          if worn[id] and not wornSlot[slot] then
            wornSlot[slot] = true
            nworn = nworn + 1
          end
        end
      end
      -- The progress counts the set's slots covered (one piece per slot), as the set tiers count them.
      G.icSet = {rows = rows, worn = wornSlot, nworn = nworn, nslots = nslots}
      local template = IC.no_player and set.title_any or set.title
      local title = VRFW.text_fold.fill_template(template or set.title, set.name, tonumber(set.worn) or nworn, nslots)
      if type(set.also) == "string" and set.also ~= "" then
        title = title .. "  " .. set.also
      end
      G.icSetTitle = title
      return G.item_card_centred(title)
    end
end
