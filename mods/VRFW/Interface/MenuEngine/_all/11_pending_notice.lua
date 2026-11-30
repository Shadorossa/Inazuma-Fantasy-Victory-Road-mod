-- lua_patch.scope: lazy

-- Pending notices (VRFW): a notice the loader has waiting is shown once, by the first idle menu (on_open: asked once
-- per opening of a menu; owner rule 2026-11-29: no menu call loops). Defines functions only: no engine call at load time.
if VRFW.pending_notice == nil then
  local N = {}
  --- Advanced: Namespace: the loader's waiting notices, each shown once by the first idle menu.
  VRFW.pending_notice = N

  -- True when no fade runs and no general window is open.
  local function idle()
    if type(BrightIsFade) == "function" and BrightIsFade() then
      return false
    end
    if type(MenuIsFade) == "function" and MenuIsFade() then
      return false
    end
    return VRFW.host.command(VRFW.question.BUSY) ~= true
  end

  -- The answer of `ask` (a command hash, or a function of this VM) to `...`.
  local function answer(ask, ...)
    if type(ask) == "function" then
      return ask(...)
    end
    return VRFW.host.command(ask, ...)
  end

  -- What shows the waiting notice of `source`; nil when none waits, a match runs, the menu is busy or another script took it.
  local function take(source)
    local waiting = table.pack(answer(source.pending))
    local number = waiting[1]
    if type(number) ~= "number" or number <= 0 or type(waiting[2]) ~= "string" then
      return nil
    end
    if VRFW.host.command(VRFW.commands.IS_SOCCER_MODE) == true or not idle() then
      return nil
    end
    if answer(source.take, number) ~= true then
      return nil
    end
    return source.open(table.unpack(waiting, 1, waiting.n))
  end

  -- Runs the coroutine that shows a notice for one more step; answers it while it is not finished.
  local function advance(showing, source)
    local ok, err = coroutine.resume(showing)
    if not ok then
      source.log("error " .. tostring(err))
    end
    if not ok or coroutine.status(showing) == "dead" then
      return nil
    end
    return showing
  end

  --- VRFW.pending_notice.on_open(owner, source): once per opening of this script's menu, at its first frame step with no fade and no general window, asks `source` = { pending, take, open, log } for its waiting notice and shows it (`pending` and `take` are command hashes or functions of this VM: `pending` answers the waiting notice's number (0 = none) and its values, `take` (number) answers true to the one script that shows it, open(number, ...) answers the function that shows it (nil = nothing to show), log(text) writes a line); after that step nothing is asked again (owner 2026-11-29: no menu call loops). Returns as VRFW.host.wrap. Safe at load.
  function N.on_open(owner, source)
    local asked, showing = false, nil
    -- the step's results, once the notice was asked for or went on one step
    local function after_step(...)
      if showing ~= nil then
        showing = advance(showing, source)
      elseif idle() then
        asked = true
        local ok, show = pcall(take, source)
        if not ok then
          source.log("error " .. tostring(show))
        elseif show ~= nil then
          showing = coroutine.create(show)
        end
      end
      return ...
    end
    -- frame-calls: asks once per menu opening, at the first idle frame (the busy check runs until then), and steps a
    -- shown notice; after that the wrapper calls nothing
    return VRFW.host.wrap("Step", function(game_step)
      return function(...)
        if asked and showing == nil then
          return game_step(...)
        end
        return after_step(game_step(...))
      end
    end, { id = owner })
  end

end
