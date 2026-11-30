-- menu_scene (VRFW): the people items a [[VRFW.Menu.ScenePeopleSource]]'s function answers for
-- CMND_VRFW_MENU_SCENE_PEOPLE (docs/framework/menu-scene.md), written one way for every mod. No engine call at load time.
if VRFW.menu_scene_people == nil then
  local P = {
    OWN_LOOK = 0,   -- kit 0: the person wears his own outfit
  }
  --- Advanced: Namespace: the people items of a scene's people sources (VRFW.Menu.ScenePeopleSource).
  VRFW.menu_scene_people = P

  --- Advanced: One people item <id>:<kit>:<card>@<map>;<x>;<z>: person `id` wears kit `kit` (a uniform_config nameId;
  --- P.OWN_LOOK or nil = his own outfit), is card `card` (a number or "0x…" text) and stands on the free spot of walk
  --- map `map` nearest (x, z), or on the map's first free spot when x is nil. nil when there is no card.
  function P.item(id, kit, card, map, x, z)
    card = tonumber(card)
    if card == nil or card == 0 then return nil end
    local head = string.format("%s:%.0f:%.0f@%s", tostring(id), VRFW.ids.unsigned(tonumber(kit) or P.OWN_LOOK),
      VRFW.ids.unsigned(card), tostring(map))
    if x == nil then return head end
    return string.format("%s;%.2f;%.2f", head, tonumber(x) or 0, tonumber(z) or 0)
  end
end
