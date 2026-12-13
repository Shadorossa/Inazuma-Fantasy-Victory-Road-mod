-- «Play vs My Teams» (docs/framework/modes-hub.md §66): the game's team pick, soccer_vs_mydock_menu, in two ways.
-- * Over the «Game modes» stadium (opened by ../victoryroaddeluxe_modes_hub_menu/300_vs_my_teams_hub.lua): the
--   screen is the game's own (dock panel left, the rival's formation right) without its black background; the focused
--   rival's captain stands before the hub's team photo (the menu scene's face-off `my_teams`); a yes reserves no match
--   here (the hub over the title would never start it): the rival is noted for the hub.
-- * Opened straight by the Competition menu after that hand-over (the rival noted): the pick plays the noted rival at
--   once, as the game's own yes does (the Competition menu's match flag, the level sync, CMND_RESERVE_SOCCER, close).
-- Nothing runs per frame: the face-off is sent at a change of team, the noted match runs on a Step hooked for it alone.
do
  local K = {
    OVER = "victoryroaddeluxe_vs_my_teams_over",          -- written by the hub while the pick is open over it
    RIVAL = "victoryroaddeluxe_vs_my_teams_rival",        -- the rival team set (+ 1), outlives the reset
    CAP = "victoryroaddeluxe_vs_my_teams_level_cap",      -- the level sync byte the yes set (0 = none)
    STADIUM = "victoryroaddeluxe_vs_my_teams_stadium",    -- the stadium the yes reserved (VRFW.param.set_u32)
    DUEL = "my_teams",                                     -- the [[VRFW.Menu.SceneDuel]] of the hub's stadium
    PICK = VRFW.crc32("soccer_vs_mydock_menu"),
    TOP_MENU = VRFW.crc32("soccer_top_menu"),
    LIST = VRFW.crc32("mainmenu90_26_list_item_locator"),
    ITEM = VRFW.crc32("mainmenu90_19_02_list_item"),
    MATCH_FLAG = VRFW.menu_keys.TOP_MENU_MATCH,           -- the Competition menu closes for a match when it is set
    LEVEL_CAP_FLAG = 4272841233,                          -- temp byte flag of the level sync (retail SetLevelCapByteFlag)
    MATCH_GAME = VRFW.crc32("fbtl_mydock_00"),            -- the game's own reservation of this screen
    ENCOUNTER_FADE = "fade_menu_encount",
    START_FRAMES = 10,                                    -- frames the noted match waits for the screen to settle
    over = false, auto = nil, cap = 0, sent = nil,
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe vs_my_teams pick")
    K.logger(...)
  end

  -- The team set of the focused rival row, as the game counts it (the first dock's set + the row).
  local function rival_set()
    local first = funcLuaCommand(VRFW.commands.FIRST_DOCK_SET)
    local row = funcLuaMenuCommand(VRFW.commands.FOCUSED_ROW, K.LIST)
    if type(first) ~= "number" or type(row) ~= "number" then return nil end
    return first + row
  end

  -- The focused rival's captain before the team photo; he wears his kit's away row when the player's team (the active
  -- VS set) wears the same kit (the exact clash rule of the match is the game's, not read yet:
  -- docs/framework/modes-hub.md §66).
  local function face_off()
    if not K.over then return end
    local _, own_kit = VRFW.menu_scene_team_captain(VRFW.host.command(VRFW.commands.GET_VS_USE_TEAM_SET))
    local rival, rival_kit = VRFW.menu_scene_team_captain(rival_set())
    if rival ~= "" and own_kit ~= 0 and own_kit == rival_kit then rival = rival .. ":away" end
    if rival == K.sent then return end
    K.sent = rival
    local ok, why = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, K.DUEL, rival)
    if ok ~= true then log("face-off refused:", tostring(why)) end
  end

  local function end_face_off()
    K.sent = nil
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
  end

  -- The noted match, as the game's own yes plays it (retail OnDecideFocus): the encounter fade, the Competition
  -- menu's match flag, the level sync, the reservation, the close.
  local function play_noted(rival)
    for _ = 1, K.START_FRAMES do coroutine.yield() end
    if funcLuaMenuCommand(VRFW.commands.IS_EXIST_MENU_OBJECT, K.TOP_MENU) then
      VRFW.param.replace(K.MATCH_FLAG, 1)
    end
    local cap = tonumber(VRFW.param.take(K.CAP)) or 0
    if cap ~= 0 then funcLuaCommand(VRFW.commands.SET_TEMP_BYTE_FLAG, K.LEVEL_CAP_FLAG, cap) end
    local stadium = VRFW.param.get_u32(K.STADIUM) or VRFW.crc32("s90g001")
    log("plays the noted rival, team set", rival, "level sync", cap)
    funcLuaCommand(VRFW.commands.RESERVE_SOCCER, K.MATCH_GAME, stadium, 0, 0, false, -1, 0, false, true, rival)
    funcLuaCommand(VRFW.commands.CLOSE_MENU_OBJECT, K.PICK)
  end

  VRFW.host.wrap_once("OnInit", "VictoryRoadDeluxe.vs_my_teams.init", function(nxt, ...)
    local r = table.pack(nxt(...))
    K.over = tonumber(VRFW.param.get(K.OVER)) == 1
    local rival = not K.over and tonumber(VRFW.param.take(K.RIVAL)) or nil
    if rival ~= nil and rival > 0 then
      -- the noted match: the screen stays dark (the encounter fade, as at the game's yes) and plays it
      if type(BrightFadeAllMenu) == "function" then pcall(BrightFadeAllMenu, K.ENCOUNTER_FADE, true) end
      K.auto = coroutine.create(function() play_noted(rival - 1) end)
      VRFW.host.wrap_once("Step", "VictoryRoadDeluxe.vs_my_teams.noted_match", function(step, ...)
        if K.auto ~= nil and coroutine.status(K.auto) == "suspended" then
          local ok, err = coroutine.resume(K.auto)
          if not ok then
            log("the noted match failed:", tostring(err))
            K.auto = nil
          end
          return
        end
        return step(...)
      end)
    end
    return table.unpack(r, 1, r.n)
  end)

  -- over the stadium: the screen's black background is hidden as it opens (the stadium shows through)
  VRFW.host.wrap_once("OnOpenLayer", "VictoryRoadDeluxe.vs_my_teams.open_layer", function(nxt, a1, a2, ...)
    local r = table.pack(nxt(a1, a2, ...))
    if K.over then
      if LAYER_NAME_CRC_BLACK_BG ~= nil and a1 == LAYER_NAME_CRC_BLACK_BG then
        funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)
      elseif a1 == K.LIST then
        face_off()
      end
    end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("OnChangeFocus", "VictoryRoadDeluxe.vs_my_teams.focus", function(nxt, a1, ...)
    local r = table.pack(nxt(a1, ...))
    if K.over and a1 == K.ITEM then face_off() end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("CallbackCloseTeamDockSubWin", "VictoryRoadDeluxe.vs_my_teams.own_team", function(nxt, ...)
    local r = table.pack(nxt(...))
    face_off()
    return table.unpack(r, 1, r.n)
  end)
  -- Back: the camera goes back to the cards (the game itself clears the level sync flag here)
  VRFW.host.wrap_once("OnBack", "VictoryRoadDeluxe.vs_my_teams.back", function(nxt, ...)
    local r = table.pack(nxt(...))
    if K.over then end_face_off() end
    return table.unpack(r, 1, r.n)
  end)

  -- the level sync byte the yes sets just before its reservation
  VRFW.host.hook_command(VRFW.commands.SET_TEMP_BYTE_FLAG, function(nxt, id, flag, value, ...)
    if flag == K.LEVEL_CAP_FLAG then K.cap = value end
    return nxt(id, flag, value, ...)
  end, "VictoryRoadDeluxe.vs_my_teams.level_cap")
  -- Over the stadium the yes reserves nothing: the rival (BasicQOL's template pages already turned into a real team
  -- set by their own hook, which runs first) is noted for the hub's hand-over.
  VRFW.host.hook_command(VRFW.commands.RESERVE_SOCCER, function(nxt, id, game, stadium, a, b, c, d, e, f, g, rival, ...)
    if not K.over or type(rival) ~= "number" then
      return nxt(id, game, stadium, a, b, c, d, e, f, g, rival, ...)
    end
    VRFW.param.replace(K.RIVAL, rival + 1)
    VRFW.param.replace(K.CAP, tonumber(K.cap) or 0)
    VRFW.param.set_u32(K.STADIUM, stadium)
    -- the game's own yes set the level sync byte for this reservation; the noted match sets it again
    funcLuaCommand(VRFW.commands.SET_TEMP_BYTE_FLAG, K.LEVEL_CAP_FLAG, 0)
    log("rival team set", rival, "noted for the hub (level sync", tostring(K.cap) .. ")")
    return true
  end, "VictoryRoadDeluxe.vs_my_teams.reserve", { priority = 100 })
end
