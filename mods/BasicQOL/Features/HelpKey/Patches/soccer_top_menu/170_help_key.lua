-- BasicQOL main menu: the controls guide key (V) opens the Help screen with every tab instead of the controls guide
-- window. The retail WaitExecHelpWindow keeps switching the menu off and on: only its open and its wait change.
BasicQOL = BasicQOL or {}
if BasicQOL.help_key == nil and type(WaitExecHelpWindow) == "function" then
  local C = VRFW.commands
  local K = {
    THIS_MENU = VRFW.crc32("soccer_top_menu"),
    HELP_MENU = VRFW.crc32("help_menu"),
    -- Retail menu commands of the controls guide window: open it, and whether it is open.
    OPEN_CONTROLS_GUIDE = 2398648456,
    CONTROLS_GUIDE_OPEN = 2968794903,
    -- The locator the cursor follows (SET_CURSOR_LOCATOR: layer, locator, instance, instance count).
    CURSOR_LOCATOR = VRFW.crc32("cursor"),
    -- Parameters of help_menu: which tabs it shows, and the menu that closes it.
    HELP_MODE = VRFW.menu_keys.HELP_TABS,
    HELP_CLOSER = VRFW.menu_keys.HELP_CLOSER,
    -- The value play_guide_top_menu passes for every tab.
    FULL_TAB_MODE = 4,
    -- Retail button guide sets: a child menu, the top menu.
    BUTTON_GUIDE_CHILD_MENU = 16,
    BUTTON_GUIDE_TOP_MENU = 10,
    HEADER_MAIN_MENU_TEXT = 1846856871,
    -- The layers the key is read on; the one with the focus gets it back when the Help screen closes.
    FOCUS_LAYERS = {
      VRFW.crc32("mainmenu90_10_list_item_large"),
      VRFW.crc32("mainmenu90_12_list_item_small"),
      VRFW.crc32("mainmenu90_24_tutorial_button"),
      VRFW.crc32("mainmenu90_24_02_play_guide_button"),
    },
  }
  BasicQOL.help_key = K

  -- The layer that holds the focus and its instance; nil when none does.
  local function focused_layer()
    for _, layer in ipairs(K.FOCUS_LAYERS) do
      if funcLuaMenuCommand(C.IS_CTRL_FOCUS_ACTIVE, layer) then
        return layer, funcLuaMenuCommand(C.FOCUS_INDEX, layer)
      end
    end
    return nil, nil
  end

  -- Opens the Help screen as play_guide_top_menu does; the menu's layers leave the screen meanwhile.
  local function open_help()
    funcLuaMenuCommand(C.SUSPEND_LAYER_GROUP, K.THIS_MENU)
    UpdateButtonGuideFromTopMenu(K.BUTTON_GUIDE_CHILD_MENU)
    funcLuaCommand(C.OPEN_MENU_OBJECT, K.HELP_MENU)
    funcLuaCommand(C.PARAM_DELETE, K.HELP_MODE)
    funcLuaCommand(C.PARAM_SET, K.HELP_MODE, 0, K.FULL_TAB_MODE, 1)
    funcLuaCommand(C.PARAM_DELETE, K.HELP_CLOSER)
    funcLuaCommand(C.PARAM_SET, K.HELP_CLOSER, 0, K.HELP_MENU, 1)
  end

  -- The menu's layers come back and the focus returns to where the key was pressed.
  local function restore_menu(layer, instance)
    funcLuaMenuCommand(C.RESUME_LAYER_GROUP, K.THIS_MENU)
    if layer ~= nil then
      funcLuaMenuCommand(C.SET_ENABLE_CTRL_FOCUS, layer, true)
      funcLuaMenuCommand(C.FOCUS_MOVE, layer, instance)
      funcLuaMenuCommand(C.SET_CURSOR_LOCATOR, layer, K.CURSOR_LOCATOR, instance,
        funcLuaMenuCommand(C.GET_CREATE_LAYER_NUM, layer))
    end
    UpdateButtonGuideFromTopMenu(K.BUTTON_GUIDE_TOP_MENU)
    SwapSoccerTopCommonHeaderByHeaderType(0, K.HEADER_MAIN_MENU_TEXT)
  end

  VRFW.host.wrap_once("WaitExecHelpWindow", "BasicQOL.help_key", function(nxt, ...)
    local layer, instance = focused_layer()
    local results = table.pack(VRFW.host.with_commands({
      menu = {
        [K.OPEN_CONTROLS_GUIDE] = function() open_help() return true end,
        [K.CONTROLS_GUIDE_OPEN] = function() return funcLuaMenuCommand(C.IS_EXIST_MENU_OBJECT, K.HELP_MENU) end,
      },
    }, nxt, ...))
    restore_menu(layer, instance)
    return table.unpack(results, 1, results.n)
  end)
end
