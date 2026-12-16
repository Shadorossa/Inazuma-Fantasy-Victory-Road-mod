  local RF = {
    SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,     -- () -> rogueSlot, active, ...
    SOCCER = @crc:CMND_IS_SOCCER_MODE@,                  -- CMND_IS_SOCCER_MODE: a match (its menus included) is running
    EXIST = @crc:CMND_IS_EXIST_MENU@,                    -- CMND_IS_EXIST_MENU? (menu object)
    MENUS = {@crc:title_menu_2@, @crc:soccer_team_dock_menu@, @crc:inarogue_menu@,
             @crc:inarogue_map_menu@, @crc:inarogue_album_menu@, @crc:team_dock_common_top_menu@,
             @crc:vs_route_town_vs_team_menu@ --[[vs_route_town_vs_team_menu (INAROGUE VS preview)]],
             @crc:vs_route_town_vs_enemy_formation_menu@},
    SAVE_CAP = 600,                       -- hard cap of the whole save wait (10 s at 60 fps): reset anyway
    done = false, rogue = nil, sv = nil, busy_news = nil, busy_was = false,
  }

  --@lib vrfw_menu_kit.lua#call

  local function log(...)
    VRFW.logger.new("inarogue field")(...)
  end

  --@lib victoryroaddeluxe_inarogue_screen.lua#SaveWatch

  function RF.inRogue()
    if RF.rogue == nil then
      local rs, act = call(RF.SLOT)
      RF.rogue = type(rs) == "number" and rs == act
    end
    return RF.rogue
  end

  -- whether a match or one of RF.MENUS is up; asked again only after a menu opened or closed somewhere
  -- (VRFW.menu.presence.version: a match starts and ends with its menus), so a quiet frame sends no game call
  local function Busy()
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

  function RF.busy()
    local news = VRFW.menu.presence.version()
    if news == nil or news ~= RF.busy_news then
      RF.busy_news, RF.busy_was = news, Busy()
    end
    return RF.busy_was
  end

  -- Runs the retail back to the title (rpg_save_menu.BackToTitle or the dock's FadeOutWait) with the screen already covered.
  function RF.reset()
    VRFW.host.command(VRFW.commands.SKIP_PRESS_START, true)          -- no press-start screen (the dock's FadeOutWait does this too)
    VRFW.host.command(@crc:CMND_GAME_RESET@)
    VRFW.host.command(VRFW.commands.SCENE_END_WAIT, 0.5)
  end

  -- Game command whose name is not known (menu): the menu the next game state opens as its root, 0 = none.
  local NEXT_STATE_ROOT_MENU = 3479138216

  -- Starts the way back.
  function RF.back(where)
    if RF.done then
      return
    end
    RF.done = true
    log("story field / menu in the INAROGUE save -> INAROGUE's slot, then back to INAROGUE", where)
    VRFW.host.command(VRFW.commands.FADE, 1, 0)
    if type(funcLuaMenuCommand) == "function" then
      VRFW.host.menu_command(NEXT_STATE_ROOT_MENU, 0)
    end
    RF.sv = {watch = SaveWatch("before the reset", log), total = 0}
  end

  -- Runs one step of the save-then-reset sequence.
  function RF.tick()
    local s = RF.sv
    if s == nil then
      return false
    end
    s.total = s.total + 1
    local finished = s.watch.step() ~= "waiting"
    if not finished and s.total >= RF.SAVE_CAP then
      log("save wait cap reached: back to the title anyway", s.watch.tries, s.watch.seen)
      finished = true
    end
    if finished then
      RF.sv = nil
      RF.reset()
      return false
    end
    return true
  end
