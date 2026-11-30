-- BasicQOL top bar, title_main side: tells title_menu_2 when the title reads requests, and keeps the screen black
-- (no white flash) while a shortcut's hand-off runs over a black title.
BasicQOL = BasicQOL or {}
if BasicQOL.top_bar_title_main == nil then
  local C = VRFW.commands
  local M = {
    READY_PARAM = VRFW.crc32("basicqol_title_ready"),
    -- (0) -> true while the black fade covers the screen.
    FADE_COVERED = 3249777136,
  }
  BasicQOL.top_bar_title_main = M

  -- True while the black fade is done and covers the screen.
  local function title_is_black()
    return VRFW.host.command(C.BRIGHT_IS_CLOSED) == true and VRFW.host.command(M.FADE_COVERED, 0) == true
  end

  VRFW.host.wrap("SwitchCaseTitleInputWait", function(wait)
    return function(...)
      VRFW.param.clear(M.READY_PARAM)
      VRFW.param.set(M.READY_PARAM, 1)
      return wait(...)
    end
  end, { id = "BasicQOL.top_bar_title_main.SwitchCaseTitleInputWait" })

  VRFW.host.wrap("SwitchCaseTitleFade", function(fade)
    return function(...)
      if not title_is_black() then
        return fade(...)
      end
      return VRFW.host.with_commands({ [C.WHITE_FADE] = function(nxt, _, ...)
        return nxt(C.FADE, ...)
      end }, fade, ...)
    end
  end, { id = "BasicQOL.top_bar_title_main.SwitchCaseTitleFade" })
end
