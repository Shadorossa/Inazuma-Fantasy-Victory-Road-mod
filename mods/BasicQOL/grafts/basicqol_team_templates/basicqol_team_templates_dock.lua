--@lib vrfw_menu_kit.lua#Keys
-- Team dock: L1 / R1 walk the team templates 1..N and R3 / N opens the template bank (BasicQOL's screen
-- basicqol_template_bank_menu); the dock that holds the template is the one shown.
do
  local T = {
    screen = "soccer_team_dock_menu",
    INFO = @crc:CMND_BASICQOL_TEMPLATE_INFO@,       -- -> usable, template count, slot
    LIST = @crc:CMND_BASICQOL_TEMPLATE_LIST@,       -- -> the templates that hold a team ("1,2,..."), their count
    USE = @crc:CMND_BASICQOL_TEMPLATE_USE@,         -- (template, owner, 1 = online squad) -> team set; nil, refusal code
    MENU = @crc:CMND_BASICQOL_TEMPLATE_MENU@,       -- (1 = the dock opened, 0 = it closed) -> ready
    OWNER = "team_dock",
    STEPS = { [@crc:left@] = -1, [@crc:right@] = 1 },   -- its direction argument: left, right
    WALK_RIGHT = @crc:right@,
    DOCK_NUMBER = @crc:team01_05_team_dock_no@,        -- team01_05_team_dock_no
    NUMBER_PRIMITIVES = { 409314241, 2171400827 },     -- its number: plain, active team
    PLAY_SOUND = @crc:CMND_SND_PLAY_SE@,
    SOUND_REFUSED = @crc:sy0003@,      -- sy0003
    SOUND_OPEN = @crc:sy0000@,         -- sy0000
    MENU_ID = @crc:soccer_team_dock_menu@,             -- soccer_team_dock_menu
    REFUSED_TEXT = { [4] = "basicqol_template_refused_busy" },   -- refusal code -> text row
    REFUSED_TEXT_OTHER = "basicqol_template_refused_error",
    ACTIVE_SET = @crc:CMND_GET_VS_USE_TEAM_SET@,         -- CMND_GET_VS_USE_TEAM_SET -> the team set of the active team
    LIST_KEY = @crc:CMD_FUNC6@,           -- CMD_FUNC6 (pad R3, keyboard N)
    CURSOR = @crc:cmn05_01_cursor@,             -- cmn05_01_cursor
    SET_LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
    FORMATION_MENU = @crc:soccer_formation_menu@,     -- the lineup screen and the player page a card opens
    BASE_GUIDE = @crc:mainmenu01_06_base_button_guide@,   -- the top menu's button guide, handed to the bank while it is up
    MOD = "BasicQOL", BANK_CONFIG = "template_bank.",   -- the mod and the [config] table of the template bank
    count = 0, opened = false, log = nil, jump = nil, redraw = nil, list = nil, press = nil,
    flows = setmetatable({}, {__mode = "k"}),
  }

  local function log(...)
    T.log = T.log or VRFW.logger.new("BasicQOL team templates, dock")
    T.log(...)
  end

  -- the retail script's locals (VRFW.host)
  local function locals()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[T.screen] or nil
    return host ~= nil and host.L or nil
  end

  -- the stored templates can be walked: the player's own offline docks and a save that has them
  local function ready()
    if VRFW.team_dock.is_owned() or VRFW.team_dock.online() then
      return false
    end
    local usable, count = VRFW.host.command(T.INFO)
    if usable ~= true or type(count) ~= "number" or count < 1 then
      return false
    end
    T.count = count
    return true
  end

  BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
  BasicQOL.team_templates = type(BasicQOL.team_templates) == "table" and BasicQOL.team_templates or {}
  --- True when the stored templates can be walked on this dock.
  BasicQOL.team_templates.ready = ready

  --- Draws the shown team again from its dock, the way a walk onto its template does.
  function BasicQOL.team_templates.redraw_shown()
    T.redraw = true
    OnFunction(VRFW.menu_keys.NEXT_DOCK, T.WALK_RIGHT)
    T.redraw = nil
  end

  -- the template number of the dock on screen (nil: the dock numbers are the retail ones)
  local function template_shown()
    local L = locals()
    return L ~= nil and BasicQOL.template_numbers.of_team_set(L.n5) or nil
  end

  --- The template on screen and how many templates hold a team while the templates can be walked on this dock; nil
  --- otherwise. The header's squad list hint reads it (on the dock's events, never per frame).
  function BasicQOL.team_templates.status()
    if not ready() then
      return nil
    end
    local _, saved = VRFW.host.command(T.LIST)
    return template_shown(), saved
  end

  local function refuse(template, code)
    log("template", template, "refused, code", tostring(code))
    VRFW.host.command(T.PLAY_SOUND, T.SOUND_REFUSED)
    local text = VRFW.host.text(T.REFUSED_TEXT[code] or T.REFUSED_TEXT_OTHER)
    if text ~= "" then
      VRFW.menu_input.set(T.MENU_ID, false)
      VRFW.question.notice(text)
      VRFW.menu_input.set(T.MENU_ID, true)
    end
  end

  -- Runs a retail callback; while it waits for a sub menu, its coroutine counts as an open flow of the screen.
  local function tracked(retail, ...)
    local running, is_main = coroutine.running()
    if running == nil or is_main then
      return retail(...)
    end
    T.flows[running] = true
    local results = table.pack(retail(...))
    T.flows[running] = nil
    return table.unpack(results, 1, results.n)
  end

  local function alive(thread)
    return type(thread) == "thread" and coroutine.status(thread) ~= "dead"
  end

  -- why the template bank cannot open now; nil when it can
  local function list_blocked(L)
    if alive(L.l1) then
      return "member move"
    elseif alive(L.l5) then
      return "fade"
    elseif alive(L.l6) then
      return "team command list"
    elseif alive(L.l7) then
      return "training"
    elseif type(IsChangeMemberMode) == "function" and IsChangeMemberMode() then
      return "member change"
    elseif funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, T.FORMATION_MENU) == true then
      return "formation screen"
    end
    for flow in pairs(T.flows) do
      if alive(flow) then
        return "sub menu open"
      end
    end
    return nil
  end
  -- a value of the template bank's layout ([config.template_bank] of BasicQOL's options.toml)
  local function bank_config(key)
    return VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, T.MOD, T.BANK_CONFIG .. key)
  end

  local function bank_up(menu)
    return funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, menu) == true
      or VRFW.host.command(VRFW.commands.IS_OPENING_MENU_OBJECT, menu) == true
  end

  -- Opens the template bank over the dock with the shown and the active template and waits until it closes; answers
  -- the template picked (nil for Back or when the bank did not open) and whether the bank wrote a template (a paste or
  -- an import: the shown team is drawn again). The top menu's button guide (the one footer on
  -- screen, where the dock writes its keys) is cleared and handed to the bank, as the game hands it to «Banco»; the
  -- caller writes the dock's keys back after.
  local function open_bank(shown, active)
    local name, shown_key, active_key, result_key, changed_key = bank_config("menu"), bank_config("shown_param"),
      bank_config("active_param"), bank_config("result_param"), bank_config("changed_param")
    local open_wait = tonumber(bank_config("open_wait")) or 0
    if type(name) ~= "string" or type(shown_key) ~= "string" or type(active_key) ~= "string"
        or type(result_key) ~= "string" or type(changed_key) ~= "string" then
      log("template bank: [config.template_bank] lacks its menu or parameter names")
      return nil, false
    end
    local menu, result, changed = VRFW.crc32(name), VRFW.crc32(result_key), VRFW.crc32(changed_key)
    VRFW.param.replace(VRFW.crc32(shown_key), shown)
    VRFW.param.replace(VRFW.crc32(active_key), active)
    VRFW.param.clear(result)
    VRFW.param.clear(changed)
    local parent = rawget(_ENV, "g_parentMenuId")
    if type(parent) == "number" and parent ~= 0 then
      funcLuaMenuCommand(VRFW.commands.GUIDE_RESET, parent, T.BASE_GUIDE, 0)
      VRFW.param.replace(VRFW.menu_keys.GUIDE_OWNER, parent)
    end
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local waited = 0
    while not bank_up(menu) and waited < open_wait do
      waited = waited + 1
      coroutine.yield()
    end
    local opened = bank_up(menu)
    while bank_up(menu) do
      coroutine.yield()
    end
    VRFW.param.clear(VRFW.menu_keys.GUIDE_OWNER)
    local pick = math.floor(tonumber(VRFW.param.take(result)) or 0)
    local wrote = tonumber(VRFW.param.take(changed)) == 1
    log("template bank", opened and "closed" or "never came up", "after", waited, "frames to open, pick", pick,
      wrote and "(a template was written)" or "")
    return opened and pick >= 1 and pick <= T.count and pick or nil, opened and wrote
  end

  -- The template bank (BasicQOL's screen basicqol_template_bank_menu): a pick shows that template as L1 / R1 would reach it.
  local function template_list()
    local shown = template_shown()
    local active = BasicQOL.template_numbers.of_team_set(funcLuaCommand(T.ACTIVE_SET)) or 0
    VRFW.menu_input.set(T.MENU_ID, false)
    funcLuaMenuCommand(T.SET_LAYER_VISIBLE, T.CURSOR, 0, false, T.MENU_ID)
    VRFW.host.command(T.PLAY_SOUND, T.SOUND_OPEN)
    log("template bank open: shown", shown, "active", active, "of", T.count)
    local picked, wrote = open_bank(shown, active)
    funcLuaMenuCommand(T.SET_LAYER_VISIBLE, T.CURSOR, 0, true, T.MENU_ID)
    SetupButtonGuideText()   -- the dock's keys in the top menu's guide again (the bank wrote its own there)
    if picked ~= nil and picked ~= shown then
      T.jump = picked
      OnFunction(VRFW.menu_keys.NEXT_DOCK, T.WALK_RIGHT)
    elseif wrote then
      BasicQOL.team_templates.redraw_shown()
    end
    VRFW.menu_input.set(T.MENU_ID, true)
  end

  local function resume_list()
    local ok, problem = coroutine.resume(T.list)
    if not ok then
      log("template bank error", tostring(problem))
      VRFW.menu_input.set(T.MENU_ID, true)
    end
    if not ok or coroutine.status(T.list) == "dead" then
      T.list, T.jump = nil, nil
    end
  end


  VRFW.host.on(T.screen, "OnInit", {id = "BasicQOL.team_templates.open", phase = "after", fn = function()
    T.list, T.jump = nil, nil
    T.press = BasicQOL.menu_key.new_press()
    T.press.reset()
    T.opened = ready() and VRFW.host.command(T.MENU, 1) == true
    log("open", T.opened and "templates " .. T.count or "retail docks", "shown", tostring(template_shown()))
  end})

  VRFW.host.on(T.screen, "FuncOnBack", {id = "BasicQOL.team_templates.close", phase = "before", fn = function()
    if T.opened then
      T.opened = false
      VRFW.host.command(T.MENU, 0)
    end
  end})

  VRFW.host.on(T.screen, "OnFunction", {id = "BasicQOL.team_templates.walk", phase = "around", fn = function(retail, id, direction, ...)
    local step = id == VRFW.menu_keys.NEXT_DOCK and T.STEPS[direction] or nil
    local jump = step ~= nil and T.jump or nil
    local redraw = step ~= nil and T.redraw == true
    if step ~= nil then
      T.jump, T.redraw = nil, nil
    end
    local L = locals()
    -- a player being moved to another dock (l1) walks the 11 docks: no template enters or leaves a dock under the move
    if step == nil or L == nil or L.l1 ~= nil or not ready() then
      if jump ~= nil or redraw then
        return
      end
      return tracked(retail, id, direction, ...)
    end
    local shown = BasicQOL.template_numbers.of_team_set(L.n5)
    if shown == nil then
      if jump ~= nil or redraw then
        return
      end
      return tracked(retail, id, direction, ...)
    end
    -- a redraw mounts nothing: retail steps back onto the shown dock and draws it again
    if redraw then
      VRFW.team_dock.emit("page_changing")
      L.n5 = L.n5 - step
      local results = table.pack(retail(id, direction, ...))
      VRFW.team_dock.emit("page_changed")
      return table.unpack(results, 1, results.n)
    end
    -- the template bank jumps straight to its pick; L1 / R1 step to the next or the previous template
    local template = jump or (shown - 1 + step) % T.count + 1
    VRFW.team_dock.emit("page_changing")
    local team_set, code = VRFW.host.command(T.USE, template, T.OWNER, 0)
    if type(team_set) ~= "number" then
      refuse(template, code)
      return
    end
    -- retail steps one dock from the shown one and redraws the screen: it starts one dock before the template's
    L.n5 = team_set - step
    local results = table.pack(retail(id, direction, ...))
    VRFW.team_dock.emit("page_changed")
    return table.unpack(results, 1, results.n)
  end})

  VRFW.host.on(T.screen, "OnEnter", {id = "BasicQOL.team_templates.flow", phase = "around", fn = tracked})
  VRFW.host.on(T.screen, "OnDecideFocus", {id = "BasicQOL.team_templates.flow", phase = "around", fn = tracked})

  -- frame-calls: the list key (T.press) is asked of the game only on input news (BasicQOL.menu_key); the template
  -- bank opens only on a press, a running list resumes its coroutine.
  VRFW.host.on(T.screen, "Step", {id = "BasicQOL.team_templates.list", phase = "after", fn = function()
    if T.list ~= nil then
      resume_list()
      return
    end
    if not T.opened or not T.press.pressed(T.LIST_KEY) then
      return
    end
    local L = locals()
    if L == nil or not ready() or template_shown() == nil then
      return
    end
    local why = list_blocked(L)
    if why ~= nil then
      log("template bank not opened:", why)
      return
    end
    T.list = coroutine.create(template_list)
    resume_list()
  end})

  VRFW.host.on(T.screen, "UpdateTeamDockNo", {id = "BasicQOL.team_templates.number", phase = "after", fn = function()
    local template = template_shown()
    if template == nil then
      return
    end
    for _, primitive in ipairs(T.NUMBER_PRIMITIVES) do
      local index = funcLuaMenuCommand(VRFW.commands.SEARCH_PRIM_INDEX, T.DOCK_NUMBER, 0, primitive)
      funcLuaMenuCommand(VRFW.commands.SET_PRIM_NUMBER, T.DOCK_NUMBER, 0, index, template)
    end
  end})

  -- the «team N is now the active team» message: N is the template
  VRFW.host.on(T.screen, "OpenChangeTeamDockMessage", {id = "BasicQOL.team_templates.message", phase = "around", fn = function(retail, ...)
    local template = template_shown()
    if template == nil then
      return retail(...)
    end
    -- the message's own VALUE only: the override stays while the window waits
    return VRFW.host.with_commands({[VRFW.commands.TEXT_FILL_VALUE] = function(convert, id, text, tag, value, ...)
      if template ~= nil and tag == "VALUE" then
        value, template = template, nil
      end
      return convert(id, text, tag, value, ...)
    end}, retail, ...)
  end})
end
