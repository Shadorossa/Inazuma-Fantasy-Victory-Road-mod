-- lua_patch.scope: lazy
-- VRFW.side_select: opens the local multiplayer side screen (docs/framework/local-multiplayer-sides.md) over this menu
-- from a menu coroutine and waits until it closes. Defines functions only: no engine call at load time.
if VRFW.side_select == nil then
  local M = {}
  local MOD, CONFIG = "VRFW", "side_select."
  -- What the screen leaves as its result (Menus/side_select/vrfw_side_select_menu.lua); 0 is Back.
  local KEPT, LOST = 1, -1

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW side select")
    logger(...)
  end

  -- The menu parameter that carries `field` of a team ("yours" / "rival") to the screen.
  local function team_param(team, field)
    return VRFW.crc32(VRFW.host.config(MOD, CONFIG .. "menu", "string") .. "." .. team .. "." .. field)
  end

  -- Leaves a team's name and its crest's texture name for the screen; "" = unknown.
  local function name_team(team, look)
    look = look or {}
    local crest = look.emblem ~= nil and VRFW.host.command(VRFW.commands.VRFW_EMBLEM_KEY, look.emblem) or nil
    VRFW.param.replace(team_param(team, "name"), type(look.name) == "string" and look.name or "")
    VRFW.param.replace(team_param(team, "crest"), type(crest) == "string" and crest or "")
  end

  --- Internal: The team ("yours" / "rival") the opener named, for the screen: { name, crest = the crest's texture name },
  --- "" = unknown.
  function M.team(team)
    local function read(field)
      local value = VRFW.param.take(team_param(team, field))
      return type(value) == "string" and value or ""
    end
    return {name = read("name"), crest = read("crest")}
  end

  --- VRFW.side_select.open([menu[, teams]]): opens the side screen over this menu (each local device picks your team, no team or
  --- the rival) and waits until it closes; `menu` (a menu id) has its input off meanwhile and this menu's bottom bars are
  --- hidden. `teams` = { yours = { name, emblem = a crest id }, rival = the same } draws both teams at the top (a team or
  --- field left out: its column's title, no crest). Answers true when the player accepted the sides, false on Back, nil when the screen
  --- could not open or no device answers. Call
  --- only from a menu coroutine.
  function M.open(menu, teams)
    if not VRFW.host.in_coroutine() then
      log("open: not in a coroutine")
      return nil
    end
    local screen = VRFW.crc32(VRFW.host.config(MOD, CONFIG .. "menu", "string"))
    local result = VRFW.crc32(VRFW.host.config(MOD, CONFIG .. "result", "string"))
    if VRFW.opened_menu.shown(screen) then
      log("open: the screen is already up")
      return nil
    end
    VRFW.param.clear(result)
    teams = teams or {}
    name_team("yours", teams.yours)
    name_team("rival", teams.rival)
    local bars = VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
    local wait = VRFW.host.config(MOD, CONFIG .. "open_wait", "number")
    local opened
    if menu ~= nil then
      opened = VRFW.menu_input.while_off(menu, VRFW.opened_menu.open, screen, wait)
    else
      opened = VRFW.opened_menu.open(screen, wait)
    end
    VRFW.bottom_bars.show(bars)
    local kept = VRFW.param.take(result)
    log("open:", opened and "shown" or "never shown", "result", tostring(kept))
    if not opened or kept == LOST then
      return nil
    end
    return kept == KEPT
  end

  --- VRFW.side_select.use_rule(name): the screen and the next matches use the rule of sides `name` (VRFW's
  --- options.toml [config.local_multiplayer.rules]), which keeps a choice of its own. Answers whether it did.
  function M.use_rule(name)
    local asked, used = VRFW.host.try_command(VRFW.commands.VRFW_LOCAL_SEATS_RULE, name)
    return asked and used == true
  end

  --- Advanced: The local multiplayer side screen: open([menu[, teams]]), use_rule(name).
  VRFW.side_select = M
end
