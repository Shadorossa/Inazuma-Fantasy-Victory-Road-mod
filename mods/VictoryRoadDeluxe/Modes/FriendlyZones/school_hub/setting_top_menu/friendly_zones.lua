-- The pachangas' people of the BasicQOL school hub ([[VRFW.Menu.ScenePeopleSource]] people of
-- Menus/Scenes/school_pachangas.toml): one player NPC per open friendly (its zone's Chronicle game won), asked by
-- setting_top_menu before the school's map loads; the scene spreads them over the walk maps. The friendlies are
-- Scripts/friendly_zones.lua's.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VRFW.host ~= nil and VictoryRoadDeluxe.FriendlySchool == nil then
  local S = {
    PEOPLE = VRFW.commands.VICTORYROADDELUXE_FRIENDLY_PEOPLE,   -- () -> { { key, team, cards, after, after_won } ... }
    TEAM_KIT = VRFW.commands.VRFW_TEAM_KIT,                     -- (team) -> its kit (uniform id; 0 = none)
    GAME_CLEAR = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,      -- (game, difficulty) -> won
    KEEPER = "k",                                               -- a card's mark: he wears the keeper kit
  }
  --- Namespace: the pachanga NPCs of the school hub (the FriendlyZones folders (`<kind>/FriendlyZones/`)).
  VictoryRoadDeluxe.FriendlySchool = S

  function S.log(...)
    VRFW.host.command(VRFW.commands.VRFW_LOG, "VictoryRoadDeluxe school pachangas", ...)
  end

  --- Whether a friendly is open: its zone's Chronicle game won at one of its difficulties (the rule of its old board
  --- point).
  function S.open(friendly)
    for _, d in ipairs(type(friendly.after_won) == "table" and friendly.after_won or {}) do
      if VRFW.host.command(S.GAME_CLEAR, friendly.after, d) == true then return true end
    end
    return false
  end

  --- The people source of the school (a text of CMND_VRFW_MENU_SCENE_PEOPLE): <friendly>:<kit>:<card>/<card>/…, one
  --- per open friendly, its rival team's field players first and its goalkeeper last (in the keeper kit); the scene
  --- puts each on a free spot of the walk map with the lowest share of them (school_pachangas.toml). Call: in a handler.
  function S.people()
    local list = VRFW.host.command(S.PEOPLE)
    if type(list) ~= "table" then
      S.log("people: the friendlies are not readable")
      return ""
    end
    local items, closed, kits = {}, 0, {}
    for _, f in ipairs(list) do
      if not S.open(f) then
        closed = closed + 1
      else
        local cards = type(f.cards) == "table" and f.cards or {}
        local order = {}
        for i = 2, #cards do order[#order + 1] = string.format("%.0f", cards[i]) end
        if cards[1] ~= nil then order[#order + 1] = string.format("%.0f", cards[1]) .. S.KEEPER end
        kits[f.team] = kits[f.team] or VRFW.ids.unsigned(VRFW.host.command(S.TEAM_KIT, f.team))
        items[#items + 1] = string.format("%s:%.0f:%s", f.key, kits[f.team], table.concat(order, "/"))
      end
    end
    S.log("people", #items, "open pachanga(s),", closed, "closed (their Chronicle game not won)")
    return table.concat(items, ",")
  end
end
