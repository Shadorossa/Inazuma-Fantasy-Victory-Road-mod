do
  local YES_PARAM = 4261573565          -- crc32 vrfw_window_yes_text: the first button's text row
  local NO_PARAM = 1121728934           -- crc32 vrfw_window_no_text: the second button's text row
  --- VRFW.window_buttons.NAME: the general window's yes / no buttons (layer general_win_yn_btn). Safe at load.
  VRFW.window_buttons = VRFW.window_buttons or {}
  --- The button's text node (_text_cmd_btn01; retail setButtonText).
  VRFW.window_buttons.TEXT_NODE = 2921358143
  local BUTTON_TEXT = VRFW.window_buttons.TEXT_NODE

  local function asked(key)
    local v = VRFW.param.get(key)
    if type(v) == "number" and v ~= 0 then
      return math.floor(v + 0.5)
    end
    return nil
  end

  -- Back closes the window whichever button the game then answers: the window's Back (OnBack) and its «cancel»
  -- function (B and the touch cancel) mark it, so VRFW.question reads a closed window, never the second button.
  local CANCELLED = VRFW.crc32("vrfw_window_cancelled")
  local CANCEL_FUNCTION = VRFW.crc32("cancel")
  VRFW.host.wrap_once("OnBack", "VRFW.window_buttons.back", function(prev, ...)
    VRFW.param.replace(CANCELLED, 1)
    return prev(...)
  end)
  VRFW.host.wrap_once("OnFunction", "VRFW.window_buttons.cancel", function(prev, key, ...)
    if key == CANCEL_FUNCTION then
      VRFW.param.replace(CANCELLED, 1)
    end
    return prev(key, ...)
  end)

  local setup = setupButton
  if type(setup) == "function" and type(setButtonText) == "function" then
    setupButton = function(...)
      local r = table.pack(setup(...))
      local yes, no = asked(YES_PARAM), asked(NO_PARAM)
      if yes ~= nil then
        pcall(setButtonText, BUTTON_TEXT, yes, 0, 0)
      end
      if no ~= nil then
        pcall(setButtonText, BUTTON_TEXT, no, 0, 1)
      end
      return table.unpack(r, 1, r.n)
    end
  end
end
