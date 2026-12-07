-- The pachangas' people of the South Cirrus school (Modes/SouthCirrus) ([[VRFW.Menu.ScenePeopleSource]] people of
-- Modes/SouthCirrus/Menus/school_pachangas.toml): one player NPC per scout pachanga (Modes/SouthCirrus/ScoutPachangas.toml,
-- every one from the start), asked by setting_top_menu before the school's map loads; each stands on the walk map the
-- scout_pachangas builder gave it. The pachangas are Scripts/friendly_zones.lua's.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.FriendlySchool == nil then
  local S = {
    PEOPLE = VRFW.commands.VICTORYROADDELUXE_FRIENDLY_PEOPLE,   -- () -> { { key, team, map, leader, keeper, cards } ... }
    TEAM_KIT = VRFW.commands.VRFW_TEAM_KIT,                     -- (team) -> its kit (uniform id; 0 = none)
    KEEPER = "k",                                               -- a card's mark: he wears the keeper kit
  }
  --- Namespace: the pachanga NPCs of the school hub (the FriendlyZones folders (`<kind>/FriendlyZones/`)).
  VictoryRoadDeluxe.FriendlySchool = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe school pachangas", ...)
  end

  --- A card of the people text: its number, with the keeper mark when it is the pachanga's goalkeeper.
  function S.card(card, keeper)
    return string.format("%.0f", card) .. (card == keeper and S.KEEPER or "")
  end

  --- The people source of the school (a text of CMND_VRFW_MENU_SCENE_PEOPLE): <pachanga>:<kit>:<card>/<card>/…@<map>,
  --- one per scout pachanga, its leader first, then its other players (the goalkeeper in the keeper kit); the scene
  --- puts each on a free spot of his map (school_pachangas.toml: the pachanga spots, then the standing ones). Call: in
  --- a handler.
  function S.people()
    local list = VRFW.host.command(S.PEOPLE)
    if type(list) ~= "table" then
      S.log("people: the pachangas are not readable")
      return ""
    end
    local items, kits = {}, {}
    for _, f in ipairs(list) do
      local order = { S.card(f.leader, f.keeper) }
      for _, c in ipairs(type(f.cards) == "table" and f.cards or {}) do
        if c ~= f.leader then order[#order + 1] = S.card(c, f.keeper) end
      end
      kits[f.team] = kits[f.team] or VRFW.ids.unsigned(VRFW.host.command(S.TEAM_KIT, f.team))
      items[#items + 1] = string.format("%s:%.0f:%s@%s", f.key, kits[f.team], table.concat(order, "/"), f.map)
    end
    S.log("people", #items, "pachanga(s)")
    return table.concat(items, ",")
  end
end
