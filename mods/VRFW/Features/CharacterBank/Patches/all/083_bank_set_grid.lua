-- lua_patch.scope: lazy
-- VRFW bank set grid (docs/plans/bank-sets.md §4, owner 2026-12-01: the sets live in the bank grid): the same code path in
-- every bank grid (chara_bank_menu, chara_bank_menu_for_search). The unfiltered bank lists each player once. A press on
-- a player filters the SAME grid to his set cards (plain bank cards of him, told apart by the stats his page shows on
-- focus) and a last «+» card (the retail blank card); the title reads «Sets of <name>». Only the «+» card makes a set.
-- His own card comes first: his card to pick while he has no set; once he has one it is an example, tinted orange
-- ([config.bank_set_grid]), with no state mark, focused like any card (his page shows his base build's stats) but never
-- picked (owner 2026-12-02). A bank attached with `base_never_picked` (the team dock's bank; the search bank while a
-- pick asks a set, the miximax partner pick; owner 2026-12-02) makes his own card an example always, even while he has
-- no set. The example wears the base badge (an orange «B» in the
-- card's corner, VRFW.player_badges) and a press on it names him in a notice («This is the base version of <NAME>.»).
-- Each set card answers the game's team questions by its own set: the team mark only on a set a team plays, greyed
-- only when the bank's team already plays that set; the sets' teams are read again whenever the game redraws the list
-- (a placement, a swap, a removal), never per frame.
-- A press on a set card is the press on the player the bank would have done (popup, team slot pick, search pick), with
-- that set chosen (VRFW.bank_set_grid.chosen). Back on the filtered grid restores the full bank on that player. Any
-- rebuild the game asks while filtered (tab, filter, search, a placement, a retire) ends the filter first. Definitions
-- only at load: a bank's patch file calls VRFW.bank_set_grid.attach(stem, opts).
if VRFW.bank_set_grid == nil then
  local C = VRFW.commands
  local crc32 = VRFW.crc32
  local G = {
    LIST = crc32("team14_01_chara_bank_list"),          -- the bank's card list
    CARD = crc32("team00_01_chara_card_for_list"),      -- the list's card layer
    BLANK = crc32("team00_01_chara_card_blank_for_list"),  -- the retail blank card of a list instance (dotted frame)
    BLANK_MARK = crc32("_icon_blank_mark_s01"),         -- its «+» mark
    BLANK_FACE = crc32("_icon_blank_chr_s01"),          -- its empty face
    TAB_BAR = crc32("cmn06_04_list_tab_attach_11_only"),  -- the strip above the grid that names it
    TAB_TEXT = crc32("_text_list_tab01"),
    BACK = crc32("back"),                               -- OnFunction key of Back
    TITLE = crc32("VRFW.PlayerSetScreen"),              -- «Sets of {1}»
    BASE_NOTICE = crc32("VRFW.PlayerSetBaseNotice"),    -- «This is the base version of <NAME>.»
    BASE_BADGE = "vrfw_bank_base_badge",                -- the example card's corner badge (Features/MenuEngine/Images/vrfw_bank_base_badge)
    BASE_BADGE_ORDER = 10,                              -- before the mods' player badges: the grid's own card mark
    CHARA_FIELD = 1,                                    -- CHARA_STATUS field: the card's character (his name)
    SE = { DECIDE = crc32("sy0000"), REFUSE = crc32("sy0003"), BACK = crc32("sy0006") },
    PRESS_MODES = { [0] = true, [3] = true },           -- select modes whose list press picks a player (retail n18)
    on = nil,           -- the filter: { handle, entries } (nil = the full bank)
    counts = nil,       -- the full bank's { count, default count } when the filter began
    chosen = nil,       -- the card the last press picked: { handle, set } / { handle, base = true }
    mode = 0,           -- the bank's select mode
    rows = {},          -- card instance -> the filtered grid's row it draws (UpdateItem)
    drawing = nil,      -- the entry of the card UpdateCharaCard is drawing now
    asking = nil,       -- the entry whose grey the game asks now (outside a draw: the focused card)
    tinted = {},        -- card instances drawn with the example tint
    tint = nil,         -- { colour = { r, g, b }, meshes } of [config.bank_set_grid], false when it is missing
    worn = nil,         -- { handle, slot }: the set the focused card wears while the filter is on
    own_build = false,  -- true while this library rebuilds the list
    tab_text = nil,     -- the strip's text as the game wrote it last
    swallowed = false,  -- the last OnEnter on the list was this library's: its OnDecideFocus is too
    refusals = {},      -- id -> { refused = function(entry), pressed = function(entry) }: cards a mod refuses (G.refuse)
    window_co = nil,    -- the coroutine of a window a press opened (G.window), resumed from Step until it ends
    opts = {},
    logger = nil,
  }
  --- Advanced: The bank set grid of this menu VM (docs/plans/bank-sets.md §4).
  VRFW.bank_set_grid = G

  local function log(...)
    G.logger = G.logger or VRFW.logger.new("VRFW.bank_set_grid")
    G.logger(...)
  end

  local function TL()
    return VRFW.team_loadout
  end

  local function sound(se)
    VRFW.host.command(C.SND_PLAY_SE, se)
  end

  -- True when this bank never picks a player's own card (attach's `base_never_picked`: true, or a function asked now).
  local function base_never_picked()
    local rule = G.opts.base_never_picked
    if type(rule) == "function" then
      return rule() == true
    end
    return rule == true
  end

  -- The cards of player `handle`'s filtered grid: his own card first (`base`; only an example, `example`, once he has a
  -- set a team can play), his sets (then his miximax / change builds), and the «+» card last.
  local function entries_of(handle)
    local list, any = {}, false
    for _, s in ipairs(TL().sets(handle)) do
      list[#list + 1] = { handle = handle, set = s }
      any = any or not s.locked
    end
    table.insert(list, 1, { handle = handle, base = true, example = any or base_never_picked() })
    list[#list + 1] = { handle = handle, new = true }
    return list
  end

  -- The first row of `entries` the cursor may stand on (0-based): his own card while he has no set, else his first set.
  local function first_open(entries)
    for i, e in ipairs(entries) do
      if not e.example then
        return i - 1
      end
    end
    return 0
  end

  -- Text `text_id` with player `handle`'s name for {1}.
  local function named(text_id, handle)
    local text = VRFW.host.command(C.TEXT_GET, text_id)
    local name = VRFW.host.command(C.CHARA_NAME, VRFW.host.command(C.CHARA_STATUS, handle, G.CHARA_FIELD))
    return VRFW.text_fold.fill_template(type(text) == "string" and text or "", type(name) == "string" and name or "")
  end

  -- «Sets of <name>» for player `handle`.
  local function title_of(handle)
    return named(G.TITLE, handle)
  end

  local function write_title(text)
    if text ~= nil then
      VRFW.host.real_menu_command(C.SET_MENU_TEXT_STRING, G.TAB_BAR, G.TAB_TEXT, text)
    end
  end

  -- The focused set card wears its set (his page shows its stats); nil slot = what he wore before.
  -- Another set of the same card goes straight on him (TL.set_wear ends the one he wore): one build change, so the plate
  -- redraws him once (TL.WORN_EVENT).
  local function wear(handle, slot)
    local worn = G.worn
    if worn ~= nil and worn.handle == handle and slot ~= nil and worn.slot ~= slot then
      G.worn = nil
    elseif worn ~= nil and (worn.handle ~= handle or worn.slot ~= slot) then
      TL().set_wear(worn.handle, nil)
      G.worn = nil
    end
    if slot ~= nil and G.worn == nil then
      local ok, why = TL().set_wear(handle, slot)
      if ok == true then
        G.worn = { handle = handle, slot = slot }
      else
        TL().set_wear(handle, nil)                  -- the set he wore before the refused one ends too
        log("set", slot, "of", VRFW.ids.hex_text(handle), "not worn:", tostring(why))
      end
    end
  end

  local function hide_blanks()
    local count = tonumber(VRFW.host.menu_command(C.GET_CREATE_LAYER_NUM, G.BLANK)) or 0
    for i = 0, count - 1 do
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, G.BLANK, i, false)
    end
  end

  -- The filter is off: nothing worn, no blank card, the game's title (the caller rebuilds the list or the game does).
  local function forget()
    wear(nil, nil)
    G.on, G.chosen, G.rows, G.drawing = nil, nil, {}, nil
    hide_blanks()
    write_title(G.tab_text)
  end

  -- Rebuilds the list the way the bank's filter screen does (ApplyCharaBankFilter: the list built again, the grid laid
  -- out again for its new length from its first row, the counters): a plain UpdateList keeps the grid's old length.
  local function rebuild()
    G.own_build = true
    local ok, err = pcall(ApplyCharaBankFilter)
    G.own_build = false
    if not ok then
      log("list rebuild failed:", tostring(err))
    end
  end

  --- Advanced: The entry of the focused card of the filtered grid; nil while the bank is not filtered.
  function G.focused()
    if G.on == nil then
      return nil
    end
    local row = tonumber(VRFW.host.menu_command(C.FOCUSED_ROW, G.LIST))
    return row ~= nil and G.on.entries[row + 1] or nil
  end

  --- Advanced: The entry of the filtered grid's card that card instance `instance` draws (its own state: a set entry
  --- carries the set's kind, partner and teams); nil on the full bank.
  function G.card_at(instance)
    if G.on == nil or instance == nil then
      return nil
    end
    local row = G.rows[instance]
    return row ~= nil and G.on.entries[row + 1] or nil
  end

  -- The focused card shows on his page: a set card wears its set, his own card his base build.
  local function show_focused()
    local entry = G.focused()
    if entry == nil then
      return
    end
    wear(entry.handle, entry.set ~= nil and entry.set.slot or nil)
    if type(UpdatePersonalPlate) == "function" then
      UpdatePersonalPlate(entry.handle)
    end
  end

  --- Advanced: Filters the grid on player `handle` (his own card, his set cards and the «+» card), the cursor on set
  --- `slot` (nil = his own card while he has no set, else his first set). True when the grid is filtered.
  function G.filter(handle, slot)
    local entries = entries_of(handle)
    if G.on == nil then
      G.counts = { GetCharaCountInList(), GetDefaultCharaCountInList() }
    end
    local ok, why = VRFW.host.command(C.VRFW_BANK_FILTER_ON, handle, #entries)
    if ok ~= true then
      log("player", VRFW.ids.hex_text(handle), "not filtered:", tostring(why))
      return false
    end
    wear(nil, nil)
    G.on, G.chosen = { handle = handle, entries = entries }, nil
    rebuild()
    if G.on == nil then
      return false
    end
    write_title(title_of(handle))
    local row = first_open(entries)
    for i, e in ipairs(entries) do
      if slot ~= nil and e.set ~= nil and e.set.slot == slot then
        row = i - 1
      end
    end
    VRFW.host.menu_command(C.LIST_FOCUS_ROW, G.LIST, row)
    show_focused()
    log("player", VRFW.ids.hex_text(handle), "filtered:", #entries, "card(s)")
    return true
  end

  --- Advanced: The sets of the filtered player changed (made, renamed, deleted): the grid shows them again, the cursor
  --- on set `slot` (nil = the card it was on when that card still stands, else his first set or «+»).
  function G.refresh(slot)
    if G.on == nil then
      return
    end
    local entry = G.focused()
    G.filter(G.on.handle, slot or (entry ~= nil and entry.set ~= nil and entry.set.slot or nil))
  end

  -- The filtered player's sets read again (the teams that play each one): a placement, a swap or a removal changed
  -- them. The rows keep their order: a set card takes its set's new data by slot.
  local function reread_sets()
    local by_slot = {}
    for _, s in ipairs(TL().sets(G.on.handle)) do
      by_slot[s.slot] = s
    end
    for _, e in ipairs(G.on.entries) do
      if e.set ~= nil and by_slot[e.set.slot] ~= nil then
        e.set = by_slot[e.set.slot]
      end
    end
  end

  --- Advanced: Runs window `fn` (VRFW.question.*) in a coroutine resumed from the bank's Step; while it runs the bank
  --- takes no press. False when a window already runs.
  function G.window(fn)
    if G.window_co ~= nil then
      return false
    end
    G.window_co = coroutine.create(fn)
    return true
  end

  -- A press on his own card when it is an example: the refused sound and the notice that names him over his card.
  local function base_notice(entry)
    sound(G.SE.REFUSE)
    local text = named(G.BASE_NOTICE, entry.handle)
    if text ~= "" then
      G.window(function()
        VRFW.question.notice(text, { window = VRFW.bank_pick.CONFIRM_WINDOW, object = entry.handle })
      end)
    end
  end

  --- Advanced: The full bank again, the cursor on the player the grid was filtered on.
  function G.restore()
    if G.on == nil then
      return
    end
    local handle = G.on.handle
    VRFW.host.command(C.VRFW_BANK_FILTER_OFF)
    forget()
    rebuild()
    if type(SelectListCharaByCharaStHdl) == "function" then
      SelectListCharaByCharaStHdl(handle)
    end
    if type(UpdatePersonalPlate) == "function" then
      UpdatePersonalPlate(handle)
    end
    log("player", VRFW.ids.hex_text(handle), "full bank again")
  end

  -- The grid entry the game asks about now (the card being drawn, or the one whose grey it asks) when it is a card of
  -- player `handle`; nil otherwise.
  local function row_entry(handle)
    local entry = G.drawing or G.asking
    if entry == nil or entry.handle ~= handle then
      return nil
    end
    return entry
  end

  -- True when a team slot of team set `set` plays the set of grid entry `entry` (his own card and «+»: never).
  local function set_in_team(entry, set)
    local key = entry.set ~= nil and entry.set.keys ~= nil and TL().team_key(set) or nil
    return key ~= nil and entry.set.keys[key] == true
  end
  --- Advanced: True when a team slot of team set `set` plays the set of grid entry `entry` (a set card); false for his
  --- own card and «+».
  G.set_in_team = set_in_team

  -- [config.bank_set_grid]: the example card's tint and the meshes it colours; false (logged once) when missing.
  local function example_tint()
    if G.tint == nil then
      local colour = table.pack(VRFW.host.command(C.VRFW_CONFIG_GET, "VRFW", "bank_set_grid.example_tint"))
      local names = table.pack(VRFW.host.command(C.VRFW_CONFIG_GET, "VRFW", "bank_set_grid.example_meshes"))
      local meshes = {}
      for i = 1, names.n do
        if type(names[i]) == "string" then meshes[#meshes + 1] = VRFW.name_ids[names[i]] end
      end
      if colour.n == 3 and type(colour[1]) == "number" and type(colour[2]) == "number" and type(colour[3]) == "number"
        and #meshes > 0 then
        G.tint = { colour = { colour[1], colour[2], colour[3] }, meshes = meshes }
      else
        log("ERROR options.toml [config.bank_set_grid] example_tint / example_meshes missing: the example card keeps its colours")
        G.tint = false
      end
    end
    return G.tint or nil
  end

  -- Card instance `instance` drawn with the example tint (`on`) or with its own colours.
  local function paint_example(instance, on)
    local t = example_tint()
    if t == nil then
      return
    end
    local c = on and t.colour or { 1, 1, 1 }
    for _, mesh in ipairs(t.meshes) do
      VRFW.host.menu_command(C.SET_PRIM_COLOR, G.CARD, instance, mesh, c[1], c[2], c[3])
    end
    G.tinted[instance] = on or nil
  end

  --- Advanced: Adds (or replaces) rule `id` that refuses cards of the filtered grid: `rule.refused(entry)` answers true
  --- for a card (an entry as `card_at` gives it) that is drawn greyed and whose press is refused (the refused sound, then
  --- `rule.pressed(entry)` when given, e.g. a notice). The rest of his cards stay free. nil `rule` removes it.
  function G.refuse(id, rule)
    G.refusals[id] = rule
  end

  -- The rule that refuses grid card `entry`, or nil when none does.
  local function refusal_of(entry)
    for id, rule in pairs(G.refusals) do
      local ok, refused = pcall(rule.refused, entry)
      if not ok then
        log("refusal", id, "failed:", tostring(refused))
      elseif refused == true then
        return rule
      end
    end
    return nil
  end

  --- Advanced: The set card the last press on the filtered grid picked ({ handle, set = an entry of
  --- VRFW.team_loadout.sets } or, while he has no set, { handle, base = true }); nil for a press on the full bank.
  function G.chosen_card()
    return G.chosen
  end

  -- The «+» card: an empty set, the grid shown again on it.
  local function make_set()
    local handle = G.on.handle
    local slot, why = TL().set_create(handle)
    log("player", VRFW.ids.hex_text(handle), "new set", tostring(slot), tostring(why))
    if slot == nil then
      sound(G.SE.REFUSE)
      return
    end
    sound(G.SE.DECIDE)
    G.refresh(slot)
  end

  -- True when this bank's press on `handle` would act on him (the game's own checks).
  local function pressable(handle)
    if type(handle) ~= "number" or handle == 0 then
      return false
    end
    if type(IsBankCharaEnabled) == "function" and not IsBankCharaEnabled(handle) then
      return false
    end
    return not (G.opts.refuse_greyed and type(IsGrayOutBankChara) == "function" and IsGrayOutBankChara(handle))
  end

  -- True when the bank's grid filters on `handle`: not the hidden card box, not a player a bank rule keeps retail.
  local function applies(handle)
    if TL() == nil or VRFW.host.command(C.VRFW_CARD_BOX_BANK_ACTIVE) == true then
      return false
    end
    local Bank = VRFW.bank_commands
    for name, rule in pairs(Bank ~= nil and Bank.rules() or {}) do
      local retail = type(rule) == "table" and rule.retail or nil
      if type(retail) == "function" then
        local ok, answer = pcall(retail, handle)
        if not ok then
          log("bank rule", name, "failed:", tostring(answer))
        elseif answer == true then
          return false
        end
      end
    end
    return true
  end

  -- A press on the list: on the full bank it filters on the player; on the filtered grid «+» makes a set, a card a
  -- mod refuses plays the refused sound (and the rule's notice), his example card shows the base notice, and his own card
  -- (no set yet) or a set card is the bank's own press with that card chosen. Answers true when this library took the
  -- press.
  local function press()
    G.chosen = nil
    if not G.PRESS_MODES[G.mode] then
      return false
    end
    if G.on == nil then
      local handle = GetSelectedCharaStHdlInList()
      if not pressable(handle) or not applies(handle) or not G.filter(handle) then
        return false
      end
      sound(G.SE.DECIDE)
      return true
    end
    local entry = G.focused()
    if entry == nil then
      return false
    end
    if entry.new then
      make_set()
      return true
    end
    local rule = refusal_of(entry)
    if rule == nil and entry.example then
      base_notice(entry)
      return true
    end
    if rule ~= nil then
      sound(G.SE.REFUSE)
      if type(rule.pressed) == "function" then
        local ok, why = pcall(rule.pressed, entry)
        if not ok then
          log("refused press failed:", tostring(why))
        end
      end
      return true
    end
    wear(nil, nil)
    G.chosen = entry
    return false
  end

  local function attach_hooks(stem)
    local ID = "VRFW.bank_set_grid"

    VRFW.host.on(stem, "OnInit", { id = ID .. ".open", phase = "before", fn = function()
      VRFW.host.command(C.VRFW_BANK_FILTER_OFF)
      G.on, G.chosen, G.worn, G.mode, G.tab_text, G.swallowed = nil, nil, nil, 0, nil, false
      G.rows, G.drawing, G.asking, G.tinted, G.window_co = {}, nil, nil, {}, nil
    end })

    -- A window a press opened (G.window) runs from Step until it closes.
    -- frame-calls: resumes only while such a window is up; idle frames call nothing
    VRFW.host.on(stem, "Step", { id = ID .. ".window", phase = "after", fn = function()
      local co = G.window_co
      if co == nil then
        return
      end
      local ok, err = coroutine.resume(co)
      if not ok then
        log("window failed:", tostring(err))
        G.window_co = nil
      elseif coroutine.status(co) == "dead" then
        G.window_co = nil
      end
    end })

    VRFW.host.on(stem, "FinalizeMenu", { id = ID .. ".close", phase = "before", create = true, fn = function()
      if G.on ~= nil then
        VRFW.host.command(C.VRFW_BANK_FILTER_OFF)
        wear(nil, nil)
        G.on, G.chosen, G.rows, G.drawing = nil, nil, {}, nil
      end
    end })

    VRFW.host.on(stem, "ChangeSelectMode", { id = ID .. ".mode", phase = "before", fn = function(mode)
      G.mode = tonumber(mode) or 0
    end })

    -- A rebuild the game asks while filtered ends the filter first; a rebuild of this library that no longer holds the
    -- player (he left the bank) ends it before the grid paints.
    VRFW.host.on(stem, "SetCharaBankListFilter", { id = ID .. ".build", phase = "around", fn = function(nxt, ...)
      if G.on ~= nil and not G.own_build then
        VRFW.host.command(C.VRFW_BANK_FILTER_OFF)
        forget()
      end
      local r = table.pack(nxt(...))
      if G.on ~= nil and G.own_build and VRFW.host.command(C.VRFW_BANK_FILTER_HANDLE) == nil then
        forget()
      end
      return table.unpack(r, 1, r.n)
    end })

    -- The counters keep the full bank's numbers while filtered (owner answer 15).
    VRFW.host.on(stem, "GetCharaCountInList", { id = ID .. ".count", phase = "around", fn = function(nxt, ...)
      if G.on ~= nil and G.counts ~= nil then
        return G.counts[1]
      end
      return nxt(...)
    end })
    VRFW.host.on(stem, "GetDefaultCharaCountInList", { id = ID .. ".default_count", phase = "around",
      fn = function(nxt, ...)
      if G.on ~= nil and G.counts ~= nil then
        return G.counts[2]
      end
      return nxt(...)
    end })

    -- Each card instance remembers the row it draws (VRFW.bank_set_grid.card_at). The last card of the filtered grid is
    -- the «+» card: the retail blank card on an empty card.
    VRFW.host.on(stem, "UpdateItem", { id = ID .. ".card", phase = "around",
      fn = function(nxt, layer, instance, index, ...)
      local draw = select(3, ...)
      if layer == G.CARD and type(instance) == "number" then
        G.rows[instance] = (G.on ~= nil and draw) and tonumber(index) or nil
      end
      local r = table.pack(nxt(layer, instance, index, ...))
      if layer ~= G.CARD or type(instance) ~= "number" or G.on == nil or not draw then
        return table.unpack(r, 1, r.n)
      end
      local plus = index == #G.on.entries - 1
      if plus then
        UpdateCharaCard(layer, instance, 0)
        VRFW.host.menu_command(C.SET_MESH_VISIBLE, G.BLANK, G.BLANK_FACE, false, instance)
        VRFW.host.menu_command(C.SET_MESH_VISIBLE, G.BLANK, G.BLANK_MARK, true, instance)
      end
      VRFW.host.menu_command(C.SET_LAYER_VISIBLE, G.BLANK, instance, plus)
      return table.unpack(r, 1, r.n)
    end })

    -- The card being drawn (its row, not its player: every row is the same player); his example card gets the
    -- example tint, any other card drawn by an instance that wore it gets its own colours back.
    VRFW.host.on(stem, "UpdateCharaCard", { id = ID .. ".drawing", phase = "around", fn = function(nxt, layer, instance, ...)
      G.drawing = layer == G.CARD and G.card_at(instance) or nil
      local entry = G.drawing
      local r = table.pack(nxt(layer, instance, ...))
      G.drawing = nil
      if layer == G.CARD and type(instance) == "number" then
        local example = entry ~= nil and entry.example == true
        if example or G.tinted[instance] then
          paint_example(instance, example)
        end
      end
      return table.unpack(r, 1, r.n)
    end })

    -- A grid card is greyed when a mod's rule refuses it or the bank's team already plays its set (the game asks
    -- IsCharaInTeam, answered by the row below); his example card is tinted instead, never greyed. The card being
    -- drawn, else the focused one, answers for the filtered grid.
    VRFW.host.on(stem, "IsGrayOutBankChara", { id = ID .. ".grey", phase = "around", fn = function(nxt, ...)
      local entry = G.drawing
      if entry == nil and G.on ~= nil then
        entry = G.focused()
      end
      if entry == nil then
        return nxt(...)
      end
      if entry.example then
        return false
      end
      if not entry.new and refusal_of(entry) ~= nil then
        return true
      end
      G.asking = entry
      local r = table.pack(pcall(nxt, ...))
      G.asking = nil
      if not r[1] then
        error(r[2], 0)
      end
      return table.unpack(r, 2, r.n)
    end })

    -- Whether the card of a grid row is in team set `set`: a set card when a team slot of that team plays its set, his
    -- example card and «+» never. His own card while he has no set and rows of another player keep the game's answer.
    VRFW.host.on(stem, "IsCharaInTeam", { id = ID .. ".in_team", phase = "around", fn = function(nxt, handle, set, ...)
      local entry = row_entry(handle)
      if entry == nil or (entry.base and not entry.example) then
        return nxt(handle, set, ...)
      end
      return set_in_team(entry, set)
    end })

    -- Whether the card of a grid row is in any team (the team mark on its corner): only a set some team plays; his own
    -- card never wears it.
    VRFW.host.on(stem, "IsCharaInAnyTeam", { id = ID .. ".any_team", phase = "around", fn = function(nxt, handle, ...)
      local entry = row_entry(handle)
      if entry == nil then
        return nxt(handle, ...)
      end
      return entry.set ~= nil and entry.set.teams ~= nil and #entry.set.teams > 0
    end })

    -- The focused card shows on his page (a set card wears its set, his own card his base build).
    VRFW.host.on(stem, "OnChangeFocus", { id = ID .. ".focus", phase = "around", fn = function(nxt, layer, ...)
      local r = table.pack(nxt(layer, ...))
      if G.on ~= nil and layer == G.CARD then
        show_focused()
      end
      return table.unpack(r, 1, r.n)
    end })

    VRFW.host.on(stem, "OnEnter", { id = ID .. ".press", phase = "around", after = { "VRFW.bank_pick.enter" },
      fn = function(nxt, layer, ...)
      if G.window_co ~= nil then                     -- a window of the grid is up: no press
        return 1
      end
      G.swallowed = false
      if layer ~= G.LIST or not press() then
        return nxt(layer, ...)
      end
      G.swallowed = true
      return 1
    end })

    -- The decide of a press this library took goes nowhere (before the search pick and the team slot pick see it).
    VRFW.host.on(stem, "OnDecideFocus", { id = ID .. ".decide", phase = "around",
      before = { "VRFW.bank_pick.decide", "VRFW.bank_sets.pick" }, fn = function(nxt, layer, ...)
      if G.window_co ~= nil or (layer == G.LIST and G.swallowed) then
        G.swallowed = false
        return
      end
      return nxt(layer, ...)
    end })

    -- Back on the filtered grid: the full bank again, on that player.
    VRFW.host.on(stem, "OnFunction", { id = ID .. ".back", phase = "around", fn = function(nxt, key, ...)
      if key ~= G.BACK or G.on == nil or VRFW.host.menu_command(C.IS_CTRL_FOCUS_ACTIVE, G.LIST) ~= true then
        return nxt(key, ...)
      end
      sound(G.SE.BACK)
      G.restore()
    end })

    -- The game redraws the list after a placement, a swap or a removal (ChangeTeamDock, UpdateList): the filtered
    -- player's set cards are drawn with the teams that play them now.
    VRFW.host.hook_command(C.LIST_REFRESH, function(nxt, id, layer, ...)
      if layer == G.LIST and G.on ~= nil and not G.own_build then
        reread_sets()
      end
      return nxt(id, layer, ...)
    end, ID .. ".teams", { menu = true })

    -- The strip's text as the game writes it: written back when the filter ends.
    VRFW.host.hook_command(C.SET_MENU_TEXT_STRING, function(nxt, id, layer, node, text, ...)
      if layer == G.TAB_BAR and node == G.TAB_TEXT then
        G.tab_text = text
      end
      return nxt(id, layer, node, text, ...)
    end, ID .. ".title", { menu = true })
  end

  -- The example card wears the base badge in its corner (the card being drawn is a row of the filtered grid).
  local function register_base_badge()
    VRFW.player_badge_providers = VRFW.player_badge_providers or {}
    table.insert(VRFW.player_badge_providers, {
      id = "VRFW.bank_set_grid.base",
      badge = {
        order = G.BASE_BADGE_ORDER,
        sprite = G.BASE_BADGE,
        has = function()
          return G.drawing ~= nil and G.drawing.example == true
        end,
      },
    })
  end

  --- Advanced: Puts the set grid on bank menu `stem` (a chara_bank_menu-like screen). `opts.refuse_greyed`: a greyed
  --- card is no press (the search bank's rule); `opts.base_never_picked` (true, or a function asked at each filter):
  --- the player's own card is an example even while he has no set.
  function G.attach(stem, opts)
    G.opts = opts or {}
    attach_hooks(stem)
    register_base_badge()
  end
end
