-- lua_patch.scope: menus (wraps Step at load: the first Step of a [config.recruit] obtained_menus menu runs the visit; that menu list is data, no menu names it in its own patches)
-- menu_engine: the OBTAINED MENUS: VRFW's [config.recruit] obtained_menus, the menus of a loaded save where a grant,
-- a signing and the autosave are safe. At the first step of one of them, in this order: the noted player spirits are
-- signed (VRFW.recruit), the cards a mod replaces are handed over (VRFW.card_handover),
-- the achievements pay their rewards (VRFW.achievement_rewards) and the daily boards their prizes (VRFW.daily_board);
-- their OK windows then follow one another. This is the visit's one entry: the libraries are lazy, read here by name.
if VRFW.obtained_menus == nil then
  local M = {}
  --- Advanced: The menus of VRFW's [config.recruit] obtained_menus and their first-step visit.
  VRFW.obtained_menus = M

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("obtained_menus")
    logger(...)
  end

  --- Advanced: True when `menu` is a menu of VRFW's [config.recruit] obtained_menus: a menu of a loaded save where a signing is safe (false while the loader's commands are not on yet: no save is loaded then).
  function M.has(menu)
    -- a menu that steps before the loader's commands answer is a boot menu: no save is loaded yet
    if not VRFW.host.commands_on() then
      return false
    end
    for _, name in ipairs({ VRFW.host.config("VRFW", "recruit.obtained_menus", "string") }) do
      if name == menu then
        return true
      end
    end
    return false
  end

  -- The visit's parts in order: what the log calls each one, and its run; `notices` gets { text = <window text>,
  -- shown = <function run once the window closed, or nil> } for each window the part wants. `prize` = what the player is
  -- given for what he did: never in a mode's own game.
  local PARTS = {
    { "signing the obtained players", function() VRFW.recruit.sign_obtained(stem) end },
    { "the card hand-over", function(notices) VRFW.card_handover.run(stem, notices) end },
    { "the achievement rewards", function(notices) VRFW.achievement_rewards.visit(notices) end, prize = true },
    { "the daily prizes", function(notices) VRFW.daily_board.visit(notices) end, prize = true },
  }

  --- VRFW.obtained_menus.add(name, run): a mod's own part of the visit, after the framework's: `run(notices)` runs once,
  --- at the first step of a menu of `obtained_menus`, and may add { text = <window text> } to `notices`. `name` is what the
  --- log calls it. It never runs in a mode's own game. Call while the menu loads.
  function M.add(name, run)
    PARTS[#PARTS + 1] = { name, run, prize = true }
  end

  local function in_mode_game()
    local slot = VRFW.host.command(VRFW.commands.VRFW_SLOT_ACTIVE)
    return type(slot) == "number" and VRFW.host.command(VRFW.commands.VRFW_SLOT_RESERVED, slot) == true
  end

  local passing = false
  --- VRFW.obtained_menus.passing(on): this menu closes by itself at once (a skipped menu on the way to another): no visit
  --- here, whose window would stay open over the next menu; that menu runs it. Call before the menu's first step.
  function M.passing(on)
    passing = on == true
  end

  -- Runs every part (one that fails leaves the others their turn); answers the windows to show, in order.
  local function visit()
    local notices, no_prizes = {}, in_mode_game()
    for _, part in ipairs(PARTS) do
      if not (part.prize and no_prizes) then
        local ok, err = pcall(part[2], notices)
        if not ok then
          log(stem, part[1], "failed:", tostring(err))
        end
      end
    end
    return notices
  end

  local function show(notices)
    for _, notice in ipairs(notices) do
      VRFW.question.notice(notice.text)
      if notice.shown ~= nil then
        notice.shown()
      end
    end
  end

  local checked, windows = false, nil
  local function after_step(...)
    if windows ~= nil then
      local ok, err = coroutine.resume(windows)
      if not ok then
        log(stem, "a notice failed:", tostring(err))
      end
      if coroutine.status(windows) == "dead" then
        windows = nil
      end
    end
    return ...
  end

  --- VRFW.obtained_menus.now(run): runs `run(notices)` at once, here in this menu, and shows its windows over the menu's
  --- frames, as the visit does. For a menu where a signing is safe and that earned something itself. Call only from a
  --- callback of the menu.
  function M.now(run)
    local notices = {}
    local ok, err = pcall(run, notices)
    if not ok then
      log(stem, "a part run here failed:", tostring(err))
    end
    if #notices > 0 then
      local before = windows
      windows = coroutine.create(function()
        while before ~= nil and coroutine.status(before) ~= "dead" do
          assert(coroutine.resume(before))
          coroutine.yield()
        end
        show(notices)
      end)
    end
  end

  -- frame-calls: visits once, at the first step of the menu (checked), then steps its windows while they are shown
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and not passing and M.has(stem) and not VRFW.online_play() and VRFW.host.command(VRFW.commands.IN_STORY) ~= true then
          local notices = visit()
          if #notices > 0 then
            windows = coroutine.create(function() show(notices) end)
          end
        end
      end
      return after_step(game_step(...))
    end
  end, { id = "VRFW.obtained_menus.visit" })
end
