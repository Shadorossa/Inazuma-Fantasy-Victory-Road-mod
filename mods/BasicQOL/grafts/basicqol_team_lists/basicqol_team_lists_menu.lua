-- BasicQOL team lists, list side (soccer_performance_change_menu): opened from the team commands window, the goal
-- celebration list shows one value per player (shirt number or AI role) and a decide edits it.
@TEAM_LISTS@
do
  Lists.menu = {mode = nil, team = 0, team_type = 0, rows = {}, focused = nil}
  local menu = Lists.menu

  local PLAYER_LIST = @crc:win05_35_performance_chara_list@
  local PLAYER_ROW = @crc:win05_36_performance_chara_list_item@
  local THIS_MENU = @crc:soccer_performance_change_menu@
  local LIST_TITLE = @crc:_gtxt_performance01@
  local CURSOR = @crc:cmn05_01_cursor@
  local BLACK_BACKGROUND = @crc:cmn02_01_blackbg@
  local SUB_WINDOW = @crc:sub_window@
  local NUMBER_WINDOW = @crc:uniform_no_window@
  local SOUND_DECIDE = @crc:sy0000@
  local SOUND_REFUSED = @crc:sy0003@
  -- The black background's draw priority while a window is over the list, and its own.
  local BACKGROUND_UNDER_WINDOW, BACKGROUND_PRIORITY = 750, 740
  -- Where the role chooser opens (screen px).
  local CHOOSER_X, CHOOSER_Y = 960, -350
  -- Team member info fields (CMND_REJECT_ALIGN_HUMAN): the player's handle, his position slot, his shirt number.
  local INFO_HANDLE, INFO_POSITION, INFO_NUMBER = 0, 1, 2
  -- Retail AI roles: -1 = none, 0..3; the chooser's rows are role + 1.
  local NO_ROLE, LAST_ROLE = -1, 3

  -- Retail commands whose names are not known: named here by what they do.
  Lists.TEAM_PARAMETER = 3357163798          -- parameter store: the team the list shows
  Lists.IS_OPENING = 667479479               -- (menu object) -> true while it opens
  Lists.NUMBER_OWNER = 1967539593            -- (team, type, number) -> team index wearing it, -1 = none
  Lists.NUMBER_CHANGEABLE = 2573177663       -- (handle) -> true when his number may change
  Lists.NUMBER_WINDOW_DUPLICATE = 2821144936 -- (window, other handle, shown): the «already worn by» popup
  Lists.NUMBER_WINDOW_RESET = 1129326309     -- (window): digits back to the start
  Lists.NUMBER_WINDOW_REFRESH = 1453710531   -- (window)
  Lists.SUB_WINDOW_POSITION = 63483614       -- (x, y) of the open sub window
  Lists.GET_AI_ROLE = 766740776              -- (team, type, index) -> role
  Lists.SET_AI_ROLE = 748531447              -- (team, type, index, role)
  Lists.ROLE_TEXTS = {3547488057, 2081656054, 185908320, 2451434970, 3843743052}   -- menu_text rows: none, roles 0..3

  local function command(...)
    return funcLuaCommand(...)
  end

  local function menu_command(...)
    return funcLuaMenuCommand(...)
  end

  local function read_mode()
    menu.mode = VRFW.param.take(Lists.MODE_KEY)
    menu.team_type = VRFW.param.take(Lists.TEAM_TYPE_KEY) or 0
    menu.rows, menu.focused = {}, nil
    if VRFW.param.has(Lists.TEAM_PARAMETER) then
      menu.team = VRFW.param.get(Lists.TEAM_PARAMETER)
    end
  end

  -- The team index of a player handle; nil when he is not in the team.
  local function team_index(handle)
    if handle == nil or handle == 0 then
      return nil
    end
    local ok, index = command(@crc:CMND_GET_TEAM_CHARA_INDEX@, menu.team, menu.team_type, handle)
    return ok and index or nil
  end

  local function member_info(index, field)
    local ok, value = command(@crc:CMND_REJECT_ALIGN_HUMAN@, menu.team, menu.team_type, index, field)
    if ok then
      return value
    end
    return nil
  end

  local function text(id)
    local s = command(@crc:CMND_TEXT_GET@, id)
    return type(s) == "string" and s or ""
  end

  local function hide_title()
    menu_command(@crc:CMND_SET_MESH_VISIBLE@, PLAYER_LIST, LIST_TITLE, false)
  end

  -- Takes the list's input and cursor while a window of this list is up, and gives them back.
  local function list_input(on)
    menu_command(@crc:CMND_SET_LAYER_VISIBLE@, CURSOR, 0, on)
    menu_command(@crc:CMND_SET_INPUT_ENABLE_MENU_OBJECT@, THIS_MENU, on)
  end

  ------------------------------------------------------------------ shirt numbers

  local numbers = {editing = nil, previous = nil, forced = false}

  -- The shirt number of a player and his team index; nil when unknown.
  local function number_of(handle)
    local index = team_index(handle)
    if index == nil then
      return nil, nil
    end
    local ok, number = command(@crc:CMND_SORT_GIMMICK_MP@, menu.team, menu.team_type, index)
    if not ok or type(number) ~= "number" then
      number = member_info(index, INFO_NUMBER)
    end
    return number, index
  end

  -- True when the player may share his number with another (the coach), as retail IsUniformNoOverlapFreeChara.
  local function may_share(handle)
    if handle == nil or handle == 0 then
      return true
    end
    local index = team_index(handle)
    return index ~= nil and member_info(index, INFO_POSITION) == VRFW.team_editor.COACH_POSITION
  end

  -- The other player already wearing `number` (handle, team index); 0, -1 when none (retail CheckSameUniformNoToTeamMember).
  local function wearer_of(number)
    local index = command(Lists.NUMBER_OWNER, menu.team, menu.team_type, number)
    local _, own = number_of(numbers.editing)
    if type(index) == "number" and index ~= -1 and index ~= own then
      local handle = member_info(index, INFO_HANDLE)
      if handle ~= nil then
        return handle, index
      end
    end
    return 0, -1
  end

  local function number_row_text(handle)
    local number = number_of(handle)
    if number == nil then
      return "-"
    end
    return (string.gsub(text(@crc:basicqol_shirt_number_value@), "{n}", string.format("%d", number)))
  end

  local function close_number_window()
    command(@crc:CMND_CLOSE_MENU_OBJECT@, NUMBER_WINDOW)
  end

  -- The number window's digit callback: shows who already wears the number.
  local function number_changed(number)
    local other = wearer_of(number)
    menu_command(Lists.NUMBER_WINDOW_DUPLICATE, NUMBER_WINDOW, other, other ~= 0 and not may_share(other))
  end

  -- The number window's decide callback: sets the number; the player who wore it takes the old one, and the window
  -- stays open on him (no cancel) until his number is unique, unless he may share it.
  local function number_done(number)
    if number < 0 then
      if not numbers.forced then
        close_number_window()
      end
      return
    end
    local other, other_index = wearer_of(number)
    local old, own = number_of(numbers.editing)
    if own == nil then
      close_number_window()
      return
    end
    command(@crc:CMND_OPEN_SEARCH_EQ_CG@, menu.team, menu.team_type, number, own)
    if other == 0 then
      numbers.forced = false
      close_number_window()
    else
      command(@crc:CMND_OPEN_SEARCH_EQ_CG@, menu.team, menu.team_type, old or 0, other_index)
      if may_share(other) then
        numbers.forced = false
        close_number_window()
      else
        numbers.previous, numbers.editing, numbers.forced = numbers.editing, other, true
        menu_command(Lists.NUMBER_WINDOW_RESET, NUMBER_WINDOW)
        menu_command(Lists.NUMBER_WINDOW_DUPLICATE, NUMBER_WINDOW, numbers.previous, not may_share(numbers.previous))
        menu_command(Lists.NUMBER_WINDOW_REFRESH, NUMBER_WINDOW)
      end
    end
  end

  local function edit_number(handle)
    if not command(Lists.NUMBER_CHANGEABLE, handle) then
      command(@crc:CMND_SND_PLAY_SE@, SOUND_REFUSED)
      return
    end
    local number = number_of(handle) or 0
    numbers.editing, numbers.previous, numbers.forced = handle, nil, false
    list_input(false)
    command(@crc:CMND_SND_PLAY_SE@, SOUND_DECIDE)
    MENU_DEF.OpenNumDigitWindow(Lists.CALLBACKS.number_done, Lists.CALLBACKS.number_changed, NUMBER_WINDOW, true, 1, 0, 0, 2, 1)
    local ones = number % 10
    MENU_DEF.AddNumWindow(NUMBER_WINDOW, 0, 9, ones)
    MENU_DEF.AddNumWindow(NUMBER_WINDOW, 0, 9, (number - ones) / 10)
    waitFalse(function() return command(Lists.IS_OPENING, NUMBER_WINDOW) end)
    waitTrue(function() return command(@crc:CMND_IS_CLOSE_MENU_OBJECT@, NUMBER_WINDOW) end)
    list_input(true)
    numbers.editing, numbers.forced = nil, false
  end

  ------------------------------------------------------------------ AI roles

  local roles = {picked = nil}

  local function role_of(index)
    if index == nil then
      return nil
    end
    local ok, role = command(Lists.GET_AI_ROLE, menu.team, menu.team_type, index)
    if ok and type(role) == "number" and role >= NO_ROLE and role <= LAST_ROLE then
      return role
    end
    return NO_ROLE
  end

  -- Gives `role` to team index `index`; a role is held by one player, so the one who held it loses it.
  local function set_role(index, role)
    if role ~= NO_ROLE then
      for slot = 0, VRFW.team_editor.RESERVE_LAST do
        local other = team_index(member_info(slot, INFO_HANDLE))
        if other ~= nil and other ~= index and role_of(other) == role then
          command(Lists.SET_AI_ROLE, menu.team, menu.team_type, other, NO_ROLE)
        end
      end
    end
    command(Lists.SET_AI_ROLE, menu.team, menu.team_type, index, role)
  end

  local function role_row_text(handle)
    local role = role_of(team_index(handle))
    if role == nil then
      return "-"
    end
    return text(Lists.ROLE_TEXTS[role + 2])
  end

  -- The retail role chooser's callback: the picked row (role + 1).
  local function role_picked(row)
    roles.picked = row
    command(@crc:CMND_CLOSE_MENU_OBJECT@, SUB_WINDOW)
  end

  local function edit_role(handle)
    local index = team_index(handle)
    if index == nil then
      return
    end
    roles.picked = nil
    list_input(false)
    menu_command(@crc:CMND_SET_DRAW_PRIORITY@, BLACK_BACKGROUND, 0, BACKGROUND_UNDER_WINDOW, true)
    MENU_DEF.OpenSubWindowRoleAISettings(Lists.CALLBACKS.role_picked, "", role_of(index) + 1)
    waitTrue(function() return command(@crc:CMND_IS_OPEN_MENU_OBJECT@, SUB_WINDOW, CURSOR) end)
    command(Lists.SUB_WINDOW_POSITION, CHOOSER_X, CHOOSER_Y)
    waitFalse(function() return menu_command(@crc:CMND_IS_EXIST_MENU_OBJECT@, SUB_WINDOW) end)
    menu_command(@crc:CMND_SET_DRAW_PRIORITY@, BLACK_BACKGROUND, 0, BACKGROUND_PRIORITY, true)
    list_input(true)
    local row = roles.picked
    if type(row) == "number" and row >= 0 and row <= LAST_ROLE + 1 then
      set_role(index, row - 1)
    end
  end

  ------------------------------------------------------------------ the list

  -- The retail windows call their callbacks by global name.
  Lists.CALLBACKS = {number_done = "BasicQOL_team_lists_number_done", number_changed = "BasicQOL_team_lists_number_changed",
    role_picked = "BasicQOL_team_lists_role_picked"}
  _ENV[Lists.CALLBACKS.number_done] = number_done
  _ENV[Lists.CALLBACKS.number_changed] = number_changed
  _ENV[Lists.CALLBACKS.role_picked] = role_picked

  local MODES = {
    [Lists.SHIRT_NUMBERS] = {row_text = number_row_text, edit = edit_number},
    [Lists.AI_ROLES] = {row_text = role_row_text, edit = edit_role},
  }

  local function active()
    return MODES[menu.mode]
  end

  local function refresh_rows()
    local mode = active()
    for row, handle in pairs(menu.rows) do
      _SetPerformanceText(PLAYER_ROW, row, mode.row_text(handle), false)
    end
  end

  --@lib vrfw_block_helpers.lua#Wrap,WrapAfter
  Wrap("BasicQOL.team_lists", "OnInit", {before = read_mode})
  Wrap("BasicQOL.team_lists", "InitPerformanceChangeMenuInfo", {before = function(team)
    menu.team = team
  end})
  WrapAfter("BasicQOL.team_lists", "OnSetupLayer", function(layer)
    if active() ~= nil and layer == PLAYER_LIST then
      hide_title()
    end
  end)
  WrapAfter("BasicQOL.team_lists", "UpdateListItem", function(layer, row, handle, focused)
    local mode = active()
    if mode == nil or layer ~= PLAYER_ROW or handle == nil then
      return
    end
    menu.rows[row] = handle
    if focused then
      menu.focused = handle
    end
    _SetPerformanceText(PLAYER_ROW, row, mode.row_text(handle), false)
    hide_title()
  end)
  Wrap("BasicQOL.team_lists", "OnDecideFocus", {around = function(previous, layer, ...)
    local mode = active()
    if mode == nil or layer ~= PLAYER_LIST then
      return previous(layer, ...)
    end
    if menu.focused ~= nil and menu.focused ~= 0 then
      mode.edit(menu.focused)
      refresh_rows()
    end
  end})
end
