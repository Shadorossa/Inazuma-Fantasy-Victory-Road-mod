-- «Free match» over the «Game modes» stadium (docs/framework/modes-hub.md §67): three of the shown rival's people stand on
-- the grass at the left, his captain in front, his keeper and a third behind (the face-off `free_match` of
-- ../../../Menus/modes_hub_stadium.toml). They follow the team the list shows (VRFW.free_match.shown_team_listeners:
-- once per change, with the carousel at rest) and change all together. A rival whose players the list hides (the Rival of
-- the Day) shows three players of any teams instead, others each time. Nothing runs per frame.
do
  local K = {
    STEM = "soccer_vs_cpu_list_menu",
    ID = "VictoryRoadDeluxe.free_match_people",
    OVER = "victoryroaddeluxe_pick_over_hub",              -- written by the hub while a screen is open over it
    DUEL = "free_match", PEOPLE = 3,
    TAB_ITEM = VRFW.crc32("cmn06_20_list_tab_item"),
    over = false, sent = nil,
  }

  local function log(...)
    K.logger = K.logger or VRFW.logger.new("VictoryRoadDeluxe free match people")
    K.logger(...)
  end

  -- Stands `people` (person texts) on the grass, all at once; an empty list leaves it empty under the same shot.
  local function stand(people)
    local sent = table.concat(people, "/")
    if sent == K.sent then return end
    K.sent = sent
    local ok, why = VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, K.DUEL, table.unpack(people))
    if ok ~= true then log("people refused:", tostring(why)) end
  end

  local function show(_, _, team)
    local people, why = VRFW.stand_in_rival.bystanders(team, K.PEOPLE), "no bystanders"
    if people == nil then people, why = VRFW.menu_scene_team_people(team, K.PEOPLE) end
    if #people == 0 then log("team", team, "has nobody to stand:", tostring(why)) end
    stand(people)
  end

  VRFW.host.on(K.STEM, "OnInit", { id = K.ID .. ".open", phase = "before", fn = function()
    K.over, K.sent = tonumber(VRFW.param.get(K.OVER)) == 1, nil
    VRFW.free_match.shown_team_listeners[K.ID] = K.over and show or nil
  end })

  -- A season without teams: nobody stands, and the next team shown counts as new.
  VRFW.host.on(K.STEM, "OnChangeFocus", { id = K.ID .. ".season", phase = "after", fn = function(_, what)
    if K.over and what == K.TAB_ITEM and funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_DATA, 1) == 0 then
      VRFW.free_match.shown = nil
      stand({})
    end
  end })

  -- Back: the people leave and the camera goes back to the cards (an answer of 1 keeps the list open).
  VRFW.host.on(K.STEM, "OnBack", { id = K.ID .. ".back", phase = "after", fn = function(results)
    if K.over and results[1] ~= 1 then
      VRFW.free_match.shown_team_listeners[K.ID] = nil
      VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_DUEL, "")
    end
  end })
end
