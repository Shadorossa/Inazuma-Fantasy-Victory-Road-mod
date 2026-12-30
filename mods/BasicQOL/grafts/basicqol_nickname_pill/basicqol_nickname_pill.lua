-- BasicQOL nickname pill (soccer_team_dock_menu, soccer_vs_cpu_list_menu): the pill that switches the cards between
-- nicknames and full names stays hidden, its key does nothing, and the cards show full names.
BasicQOL = BasicQOL or {}
BasicQOL.nickname_pill = BasicQOL.nickname_pill or {}
local pill = BasicQOL.nickname_pill
pill.LAYER = @crc:team00_16_nickname@
-- Retail commands whose names are not known: named here by what they do.
pill.KEY_FUNCTION = VRFW.menu_keys.NAME_FORM_KEY    -- the OnFunction argument of the pill's key
pill.TOGGLE_NAME = 376658171      -- () switches nicknames / full names
pill.full_names_set = false

local function hide(index)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, pill.LAYER, index or 0, false)
end

-- Every request to show the pill is turned into a hide; an opening of the pill is followed by a hide.
local function on_command(next_command, id, layer, index, visible, ...)
  if layer ~= pill.LAYER then
    return next_command(id, layer, index, visible, ...)
  end
  if id == VRFW.commands.LAYER_VISIBLE_ALL then      -- (layer, visible): how the class window brings it back
    return next_command(id, layer, false)
  end
  if id == @crc:CMND_SET_LAYER_VISIBLE@ then
    return next_command(id, layer, index, false, ...)
  end
  local results = table.pack(next_command(id, layer, index, visible, ...))
  hide(0)
  return table.unpack(results, 1, results.n)
end

-- The cards show full names: switched once per menu, when the pill is first set up.
local function on_layer(layer, index)
  if layer ~= pill.LAYER then
    return
  end
  hide(index)
  if not pill.full_names_set then
    pill.full_names_set = true
    if funcLuaCommand(VRFW.commands.FULL_NAMES_SHOWN) == false then
      funcLuaCommand(pill.TOGGLE_NAME)
    end
  end
end

VRFW.host.hook_command({@crc:CMND_SET_LAYER_VISIBLE@, VRFW.commands.LAYER_VISIBLE_ALL, @crc:CMND_OPEN_LAYER@,
  @crc:CMND_OPEN_LAYER_ARRAY@}, on_command, "BasicQOL.nickname_pill", {menu = true, priority = VRFW.host.INNERMOST})

-- The two hosted dock screens that show the pill; each menu runs only the handlers of its own stem.
for _, stem in ipairs({"soccer_team_dock_menu", "soccer_vs_cpu_list_menu"}) do
  for _, point in ipairs({"OnSetupLayer", "OnOpenLayer"}) do
    VRFW.host.on(stem, point, {id = "BasicQOL.nickname_pill_" .. point, phase = "after", fn = function(_, layer, index)
      on_layer(layer, index)
    end})
  end
  VRFW.host.on(stem, "OnFunction", {id = "BasicQOL.nickname_pill_key", phase = "before", fn = function(key)
    if key == pill.KEY_FUNCTION then
      return VRFW.host.HALT
    end
  end})
end
