-- lua_patch.scope: menus (the rule registry every menu's patches register into at load; asks for the rows' engine where the retail chunk has a declared window)

-- menu_engine: LIST ROWS, VRFW.ListRows: the rule registry. The engine that applies the rules is the lazy library
-- VRFW.list_rows_engine (067_list_rows_engine.lua): loaded only where a declared list is.
if VRFW.list_rows == nil then
  local R = {
    menus = {},                       -- menu name -> declaration (adapter data)
    rules = {},
    SUBWINDOW_CALLBACK_PREFIX = "vrfw_list_rows_pick_",
    SUBWINDOW_FOCUS_PREFIX = "vrfw_list_rows_focus_",
    PLAYER_COMMAND = {
      MOVE = 0,                       -- Move (swap the player on the field)
      EQUIPMENT = 1,                  -- Equipment (equip_menu)
      RARITY_UP = 2,                  -- Upgrade (soccer_spirit_menu: rarity up)
      CAPTAIN = 3,
      VIEW_MODEL = 4,                 -- the 3D model view
      SKILL_TABLE = 5,                -- Skill Table (ability_learning_board_menu)
      SHIRT_NUMBER = 6,
      AI_ROLE = 7,
      BUILD = 8,                      -- build change (OpenSubWinChangeBuild)
      INHERITED_PASSIVES = 9,         -- Inherited Passives (soccer_passsive_inherit_menu)
      CLEAR_INHERITED_PASSIVE = 10,
      AVATAR_RARITY = 11,             -- avatar rarity change (OpenSubWinChangeAvatarRarity)
    },
    -- retail rows of the formation's team COMANDOS window (CallbackCloseCondTeamCommandSubWin cases)
    TEAM_COMMAND = {
      AUTO_EQUIP = 0,                 -- Auto-Equip Team
      REMOVE_EQUIPMENT = 1,           -- Remove Equipment
      EQUIP_BEANS = 2,
      REMOVE_BEANS = 3,
      GOAL_CELEBRATION = 4,
      AUTO_EQUIP_BEANS = 5,
    },
    -- retail row kinds of «Información» (information_top_menu, the chunk's list local t)
    INFORMATION_ROW = {
      ADVENT_CALENDAR = 0,
      NOTIFICATIONS = 1,
      GIFT_CODE = 2,
      CLAIM_BONUS = 3,
    },
    PLAYER_COMMANDS = "team_dock.player_commands",
    TEAM_COMMANDS = "formation.team_commands",
    FOCUS_PREFIX = "vrfw_list_rows_focus.",   -- + a list's name: the parameter with the row id its list opens on
    INFORMATION = "information.rows", -- the row kinds of information_top_menu (the retail chunk's list local t)
    -- the list window sizes of sub_window_group getMaxParamNum, shortest first: the rows each shows and its size code
    SIZE_CODES = {{rows = 2, code = 0}, {rows = 3, code = 1}, {rows = 4, code = 2}, {rows = 5, code = 6},
      {rows = 6, code = 3}, {rows = 7, code = 7}, {rows = 8, code = 8}, {rows = 9, code = 4}},
    -- retail sub window kinds (MENU_DEF.OpenSubWindow argument 11) a caller names
    WINDOW_KIND = {
      LIST_VIEW = 22,                 -- win05_11_sub_list_locator_15: the command list of the bank and the team dock
    },
    -- the rows a list view kind draws (its objbin CMenuListViewSubWindowCommon mViewNum): a taller size code only
    -- grows the panel round the same rows, with the list view's scroll row drawn in the empty room
    VIEW_ROWS = {
      [22] = 6,
    },
  }
  --- Advanced: Namespace: the declared list rows of menus and their sub window hooks.
  VRFW.list_rows = R

  local logger
  --- Internal: Logs through the list-rows logger.
  function R.log(...)
    logger = logger or VRFW.logger.new("VRFW.ListRows")
    logger(...)
  end

  --- Internal: The rules of `menu` ({hide, add, handle, order}), made empty on the first ask.
  function R.rules_of(menu)
    local r = R.rules[menu]
    if r == nil then
      r = {hide = {}, add = {}, handle = {}, order = {}}
      R.rules[menu] = r
    end
    return r
  end
  local rules_of = R.rules_of

  local function put(list, spec)
    for i, x in ipairs(list) do
      if x.id == spec.id then
        list[i] = spec
        return spec
      end
    end
    list[#list + 1] = spec
    return spec
  end

  local function refuse(why)
    VRFW.host.note("list_rows", why)
    return false, why
  end

  local function check(menu, spec, what, needs_run)
    if what == "Order" then
      if type(menu) ~= "string" or type(spec) ~= "table" or type(spec.id) ~= "string"
        or not (type(spec.rows) == "table" or type(spec.rows) == "function"
          or type(spec.last) == "table" or type(spec.last) == "function") then
        return "VRFW.list_rows.Order(menu, {id = \"<mod>.<name>\", rows = {<row id>, ...}, last = {<row id>, ...}}) expected"
      end
      return
    end
    if type(menu) ~= "string" or type(spec) ~= "table" or type(spec.id) ~= "string" or type(spec.row) ~= "number" then
      return "VRFW.list_rows." .. what .. "(menu, {id = \"<mod>.<name>\", row = <number>, ...}) expected"
    end
    if needs_run and type(spec.run) ~= "function" then
      return "VRFW.list_rows." .. what .. ": " .. spec.id .. ": run = function(context) expected"
    end
  end

  --- Advanced: The size code of a list sub window (MENU_DEF.OpenSubWindow) of `rows` rows and sub window `kind`, and
  --- the rows it shows: the shortest window that shows them all, so no empty room and no scroll bar; past the tallest
  --- one the kind draws (VIEW_ROWS, else the tallest code) the list scrolls in a window of that height.
  function R.size_code(rows, kind)
    local most = R.VIEW_ROWS[kind] or R.SIZE_CODES[#R.SIZE_CODES].rows
    local wanted = math.max(1, math.min(rows, most))
    for _, size in ipairs(R.SIZE_CODES) do
      if wanted <= size.rows then
        return size.code, wanted
      end
    end
    local tallest = R.SIZE_CODES[#R.SIZE_CODES]
    return tallest.code, tallest.rows
  end

  --- Advanced: Hides a retail row of `menu`; answers the rule, or false, why.
  function R.hide(menu, spec)
    local why = check(menu, spec, "Hide", false)
    if why ~= nil then
      return refuse(why)
    end
    return put(rules_of(menu).hide, spec)
  end

  --- Advanced: Adds a row to `menu`; answers the rule, or false, why.
  function R.add(menu, spec)
    local why = check(menu, spec, "Add", true)
    if why ~= nil then
      return refuse(why)
    end
    if type(spec.text) ~= "number" then
      return refuse("VRFW.list_rows.Add: " .. spec.id .. ": text = <text id> expected")
    end
    return put(rules_of(menu).add, spec)
  end

  --- Advanced: The list of `menu` (a local list with a `decided` local) opens next with the cursor on row id `row`. Call only from a callback.
  function R.focus_next(menu, row)
    VRFW.param.set_u32(R.FOCUS_PREFIX .. menu, row)
  end

  --- Advanced: Takes over a retail row of `menu`; answers the rule, or false, why.
  function R.handle(menu, spec)
    local why = check(menu, spec, "Handle", true)
    if why ~= nil then
      return refuse(why)
    end
    return put(rules_of(menu).handle, spec)
  end

  --- Advanced: Orders the rows of `menu`; answers the rule, or false, why.
  function R.order(menu, spec)
    local why = check(menu, spec, "Order", false)
    if why ~= nil then
      return refuse(why)
    end
    return put(rules_of(menu).order, spec)
  end

  -- The formation's team COMANDOS window: the engine declares it (wraps the window and its opener) in the menus whose
  -- retail chunk has the window's callback or its opener, at load like before; no other menu loads the engine for it.
  if type(_ENV.CallbackCloseCondTeamCommandSubWin) == "function"
    or type(_ENV.OpenSelectTeamMemberControlSubWindowCore) == "function" then
    VRFW.list_rows_engine.declare_team_commands()
  end
end

do
  local queue = rawget(VRFW, "list_rows_queue")
  if type(queue) == "table" and VRFW.list_rows ~= nil then
    rawset(VRFW, "list_rows_queue", nil)
    for _, register in ipairs(queue) do
      if type(register) == "function" then
        local ok, problem = pcall(register, VRFW.list_rows)
        if not ok then
          VRFW.list_rows.log("queued registration failed", tostring(problem))
        end
      end
    end
  end
end
