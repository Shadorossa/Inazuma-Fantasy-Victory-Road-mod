-- «Play vs My Teams» over the «Game modes» stadium (docs/framework/modes-hub.md §66): the game's team pick,
-- soccer_vs_mydock_menu, opened over the hub by ../victoryroaddeluxe_modes_hub_menu/300_pick_over_hub.lua. The screen is
-- the game's own (dock panel left, the rival's formation right) without its black background; the player's captain
-- and the focused rival's face each other at its sides (the menu scene's face-off `my_teams`, alone on the pitch). The noted match and its play
-- through the Competition menu are the shared piece's (../pick_over_hub/290_pick_over_hub.lua).
-- Which rival the screen points at is asked of VRFW.vs_my_teams (BasicQOL's list of every team slot); without that list,
-- of the game's own rows. Nothing runs per frame: the face-off is sent at a change of team.
do
  local K = {
    ID = "VictoryRoadDeluxe.vs_my_teams.face_off",
    OVER = "victoryroaddeluxe_pick_over_hub",              -- written by the hub while a screen is open over it
    DUEL = "my_teams",                                     -- the [[VRFW.Menu.SceneDuel]] of the hub's stadium
    LIST = VRFW.crc32("mainmenu90_26_list_item_locator"),
    ITEM = VRFW.crc32("mainmenu90_19_02_list_item"),
    over = false, sent = nil,
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe vs_my_teams pick")
    K.logger(...)
  end

  -- The team set of the focused rival row of the game's own list (the first dock's set + the row).
  local function row_set()
    local first = funcLuaCommand(VRFW.commands.FIRST_DOCK_SET)
    local row = funcLuaMenuCommand(VRFW.commands.FOCUSED_ROW, K.LIST)
    if type(first) ~= "number" or type(row) ~= "number" then return nil end
    return first + row
  end

  -- The player's captain and the focused rival's, face to face; the rival's wears his kit's away row when the player's team (the active
  -- VS set) wears the same kit (the exact clash rule of the match is the game's, not read yet:
  -- docs/framework/modes-hub.md §66).
  local function face_off()
    if not K.over then return end
    local rival, rival_kit, own_set
    if VRFW.vs_my_teams.source ~= nil then
      local pointed = VRFW.vs_my_teams.rival()
      if pointed == nil then return end
      rival, rival_kit, own_set = pointed.person or "", pointed.uniform, pointed.own_set
    else
      rival, rival_kit = VRFW.menu_scene_team_captain(row_set())
      own_set = VRFW.host.command(VRFW.commands.GET_VS_USE_TEAM_SET)
    end
    local own, own_kit = VRFW.menu_scene_team_captain(own_set)
    if rival ~= "" and own_kit ~= 0 and own_kit == rival_kit then rival = rival .. ":away" end
    local pair = own .. "/" .. rival
    if pair == K.sent then return end
    K.sent = pair
    local ok, why = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, K.DUEL, rival, own)
    if ok ~= true then log("face-off refused:", tostring(why)) end
  end

  local function end_face_off()
    K.sent = nil
    VRFW.vs_my_teams.on_rival(K.ID, nil)
    VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
  end

  VRFW.host.wrap_once("OnInit", "VictoryRoadDeluxe.vs_my_teams.init", function(nxt, ...)
    local r = table.pack(nxt(...))
    K.over = tonumber(VRFW.param.get(K.OVER)) == 1
    VRFW.vs_my_teams.on_rival(K.ID, K.over and face_off or nil)
    return table.unpack(r, 1, r.n)
  end)

  -- over the stadium: the screen's black background is hidden as it opens (the stadium shows through)
  VRFW.host.wrap_once("OnOpenLayer", "VictoryRoadDeluxe.vs_my_teams.open_layer", function(nxt, a1, a2, ...)
    local r = table.pack(nxt(a1, a2, ...))
    if K.over then
      if LAYER_NAME_CRC_BLACK_BG ~= nil and a1 == LAYER_NAME_CRC_BLACK_BG then
        funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, a1, a2, false)
      elseif a1 == K.LIST and VRFW.vs_my_teams.source == nil then
        face_off()
      end
    end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("OnChangeFocus", "VictoryRoadDeluxe.vs_my_teams.focus", function(nxt, a1, ...)
    local r = table.pack(nxt(a1, ...))
    if K.over and a1 == K.ITEM and VRFW.vs_my_teams.source == nil then face_off() end
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("CallbackCloseTeamDockSubWin", "VictoryRoadDeluxe.vs_my_teams.own_team", function(nxt, ...)
    local r = table.pack(nxt(...))
    if VRFW.vs_my_teams.source == nil then face_off() end
    return table.unpack(r, 1, r.n)
  end)
  -- Back: the camera goes back to the cards (the game itself clears the level sync flag here)
  VRFW.host.wrap_once("OnBack", "VictoryRoadDeluxe.vs_my_teams.back", function(nxt, ...)
    local r = table.pack(nxt(...))
    if K.over then end_face_off() end
    return table.unpack(r, 1, r.n)
  end)
end
