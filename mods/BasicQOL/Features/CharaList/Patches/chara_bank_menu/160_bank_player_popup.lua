-- BasicQOL player bank: A on a player opens a seven-row command popup (the skill table, the equipment and the passives
-- of that player, a quick retire that saves); the bonds club bank and the players a declared rule keeps get the game's
-- own popup.
-- Sets (docs/plans/bank-sets.md §4): A on a player filters the bank grid to his set cards (VRFW.bank_set_grid, which
-- alone makes a new set from its «+» card); A on a set card opens this popup for that set: its screens edit that set
-- (he wears it meanwhile; a set several teams play asks on leaving, when changed, whether the edit goes to all of
-- them or to a copy),
-- «add to team» places him with it (VRFW.bank_sets), «use in this team» makes the team in use play it, two more rows
-- rename and delete it; a miximax / change card is never placed in a team. Back on the popup returns to the filtered
-- grid.
BasicQOL = BasicQOL or {}
if BasicQOL.bank_popup == nil then
  local C = VRFW.commands
  local Keys = VRFW.menu_keys
  local Param = VRFW.param
  local crc32 = VRFW.crc32
  local STEM = VRFW.host.script()
  local OWNER = "BasicQOL.bank_popup"
  local P = {
    BANK_MENU = crc32(STEM),
    PLATE_MENU = crc32("personal_plate_menu"),
    EQUIPMENT_MENU = crc32("equip_menu"),
    BOARD_MENU = crc32("ability_learning_board_menu"),
    MAIN_MENU = crc32("main_menu"),
    SOUND_ACCEPT = crc32("sy0000"),
    SOUND_REFUSE = crc32("sy0003"),
    -- The retail callback name of the bank's command popup.
    CALLBACK = "OnCharaBankSubWindowFunction",
    -- The retail rows of the popup this one forwards to, and the retail check box row.
    RETAIL_ROW = { ADD_TO_TEAM = 0, RETIRE = 2, RECOVER_EQUIPMENT = 4, AUTO_RECOVER = 5 },
    -- The retail menu_text ids of the rows and of their explanations.
    TEXT = {
      ADD_TO_TEAM = 3932059529, SKILL_TABLE = 2489792255, EQUIPMENT = 241013657, PASSIVES = 2906972837,
      QUICK_RETIRE = 964589140, RECOVER_EQUIPMENT = 3836303276, AUTO_RECOVER = 2951363585,
      EXPLAIN_RETIRE = 636011825, EXPLAIN_RECOVER = 3363291442,
      EXPLAIN_AUTO_RECOVER = 1955677377,
    },
    -- The popup's window: its size code from its row count and window kind (VRFW.list_rows.size_code), its place
    -- from [config.bank_player_popup] window_x / window_top (the top on the bank's list panel).
    -- The explanation window the retail popup fills; it sits explanation_below px under the popup's top.
    EXPLANATION = {
      LAYER = crc32("win05_91_explanation_window"), TEXT = crc32("_text_flavor01"), BASE = crc32("_pos_base01"),
    },
    -- A retail command whose name is not known (row, on): the check box of a sub window row.
    CHECK_BOX = 628044124,
    -- Parameters the retail OnInit reads and deletes: the menu that owns the bank's button guide, and the bank kind.
    GUIDE_OWNER = VRFW.menu_keys.GUIDE_OWNER,
    BANK_KIND = 3997999031,
    BONDS_CLUB_KIND = 1,
    -- The global bit flag of «recover equipment automatically in the bank».
    AUTO_RECOVER_FLAG = 229430511,
    -- Parameters of the screens: the formation and the player of equip_menu.
    FORMATION = VRFW.menu_keys.FORMATION,
    EQUIPMENT_PLAYER = 1038144478,
    -- The other parameters equip_menu_select reads (names not known): L1 / R1 walk the team, opened over the main menu,
    -- the card's size, the opener shows the footer, the story attack / defence plate, the player's place in the team.
    MEMBER_LIST = 2029825652, OVER_MAIN_MENU = 363718978, CARD_TYPE = 4145209998, GUIDE_ON_PARENT = 3308763177,
    RPG_PARAMS = 2719720834, MEMBER_INDEX = 622145442,
    TEAM_TYPE_ELEVEN = 0,
    -- The team set field that holds the formation (CMND_GET_TEAM_SET_INFO).
    TEAM_SET_FORMATION = 4,
    LOG_LINES = 40,
    shown = false, armed = false, save_after_retire = false, bonds_club = false,
    guide_owner = nil, window_wrapper = nil, logged = 0, logger = nil, rows = nil,
    -- The set card the popup is for (pressed on the filtered bank grid: { handle, set } / { handle, base = true });
    -- nil = a plain card.
    card = nil,
    -- The texts of the set rows (bank_set_texts.toml).
    SET_TEXT = {
      USE_IN_TEAM = crc32("BasicQOL.Bank.UseInTeam"),
      RENAME_SET = crc32("BasicQOL.Bank.RenameSet"), DELETE_SET = crc32("BasicQOL.Bank.DeleteSet"),
      RENAME_BUILD = crc32("BasicQOL.Bank.RenameBuild"), DELETE_BUILD = crc32("BasicQOL.Bank.DeleteBuild"),
      DELETE_ASK = "BasicQOL.Bank.DeleteAsk", DELETE_ASK_TEAMS = "BasicQOL.Bank.DeleteAskTeams",
      -- why a row is grey (the explanation window shows it while the row is focused)
      WHY_ADD_LOCKED = crc32("BasicQOL.Bank.WhyAddLocked"),
      WHY_PASSIVES_OFF = crc32("BasicQOL.Bank.WhyPassivesOff"),
      WHY_PASSIVES_NO_SLOT = crc32("BasicQOL.Bank.WhyPassivesNoSlot"),
      WHY_USE_NOT_MEMBER = crc32("BasicQOL.Bank.WhyUseNotMember"),
      WHY_USE_ALREADY = crc32("BasicQOL.Bank.WhyUseAlready"),
      NAME_TITLE = crc32("BasicQOL.Bank.SetNameTitle"), NAME_KEEP = "BasicQOL.Bank.SetNameKeep",
    },
  }
  BasicQOL.bank_popup = P

  local function log(...)
    if P.logged < P.LOG_LINES then
      P.logged = P.logged + 1
      P.logger = P.logger or VRFW.logger.new("BasicQOL bank_popup")
      P.logger(...)
    end
  end

  -- Runs the mod's part; a failure is logged and answered as false.
  local function guarded(what, fn, ...)
    local r = table.pack(pcall(fn, ...))
    if not r[1] then
      log(what, "failed", tostring(r[2]))
      return false
    end
    return true, table.unpack(r, 2, r.n)
  end

  local function menu_exists(menu)
    return funcLuaMenuCommand(C.IS_EXIST_MENU_OBJECT, menu) == true
  end

  -- Whether a menu exists, asked again only after a menu opened or closed somewhere (VRFW.menu.presence).
  local function menu_present(menu)
    return VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, menu)
  end

  -- A started real-time wait of options.toml [config.bank_player_popup] `key` seconds (an error names a missing key).
  local function wait_of(key)
    local seconds = VRFW.host.config("BasicQOL", "bank_player_popup." .. key, "number")
    local w = VRFW.key_repeat.wait_seconds(seconds)
    w:start()
    w.seconds = seconds
    return w
  end

  -- A number of options.toml [config.bank_player_popup] `key`.
  local function popup_number(key)
    return VRFW.host.config("BasicQOL", "bank_player_popup." .. key, "number")
  end

  local function refuse_sound()
    funcLuaCommand(C.SND_PLAY_SE, P.SOUND_REFUSE)
  end

  -- True when a rule another mod declared answers true for this player (kinds "retail" and "lock").
  local function rule_says(kind, handle)
    local Bank = VRFW.bank_commands
    if type(Bank) ~= "table" or type(Bank.rules) ~= "function" then
      return false
    end
    for name, rule in pairs(Bank.rules()) do
      local answer = type(rule) == "table" and rule[kind] or nil
      if type(answer) == "function" then
        local ok, value = pcall(answer, handle)
        if not ok then
          log("rule failed", name, kind, tostring(value))
        elseif value == true then
          return true
        end
      end
    end
    return false
  end

  -- The passive editor of this mod, when its screens are loaded (run(handle, guide owner, options) -> taken).
  local function passive_session()
    local session = BasicQOL.passive_session
    if type(session) == "table" and type(session.run) == "function" then
      return session
    end
    return nil
  end

  -- What the passive choices service says of this player: "off" (no choices here, or no editor loaded), "no slot"
  -- (none of his slots may change) or "editable".
  local function passives_state(handle)
    local known, mode = VRFW.host.command(C.VRFW_PASSIVE_CONFIG_INFO, handle)
    if known ~= true or passive_session() == nil then
      return "off"
    end
    return type(mode) == "number" and mode > 0 and "editable" or "no slot"
  end

  -- Back in the bank: the list (the filtered grid on its own sets) and the player page are redrawn and the input and
  -- the guide come back.
  local function back_to_bank(handle)
    local grid = VRFW.bank_set_grid
    if grid ~= nil and grid.on ~= nil then
      pcall(grid.refresh)
    else
      pcall(UpdateList)
    end
    if menu_exists(P.PLATE_MENU) then
      pcall(UpdatePersonalPlate, handle)
    end
    SetCharaBankInputEnabled(true)
    pcall(UpdateButtonGuide)
  end

  -- The team set of the versus team and its formation.
  local function versus_team()
    local team_set = funcLuaCommand(C.GET_VS_USE_TEAM_SET)
    local known, formation = VRFW.host.command(C.GET_TEAM_SET_INFO, team_set, 0, P.TEAM_SET_FORMATION)
    return team_set, known and formation or 0
  end

  -- The parameters the formation gives equip_menu for one player (equip_menu_select OnInit), as { key, value, kind }.
  local function equipment_parameters(handle)
    local main_menu = true
    if type(MAIN_MENU) == "table" and type(MAIN_MENU.IsEnableUseMainMenu) == "function" then
      local ok, usable = pcall(MAIN_MENU.IsEnableUseMainMenu)
      main_menu = not ok or usable == true
    end
    local team_set, formation = versus_team()
    return {
      { Keys.LINEUP_TEAM_TYPE, P.TEAM_TYPE_ELEVEN, "plain" },
      { P.MEMBER_LIST, false },          -- false: one player, no walk through the team
      { P.OVER_MAIN_MENU, main_menu },
      { P.CARD_TYPE, 0 },
      { P.GUIDE_ON_PARENT, false },
      { P.RPG_PARAMS, main_menu },
      { P.EQUIPMENT_PLAYER, handle },
      { Keys.LINEUP_TEAM_SET, team_set },
      { P.MEMBER_INDEX, 0 },
      { P.FORMATION, formation },
    }
  end

  -- The parameters the team dock gives the ability board for one player, the versus team as its context.
  local function board_parameters(handle)
    local team_set, formation = versus_team()
    return {
      { Keys.BOARD_PLAYER, handle },
      { P.FORMATION, formation },
      { Keys.LINEUP_TEAM_SET, team_set },
      { Keys.LINEUP_TEAM_TYPE, P.TEAM_TYPE_ELEVEN, "plain" },
    }
  end

  local function clear_keys(keys)
    for _, key in ipairs(keys or {}) do
      Param.clear(key)
    end
  end

  local function clear_parameters(parameters)
    for _, parameter in ipairs(parameters) do
      Param.clear(parameter[1])
    end
  end

  -- Opens the screen over the bank, whose layers and player page leave the screen, and waits until it closes; answers
  -- whether it appeared.
  local function show_screen(menu, parameters, visit)
    for _, parameter in ipairs(parameters) do
      Param.replace(parameter[1], parameter[2], parameter[3])
    end
    SetCharaBankInputEnabled(false)
    if type(waitFalse) == "function" then
      waitFalse(function()
        return funcLuaCommand(C.IS_OPENING_MENU_OBJECT, P.BANK_MENU)
      end)
    end
    if menu_exists(P.PLATE_MENU) then
      visit.plate_hidden = true
      VRFW.host.menu_command(C.SUSPEND_MENU_OBJECT, P.PLATE_MENU)
    end
    funcLuaMenuCommand(C.SUSPEND_LAYER_GROUP, P.BANK_MENU, 1)
    visit.suspended = true
    funcLuaCommand(C.OPEN_MENU_OBJECT, menu)
    coroutine.yield()
    local appeared = false
    local wait = wait_of("screen_open_seconds")
    while true do
      if menu_present(menu) then
        appeared = true
        break
      end
      if wait:over() then break end
      coroutine.yield()
    end
    if appeared then
      while menu_present(menu) do
        coroutine.yield()
      end
    else
      log("menu did not open within", wait.seconds, "s", menu)
      refuse_sound()
    end
    coroutine.yield()
    return appeared
  end

  local TL = function() return VRFW.team_loadout end

  -- Text `key` with its {1}, {2}... filled with the values.
  local function text_of(key, ...)
    return VRFW.text_fold.fill_template(VRFW.host.text(key), ...)
  end

  -- The build value player `handle` wears now (the build field's line of his values); nil when none.
  local function worn_build(handle)
    local field = VRFW.host.command(C.VRFW_PLAYER_BUILD_FIELD)
    if type(field) ~= "string" or field == "" then
      return nil
    end
    for line in tostring(TL().collect(handle) or ""):gmatch("[^\n]+") do
      local key, value = line:match("^([^=]+)=(.*)$")
      if key == field then
        return value
      end
    end
    return nil
  end

  -- The build slot the popup's card edits: its set, or for the own card of a player without builds a new set made
  -- from what he wears (owner: editing a player in the bank makes him a set), which the card names from then on; nil
  -- for a plain card or a refusal.
  local function card_build(handle)
    local card = P.card
    if card == nil then
      return nil
    end
    if card.set ~= nil then
      return card.set.slot
    end
    local slot, why = TL().set_create(handle, worn_build(handle) or "")
    if slot == nil then
      log("set: no set made for", handle, tostring(why))
      return nil
    end
    log("set: base card of", handle, "made set", slot)
    card.set, card.base = { slot = slot }, nil
    return slot
  end

  -- Opens one screen for one bank player; the bank comes back whatever happens to the screen. On a set card the player
  -- wears that set while the screen is up: the edits go into the set, then he wears what he wore before.
  local function visit_screen(menu, parameters, extra_keys, handle)
    local visit = { suspended = false, plate_hidden = false }
    clear_keys(extra_keys)
    local slot = card_build(handle)
    if slot ~= nil then
      local worn, why = TL().set_wear(handle, slot)
      if worn ~= true then
        log("set wear refused", handle, slot, tostring(why))
        slot = nil
      end
    end
    local _, appeared = guarded("screen", show_screen, menu, parameters, visit)
    if visit.suspended then
      VRFW.host.menu_command(C.RESUME_LAYER_GROUP, P.BANK_MENU, 1)
    end
    if visit.plate_hidden then
      VRFW.host.menu_command(C.RESUME_MENU_OBJECT, P.PLATE_MENU)
    end
    -- after the bank is back: ending the wear may ask whether the edit of a shared set goes to all its teams
    if slot ~= nil then
      TL().set_wear(handle, nil)
    end
    -- Nothing of this call may reach another screen.
    clear_parameters(parameters)
    clear_keys(extra_keys)
    log("screen closed", menu, "player", handle, "appeared", tostring(appeared == true))
    back_to_bank(handle)
  end

  -- The skill table a mod declared (menu, params "equip" or "board", clear), or the game's ability board.
  local function skill_table_screen()
    local Bank = VRFW.bank_commands
    local spec = nil
    if type(Bank) == "table" and type(Bank.skill_table) == "function" then
      spec = Bank.skill_table()
    end
    if type(spec) ~= "table" or type(spec.menu) ~= "number" then
      return P.BOARD_MENU, board_parameters, nil
    end
    return spec.menu, spec.params == "equip" and equipment_parameters or board_parameters, spec.clear
  end

  local function open_skill_table(handle)
    WaitCloseSubWindow(false)
    funcLuaCommand(C.SND_PLAY_SE, P.SOUND_ACCEPT)
    local menu, parameters_of, extra_keys = skill_table_screen()
    visit_screen(menu, parameters_of(handle), extra_keys, handle)
  end

  local function open_equipment(handle)
    WaitCloseSubWindow(false)
    funcLuaCommand(C.SND_PLAY_SE, P.SOUND_ACCEPT)
    visit_screen(P.EQUIPMENT_MENU, equipment_parameters(handle), nil, handle)
  end

  -- Whether the player page is open over the bank (the bank script's local `flag`); nil when it cannot be read.
  local function plate_open()
    local flag = VRFW.host.local_value(STEM, "flag")
    if type(flag) == "boolean" then
      return flag
    end
    return nil
  end

  -- The passive editor runs on the player page, which the bank always builds and only hides.
  local function edit_passives(session, handle)
    SetCharaBankInputEnabled(false)
    local was_open = plate_open()
    local close_after = false
    if was_open ~= true and type(OpenPersonalPlate) == "function" then
      close_after = pcall(OpenPersonalPlate) and was_open == false
      -- the page slides in (retail PlayOffsetAnimCharaBankPersonalPlate): the editor starts once that animation ran
      local slide = wait_of("plate_slide_seconds")
      while not slide:over() do
        coroutine.yield()
      end
    end
    log("passives: page open before", tostring(was_open), "close after", tostring(close_after))
    pcall(UpdatePersonalPlate, handle)
    coroutine.yield()
    local ok, taken = guarded("passive editor", session.run, handle, P.guide_owner, { hide_menu = P.BANK_MENU })
    if ok and not taken then
      log("passive editor not taken", handle)
    end
    if close_after and type(ClosePersonalPlate) == "function" then
      pcall(ClosePersonalPlate)
    end
  end

  local function open_passives(handle)
    WaitCloseSubWindow(false)
    local session = passive_session()
    if passives_state(handle) ~= "editable" then
      refuse_sound()
    else
      local slot = card_build(handle)
      if slot ~= nil and TL().set_wear(handle, slot) ~= true then
        slot = nil
      end
      guarded("passives", edit_passives, session, handle)
      if slot ~= nil then
        TL().set_wear(handle, nil)
      end
    end
    back_to_bank(handle)
  end

  -- The game's «recover equipment automatically» flag of the bank.
  local function auto_recover_on()
    return funcLuaCommand(C.GET_GLOBAL_BIT_FLAG, P.AUTO_RECOVER_FLAG)
  end

  local check_box_position

  -- The check box row switches the game's flag and shows it.
  local function switch_auto_recover()
    funcLuaCommand(C.SET_GLOBAL_BIT_FLAG, P.AUTO_RECOVER_FLAG, not auto_recover_on())
    funcLuaCommand(P.CHECK_BOX, check_box_position(), auto_recover_on())
  end

  -- The name of the popup's set card, its dock numbers (VRFW.team_loadout.set_label).
  local function card_label()
    return TL().set_label(P.card.set)
  end

  -- True when the popup's set may become the one its player plays in the team in use: a set (never a miximax / change
  -- build), a player of that team, a set that team does not play for him yet.
  local function usable_in_team(handle)
    local set = P.card ~= nil and P.card.set or nil
    if set == nil or set.locked or not TL().is_active_member(handle) then
      return false
    end
    return TL().build_ref("", handle, 1) ~= set.slot
  end

  -- The text that says why «use in this team» is grey for this player (nil when it is not).
  local function why_not_usable(handle)
    local set = P.card ~= nil and P.card.set or nil
    if set == nil or set.locked or not TL().is_active_member(handle) then
      return P.SET_TEXT.WHY_USE_NOT_MEMBER
    end
    return P.SET_TEXT.WHY_USE_ALREADY
  end

  -- The team in use plays the popup's set for its player (owner 2026-12-09: «usar en este equipo»).
  local function use_in_team(handle)
    WaitCloseSubWindow(false)
    local slot = P.card.set.slot
    if TL().use_build(handle, 1, slot) then
      funcLuaCommand(C.SND_PLAY_SE, P.SOUND_ACCEPT)
      log("set", slot, "of", handle, "now played in the team in use")
    else
      refuse_sound()
    end
    back_to_bank(handle)
  end

  -- Renames the popup's set (or extra build) with the game keyboard.
  local function rename_set(handle)
    WaitCloseSubWindow(false)
    funcLuaCommand(C.SND_PLAY_SE, P.SOUND_ACCEPT)
    SetCharaBankInputEnabled(false)
    local set = P.card.set
    local name = VRFW.question.name(set.name or card_label().name, { title = P.SET_TEXT.NAME_TITLE,
      confirm = function(live) return VRFW.question.ask(text_of(P.SET_TEXT.NAME_KEEP, live)) end })
    if type(name) == "string" then
      if TL().rename_build(handle, set.slot, name) then
        log("set", set.slot, "of", handle, "renamed")
      else
        refuse_sound()
      end
    end
    back_to_bank(handle)
  end

  -- Deletes the popup's set (or extra build); asks first, naming the teams that play it (owner answer 10) and what
  -- else is lost with it (TL.delete_notes).
  local function delete_set(handle)
    WaitCloseSubWindow(false)
    SetCharaBankInputEnabled(false)
    local set, label = P.card.set, card_label()
    local ask = label.teams ~= "" and text_of(P.SET_TEXT.DELETE_ASK_TEAMS, label.name, label.teams)
      or text_of(P.SET_TEXT.DELETE_ASK, label.name)
    -- what else goes with it (owner 2026-12-21: a set's miximax), one line each
    for _, line in ipairs(TL().delete_notes(handle, set.slot)) do ask = ask .. "\n" .. line end
    if VRFW.question.ask(ask) then
      local delete = set.locked and TL().extra_delete or TL().set_delete
      local deleted, renewed = delete(handle, set.slot)
      log("set", set.slot, "of", handle, "deleted", tostring(deleted), "team slots on his pure card", renewed)
      if not deleted then
        refuse_sound()
      end
    end
    back_to_bank(handle)
  end

  -- True when the popup is a set card's (a set or an extra build).
  local function on_set_card()
    return P.card ~= nil and P.card.set ~= nil
  end

  -- True when the popup's card may go into a team: never a miximax / change card (owner answer 11).
  local function placeable()
    return P.card == nil or P.card.set == nil or not P.card.set.locked
  end

  -- The set rows: after the passives row, only on a set card.
  local function set_or_build(set_text, build_text)
    return function() return P.card.set.locked and build_text or set_text end
  end
  local SET_ROWS = {
    { name = "use in team", text = P.SET_TEXT.USE_IN_TEAM, run = use_in_team,
      enabled = function(handle) return usable_in_team(handle) end, why = why_not_usable },
    { name = "rename set", text = set_or_build(P.SET_TEXT.RENAME_SET, P.SET_TEXT.RENAME_BUILD), run = rename_set },
    { name = "delete set", text = set_or_build(P.SET_TEXT.DELETE_SET, P.SET_TEXT.DELETE_BUILD), run = delete_set },
  }
  local SET_ROWS_AFTER = "passives"

  -- The rows in the popup's order: `retail` forwards to that retail row, `run` is the mod's own screen or switch.
  P.plain_rows = {
    { name = "add to team", text = P.TEXT.ADD_TO_TEAM, retail = P.RETAIL_ROW.ADD_TO_TEAM, places = true,
      enabled = function() return placeable() end, why = function() return P.SET_TEXT.WHY_ADD_LOCKED end },
    { name = "skill table", text = P.TEXT.SKILL_TABLE, run = open_skill_table },
    { name = "equipment", text = P.TEXT.EQUIPMENT, run = open_equipment },
    { name = "passives", text = P.TEXT.PASSIVES, run = open_passives,
      enabled = function(handle) return passives_state(handle) == "editable" end,
      why = function(handle)
        return passives_state(handle) == "off" and P.SET_TEXT.WHY_PASSIVES_OFF or P.SET_TEXT.WHY_PASSIVES_NO_SLOT
      end },
    { name = "quick retire", text = P.TEXT.QUICK_RETIRE, retail = P.RETAIL_ROW.RETIRE, save = true,
      explanation = P.TEXT.EXPLAIN_RETIRE, enabled = function(handle) return CanCharaBankRemove(handle) end },
    { name = "recover equipment", text = P.TEXT.RECOVER_EQUIPMENT, retail = P.RETAIL_ROW.RECOVER_EQUIPMENT,
      explanation = P.TEXT.EXPLAIN_RECOVER },
    { name = "recover automatically", text = P.TEXT.AUTO_RECOVER, run = switch_auto_recover,
      check_box = true, explanation = P.TEXT.EXPLAIN_AUTO_RECOVER },
  }

  P.rows = P.plain_rows

  -- The popup's rows for its card: the plain rows, with the set rows on a set card.
  local function rows_for_card()
    if not on_set_card() then
      return P.plain_rows
    end
    local rows = {}
    for _, row in ipairs(P.plain_rows) do
      rows[#rows + 1] = row
      if row.name == SET_ROWS_AFTER then
        for _, set_row in ipairs(SET_ROWS) do rows[#rows + 1] = set_row end
      end
    end
    return rows
  end

  -- The window position of the check box row (rows count from 0 there).
  function check_box_position()
    for index, row in ipairs(P.rows) do
      if row.check_box then
        return index - 1
      end
    end
    return nil
  end

  -- The texts, enabled marks and check box marks of the popup for one player.
  local function popup_rows(handle)
    local locked = rule_says("lock", handle)
    local window = { texts = {}, enabled = {}, check_boxes = {} }
    for index, row in ipairs(P.rows) do
      local enabled = not locked and (row.enabled == nil or row.enabled(handle) == true)
      window.texts[index] = type(row.text) == "function" and row.text() or row.text
      window.enabled[index] = enabled and 1 or 0
      window.check_boxes[index] = row.check_box and 1 or 0
    end
    return window
  end

  -- The game's window opener of this script: the armed popup call gets the mod's rows, or the retail ones on a failure.
  local function wrap_window_opener()
    if type(MENU_DEF) ~= "table" or type(MENU_DEF.OpenSubWindow) ~= "function" then
      return false
    end
    if MENU_DEF.OpenSubWindow == P.window_wrapper then
      return true
    end
    local previous = MENU_DEF.OpenSubWindow
    P.window_wrapper = function(callback, focus_callback, count, texts, size, title, enabled, focus, b1, b2, kind, x0,
                                t1, n1, t2, t3, n2, check_boxes, ...)
      if P.armed and callback == P.CALLBACK then
        P.armed = false
        local ok, window = guarded("rows", popup_rows, GetSelectedCharaStHdlInList())
        if ok then
          P.shown = true
          count, texts = #window.texts, window.texts
          -- The shortest window of this kind that shows the rows: past the rows its list view draws, the list
          -- scrolls in a window of that height (no empty room under the rows).
          size = VRFW.list_rows.size_code(count, kind)
          enabled, check_boxes = window.enabled, window.check_boxes
        end
      end
      return previous(callback, focus_callback, count, texts, size, title, enabled, focus, b1, b2, kind, x0,
        t1, n1, t2, t3, n2, check_boxes, ...)
    end
    MENU_DEF.OpenSubWindow = P.window_wrapper
    return true
  end

  -- Arms the next popup call unless this bank or this player keeps the retail popup.
  local function arm_popup()
    if P.bonds_club or not wrap_window_opener() then
      return
    end
    if not rule_says("retail", GetSelectedCharaStHdlInList()) then
      P.armed = true
    end
  end

  -- After the popup opened: the check box sits on its new row and the window's top goes on the bank's list panel.
  local function settle_popup()
    funcLuaCommand(P.CHECK_BOX, P.RETAIL_ROW.AUTO_RECOVER, false)
    funcLuaCommand(P.CHECK_BOX, check_box_position(), auto_recover_on())
    funcLuaCommand(C.SET_SUB_WINDOW_POSITION, popup_number("window_x"), popup_number("window_top"))
  end

  -- Shows the explanation of a row, or closes the window for a row without one.
  local function explain(row)
    local E = P.EXPLANATION
    local handle = GetSelectedCharaStHdlInList()
    local grey = row.why ~= nil and row.enabled ~= nil and row.enabled(handle) ~= true and not rule_says("lock", handle)
    local text = grey and row.why(handle) or row.explanation
    if text == nil then
      funcLuaMenuCommand(C.CLOSE_LAYER, E.LAYER)
      return
    end
    funcLuaMenuCommand(C.OPEN_LAYER, E.LAYER)
    funcLuaMenuCommand(C.SET_MENU_TEXT_STRING, E.LAYER, E.TEXT, VRFW.host.text(text))
    funcLuaMenuCommand(C.NODE_POSITION, E.LAYER, 0, E.BASE, 0, popup_number("window_x"))
    funcLuaMenuCommand(C.NODE_POSITION, E.LAYER, 0, E.BASE, 1,
      popup_number("window_top") - popup_number("explanation_below"))
  end

  -- The row of the mod's popup a callback argument names; nil for the retail popup and for a cancel.
  local function shown_row(position)
    if not P.shown or type(position) ~= "number" or position < 0 then
      return nil
    end
    return P.rows[position + 1]
  end

  -- The bonds club bank keeps the game's grid: no player filters on his sets there (VRFW.bank_set_grid reads the rule).
  VRFW.bank_commands.add_rule(OWNER .. ".bonds_club", { retail = function() return P.bonds_club end })

  -- The retail OnInit deletes both parameters, so they are read before it.
  VRFW.host.on(STEM, "OnInit", { id = OWNER .. ".init", phase = "before", fn = function()
    P.shown, P.armed, P.save_after_retire, P.card = false, false, false, nil
    P.guide_owner = Param.has(P.GUIDE_OWNER) and Param.get(P.GUIDE_OWNER) or P.MAIN_MENU
    P.bonds_club = Param.has(P.BANK_KIND) and Param.get(P.BANK_KIND) == P.BONDS_CLUB_KIND
  end })

  VRFW.host.on(STEM, "OpenCharaBankSubWindow", { id = OWNER .. ".open", phase = "around", fn = function(nxt, ...)
    P.shown, P.armed, P.save_after_retire = false, false, false
    local grid = VRFW.bank_set_grid
    P.card = grid ~= nil and grid.chosen_card() or nil
    P.rows = rows_for_card()
    guarded("arm", arm_popup)
    local r = table.pack(nxt(...))
    P.armed = false
    if P.shown then
      guarded("settle", settle_popup)
    end
    return table.unpack(r, 1, r.n)
  end })

  VRFW.host.on(STEM, P.CALLBACK, { id = OWNER .. ".pick", phase = "around", fn = function(nxt, a1, ...)
    local row = shown_row(a1)
    if row == nil then
      return nxt(a1, ...)
    end
    local handle = GetSelectedCharaStHdlInList()
    if rule_says("lock", handle) == true then
      refuse_sound()
      WaitCloseSubWindow(false)
      back_to_bank(handle)
      return
    end
    if row.retail ~= nil then
      P.save_after_retire = row.save == true
      if row.places and P.card ~= nil and P.card.base then
        -- the own card of a player without builds goes in with a set of what he wears: the team mode the row opens
        -- places the chosen set card (VRFW.bank_sets)
        card_build(handle)
      end
      return nxt(row.retail, ...)
    end
    -- A row of the mod has no retail row to fall back to: a failure is logged and the bank takes the input back.
    if not guarded(row.name, row.run, handle) then
      pcall(back_to_bank, handle)
    end
  end })

  VRFW.host.on(STEM, "OnCharaBankSubWindowFocusFunction", { id = OWNER .. ".focus", phase = "around",
    fn = function(nxt, a1, ...)
    local row = shown_row(a1)
    if row == nil or not guarded("explanation", explain, row) then
      return nxt(a1, ...)
    end
  end })

  -- The quick retire saves once the game retired the player.
  VRFW.host.on(STEM, "RemoveCharaFromCharaBank", { id = OWNER .. ".retire", phase = "around", fn = function(nxt, ...)
    local r = table.pack(nxt(...))
    if P.save_after_retire then
      P.save_after_retire = false
      if guarded("auto save", funcLuaCommand, C.SYSTEM_AUTO_SAVE) then
        log("quick retire: auto save")
      end
    end
    return table.unpack(r, 1, r.n)
  end })
end
