-- lua_patch.scope: lazy
-- VRFW.local_people: the short name (J1, J2, ...) and the colour of each person of a local multiplayer match, the same
-- on the side screen and over the players in the match (docs/framework/local-multiplayer.md «The labels»). Defines
-- functions only: no engine call at load time.
if VRFW.local_people == nil then
  local MOD, COLOURS = "VRFW", "local_people.colours"
  local NAME_TEXT = "vrfw_local_person"
  local M = {}
  local colours = nil                        -- person -> {r, g, b}, read once per VM

  --- VRFW.local_people.colour(person): {r, g, b} (0..1) of person `person` (from 1 over both teams); the list starts
  --- again after its last colour. Call only from OnInit, Step or another callback.
  function M.colour(person)
    if colours == nil then
      colours = {}
      for i, rgb in ipairs({VRFW.host.config(MOD, COLOURS, "number")}) do
        colours[i] = {math.floor(rgb / 0x10000) % 0x100 / 0xFF, math.floor(rgb / 0x100) % 0x100 / 0xFF, rgb % 0x100 / 0xFF}
      end
    end
    return colours[(person - 1) % #colours + 1]
  end

  --- VRFW.local_people.name(person): the short name of person `person` in the game's language.
  function M.name(person)
    return VRFW.text_fold.fill_template(VRFW.host.text(NAME_TEXT), string.format("%d", person))
  end

  --- Advanced: The people of a local multiplayer match: colour(person), name(person).
  VRFW.local_people = M
end
