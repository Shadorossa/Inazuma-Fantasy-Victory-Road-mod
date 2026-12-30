-- What the choices of a team of «Plantilla de equipo» share (its home stadium, its ball): the team on screen and the way to
-- the screen of the choice and back, over the suspended dock as the game opens its own screens from it.
if type(VictoryRoadDeluxe) == "table" and VRFW.host ~= nil then
  --- The choices of a team: the team on screen (shown_set, foreign_team, own_set) and their screens (open).
  VictoryRoadDeluxe.TeamChoice = VictoryRoadDeluxe.TeamChoice or {}
  local C = VictoryRoadDeluxe.TeamChoice
  local STEM = "soccer_team_dock_menu"
  local K = {
    DOCK = VRFW.crc32(STEM), CURSOR = VRFW.crc32("cmn05_01_cursor"),
    SE_GO = VRFW.crc32("sy0080"), SE_NO = VRFW.crc32("sy0003"),
  }
  local opened, opener = nil, nil   -- the coroutine while a choice's screen is up, and the layer that opened it

  local function log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "team_choice", ...)
  end

  --- Whether layer `layer` is open.
  function C.is_open(layer)
    return VRFW.host.layers.open(layer, 0) == true
  end

  --- The team set on screen: the dock's main-chunk local n5, served by the framework host.
  function C.shown_set()
    return VRFW.host.local_value(STEM, "n5")
  end

  --- The team on screen when it is not one of the player's (the team editor's); nil for his own.
  function C.foreign_team()
    local editor = VRFW.team_editor
    return type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() or nil
  end

  --- The team set on screen; nil for a team that is not the player's.
  function C.own_set()
    local set = C.shown_set()
    return type(set) == "number" and set >= 0 and C.foreign_team() == nil and set or nil
  end

  -- The screen of `choice` for team set `set`, until it closes.
  local function show(choice, set)
    local Menu, Cmd = VRFW.host.menu_command, VRFW.commands
    VRFW.host.command(Cmd.SND_PLAY_SE, K.SE_GO)
    VRFW.param.set(choice.param, set)
    VRFW.menu_input.set(K.DOCK, false)
    Menu(Cmd.SET_LAYER_VISIBLE, K.CURSOR, 0, false, K.DOCK)
    -- one footer on screen: the choice's screen writes its keys in the button guide the dock writes, the top menu's
    Menu(Cmd.GUIDE_RESET, g_parentMenuId, VRFW.name_ids.mainmenu01_06_base_button_guide, 0)
    VRFW.param.replace(VRFW.menu_keys.GUIDE_OWNER, g_parentMenuId)
    -- the header of that menu would draw under the screen's own
    Menu(Cmd.SET_LAYER_VISIBLE, VRFW.name_ids.mainmenu90_01_header, 0, false, g_parentMenuId)
    Menu(Cmd.MENU_SUSPEND, K.DOCK, 1)
    local shown = VRFW.opened_menu.open(choice.screen, choice.open_wait)
    if not shown then log("dock: a screen did not open:", choice.param) end
  end

  -- The dock takes input again: its header, its cursor and the focus on layer `from`.
  local function wake(from)
    local Menu, Cmd = VRFW.host.menu_command, VRFW.commands
    Menu(Cmd.SET_LAYER_VISIBLE, VRFW.name_ids.mainmenu90_01_header, 0, true, g_parentMenuId)
    Menu(Cmd.SET_LAYER_VISIBLE, K.CURSOR, 0, true, K.DOCK)
    VRFW.menu_input.set(K.DOCK, true)
    Menu(Cmd.SET_ENABLE_CTRL_FOCUS, from, true)
  end

  -- What the dock gets back once the screen has gone, or failed: the retail return, then its input.
  local function back(choice, from)
    VRFW.param.clear(VRFW.menu_keys.GUIDE_OWNER)
    ResumeTeamDock()
    coroutine.yield()
    SetupButtonGuideText()
    wake(from)
    choice.closed()
  end

  --- Opens the screen of `choice` for the team on screen, asked on layer `from`: `screen` (menu hash), `param` (the menu
  --- parameter that gives it the team set), `open_wait` (the most frames it may take to appear), `closed()` once the dock is
  --- back. A team that is not the player's has nothing to choose.
  function C.open(choice, from)
    if opened ~= nil then return end
    local set = C.own_set()
    if set == nil then
      log("dock: the team on screen is not one of the player's: nothing to choose")
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, K.SE_NO)
      VRFW.host.menu_command(VRFW.commands.SET_ENABLE_CTRL_FOCUS, from, true)
      return
    end
    opener = from
    opened = coroutine.create(function()
      local ok, why = pcall(show, choice, set)
      if not ok then log("dock: a screen failed:", choice.param, tostring(why)) end
      back(choice, from)
    end)
  end

  local function tick()
    if opened == nil then return end
    local ok, why = coroutine.resume(opened)
    if not ok then
      log("dock: the return from a screen failed:", tostring(why))
      opened = nil
      wake(opener)
    elseif coroutine.status(opened) == "dead" then
      opened = nil
    end
  end

  local installed = false
  local function install()
    if installed then return end
    installed = true
    -- frame-calls: steps the coroutine only while a choice's screen is up; idle frames call nothing
    local ok, missing = VRFW.host.chain("Step", function(prev)
      return function(...)
        local r = table.pack(prev(...))
        tick()
        return table.unpack(r, 1, r.n)
      end
    end)
    if not ok then log("no Step to wrap:", tostring(missing), ": no screen opens") end
  end

  VRFW.host.on(STEM, "@edit", { id = "VictoryRoadDeluxe.team_choice_install", fn = install })
end
