-- lua_patch.scope: every (wraps BackToTitle at load)

-- Advanced: the save of a menu's return to the title under PC pacing (docs/framework/pc-pacing.md «The save before the
-- title»). A retail BackToTitle (market, information) asks for the autosave first, fades to black and then waits while
-- the save's cover is up, so the screen stays on the menu or black for the whole write before CMND_GAME_RESET. With
-- the preset's background_title_save on, the autosave that BackToTitle asks for is held and started right before its
-- CMND_GAME_RESET, in the same Lua step, as the top bar's shortcut does (top-bar.md §15.1): the game copies the whole
-- save into its own buffer inside the call, and its save manager runs the title's read after that write, so the title
-- loads the saved game while the old scene ends. Every other step of the retail function runs as it is. A
-- BackToTitle that ends without a reset still saves, at its end. Load only wraps; the command runs inside the menu's
-- own coroutine, never at load.
do
  local PACING = VRFW.crc32("CMND_VRFW_PC_PACING")   -- () -> wait scale, minimum display scale, background title save
  local BACKGROUND_SAVE = 3                          -- position of the background title save in the command's answer
  local AUTO_SAVE = VRFW.commands.SYSTEM_AUTO_SAVE   -- CMND_SYSTEM_AUTO_SAVE
  local GAME_RESET = VRFW.commands.GAME_RESET        -- CMND_GAME_RESET
  local log = VRFW.logger.new("pc_pacing title_save")

  -- The running return to the title whose autosave is held ({ save = true } once it asked for one), nil otherwise.
  local leaving = nil

  -- Whether the preset in force moves the save of a return to the title right before its reset.
  local function background()
    return tonumber(table.pack(VRFW.host.command(PACING))[BACKGROUND_SAVE]) == 1
  end

  -- Starts the held autosave through the game's own command (not this wrapper), after any save still being written.
  local function start_held_save(game_command, when)
    leaving.save = false
    VRFW.reset.wait_save()
    game_command(AUTO_SAVE)
    log("autosave started " .. when .. ": its write runs in the background")
  end

  -- only a menu that defines BackToTitle gets the command wrapper
  local wrapped = VRFW.host.wrap("BackToTitle", function(game_back)
    return function(...)
      if leaving ~= nil or not background() then return game_back(...) end
      leaving = { save = false, command = nil }
      local result = table.pack(pcall(game_back, ...))
      local held = leaving
      leaving = nil
      if held.save and held.command ~= nil then
        leaving = held
        start_held_save(held.command, "at the end of BackToTitle (no reset came)")
        leaving = nil
      end
      if not result[1] then error(result[2], 0) end
      return table.unpack(result, 2, result.n)
    end
  end, { id = "VRFW.pc_pacing.title_save" })

  if wrapped then VRFW.host.wrap("funcLuaCommand", function(game_command)
    return function(id, ...)
      if leaving ~= nil then
        leaving.command = game_command
        if id == AUTO_SAVE then
          leaving.save = true
          log("autosave of the return to the title held until its reset")
          return nil
        end
        if id == GAME_RESET and leaving.save then
          start_held_save(game_command, "right before the reset")
        end
      end
      return game_command(id, ...)
    end
  end, { id = "VRFW.pc_pacing.title_save_command" }) end
end
