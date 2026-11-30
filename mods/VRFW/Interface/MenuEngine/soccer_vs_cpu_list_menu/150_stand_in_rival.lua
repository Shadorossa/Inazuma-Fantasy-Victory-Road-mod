-- Stand-in rivals in the free-match list (docs/framework/stand-in-rival.md): the slot teams go back to their own data
-- when the list opens (the stand-in of the match just played ends), a beaten period's reward is given, a rule with
-- hide_players shows its slot team's player and coach cards blank, and its row's guide line says the time left in the
-- period and whether it is beaten. The stand-in itself is applied by the script at the match request (any booking menu).
if VRFW.host ~= nil then
  local S = VRFW.stand_in_rival

  local K = {
    STEM = "soccer_vs_cpu_list_menu",
    ID = "VRFW.stand_in_rival",
    ITEM = VRFW.name_ids.mainmenu90_19_vs_cpu_list_item,
    FOCUS_DATA = VRFW.commands.LIST_FOCUS_DATA,           -- (0) -> ok, the focused row's game
    GUIDE = VRFW.name_ids.mainmenu90_05_content_guide_line01,
    GUIDE_MESH = VRFW.name_ids._text_guide01,
    GUIDE_RETAIL = VRFW.free_match_tabs.RETAIL_GUIDE,     -- the retail guide text
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    TEXT_GET = VRFW.commands.TEXT_GET,
    LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE,
    LAYER_COUNT = VRFW.commands.GET_CREATE_LAYER_NUM,
    CARD = VRFW.name_ids.team00_01_chara_card_for_soccer,  -- a player card of the formation board (one instance per slot)
    COACH_CARD = VRFW.name_ids.team00_01_chara_card_for_leader,
    shown = false,
  }

  local function text(key)
    local s = type(key) == "string" and VRFW.host.command(K.TEXT_GET, VRFW.crc32(key)) or nil
    return type(s) == "string" and s or ""
  end

  -- `s` with each {name} replaced by values[name]
  local function fill(s, values)
    return (s:gsub("{(%w+)}", function(name)
      local v = values[name]
      return v ~= nil and tostring(v) or nil
    end))
  end

  VRFW.host.on(K.STEM, "OnInit", {
    id = K.ID, phase = "before",
    fn = function() S.restore() end,
  })

  VRFW.host.on(K.STEM, "OnInit", {
    id = K.ID .. ".reward", phase = "after",
    fn = function() S.pay() end,
  })

  -- the retail draw of a hide_players slot team, then its player and coach cards hidden (the blank cards stay)
  VRFW.host.on(K.STEM, "UpdateFormation", {
    id = K.ID, phase = "after",
    fn = function(_, team)
      local r = S.rule_by("slot", team)
      if r == nil or r.hide_players ~= true then return end
      local n = VRFW.host.menu_command(K.LAYER_COUNT, K.CARD)
      for i = 0, (type(n) == "number" and n or 0) - 1 do
        VRFW.host.menu_command(K.LAYER_VISIBLE, K.CARD, i, false)
      end
      VRFW.host.menu_command(K.LAYER_VISIBLE, K.COACH_CARD, 0, false)
    end,
  })

  VRFW.host.on(K.STEM, "OnChangeFocus", {
    id = K.ID, phase = "after",
    fn = function(_, layer)
      if layer ~= K.ITEM then return end
      local ok, game = VRFW.host.menu_command(K.FOCUS_DATA, 0)
      local r = ok and S.rule_by("game", game) or nil
      if r ~= nil and r.guide_text ~= nil then
        local got = S.pick(r)
        local _, _, hours, minutes = S.period(r)
        local state = fill(text(got and got.beaten and r.beaten_text or r.open_text), { count = r.reward_count })
        local line = fill(text(r.guide_text), { hours = math.floor(tonumber(hours) or 0),
          minutes = string.format("%02d", math.floor(tonumber(minutes) or 0)), state = state })
        VRFW.host.menu_command(K.SET_TEXT, K.GUIDE, K.GUIDE_MESH, line, 0)
        K.shown = true
      elseif K.shown then
        local retail = VRFW.host.command(K.TEXT_GET, K.GUIDE_RETAIL)
        VRFW.host.menu_command(K.SET_TEXT, K.GUIDE, K.GUIDE_MESH, type(retail) == "string" and retail or "", 0)
        K.shown = false
      end
    end,
  })
end
