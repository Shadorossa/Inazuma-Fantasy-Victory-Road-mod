-- BasicQOL player bank: A on a player opens a seven-row command popup (the skill table, the equipment and the passives
-- of that player, a quick retire that saves); the bonds club bank and the players a declared rule keeps get the game's
-- own popup. The VRFW hidden card box opens from the team menu (docs/framework/card-box.md §4), not from here.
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
    -- The popup's window: sub_window_group getMaxParamNum takes the row count as its size code; the retail window
    -- holds six rows and stands at x 480, and each row past those six moves it up by one row height (70 px).
    RETAIL_ROWS = 6, ROW_HEIGHT = 70, WINDOW_X = 480,
    -- The explanation window the retail popup fills, and where the retail puts it.
    EXPLANATION = {
      LAYER = crc32("win05_91_explanation_window"), TEXT = crc32("_text_flavor01"), BASE = crc32("_pos_base01"),
      POSITION = { 480, -689 },
    },
    -- A retail command whose name is not known (row, on): the check box of a sub window row.
    CHECK_BOX = 628044124,
    -- Parameters the retail OnInit reads and deletes: the menu that owns the bank's button guide, and the bank kind.
    GUIDE_OWNER = 115099233,
    BANK_KIND = 3997999031,
    BONDS_CLUB_KIND = 1,
    -- The global bit flag of «recover equipment automatically in the bank».
    AUTO_RECOVER_FLAG = 229430511,
    -- Parameters of the screens: the formation and the player of equip_menu.
    FORMATION = 813466851,
    EQUIPMENT_PLAYER = 1038144478,
    TEAM_TYPE_ELEVEN = 0,
    -- The team set field that holds the formation (CMND_GET_TEAM_SET_INFO).
    TEAM_SET_FORMATION = 4,
    -- Frames a screen gets to appear, and frames the player page gets to open.
    SCREEN_OPEN_FRAMES = 120,
    PLATE_OPEN_FRAMES = 20,
    LOG_LINES = 40,
    shown = false, armed = false, save_after_retire = false, bonds_club = false,
    guide_owner = nil, window_wrapper = nil, logged = 0, logger = nil, rows = nil,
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

  -- True when the passive choices service lets this player be edited.
  local function passives_editable(handle)
    local known, mode = VRFW.host.command(C.VRFW_PASSIVE_CONFIG_INFO, handle)
    return known == true and type(mode) == "number" and mode > 0
  end

  -- Back in the bank: the list and the player page are redrawn and the input and the guide come back.
  local function back_to_bank(handle)
    pcall(UpdateList)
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
      { 2029825652, false },          -- false: one player, no walk through the team
      { 363718978, main_menu },
      { 4145209998, 0 },
      { 3308763177, false },
      { 2719720834, main_menu },
      { P.EQUIPMENT_PLAYER, handle },
      { Keys.LINEUP_TEAM_SET, team_set },
      { 622145442, 0 },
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
    for _ = 1, P.SCREEN_OPEN_FRAMES do
      if menu_exists(menu) then
        appeared = true
        break
      end
      coroutine.yield()
    end
    if appeared then
      while menu_exists(menu) do
        coroutine.yield()
      end
    else
      log("menu did not open", menu)
      refuse_sound()
    end
    coroutine.yield()
    return appeared
  end

  -- Opens one screen for one bank player; the bank comes back whatever happens to the screen.
  local function visit_screen(menu, parameters, extra_keys, handle)
    local visit = { suspended = false, plate_hidden = false }
    clear_keys(extra_keys)
    local _, appeared = guarded("screen", show_screen, menu, parameters, visit)
    if visit.suspended then
      VRFW.host.menu_command(C.RESUME_LAYER_GROUP, P.BANK_MENU, 1)
    end
    if visit.plate_hidden then
      VRFW.host.menu_command(C.RESUME_MENU_OBJECT, P.PLATE_MENU)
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
    local ok, flag = pcall(function()
      return VRFW.host.hosts[STEM].L.flag
    end)
    if ok and type(flag) == "boolean" then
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
      for _ = 1, P.PLATE_OPEN_FRAMES do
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
    if session == nil or not passives_editable(handle) then
      refuse_sound()
    else
      guarded("passives", edit_passives, session, handle)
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

  -- The rows in the popup's order: `retail` forwards to that retail row, `run` is the mod's own screen or switch.
  P.rows = {
    { name = "add to team", text = P.TEXT.ADD_TO_TEAM, retail = P.RETAIL_ROW.ADD_TO_TEAM },
    { name = "skill table", text = P.TEXT.SKILL_TABLE, run = open_skill_table },
    { name = "equipment", text = P.TEXT.EQUIPMENT, run = open_equipment },
    { name = "passives", text = P.TEXT.PASSIVES, run = open_passives,
      enabled = function(handle) return passive_session() ~= nil and passives_editable(handle) end },
    { name = "quick retire", text = P.TEXT.QUICK_RETIRE, retail = P.RETAIL_ROW.RETIRE, save = true,
      explanation = P.TEXT.EXPLAIN_RETIRE, enabled = function(handle) return CanCharaBankRemove(handle) end },
    { name = "recover equipment", text = P.TEXT.RECOVER_EQUIPMENT, retail = P.RETAIL_ROW.RECOVER_EQUIPMENT,
      explanation = P.TEXT.EXPLAIN_RECOVER },
    { name = "recover automatically", text = P.TEXT.AUTO_RECOVER, run = switch_auto_recover,
      check_box = true, explanation = P.TEXT.EXPLAIN_AUTO_RECOVER },
  }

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
      window.texts[index] = row.text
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
          count, texts, size = #window.texts, window.texts, #window.texts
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

  -- After the popup opened: the check box sits on its new row and the taller window moves up.
  local function settle_popup()
    funcLuaCommand(P.CHECK_BOX, P.RETAIL_ROW.AUTO_RECOVER, false)
    funcLuaCommand(P.CHECK_BOX, check_box_position(), auto_recover_on())
    funcLuaCommand(C.SET_SUB_WINDOW_POSITION, P.WINDOW_X, -(#P.rows - P.RETAIL_ROWS) * P.ROW_HEIGHT)
  end

  -- Shows the explanation of a row, or closes the window for a row without one.
  local function explain(row)
    local E = P.EXPLANATION
    if row.explanation == nil then
      funcLuaMenuCommand(C.CLOSE_LAYER, E.LAYER)
      return
    end
    funcLuaMenuCommand(C.OPEN_LAYER, E.LAYER)
    funcLuaMenuCommand(C.SET_MENU_TEXT_STRING, E.LAYER, E.TEXT, funcLuaCommand(C.TEXT_GET, row.explanation))
    funcLuaMenuCommand(C.NODE_POSITION, E.LAYER, 0, E.BASE, 0, E.POSITION[1])
    funcLuaMenuCommand(C.NODE_POSITION, E.LAYER, 0, E.BASE, 1, E.POSITION[2])
  end

  -- The row of the mod's popup a callback argument names; nil for the retail popup and for a cancel.
  local function shown_row(position)
    if not P.shown or type(position) ~= "number" or position < 0 then
      return nil
    end
    return P.rows[position + 1]
  end

  -- The retail OnInit deletes both parameters, so they are read before it.
  VRFW.host.on(STEM, "OnInit", { id = OWNER .. ".init", phase = "before", fn = function()
    P.shown, P.armed, P.save_after_retire = false, false, false
    P.guide_owner = Param.has(P.GUIDE_OWNER) and Param.get(P.GUIDE_OWNER) or P.MAIN_MENU
    P.bonds_club = Param.has(P.BANK_KIND) and Param.get(P.BANK_KIND) == P.BONDS_CLUB_KIND
  end })

  VRFW.host.on(STEM, "OpenCharaBankSubWindow", { id = OWNER .. ".open", phase = "around", fn = function(nxt, ...)
    P.shown, P.armed, P.save_after_retire = false, false, false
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
