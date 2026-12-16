-- Locked skills of the move list (ability_list_menu; docs/mods/basicqol.md B10): the «Habilidades» screen and the
-- pickers another screen opens on it (VRFW.ability_list_pick, docs/framework/ability-list-pick.md: a mod's skill board)
-- list every technique of the shown tab, the ones the bag does not hold greyed in the game's order and without counts
-- (VRFW.ability_list_locked, VRFW.ability_list_rows: docs/framework/ability-list-locked.md). A locked row can be focused
-- and its card read. In a pick it cannot be placed: this file refuses it through VRFW.ability_list_pick.refuse, so the
-- picking screen greys it and refuses it with the game's sound; outside a pick this file greys it.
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
    ITEM = VRFW.crc32("team08_02_ability_list_item"),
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
    ROWS_ID = "BasicQOL.locked_skills",                                -- who hides the counts (VRFW.ability_list_rows)
  }
  -- on: the list adds the locked rows; moves: [move] = item of the locked rows drawn; focused: the focused row's move;
  -- how: the card line of the focused locked row (nil = the game's description); sources: [item] = its card line;
  -- card: the arguments the focused row's card was last filled with; over: the list is closing (its rows stay as drawn)
  local L = { on = false, moves = {}, focused = 0, how = nil, sources = {}, card = nil, over = false }
  BasicQOL.locked_skills = L

  local Log = VRFW.logger.new("BasicQOL locked skills")

  -- The move list picks for another screen (VRFW.ability_list_pick).
  local function Picking()
    return VRFW.ability_list_pick.current() ~= nil
  end

  local function Wanted()
    return VRFW.host.command(VRFW.commands.VRFW_OPTION_GET, K.OPTION) == 1
      and VRFW.technique_filter.option(K.STATUS_TAB, K.SHOW_ROW) == true
  end

  local function Set(on)
    L.on, L.moves, L.focused, L.how, L.sources, L.card = on, {}, 0, nil, {}, nil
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
    local pick = VRFW.ability_list_pick.current()
    local chara = pick ~= nil and pick.chara or 0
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

  -- the list rebuilt with the locked rows added or taken out (Features/SkillsMenu/Patches/ability_list_menu/890_ability_list.lua)
  local function Rebuild()
    BasicQOL.ability_list.rebuild()
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  local Refuse -- the refusal of a locked row (below)

  -- set before the game's OnInit builds the list
  on("OnInit", function(nxt, ...)
    L.over = false
    Set(Wanted())
    VRFW.ability_list_pick.refuse("BasicQOL.locked_skills", Refuse)
    Log("locked rows", L.on and "on" or "off")
    return nxt(...)
  end)

  -- The filter came back: «Mostrar bloqueadas» may have changed (read after the game's answer, which takes it out of
  -- the list's filter); a change rebuilds the list once.
  on("OnAfterReceiveFilterParam", function(nxt, ...)
    local r = table.pack(nxt(...))
    local want = Wanted()
    if want ~= L.on then
      Set(want)
      Log("locked rows", want and "on" or "off", "(filter)")
      Rebuild()
    end
    return table.unpack(r, 1, r.n)
  end)

  -- A drawn row: its move is marked locked before the pick graft asks the board about it; a locked row shows no counts
  -- (it has no copies) and, outside a pick, is greyed here (a pick greys every row it refuses).
  on("UpdateListItem", function(nxt, layer, instance, inventory, ...)
    if layer ~= K.ITEM or L.over then
      return nxt(layer, instance, inventory, ...)
    end
    local locked = L.on and VRFW.ability_list_locked.is_locked(inventory)
    local move = L.on and VRFW.ids.unsigned(VRFW.host.command(VRFW.commands.ITEM_TO_SKILL, inventory) or 0) or 0
    local news = locked and move ~= 0 and L.moves[move] == nil
    if move ~= 0 then
      L.moves[move] = locked and inventory or nil
    end
    local r = table.pack(nxt(layer, instance, inventory, ...))
    VRFW.ability_list_rows.hide_counts(layer, instance, K.ROWS_ID, locked and "all" or nil)
    if not Picking() then
      VRFW.ability_list_rows.shade(layer, instance, locked)
    end
    -- the card was filled before its row was drawn: filled again, now that the row is known to be locked
    if news and move == L.focused and L.card ~= nil then
      UpdateSkillDetailWindow(table.unpack(L.card, 1, L.card.n))
    end
    return table.unpack(r, 1, r.n)
  end)

  -- The focused row's move, for the footer, and its card line when it is locked (set before the game fills the card).
  on("UpdateSkillDetailWindow", function(nxt, move, ...)
    L.focused = type(move) == "number" and VRFW.ids.unsigned(move) or 0
    L.card = L.on and table.pack(move, ...) or nil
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
    L.over = true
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

  -- A locked row is refused in the pick (VRFW.ability_list_pick): the picking screen greys it and its Accept plays the
  -- refusal sound. Registered in a handler (the library is lazy: no read at load).
  Refuse = function(move)
    if L.on and L.moves[VRFW.ids.unsigned(tonumber(move) or 0)] ~= nil then
      return K.REASON
    end
    return nil
  end

  -- The card of a focused locked row: its description says how to get it (every page the game's card writes it on;
  -- only the game's cards, K.CARDS: the level row under the card writes its level logos on the same node).
  VRFW.host.hook_command(K.TEXT_STRING, function(nxt, id, layer, node, text, ...)
    if L.how ~= nil and node == K.DESCRIPTION and K.CARDS[layer] == true then
      return nxt(id, layer, node, L.how, ...)
    end
    return nxt(id, layer, node, text, ...)
  end, "BasicQOL.locked_skills", { menu = true })

  -- In a pick, Accept on a locked row says why (in place of the pick's Accept entry, VictoryRoadDeluxe order 0).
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
        return L.on and Picking() and L.moves[L.focused] ~= nil
      end,
    })
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide")
  end
end
