-- lua_patch.scope: lazy

-- VRFW › menu over (every menu VM): a screen opens one of the game's menus over itself and takes the screen back when
-- that menu closes, as the game's own top menus do with their side rows (team roster, bag, help): the screen is hidden
-- and suspended meanwhile (docs/framework/modes-hub.md §3). No engine call at load time.
if VRFW.menu_over == nil then
  local M = {}
  --- Advanced: Opens one of the game's menus over a screen and waits for it to close (VRFW.menu_over.run).
  VRFW.menu_over = M

  --- Advanced: Frames a menu may take to come up: a menu that does not exist after this many frames never opened.
  M.OPEN_WAIT_FRAMES = 60
  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW menu_over")
    logger(...)
  end

  -- frame-calls: asked again only after a menu opened or closed somewhere (VRFW.menu.presence). The presence asks
  -- through funcLuaCommand, so the question is CMND_IS_EXIST_MENU (a funcLuaCommand command, as the retail
  -- team_dock_menu_rpg_battle asks it); CMND_IS_EXIST_MENU_OBJECT is a menu command (funcLuaMenuCommand) and asked
  -- that way never answers true: an open menu read as «never came up» (owner 2026-11-30, blank «Equipamiento»).
  local function Exists(menu)
    return VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, menu)
  end

  --- Advanced: Hides and suspends screen `screen` (its menu crc32) while another menu stands in its place (away = true),
  --- or draws and resumes it again (false), as the game's own top menus do around the menus they open.
  function M.away(screen, away)
    if away then
      VRFW.host.menu_command(VRFW.commands.MENU_HIDE, 1, screen)
      VRFW.host.menu_command(VRFW.commands.MENU_SUSPEND, screen)
    else
      VRFW.host.menu_command(VRFW.commands.MENU_SHOW, screen)
      VRFW.host.menu_command(VRFW.commands.MENU_RESUME, screen)
    end
  end

  -- the menu parameters {{key, value}, ...} set as the game sets them around the open of a menu
  local function SetParams(params)
    for _, param in ipairs(params or {}) do
      VRFW.host.command(VRFW.commands.PARAM_DELETE, param[1])
      VRFW.host.command(VRFW.commands.PARAM_SET, param[1], 0, param[2], 1)
    end
  end

  --- VRFW.menu_over.run(spec): inside a coroutine, opens the game's menu `spec.menu` (its registry name) as a child of
  --- the menu `spec.screen` (crc32), as the game's menus open theirs (rpg_team_dock_menu_inc OnDecideFocusTactics,
  --- the learning board's move list): the screen's input off (VRFW.menu_input), the screen hidden and stopped
  --- (MENU_HIDE_SUSPEND), the parameters `spec.params` ({{key, value}, ...}) set before the open (a menu reads them at
  --- its OnInit, inside the open), the menu opened (`spec.script`: the script variant, ability_list_menu_on_bluebg for
  --- ability_list_menu), `spec.after` set after it. Once the menu is gone the screen is drawn and resumed
  --- (MENU_SHOW_RESUME) and its input comes back a frame later. Answers true when the menu came up.
  --- `spec.keep_running = true`: the screen is only hidden (MENU_HIDE / MENU_SHOW) and keeps running under the menu,
  --- as the game's main menu leaves itself when it opens its own child menus. For a screen whose layers must not open
  --- again: MENU_SHOW_RESUME runs the screen's OnOpenLayer once more for every layer the suspend closed (nie.exe
  --- v7.3.1: the resume event, RVA 0x10E62D0 -> 0x10D1460 -> 0x10D17E0 -> open layer 0x10CFE80), and the main menu
  --- names its information banner there a second time (docs/framework/help-screen.md §4).
  --- `spec.veil = true` (with keep_running): the screen is taken off with VRFW.menu_veil, every layer of it. MENU_HIDE
  --- leaves some drawn: a picker's grid stayed under the shop (owner 2026-12-27).
  function M.run(spec)
    if not VRFW.host.in_coroutine() or type(spec) ~= "table" or type(spec.menu) ~= "string" then
      log("run: not in a coroutine, or no menu")
      return false
    end
    local menu = VRFW.crc32(spec.menu)
    VRFW.menu_input.set(spec.screen, false)
    local veiled = spec.keep_running == true and spec.veil == true and { spec.screen } or nil
    if veiled ~= nil then
      VRFW.menu_veil.hide(veiled)
    elseif spec.keep_running == true then
      VRFW.host.menu_command(VRFW.commands.MENU_HIDE, 1, spec.screen)
    else
      VRFW.host.menu_command(VRFW.commands.MENU_HIDE_SUSPEND, spec.screen)
    end
    SetParams(spec.params)
    if type(spec.script) == "string" then
      VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu, VRFW.crc32(spec.script))
    else
      VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    end
    SetParams(spec.after)
    local opened, frames, up = M.wait(menu)
    if veiled ~= nil then
      VRFW.menu_veil.show(veiled)
    elseif spec.keep_running == true then
      VRFW.host.menu_command(VRFW.commands.MENU_SHOW, spec.screen)
    else
      VRFW.host.menu_command(VRFW.commands.MENU_SHOW_RESUME, spec.screen)
    end
    coroutine.yield()
    VRFW.menu_input.set(spec.screen, true)
    log(spec.menu, opened and "closed" or "never came up", "after", up, "frames up (", frames, "frames to come up )")
    return opened
  end

  --- VRFW.menu_over.wait(menu): inside a coroutine, waits while menu `menu` (its crc32, just opened) comes up and
  --- stands; answers whether it came up, the frames it took to come up and the frames it stood.
  function M.wait(menu)
    local frames = 0
    while not Exists(menu) and frames < M.OPEN_WAIT_FRAMES do
      frames = frames + 1
      coroutine.yield()
    end
    local opened, up = Exists(menu), 0
    while Exists(menu) do
      up = up + 1
      coroutine.yield()
    end
    return opened, frames, up
  end

  --- VRFW.menu_over.side(spec): inside a coroutine, opens the game's menu `spec.menu` (its registry name) as the game's
  --- own top menus open their side rows (chronicle_mode_top_menu's WaitExecOtherMenu): the screen `spec.screen` (crc32)
  --- fades to black and is suspended, `spec.shown(false)` hides its own layers (its background and header stay),
  --- `spec.header()` turns the header into the menu's, the menu parameters `spec.params` ({{key, value}, ...}) are set,
  --- and the menu fades itself in. Once it closed the screen goes black, `spec.shown(true)` draws it again (header
  --- included), it resumes and fades in. Answers true when the menu came up.
  function M.side(spec)
    if not VRFW.host.in_coroutine() or type(spec) ~= "table" or type(spec.menu) ~= "string" then
      log("side: not in a coroutine, or no menu")
      return false
    end
    local menu = VRFW.crc32(spec.menu)
    VRFW.reset.fade(true)
    VRFW.reset.wait_fade()
    VRFW.host.menu_command(VRFW.commands.MENU_SUSPEND, spec.screen)
    if spec.shown ~= nil then spec.shown(false) end
    if spec.header ~= nil then spec.header() end
    SetParams(spec.params)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, menu)
    local opened, frames, up = M.wait(menu)
    log("side", spec.menu, opened and "closed" or "never came up", "after", up, "frames up (", frames, "frames to come up )")
    VRFW.reset.fade(true, 0)
    if spec.shown ~= nil then spec.shown(true) end
    VRFW.host.menu_command(VRFW.commands.MENU_RESUME, spec.screen)
    coroutine.yield()
    VRFW.reset.fade(false)
    VRFW.reset.wait_fade()
    return opened
  end
end
