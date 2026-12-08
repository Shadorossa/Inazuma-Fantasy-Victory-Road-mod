-- The walkable Training Field's people ([[VRFW.Menu.ScenePeopleSource]] people of Menus/Scenes/training_field_walk.toml),
-- asked by setting_top_menu before the reception's map loads:
-- * the receptionist behind the reception's counter: a Football Museum robot (Levels/levels.toml TrainingEntry receptionist);
-- * the room's rival: the player who stands for the visit's rival team (its number 10), in that team's kit, on the
--   spot of the level's first room (the room answer's walk_room; the scene's one spot on that map);
-- * the entrance door: a touch point (nobody stands there) in front of it; walking up to it opens the door to the rooms.
-- All of it comes from Scripts/training_field.lua (CMND_VICTORYROADDELUXE_TRAINING_FIELD_ROOM).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.TrainingWalk == nil then
  local S = {
    ROOM = VRFW.commands.VICTORYROADDELUXE_TRAINING_FIELD_ROOM,   -- (room id) -> the room's table (entry, walk rival)
    TEAM_KIT = VRFW.commands.VRFW_TEAM_KIT,                        -- (team) -> its kit (uniform id; 0 = none)
    RECEPTION = VictoryRoadDeluxe.TrainingWalkIds.RECEPTION,       -- the people's ids, handed back to the talk
    RIVAL = VictoryRoadDeluxe.TrainingWalkIds.RIVAL,
    DOOR = VictoryRoadDeluxe.TrainingWalkIds.DOOR,
    -- where each stands: the scene's spot nearest this place (Menus/Scenes/training_field_walk.toml SceneSpot); the
    -- entrance door's touch point (the room build's touch point, research/scripts/vrd_training_room_build.toml); the
    -- rival on the first free spot of his room's map (its rival spot)
    RECEPTION_AT = { map = "tfmr22i05", x = 0.0, z = -3.5 },
    DOOR_AT = { map = "tfmr22i05", x = 0.0, z = 6.4 },
  }
  --- Namespace: the walkable rooms of the Training Field part.
  VictoryRoadDeluxe.TrainingWalk = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe training field walk", ...)
  end

  local function place(at)
    if at.x == nil then return "@" .. at.map end
    return string.format("@%s;%.2f;%.2f", at.map, at.x, at.z)
  end

  -- One people item of `card` (a number or "0x…" text) at `at`, nil when there is no card.
  local function item(key, kit, card, at)
    return VRFW.menu_scene_people.item(key, kit, card, at.map, at.x, at.z)
  end

  --- The people source of the scene (a text of CMND_VRFW_MENU_SCENE_PEOPLE). Call: in a handler.
  function S.people()
    local room = VRFW.host.command(S.ROOM, "")
    if type(room) ~= "table" then
      S.log("people: the training field is not readable")
      return ""
    end
    local kit = type(room.walk_team) == "number" and VRFW.host.command(S.TEAM_KIT, room.walk_team) or nil
    local out = {}
    local function add(it)
      if it ~= nil then out[#out + 1] = it end
    end
    add(item(S.RECEPTION, VRFW.menu_scene_people.OWN_LOOK, type(room.entry) == "table" and room.entry.receptionist or nil,
      S.RECEPTION_AT))
    if type(room.walk_room) == "string" then
      add(item(S.RIVAL, tonumber(kit) or VRFW.menu_scene_people.OWN_LOOK, room.walk_card, { map = room.walk_room }))
    end
    add(S.DOOR .. ":0:touch" .. place(S.DOOR_AT))
    S.log("people: level", tostring(room.level), "room", tostring(room.walk_room), "rival game", tostring(room.walk_game),
      "team", tostring(room.walk_team), "kit", tostring(kit), ":", table.concat(out, ","))
    return table.concat(out, ",")
  end
end
