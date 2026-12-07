-- Team COMMANDS window: «Set team level» (option row BasicQOL.team_level_cheat) sets every member of the shown team
-- (starters and bench) to one level, from options.toml [config.team_level_cheat] min_level up to the highest level cap in
-- force for the team. The row closes COMMANDS as the retail rows do and opens the game's plain number window
-- (`num_window`, the retail level picker: no item, no cost lines) at the team's level; left / right lower and raise it.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_level == nil then
  local C = VRFW.commands
  local Crc = VRFW.crc32
  local N = VRFW.name_ids
  local K = {
    screen = "team_dock_formation_menu",
    MOD = "BasicQOL",
    OPTION = "BasicQOL.team_level_cheat",
    ROW = 102,                                  -- the entry's row id in the team COMMANDS window
    AFTER_ROW = 101,                            -- it follows the «AI settings» row of the team dock (BasicQOL.team_ai)
    TEXT_ROW = Crc("basicqol_team_level_cmd"),
    TEXT_PICK = Crc("basicqol_team_level_pick"),
    PARAM_TEAM_SET = VRFW.menu_keys.LINEUP_TEAM_SET,   -- read and cleared by the game's OnInit
    PARAM_TEAM_TYPE = VRFW.menu_keys.LINEUP_TEAM_TYPE, -- read and cleared by the game's OnInit
    SET_LEVEL = C.SET_LEVEL_CHARA,              -- (handle, level): the game's level setter
    CHARA_INFO = C.CHARA_STATUS,                -- (handle, field) -> a value of the player's status
    FIELD_CAP = 29,                             -- CHARA_INFO field: the level cap in force for that player
    FIELD_LEVEL = 0,                            -- CHARA_INFO field: the player's current level
    TEAM_INFO = C.GET_TEAM_SET_INFO,            -- (set, team, field) -> ok, value
    TEAM_INFO_LEVEL = 1,                        -- TEAM_INFO field: the team's level (the dock's «Lv.»)
    IN_STORY = C.IN_STORY,                      -- () -> true in story mode (which dock menu is the parent)
    MENU_INPUT = C.SET_INPUT_ENABLE_MENU_OBJECT, -- (menu, on)
    VISIBLE = C.SET_LAYER_VISIBLE,              -- (layer, index, on[, menu])
    FORMATION_MENU = N.soccer_formation_menu,
    STORY_DOCK = N.team_dock_menu,
    DOCK = N.soccer_team_dock_menu,
    CURSOR = N.cmn05_01_cursor,
    SUB_WINDOW = N.sub_window,                  -- the COMMANDS window's menu object
    NUM_WINDOW = N.num_window,                  -- the game's plain number window (its level picker)
    SE_DECIDE = N.sy0000,
    SE_BEEP = N.sy0003,
    DONE = "BasicQOL_TeamLevelDone",            -- the global below: the number window calls it by name
  }
  local T = { set = nil, type = 0, picked = nil }
  --- The «Set team level» row of the team COMMANDS window.
  BasicQOL.team_level = T

  local function log(...)
    T.log = T.log or VRFW.logger.new("BasicQOL team level")
    T.log(...)
  end

  local function config_value(key)
    return VRFW.host.command(C.VRFW_CONFIG_GET, K.MOD, "team_level_cheat." .. key)
  end

  local function on()
    return VRFW.host.command(C.VRFW_OPTION_GET, K.OPTION) == 1
  end

  -- The member handles of the shown team (every member slot: starters and bench); nil when the game does not answer.
  local function members()
    local TL = VRFW.team_loadout
    if TL == nil or T.set == nil then return nil end
    return TL.members(T.set, T.type)
  end

  -- The highest level cap in force among `handles` (the cap the active mods gave the game, else the game's own).
  local function cap_of(handles)
    local cap = nil
    for _, h in ipairs(handles) do
      local v = tonumber((VRFW.host.command(K.CHARA_INFO, h, K.FIELD_CAP)))
      if v ~= nil and v >= 1 and (cap == nil or v > cap) then cap = math.floor(v) end
    end
    return cap
  end

  -- The team's level as the dock shows it; nil when the game does not answer.
  local function team_level()
    local ok, level = VRFW.host.command(K.TEAM_INFO, T.set, T.type, K.TEAM_INFO_LEVEL)
    level = ok == true and tonumber(level) or nil
    return level ~= nil and math.floor(level) or nil
  end

  -- The lineup's input and cursor while the number window is up (as the retail COMMANDS opener sets them).
  local function lineup_input(enabled)
    local dock = VRFW.host.command(K.IN_STORY) == true and K.STORY_DOCK or K.DOCK
    VRFW.host.menu_command(K.VISIBLE, K.CURSOR, 0, enabled, K.FORMATION_MENU)
    VRFW.host.menu_command(K.MENU_INPUT, K.FORMATION_MENU, enabled)
    VRFW.host.menu_command(K.MENU_INPUT, dock, enabled)
  end

  -- Receives the number window's answer (-1 = back) and closes the window; the game calls it by its global name.
  rawset(_ENV, K.DONE, function(count)
    T.picked = count
    VRFW.host.command(C.CLOSE_MENU_OBJECT, K.NUM_WINDOW)
  end)

  -- After COMMANDS closed: the number window at the team's level; the confirmed level goes to every member.
  local function flow(handles, low, cap, start)
    WaitCloseSubWindow()
    T.picked = nil
    lineup_input(false)
    MENU_DEF.OpenNumWindow(K.DONE, "", low, cap, K.TEXT_PICK, start, K.NUM_WINDOW)
    waitTrue(function() return T.picked ~= nil end)
    waitTrue(function() return VRFW.host.command(C.IS_CLOSE_MENU_OBJECT, K.NUM_WINDOW) == true end)
    lineup_input(true)
    local level = tonumber(T.picked)
    if level == nil or level < low then
      return
    end
    level = math.min(math.floor(level), cap)
    local done = 0
    for _, h in ipairs(handles) do
      VRFW.host.command(K.SET_LEVEL, h, level)
      if VRFW.host.command(K.CHARA_INFO, h, K.FIELD_LEVEL) == level then done = done + 1 end
    end
    log(string.format("team set %s team %s: level %d set on %d of %d member(s)", tostring(T.set), tostring(T.type), level, done, #handles))
  end

  -- The row's action: COMMANDS closes at once (as the retail rows close it); the flow runs in the screen's Step.
  local function run()
    local handles = members()
    local cap = handles ~= nil and cap_of(handles) or nil
    local low = tonumber(config_value("min_level"))
    local level = cap ~= nil and team_level() or nil
    if cap == nil or low == nil or low > cap or level == nil then
      log("team set", tostring(T.set), "team", T.type, ": no member, no level cap, no team level or no min_level read: nothing done")
      VRFW.host.command(C.SND_PLAY_SE, K.SE_BEEP)
      return 1
    end
    VRFW.host.command(C.SND_PLAY_SE, K.SE_DECIDE)
    VRFW.host.command(C.CLOSE_MENU_OBJECT, K.SUB_WINDOW)
    local start = math.max(low, math.min(level, cap))
    T.co = coroutine.create(function() flow(handles, low, cap, start) end)
    return nil
  end

  -- frame-calls: resumes the level flow only while one runs (T.co, after the row is picked); idle frames call nothing
  VRFW.host.on(K.screen, "Step", { id = "BasicQOL.team_level_flow", phase = "after", fn = function()
    if T.co == nil then return end
    local ok, err = coroutine.resume(T.co)
    if not ok then log("flow error", tostring(err)) end
    if not ok or coroutine.status(T.co) == "dead" then T.co = nil end
  end })

  VRFW.host.on(K.screen, "OnInit", { id = "BasicQOL.team_level_team", phase = "before", fn = function()
    T.set = VRFW.param.has(K.PARAM_TEAM_SET) and VRFW.param.get(K.PARAM_TEAM_SET) or nil
    T.type = VRFW.param.has(K.PARAM_TEAM_TYPE) and (VRFW.param.get(K.PARAM_TEAM_TYPE) or 0) or 0
  end })

  -- The entry of the team COMMANDS window, through the framework's list rows.
  local function add_row(Rows)
    Rows.add(Rows.TEAM_COMMANDS, { id = "BasicQOL.team_level", row = K.ROW, text = K.TEXT_ROW, after = K.AFTER_ROW,
      when = on,
      run = run })
  end

  if VRFW.list_rows ~= nil and VRFW.list_rows.add ~= nil then
    add_row(VRFW.list_rows)
  else
    VRFW.list_rows_queue = VRFW.list_rows_queue or {}
    table.insert(VRFW.list_rows_queue, add_row)
  end
end
