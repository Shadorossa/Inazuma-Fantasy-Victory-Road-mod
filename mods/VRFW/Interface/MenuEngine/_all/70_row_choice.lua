-- lua_patch.scope: lazy

-- VRFW › row choice (every menu VM): a row of the game's menus that asks a question of its own before it goes on (a
-- sub-window of options, then a yes / no confirmation, as the Battle Bay campaign row does with a saved campaign) is
-- answered with an option chosen elsewhere. The sub-window's selection gives the option, and the confirmation is yes
-- without its window opening. Used by VRFW.menu_pick and VRFW.direct_row (docs/framework/modes-hub.md §14).
if VRFW.row_choice == nil then
  local M = {}
  --- Advanced: Answers a game row's own question (its sub-window, then its yes / no confirmation) with an option chosen elsewhere.
  VRFW.row_choice = M

  local OWNER = "VRFW.row_choice"
  -- the general window the confirmation opens (text, …), its answer () -> row, cancelled, and () -> true once no
  -- general window is open
  local CONFIRM = {open = 2289627655, result = 1523741473, gone = 682363669}
  local st = {option = nil, given = false, skipped = false, reported = false, windows = {}}
  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("VRFW row_choice")
    logger(...)
  end

  -- the row's question asks through these commands while an option is set; the menus opened before the sub-window got
  -- its option are the question's own windows
  local function Answer(next_call, id, ...)
    if st.option == nil then
      return next_call(id, ...)
    end
    if id == VRFW.commands.GET_SUB_WINDOW_RESULT then
      if not st.given then
        st.given = true
        Log("option", st.option, "given to the row's sub-window")
      end
      return st.option
    end
    if id == CONFIRM.result then
      return 0, false
    end
    if id == CONFIRM.gone and st.skipped and not st.reported then
      st.reported = true   -- the skipped window counts as up once, so a script waiting for it to close reads its answer
      return false
    end
    if id == CONFIRM.open and not st.skipped then
      st.skipped = true
      Log("the yes / no window skipped: the option chosen is the confirmation")
      return true
    end
    if id == VRFW.commands.OPEN_MENU_OBJECT and not st.given then
      for _, value in ipairs({...}) do
        if type(value) == "number" then
          st.windows[VRFW.ids.unsigned(value)] = true
        end
      end
    end
    return next_call(id, ...)
  end

  --- Advanced: Answers the next question of a row with option `option` (the sub-window's row, 0-based) until M.stop.
  function M.start(option)
    if type(option) ~= "number" or option < 0 then
      return false
    end
    st.option, st.given, st.skipped, st.reported, st.windows = option, false, false, false, {}
    VRFW.host.hook_command({VRFW.commands.GET_SUB_WINDOW_RESULT, CONFIRM.result, CONFIRM.open, CONFIRM.gone,
      VRFW.commands.OPEN_MENU_OBJECT}, Answer, OWNER)
    Log("option", option, "answers the row's own question")
    return true
  end

  --- Advanced: Stops answering.
  function M.stop()
    if st.option ~= nil then
      st.option = nil
      VRFW.host.unhook_command(OWNER)
    end
  end

  --- Advanced: True while an option is being answered.
  function M.active()
    return st.option ~= nil
  end

  --- Advanced: True once the row's sub-window got the option.
  function M.given()
    return st.given
  end

  --- Advanced: True when `menu` (crc32) was opened before the sub-window got the option: one of the question's own windows.
  function M.window(menu)
    return type(menu) == "number" and st.windows[VRFW.ids.unsigned(menu)] == true
  end
end
