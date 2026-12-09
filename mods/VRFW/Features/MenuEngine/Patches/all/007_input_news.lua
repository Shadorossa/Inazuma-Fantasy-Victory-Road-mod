-- lua_patch.scope: lazy

-- VRFW.input_news: whether the player's input may have changed since a reader last looked, without asking the game.
-- The loader sends the menu event "VRFW.input" before a menu's per-frame entry when a controller's action bits, the
-- pointer or a mouse button changed (docs/framework/menu-event.md «VRFW.input»); a menu opening or closing anywhere and
-- this VM's input switch count as news too (a menu's input answers change with them). A reader keeps the version it
-- read its keys at and reads them again only when the version moved: no input command in a quiet frame.
if VRFW.input_news == nil then
  local N = {}
  local EVENT, OWNER = "VRFW.input", "VRFW.input_news"
  local news = 1                     -- news heard (the version)
  local started, deaf = false, false
  -- [debug] input_news_probe (docs/framework/debug-flags.md): news counted by source, one log line per PROBE_EVERY
  local PROBE_EVERY = 600
  local probe = nil                  -- { [source] = count, n = total } while the switch is on

  local function count(source)
    if probe ~= nil then
      probe[source] = (probe[source] or 0) + 1
      probe.n = probe.n + 1
      if probe.n >= PROBE_EVERY then
        VRFW.logger.new("VRFW.input_news probe")(tostring(VRFW.host.script()), "news by source:", "event",
          probe.event or 0, "menu presence", probe.presence or 0, "menu input switch", probe.menu_input or 0,
          "deaf look", probe.deaf or 0, "touch", probe.touch or 0)
        probe = {n = 0}
      end
    end
  end

  local function heard()
    news = news + 1
    count("event")
  end

  local function start()
    started = true
    local ok, on = pcall(funcLuaCommand, VRFW.commands.VRFW_DEBUG_SWITCH, "input_news_probe")
    if ok and on == true then
      probe = {n = 0}
    end
    local here = VRFW.host.script()
    -- the owner names this VM (a subscription replaces the one of the same owner in every VM, menu-event.md): two
    -- copies of one script each keep their own; bound to no menu (0), it lasts as long as this Lua state
    local owner = OWNER .. "@" .. tostring(here) .. "@" .. tostring(N):gsub("^table: ", "")
    local function listening()
      deaf = false
      heard()                        -- input missed before the subscription
      local presence = VRFW.menu.presence
      if presence ~= nil and type(presence.on_change) == "function" then
        presence.on_change(OWNER, function()
          news = news + 1
          count("presence")
        end)
      end
      local menu_input = VRFW.menu_input
      if menu_input ~= nil and type(menu_input.on_change) == "function" then
        menu_input.on_change(OWNER, function()
          news = news + 1
          count("menu_input")
        end)
      end
    end
    -- no news reaches this VM until it listens: every look is news, the keys are read every frame. For good when it
    -- cannot subscribe; in the title's first menus only until the framework's commands answer (VRFW.menu_event.LATER):
    -- the subscription is then made at this VM's first frame after that and listening() runs
    deaf = true
    if here == nil or VRFW.menu_event == nil then
      return
    end
    if VRFW.menu_event.on(EVENT, 0, owner, heard, listening) then
      listening()
    end
  end

  --- VRFW.input_news.version(): a number that moves whenever the player's input may have changed; a reader reads its keys again only when it differs from the one it kept. Call only from OnInit, Step or another callback.
  function N.version()
    if not started then
      start()
    end
    if deaf then
      news = news + 1
      count("deaf")
    end
    return news
  end

  --- VRFW.input_news.touch(): counts as news for this VM (a reader that changed what it reads, or a screen shown again). Call only from OnInit, Step or another callback.
  function N.touch()
    news = news + 1
    count("touch")
  end

  local CHECK = VRFW.commands.CHECK_INPUT_CMD
  local MENU_CONTROLS = {VRFW.name_ids.MENU_CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS}
  local answers, answers_at = {}, nil   -- controls -> command -> the game's answer, read at version answers_at

  --- VRFW.input_news.down(command[, controls]): true while menu input `command` (a CMD_* hash) is on, on any of `controls` (a controller hash or a list of them; default both menu controllers). The game is asked only in a frame with input news; a quiet frame answers what the last read answered. Call only from OnInit, Step or another callback.
  function N.down(command, controls)
    local v = N.version()
    if v ~= answers_at then
      answers, answers_at = {}, v
    end
    controls = controls or MENU_CONTROLS
    local kept = answers[controls]
    if kept == nil then
      kept = {}
      answers[controls] = kept
    end
    local on = kept[command]
    if on == nil then
      on = false
      for _, ctrl in ipairs(type(controls) == "table" and controls or {controls}) do
        if VRFW.host.command(CHECK, ctrl, command) == true then
          on = true
          break
        end
      end
      kept[command] = on
    end
    return on
  end

  --- Input news: VRFW.input_news.version, VRFW.input_news.touch and VRFW.input_news.down. Safe at load.
  VRFW.input_news = N
end
