-- The game's «Drop Rate» window opened by VRFW.drop_window (docs/framework/drop-window.md): L1 / R1 show the match at
-- another of its classes, named where the name of the tab stands, and the window writes the guide of the menu it was
-- opened from. Opened by the Chronicle, the window is the game's: nothing here acts.
if VRFW.host ~= nil then
  local crc = VRFW.crc32
  local STEM, OWNER = "vs_route_town_drop_rate_list_menu", "VRFW.drop_window"
  local S = {
    TABS = crc("win07_02_drop_rate_list_tab_attach"),
    TAB_NAME = crc("_text_list_tab01"), KEY_LEFT = crc("_text_btn_l01"), KEY_RIGHT = crc("_text_btn_r01"),
    LIST = crc("win05_37_drop_rate_list"),
    LIST_EVENT = 2253672176,         -- menu (event, argument, list layer)
    FOCUS_ROW = 4075554332,          -- its event: the focused row, as a change of tab sends it
    BACK = crc("back"),              -- the window's own Back key function
    MY_BACK = crc("VRFW.DropWindow.Back"),
    PREV = crc("VRFW.DropWindow.PrevClass"), NEXT = crc("VRFW.DropWindow.NextClass"),
    LAST_CLASS = 11,                 -- the window's list holds the classes 0 to 11
    FIRST = -1000,                   -- the priority of the handlers that run before every other one
    active = false, detail = false, hooked = false,
  }

  local function text(node, words)
    VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, S.TABS, node, words, 0)
  end

  -- The level of the class shown where the tab's name stands, with L1 / R1 when there is another class.
  local function draw_class()
    if not S.active then
      return
    end
    local has, level = VRFW.host.command(VRFW.commands.VRFW_TEAM_ROW_LEVEL, S.game, S.class)
    if has == true and type(level) == "number" then
      local words = VRFW.host.command(VRFW.commands.TEXT_GET, crc("VRFW.Common.LevelShort"))
      text(S.TAB_NAME, VRFW.text_fold.fill_template(words, string.format("%d", level)))
    end
    text(S.KEY_LEFT, #S.classes > 1 and "<CMD_FUNCL1>" or "")
    text(S.KEY_RIGHT, #S.classes > 1 and "<CMD_FUNCR1>" or "")
  end

  local function change_class(step)
    if #S.classes < 2 or S.detail then
      return
    end
    local at = 1
    for i, class in ipairs(S.classes) do
      at = class == S.class and i or at
    end
    S.class = S.classes[(at - 1 + step) % #S.classes + 1]
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, crc("sy0005"))
    VRFW.drop_list.forced = true     -- the focused row is drawn again, as after a change of tab
    UpdateSoccerId(S.game, S.class, false)
    VRFW.host.menu_command(S.LIST_EVENT, S.FOCUS_ROW, 0, S.LIST)
    draw_class()
  end

  local function on(point, phase, fn)
    VRFW.host.on(STEM, point, { id = OWNER .. "." .. point, phase = phase, fn = fn, priority = S.FIRST })
  end

  on("OnInit", "before", function()
    local guide, mask = VRFW.param.take("VRFW.DropWindow.Guide"), VRFW.param.take("VRFW.DropWindow.Classes")
    S.active, S.detail = type(guide) == "number" and type(mask) == "number", false
    if not S.active then
      return
    end
    S.guide = guide
    S.game, S.class = VRFW.param.get(VRFW.menu_keys.DROP_WINDOW_GAME), VRFW.param.get(VRFW.menu_keys.DROP_WINDOW_CLASS)
    S.classes = {}
    for class = 0, S.LAST_CLASS do
      if math.floor(mask / 2 ^ class) % 2 == 1 then
        S.classes[#S.classes + 1] = class
      end
    end
    if not S.hooked then
      S.hooked = true
      -- the window writes its guide in the menu this command names: the Chronicle's town map
      VRFW.host.hook_command(VRFW.commands.CHRONICLE_TOWN_MENU, function(nxt, ...)
        if S.active then
          return S.guide
        end
        return nxt(...)
      end, OWNER, { menu = true })
    end
  end)

  -- L1 / R1 change the class: the tabs of the groups of player spirits (1 to 4) are not shown.
  on("OnUpdateTabData", "before", function(tabs)
    if S.active and type(tabs) == "table" then
      for i = 2, #tabs do
        tabs[i] = 0
      end
    end
  end)

  for _, point in ipairs({ "OnUpdateTabData", "OnTabChanged" }) do
    VRFW.host.on(STEM, point, { id = OWNER .. "." .. point .. ".class", phase = "after", fn = draw_class })
  end

  on("StartDetailMode", "before", function() S.detail = true end)
  on("EndDetailMode", "before", function() S.detail = false end)

  on("OnFunction", "around", function(nxt, what, ...)
    if what ~= S.MY_BACK and what ~= S.PREV and what ~= S.NEXT then
      return nxt(what, ...)
    elseif not S.active then
      return
    elseif what == S.MY_BACK then
      return nxt(S.BACK, ...)
    end
    change_class(what == S.NEXT and 1 or -1)
  end)
end
