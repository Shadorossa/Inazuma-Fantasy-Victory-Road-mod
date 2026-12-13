-- Free match (soccer_vs_cpu_list_menu): the list of «Plantilla de equipo» (the team that plays) is BasicQOL's template
-- bank, opened to pick only, while the save has templates (docs/mods/basicqol.md B4). A pick puts that template into a
-- dock and makes it the team that plays, as the game's list does with a dock; Back keeps the team. Without templates
-- the game's list opens as before.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.free_match_templates == nil then
  local F = {
    screen = "soccer_vs_cpu_list_menu",
    MENU = VRFW.crc32("soccer_vs_cpu_list_menu"),
    -- the menu whose button guide the free match writes (the game's UpdateButtonGuideFromTopMenu)
    GUIDE_MENU = VRFW.crc32("soccer_top_menu"),
    CURSOR = VRFW.crc32("cmn05_01_cursor"),
    USE = VRFW.crc32("CMND_BASICQOL_TEMPLATE_USE"),         -- (template, owner, 1 = online squad) -> team set
    LET_GO = VRFW.crc32("CMND_BASICQOL_TEMPLATE_LET_GO"),   -- (owner): its template may leave its dock again
    ACTIVE_SET = VRFW.crc32("CMND_GET_VS_USE_TEAM_SET"),    -- -> the team set of the team that plays
    OF_DOCK = VRFW.crc32("CMND_BASICQOL_TEMPLATE_OF_DOCK"), -- (team set) -> the template that dock holds
    SOUND_OPEN = VRFW.crc32("sy0000"),
    OWNER = "free_match",
  }
  local log = nil

  local function Log(...)
    log = log or VRFW.logger.new("BasicQOL team templates, free match")
    log(...)
  end

  --- Free match team list as the template bank: its names.
  BasicQOL.free_match_templates = F

  -- The game's list answer for team set `set`: its place among the docks (0-based), or -1 for Back. The game's
  -- callback gives back the list's input, cursor and keys, and with a place makes that dock the team that plays.
  local function answer(set)
    local place = set ~= nil and set - VRFW.host.command(VRFW.commands.FIRST_DOCK_SET) or -1
    CallbackCloseTeamDockSubWin(place)
  end

  VRFW.host.on(F.screen, "OpenSubWinTeamDock", {id = "BasicQOL.free_match_templates", phase = "around",
    fn = function(retail, ...)
      local Bank = BasicQOL.template_bank
      if Bank.count() == nil then
        return retail(...)
      end
      local active = VRFW.host.command(F.OF_DOCK, VRFW.host.command(F.ACTIVE_SET))
      active = type(active) == "number" and active or 0
      -- as the game's list opens: the free match list takes no key and its cursor goes
      VRFW.menu_input.set(F.MENU, false)
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, F.CURSOR, 0, false)
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, F.SOUND_OPEN)
      local picked = Bank.open({shown = math.max(active, 1), active = active, guide_owner = F.GUIDE_MENU,
        pick_only = true})
      if picked == nil then
        answer(nil)
        return
      end
      local set, code = VRFW.host.command(F.USE, picked, F.OWNER, 0)
      if type(set) ~= "number" then
        answer(nil)
        Bank.refuse(picked, code, F.MENU)
        return
      end
      answer(set)
      -- the team that plays now points at that dock, which keeps the template there
      VRFW.host.command(F.LET_GO, F.OWNER)
      Log("template", picked, "plays (team set", set .. ")")
    end})
end
