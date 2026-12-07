  local RF = {
    SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,     -- () -> rogueSlot, active, ...
    BUSY = @crc:CMND_VRFW_SLOT_BUSY@,      -- () -> a save / load job is pending (vrfw-loader saveslots)
    AUTO_SAVE = @crc:CMND_SYSTEM_AUTO_SAVE@,               -- CMND_SYSTEM_AUTO_SAVE
    SOCCER = @crc:CMND_IS_SOCCER_MODE@,                  -- CMND_IS_SOCCER_MODE: a match (its menus included) is running
    EXIST = @crc:CMND_IS_EXIST_MENU@,                    -- CMND_IS_EXIST_MENU? (menu object)
    MENUS = {@crc:title_menu_2@, @crc:soccer_team_dock_menu@, @crc:inarogue_menu@,
             @crc:inarogue_map_menu@, @crc:inarogue_album_menu@, @crc:team_dock_common_top_menu@,
             @crc:vs_route_town_vs_team_menu@ --[[vs_route_town_vs_team_menu (INAROGUE VS preview)]],
             @crc:vs_route_town_vs_enemy_formation_menu@},
    SAVE_WAIT = 45,
    SAVE_TRIES = 3,
    SAVE_CAP = 600,                       -- hard cap of the whole save wait (10 s at 60 fps): reset anyway
    done = false, rogue = nil, sv = nil,
  }

  --@lib vrfw_menu_kit.lua#call

  local function log(...)
    VRFW.logger.new("inarogue field")(...)
  end

  function RF.inRogue()
    if RF.rogue == nil then
      local rs, act = call(RF.SLOT)
      RF.rogue = type(rs) == "number" and rs == act
    end
    return RF.rogue
  end

  function RF.busy()
    if call(RF.SOCCER) == true then
      return true
    end
    for _, m in ipairs(RF.MENUS) do
      if VRFW.menu.presence.ask(RF.EXIST, m) then
        return true
      end
    end
    return false
  end

  function RF.saving()
    local b = call(RF.BUSY)
    if type(b) == "boolean" then
      return b
    end
    return call(VRFW.commands.SAVE_WORKING) == true
  end

  -- Runs the retail back to the title (rpg_save_menu.BackToTitle or the dock's FadeOutWait) with the screen already covered.
  function RF.reset()
    VRFW.host.command(VRFW.commands.SKIP_PRESS_START, true)          -- no press-start screen (the dock's FadeOutWait does this too)
    VRFW.host.command(@crc:CMND_GAME_RESET@)
    VRFW.host.command(VRFW.commands.SCENE_END_WAIT, 0.5)
  end

  -- Starts the way back.
  function RF.back(where)
    if RF.done then
      return
    end
    RF.done = true
    log("story field / menu in the INAROGUE save -> INAROGUE's slot, then back to INAROGUE", where)
    VRFW.host.command(VRFW.commands.FADE, 1, 0)
    if type(funcLuaMenuCommand) == "function" then
      VRFW.host.menu_command(3479138216, 0)
    end
    RF.sv = {sent = false, seen = false, frames = 0, tries = 0, total = 0}
  end

  -- Runs one step of the save-then-reset sequence.
  function RF.tick()
    local s = RF.sv
    if s == nil then
      return false
    end
    s.total = s.total + 1
    local busy = RF.saving()
    local finished = false
    if s.total >= RF.SAVE_CAP then
      log("save wait cap reached: back to the title anyway", s.tries, s.seen)
      finished = true
    elseif s.sent then
      if busy then
        s.seen = true
      elseif s.seen then
        log("INAROGUE's slot saved before the reset", s.tries)
        finished = true
      else
        s.frames = s.frames + 1
        if s.frames >= RF.SAVE_WAIT then
          if s.tries >= RF.SAVE_TRIES then
            log("the save never started: back to the title anyway", s.tries)
            finished = true
          else
            s.sent = false
          end
        end
      end
    elseif not busy then
      s.tries = s.tries + 1
      s.sent, s.seen, s.frames = true, false, 0
      VRFW.host.command(RF.AUTO_SAVE)
    end
    if finished then
      RF.sv = nil
      RF.reset()
      return false
    end
    return true
  end
