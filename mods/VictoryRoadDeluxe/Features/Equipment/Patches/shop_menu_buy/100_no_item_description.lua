-- Y on the shop's item list only turns the pages of the card (owner 2026-12-24): the game's description balloon, opened
-- by the same key over the card, never shows, and its guide entry is gone. The item card reads the key
-- and draws its glyph by itself. A synergy and an aura turn the game's own pages with Y: they keep the key and entry.
if VRFW.host ~= nil then
  local STEM = "shop_menu_buy"
  local ID = "VictoryRoadDeluxe.no_item_description."
  local ITEM_KEY = VRFW.menu_keys.SHOP_ITEM_Y
  local TRADED_ITEM_KEY = 2582232372      -- OnFunction of Y on the items a trade asks for
  local SYNERGY_CATEGORY = 230            -- UpdateSelectItemInfo's category of a synergy
  local ITEM_PARAM_AURA_TYPE = 3          -- GET_ITEM_PARAM: the aura type of a move item

  local game_pages = false                -- the focused item turns the game's own pages with Y
  local list_guide = false                -- the list's button guide is being written

  local function has_game_pages(item, category)
    if category == SYNERGY_CATEGORY then
      return true
    end
    return type(item) == "number" and item ~= 0
      and IsAuraSkillFromType(VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, ITEM_PARAM_AURA_TYPE)) == true
  end

  VRFW.host.on(STEM, "UpdateSelectItemInfo", {
    id = ID .. "item", phase = "before",
    fn = function(_, item, category)
      game_pages = has_game_pages(item, category)
    end,
  })

  VRFW.host.on(STEM, "OnFunction", {
    id = ID .. "key", phase = "around",
    fn = function(nxt, fn, ...)
      if fn == TRADED_ITEM_KEY or (fn == ITEM_KEY and not game_pages) then
        return
      end
      return nxt(fn, ...)
    end,
  })

  VRFW.host.on(STEM, "UpdateButtonGuide", {
    id = ID .. "guide", phase = "around",
    fn = function(nxt, list_mode, ...)
      list_guide = list_mode and true or false
      local r = table.pack(nxt(list_mode, ...))
      list_guide = false
      return table.unpack(r, 1, r.n)
    end,
  })

  VRFW.footer_prompts.hide({
    name = "VictoryRoadDeluxe.no_item_description",
    text = VRFW.menu_keys.TEXT_DESCRIPTION,
    when = function() return list_guide and not game_pages end,
  })
end
