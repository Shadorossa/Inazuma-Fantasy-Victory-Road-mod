-- Locked skills on the VictoryRoadDeluxe skill board's pickers (docs/mods/basicqol.md B10): while the move list
-- (ability_list_menu) picks for the board, it lists every technique of the shown tab, the ones the bag does not hold
-- greyed in the game's order (VRFW.ability_list_locked, docs/framework/ability-list-locked.md). A locked row can be
-- focused and its card read, but not placed: the board's own test (CMND_VICTORYROADDELUXE_BOARD_CAN_PLACE, asked by
-- VictoryRoadDeluxe's pick graft) answers «locked» for it, so the pick greys it and refuses it with the game's sound.
-- On while the option row BasicQOL.locked_skills is on and the «Mostrar bloqueadas» row of the filter's «Estado» tab is
-- ticked (an option row: on by default, VRFW.technique_filter.option). The card of a focused locked row says how to get
-- it in place of its description («Cómo conseguirla: …»: the picked player's learn level, a shop, Chronicle or Taisen
-- Route matches, else the generic line; CMND_BASICQOL_LOCKED_SKILL_SOURCE, asked once per item while the list is open).
-- Event-driven: OnInit, the filter's answer, the row updates, the focus and the close; nothing per frame.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.locked_skills == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.LockedSkills."
  local K = {
    OPTION = "BasicQOL.locked_skills",                                 -- the option row (options.toml)
    STATUS_TAB = "BasicQOL.filter_tab_status",                         -- the «Estado» tab of the move filter window
    SHOW_ROW = "show_locked",                                          -- its «Mostrar bloqueadas» option row
    PICK_SLOT = VRFW.crc32("VictoryRoadDeluxe.board_pick_slot"),       -- the board's pick parameter (board_pick.lua)
    CAN_PLACE = VRFW.crc32("CMND_VICTORYROADDELUXE_BOARD_CAN_PLACE"),  -- (chara, slot, move) -> ok, reason, limit, explained
    LIST = VRFW.crc32("team05_03_ability_list"),
    ITEM = VRFW.crc32("team08_02_ability_list_item"),
    DETAIL = VRFW.crc32("team08_02_ability_list_item"),
    TAB_BAR = VRFW.crc32("cmn06_20_list_tab_item"),
    ENTER = VRFW.crc32("CMD_ENTER"),
    GUIDE_LOCKED = VRFW.crc32("basicqol_locked_skill"),                -- footer «Bloqueada: no se puede equipar»
    SOURCE = VRFW.commands.BASICQOL_LOCKED_SKILL_SOURCE,               -- (item, move, chara) -> level, shop, chronicle, taisen
    TEXT_STRING = VRFW.crc32("CMND_SET_MENU_TEXT_STRING"),             -- (layer, node, text, instance)
    DESCRIPTION = VRFW.crc32("_text_flavor01"),                        -- the move and aura cards' description node
    -- The game's own move and aura cards: the only layers whose description node holds the move's description. VRFW
    -- layers of the screen reuse the node for other texts (the level row's level logos, the passive box's values).
    CARDS = {
      [VRFW.crc32("team02_02_skill_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_keshin_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_keshin_armed_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_mixi_max_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_soul_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_kizuna_trans_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_awakening_power_detail_info")] = true,
      [VRFW.crc32("team00_30_aura_mode_change_detail_info")] = true,
    },
    REASON = "locked",
  }
  -- on: the list adds the locked rows; moves: [move] = item of the locked rows drawn; focused: the focused row's move;
  -- how: the card line of the focused locked row (nil = the game's description); sources: [item] = its card line
  local L = { on = false, moves = {}, focused = 0, how = nil, sources = {} }
  BasicQOL.locked_skills = L

  local Log = VRFW.logger.new("BasicQOL locked skills")

  -- The list picks for the VictoryRoadDeluxe skill board (its slot parameter, or the pick it started).
  local function BoardPick()
    local pick = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.board_pick or nil
    return (pick ~= nil and (tonumber(pick.slot) or 0) ~= 0) or VRFW.param.has(K.PICK_SLOT)
  end

  local function Wanted()
    return VRFW.host.command(VRFW.commands.VRFW_OPTION_GET, K.OPTION) == 1
      and VRFW.technique_filter.option(K.STATUS_TAB, K.SHOW_ROW) == true
  end

  local function Set(on)
    L.on, L.moves, L.focused, L.how, L.sources = on, {}, 0, nil, {}
    VRFW.ability_list_locked.set(on)
  end

  local function Text(key, value)
    local t = VRFW.host.text(key)
    if value ~= nil then
      t = t:gsub("{1}", function() return tostring(value) end)
    end
    return t
  end

  -- «Cómo conseguirla: …» of locked item `item` (move `move`), once per item while the list is open.
  local function HowLine(item, move)
    local line = L.sources[item]
    if line ~= nil then
      return line
    end
    local pick = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.board_pick or nil
    local chara = pick ~= nil and tonumber(pick.chara) or 0
    local level, shop, chronicle, taisen = VRFW.host.command(K.SOURCE, item, move, chara)
    local parts = {}
    if (tonumber(level) or 0) > 0 then
      parts[#parts + 1] = Text("basicqol_locked_level", math.floor(tonumber(level)))
    end
    if shop == true then
      parts[#parts + 1] = Text("basicqol_locked_shop")
    end
    if chronicle == true then
      parts[#parts + 1] = Text("basicqol_locked_chronicle")
    end
    if taisen == true then
      parts[#parts + 1] = Text("basicqol_locked_taisen")
    end
    if #parts == 0 then
      parts[1] = Text("basicqol_locked_generic")
    end
    line = Text("basicqol_locked_how", table.concat(parts, Text("basicqol_locked_join")))
    L.sources[item] = line
    return line
  end

  -- the list rebuilt with the locked rows added or taken out (as the technique search rebuilds it)
  local function Rebuild()
    funcLuaMenuCommand(VRFW.commands.LIST_REFRESH, K.LIST, true)
    funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_ROW, K.LIST, 0)
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, K.DETAIL, 0, true)
    local tab = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, K.TAB_BAR)
    funcLuaMenuCommand(VRFW.commands.FOCUS_SET, K.TAB_BAR, tab, true)
    if type(OnChangeFocus) == "function" then
      OnChangeFocus(K.TAB_BAR, tab)
    end
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  -- the flag is set before the game's OnInit builds the list
  on("OnInit", function(nxt, ...)
    local want = BoardPick() and Wanted()
    Set(want)
    if want then
      Log("board pick: locked rows on")
    end
    return nxt(...)
  end)

  -- The filter came back: «Mostrar bloqueadas» may have changed (read after the game's answer, which takes it out of
  -- the list's filter); a change rebuilds the list once.
  on("OnAfterReceiveFilterParam", function(nxt, ...)
    local r = table.pack(nxt(...))
    if BoardPick() then
      local want = Wanted()
      if want ~= L.on then
        Set(want)
        Log("locked rows", want and "on" or "off", "(filter)")
        Rebuild()
      end
    end
    return table.unpack(r, 1, r.n)
  end)

  -- A drawn row: its move is marked locked before the pick graft asks the board about it.
  on("UpdateListItem", function(nxt, layer, instance, inventory, ...)
    if L.on and layer == K.ITEM then
      local move = VRFW.ids.unsigned(VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, inventory) or 0)
      if move ~= 0 then
        L.moves[move] = VRFW.ability_list_locked.is_locked(inventory) and inventory or nil
      end
    end
    return nxt(layer, instance, inventory, ...)
  end)

  -- The focused row's move, for the footer, and its card line when it is locked (set before the game fills the card).
  on("UpdateSkillDetailWindow", function(nxt, move, ...)
    L.focused = type(move) == "number" and VRFW.ids.unsigned(move) or 0
    local item = L.on and L.moves[L.focused] or nil
    L.how = nil
    if item ~= nil then
      local ok, line = pcall(HowLine, item, L.focused)
      if ok and line ~= "" then
        L.how = line
      elseif not ok then
        Log("source failed:", tostring(line))
      end
    end
    return nxt(move, ...)
  end)

  local function Finish()
    if L.on then
      Set(false)
    end
  end

  on("OnBack", function(nxt, ...)
    Finish()
    return nxt(...)
  end)

  on("FinalizeMenu", function(nxt, ...)
    Finish()
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- The board's placement test refuses a locked row: the pick greys it and its Accept plays the refusal sound.
  VRFW.host.hook_command(K.CAN_PLACE, function(nxt, id, chara, slot, move, ...)
    if L.on and L.moves[VRFW.ids.unsigned(tonumber(move) or 0)] ~= nil then
      return false, K.REASON, 0, false
    end
    return nxt(id, chara, slot, move, ...)
  end, "BasicQOL.locked_skills")

  -- The card of a focused locked row: its description says how to get it (every page the game's card writes it on;
  -- only the game's cards, K.CARDS: the level row under the card writes its level logos on the same node).
  VRFW.host.hook_command(K.TEXT_STRING, function(nxt, id, layer, node, text, ...)
    if L.how ~= nil and node == K.DESCRIPTION and K.CARDS[layer] == true then
      return nxt(id, layer, node, L.how, ...)
    end
    return nxt(id, layer, node, text, ...)
  end, "BasicQOL.locked_skills", { menu = true })

  -- Accept on a locked row says why (in place of the pick's Accept entry, VictoryRoadDeluxe order 0).
  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "BasicQOL.locked_skill",
      menu = STEM,
      text = K.GUIDE_LOCKED,
      icon = VRFW.menu_keys.GLYPH_ENTER,
      replaces = VRFW.menu_keys.GLYPH_ENTER,
      command = K.ENTER,
      order = 10,
      when = function()
        return L.on and L.moves[L.focused] ~= nil
      end,
    })
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide")
  end
end
