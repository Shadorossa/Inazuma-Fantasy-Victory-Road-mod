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

  -- A VRFW question in the game's card window (VRFW.question opts.window, [config.window_buttons] card_windows): that
  -- window has no place of its own for the buttons of a yes / no or OK window (they open at the screen's top-left), so
  -- they are held hidden from their open on and, once their open animation ended, put under the text (one centred, two
  -- `apart` px left and right of the centre, `below` px under the window centre) and shown. A yes / no window opens its
  -- buttons on general_win_yn_btn, an OK window its one button on general_win_one_btn (retail initializeYNButton /
  -- initializeOneButton): both are placed (owner 2026-12-06: the OK of «Esta es la versión base de X.» stood at the
  -- top-left, only the yes / no layer was placed). `placed` = they stand there
  -- (read by a panel that shows the window whole, VictoryRoadDeluxe's pair panel); while `keep_hidden` is true (that
  -- panel holds the window until it is whole) placed buttons wait for `show()`.
  local L = {
    -- the button layers of a question window: yes / no, and the OK window's one button
    BUTTONS = {[VRFW.crc32("general_win_yn_btn")] = true, [VRFW.crc32("general_win_one_btn")] = true},
    layer = nil,                                      -- the button layer of the open window (its instance 0 opened)
    CURSOR = VRFW.crc32("general_win_btn_cursor"),
    TYPE = VRFW.crc32("vrfw_window_type"),            -- the window type VRFW.question opened (0 = the default window)
    C = { IS_OPEN = 2640875187, VIS = 711242136, POS = 1389957207,
      GPOS = VRFW.commands.LAYER_GLOBAL_POSITION },
    config = nil,
    held = {},
  }
  VRFW.window_buttons.placed = false
  VRFW.window_buttons.keep_hidden = false

  local function cmd(...)
    return VRFW.host.menu_command(...)
  end

  -- [config.window_buttons], read once: { windows = { [type] = true }, centre, below, apart }; false when missing.
  local function config()
    if L.config == nil then
      local get = function(key)
        return table.pack(VRFW.host.command(VRFW.commands.VRFW_CONFIG_GET, "VRFW", "window_buttons." .. key))
      end
      local windows, centre, below, apart = get("card_windows"), get("centre"), get("below"), get("apart")
      if windows.n == 0 or centre.n ~= 2 or type(below[1]) ~= "number" or type(apart[1]) ~= "number" then
        VRFW.logger("window buttons")("ERROR options.toml [config.window_buttons] missing: card window buttons stay where the game opens them")
        L.config = false
      else
        local set = {}
        for i = 1, windows.n do set[windows[i]] = true end
        L.config = { windows = set, centre = { centre[1], centre[2] }, below = below[1], apart = apart[1] }
      end
    end
    return L.config or nil
  end

  -- The open VRFW question is in a card window: its buttons are placed here.
  local function placing()
    local window = VRFW.param.get(L.TYPE)
    local c = type(window) == "number" and window ~= 0 and config() or nil
    return c ~= nil and c.windows[window] == true and c or nil
  end

  -- Hides instance i of layer `layer` (a button or the cursor) until the buttons stand.
  local function hold(layer, i)
    L.held[layer .. ":" .. i] = true
    cmd(L.C.VIS, layer, i, false)
  end

  -- Moves instance i of the buttons to screen point (tx, ty), y down: by what it lies off from its place now.
  local function put(i, tx, ty)
    local x, y = cmd(L.C.GPOS, L.layer, i)
    if type(x) ~= "number" or type(y) ~= "number" then
      return
    end
    cmd(L.C.POS, L.layer, tx - x, -(ty + y), 0, i)
  end

  --- Advanced: Keeps placed buttons hidden (on = true) until show(), for a panel shown whole; false lets placing show them.
  function VRFW.window_buttons.keep(on)
    VRFW.window_buttons.keep_hidden = on == true
  end

  --- Advanced: Shows the held buttons and their cursor again; a no-op when none are held.
  function VRFW.window_buttons.show()
    for key, visible in pairs(L.held) do
      if visible then
        local layer, i = key:match("^(%d+):(%d+)$")
        cmd(L.C.VIS, tonumber(layer), tonumber(i), true)
      end
    end
    L.held = {}
  end

  -- The buttons under the text, then shown with their cursor (unless a panel keeps them hidden).
  local function place(c)
    local two = cmd(L.C.IS_OPEN, L.layer, 1) == true
    for i = 0, two and 1 or 0 do
      if cmd(L.C.IS_OPEN, L.layer, i) == true then
        local side = two and (i == 0 and -1 or 1) or 0
        put(i, c.centre[1] + side * c.apart, c.centre[2] + c.below)
      end
    end
    VRFW.window_buttons.placed = true
    if not VRFW.window_buttons.keep_hidden then
      VRFW.window_buttons.show()
    end
  end

  VRFW.host.wrap_once("OnOpenLayer", "VRFW.window_buttons.hold", function(prev, layer, instance, ...)
    local r = table.pack(prev(layer, instance, ...))
    if L.BUTTONS[layer] and (instance or 0) == 0 then
      VRFW.window_buttons.placed = false             -- a new window's buttons
      L.layer = layer
    end
    if (L.BUTTONS[layer] or layer == L.CURSOR) and placing() ~= nil and not VRFW.window_buttons.placed then
      hold(layer, instance or 0)
    end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("OnOpenEndLayer", "VRFW.window_buttons.place", function(prev, layer, ...)
    local r = table.pack(prev(layer, ...))
    local c = layer == L.layer and placing() or nil
    if c ~= nil and not VRFW.window_buttons.placed then
      place(c)
    end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("CloseBasaraShopLayer", "VRFW.window_buttons.close", function(prev, ...)
    VRFW.window_buttons.placed, VRFW.window_buttons.keep_hidden, L.held, L.layer = false, false, {}, nil
    return prev(...)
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
