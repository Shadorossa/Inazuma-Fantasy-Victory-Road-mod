-- lua_patch.scope: menus (wraps Step at load: the first Step of a [config.recruit] obtained_menus menu runs the visit; that menu list is data, no menu names it in its own patches)
-- menu_engine: the OBTAINED MENUS: VRFW's [config.recruit] obtained_menus, the menus of a loaded save where a grant,
-- a signing and the autosave are safe. At the first step of one of them, in this order: the noted player spirits are
-- signed (VRFW.recruit), the cards a mod replaces are handed over (VRFW.card_handover)
-- and the achievements pay their rewards (VRFW.achievement_rewards); their OK
-- windows then follow one another. This is the visit's one entry: the three libraries are lazy, read here by name.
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
  -- shown = <function run once the window closed, or nil> } for each window the part wants.
  local PARTS = {
    { "signing the obtained players", function() VRFW.recruit.sign_obtained(stem) end },
    { "the card hand-over", function(notices) VRFW.card_handover.run(stem, notices) end },
    { "the achievement rewards", function(notices) VRFW.achievement_rewards.visit(notices) end },
  }

  -- Runs every part (one that fails leaves the others their turn); answers the windows to show, in order.
  local function visit()
    local notices = {}
    for _, part in ipairs(PARTS) do
      local ok, err = pcall(part[2], notices)
      if not ok then
        log(stem, part[1], "failed:", tostring(err))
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

  -- frame-calls: visits once, at the first step of the menu (checked), then steps its windows while they are shown
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and M.has(stem) and not VRFW.online_play() and VRFW.host.command(VRFW.commands.IN_STORY) ~= true then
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
