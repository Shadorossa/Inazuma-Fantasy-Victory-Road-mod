-- The archetypes of a team where the formation and dock menus draw the one of the engine's pick
-- (docs/framework/archetype.md §6): the pitch plate (soccer11_19) and the team parameter guide. The box of the team
-- dock and its balloon: Patches/all/301_archetype_box.lua. VRFW.archetype is a lazy library: read only in the functions.
VRFW.archetype_wraps = VRFW.archetype_wraps or {}
local W = VRFW.archetype_wraps

local ICON_DMY = 2789893477         -- icon_build_dmy01
local MESH_DMY = 260772049          -- _icon_build_dmy01
local FIELDS = { [0] = "large", [1] = "name", [2] = "desc" }   -- what GetTeamBuildTypeInfo answers by its last argument

local function wrap(name, make)
  local orig = _G[name]
  if type(orig) ~= "function" or orig == W[name] then return end
  W[name] = make(orig)
  _G[name] = W[name]
end

-- a field of a list's main archetype when it is a mod's (the engine answers «Libertad» for it), else `answer`
local function field_of(list, kind, answer)
  local x = VRFW.archetype.info(VRFW.archetype.declared(list))
  local value = x and x[FIELDS[kind]]
  if value ~= nil and value ~= 0 then return value end
  return answer
end

wrap("GetTeamBuildTypeInfoByTeamSetNo", function(orig)
  return function(dock, party, kind, ...)
    return field_of(VRFW.archetype.team_list(dock, party), kind, orig(dock, party, kind, ...))
  end
end)

wrap("GetTeamBuildTypeInfoByTeamNo", function(orig)
  return function(side, kind, ...)
    return field_of(VRFW.archetype.match_list(side), kind, orig(side, kind, ...))
  end
end)

-- wraps the game's update `name` of a layer instance: the update and then draw(layer, instance, ...) are the instance's
-- paint. The game updates from its OnOpenLayer too, where the layer may still load: what it shows or hides then is lost,
-- and asking it about a mesh closes the game (IS_MESH_VISIBLE, nie.exe 0x55AF78, owner crash 2026-12-17).
local function wrap_update(name, draw)
  wrap(name, function(orig)
    return function(layer, instance, ...)
      local args = table.pack(...)
      VRFW.paint.on(layer, instance, "VRFW.archetype_update", function(l, i)
        orig(l, i, table.unpack(args, 1, args.n))
        draw(l, i, table.unpack(args, 1, args.n))
      end)
    end
  end)
end

-- the pitch plate: the icons of every archetype; an opponent team picked in a menu has none to show
local function wrap_plate(name, list_of)
  wrap_update(name, function(layer, instance, ...)
    local A = VRFW.archetype
    A.draw_icons(layer, instance, list_of(A, ...), A.PLACES.plate, A.ICONS)
  end)
end
wrap_plate("UpdateTeamBuildTypeButtonByTeamSetNo", function(A, dock, party) return A.team_list(dock, party) end)
wrap_plate("UpdateTeamBuildTypeButtonByTeamNo", function(A, side) return A.match_list(side) end)
wrap_plate("UpdateTeamBuildTypeButtonFromOpponentTeamMenu", function() return {} end)

wrap_update("UpdateTeamParameterButtonGuideByTeamDockNo", function(layer, instance, dock, party)
  if VRFW.host.menu_command(VRFW.commands.IS_MESH_VISIBLE, layer, MESH_DMY, instance) ~= true then return end
  local A = VRFW.archetype
  local large = field_of(A.team_list(dock, party), 0, nil)
  if large ~= nil then A.sprite(layer, instance, A.ICONS_LG, large, ICON_DMY) end
end)
