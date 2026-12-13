-- lua_patch.scope: wraps __SetupTeamDockItemLayerCore UpdateTeamDockChangeGuideNo

-- Team plates and the dock change guide show the number of the template a dock holds (1..999).
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.template_numbers == nil then
  local N = {
    INFO = VRFW.crc32("CMND_BASICQOL_TEMPLATE_INFO"),
    OF_DOCK = VRFW.crc32("CMND_BASICQOL_TEMPLATE_OF_DOCK"),
    LIST = VRFW.crc32("CMND_BASICQOL_TEMPLATE_LIST"),       -- -> the templates that are not empty ("1,2,..."), count
    FIRST_DOCK = VRFW.commands.FIRST_DOCK_SET,              -- -> the team set of the first dock
    SET_NUMBER = VRFW.commands.SET_PRIM_NUMBER,             -- (layer, instance, primitive index, value)
    -- The page dots of a pager layer (its 34 copies minus the two key glyphs): the rival list of «Compete against my team».
    PAGER_DOTS = 32,
    CHANGE_GUIDE = VRFW.crc32("team14_04_team_dock_change_guide"),
  }
  --- The template numbers of the team plates and lineup guides.
  BasicQOL.template_numbers = N

  --- The template number dock `team_set` holds; nil when the save has no stored templates or the set is no dock.
  function N.of_team_set(team_set)
    if type(team_set) ~= "number" or VRFW.host.command(N.INFO) ~= true then
      return nil
    end
    local template = VRFW.host.command(N.OF_DOCK, team_set)
    return type(template) == "number" and template or nil
  end

  -- (layer, instance, team name, team set, ...): the plate's number is the team set's place among the docks.
  local draw_plate = rawget(_ENV, "__SetupTeamDockItemLayerCore")
  if type(draw_plate) == "function" then
    VRFW.host.wrap_once("__SetupTeamDockItemLayerCore", "BasicQOL.template_numbers", function(game_plate, layer, instance, name, team_set, ...)
      local template = N.of_team_set(team_set)
      if template ~= nil then
        team_set = VRFW.host.command(N.FIRST_DOCK) + template - 1
      end
      return game_plate(layer, instance, name, team_set, ...)
    end)

    --- Draws a team plate for template `template`: its number and the given name, level, emblem and active mark.
    function N.draw_plate(layer, instance, name, template, level, emblem, active)
      return draw_plate(layer, instance, name, VRFW.host.command(N.FIRST_DOCK) + template - 1, level, emblem, active, false)
    end
  end

  -- The L1 / R1 guide of the lineup screens writes the shown dock's place among the docks: its template instead.
  if type(rawget(_ENV, "UpdateTeamDockChangeGuideNo")) == "function" then
    VRFW.host.wrap_once("UpdateTeamDockChangeGuideNo", "BasicQOL.template_numbers", function(game_guide, ...)
      return VRFW.host.with_commands({ menu = { [N.SET_NUMBER] = function(set_number, id, layer, instance, primitive, place, ...)
        if layer == N.CHANGE_GUIDE and type(place) == "number" then
          place = N.of_team_set(VRFW.host.command(N.FIRST_DOCK) + place - 1) or place
        end
        return set_number(id, layer, instance, primitive, place, ...)
      end } }, game_guide, ...)
    end)
  end
end
