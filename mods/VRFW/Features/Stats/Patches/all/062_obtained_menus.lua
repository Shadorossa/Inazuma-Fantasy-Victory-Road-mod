-- lua_patch.scope: lazy
-- menu_engine: the OBTAINED MENUS: VRFW's [config.recruit] obtained_menus, the menus of a loaded save where a grant,
-- a signing and the autosave are safe, and the first-step visit of those menus (the card hand-over, the spirit policy,
-- the overflow mailbox, the achievement rewards). Kept apart from the RECRUIT library (062_recruit.lua), which loads
-- only where a menu signs or pays.
if VRFW.obtained_menus == nil then
  local M = {}
  --- Advanced: The menus of VRFW's [config.recruit] obtained_menus and their first-step visit.
  VRFW.obtained_menus = M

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

  --- Internal: Wraps this menu's Step (wrap id `id`): at its first step, in menu `stem` when it is one of VRFW's
  --- [config.recruit] obtained_menus (a loaded save, not online, not in the story), runs `visit()`; a function it
  --- answers runs as a notice coroutine, stepped after each game step (whose results are passed on) until it ends.
  --- `log(stem, ...)` tells a failed notice. Defines the wrap when called; engine calls only in the step.
  function M.on_first_step(id, stem, log, visit)
    local checked, notice = false, nil
    local function after_step(...)
      if notice ~= nil then
        local ok, err = coroutine.resume(notice)
        if not ok then
          log(stem, "the notice failed:", tostring(err))
        end
        if not ok or coroutine.status(notice) == "dead" then
          notice = nil
        end
      end
      return ...
    end
    -- frame-calls: visits once, at the first step of the menu (checked), then steps its notice while it is shown
    VRFW.host.wrap("Step", function(game_step)
      return function(...)
        if not checked then
          checked = true
          if stem ~= nil and M.has(stem) and not VRFW.online_play() and VRFW.host.command(VRFW.commands.IN_STORY) ~= true then
            local show = visit()
            if show ~= nil then
              notice = coroutine.create(show)
            end
          end
        end
        return after_step(game_step(...))
      end
    end, { id = id })
  end
end
