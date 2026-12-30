-- The command buttons of the match go under the screen while the feed VRFW.local_panels has a panel, and come back to
-- their place after it. Every place a script gives them meanwhile is kept for the return (hook of
-- SET_LAYER_LOCAL_POS). No logic of the menu is touched and nothing runs per frame.
-- An include patch runs before the menu's own patch files, so VRFW.host and VRFW.commands are read at call time and the
-- wraps are queued.
@EARLY_WRAP@
local CommandRoom = {
  TACTICS_MODE = @crc:CMND_IS_SPECIAL_TACTICS_CMD_MODE@,
  FEED = "VRFW.local_panels",
  TACTICS_EVENT = "VRFW.local_panels.tactics",   -- (open): the panels leave the corners to that menu
  TAG = "vrfw_local_panels_command",
  park_y = 0,
  layers = {},        -- layer -> true for each one that makes room
  places = {},        -- layer -> its own place { x, y, z } while it is parked
  panels = false,     -- the feed has a panel
  tactics = false,    -- the special tactics menu is open
  parked = false,
  installed = false,
  failed = false,
}

-- Runs fn; a failure is logged once and the match goes on.
function CommandRoom.guard(fn, ...)
  local ok, why = pcall(fn, ...)
  if not ok and not CommandRoom.failed then
    CommandRoom.failed = true
    VRFW.logger.new(CommandRoom.TAG)("failed (logged once):", tostring(why))
  end
end

function CommandRoom.set_place(layer, x, y, z)
  VRFW.host.menu_command(VRFW.commands.SET_LAYER_LOCAL_POS, layer, x, y, z, 0)
end

-- Sends an open layer that is still on its own place under the screen: the hook below adds the distance.
function CommandRoom.park(layer)
  if CommandRoom.places[layer] ~= nil then
    return
  end
  local x, y, z = VRFW.host.menu_command(VRFW.commands.GET_LAYER_LOCAL_POS, layer, 0)
  if type(x) == "number" and type(y) == "number" then
    if y < -CommandRoom.park_y / 2 then
      y = y + CommandRoom.park_y        -- a layer opened again where it was parked
    end
    CommandRoom.set_place(layer, x, y, z or 0)
  end
end

function CommandRoom.update()
  local parked = CommandRoom.panels and not CommandRoom.tactics
  if parked == CommandRoom.parked then
    return
  end
  CommandRoom.parked = parked
  if parked then
    for layer in pairs(CommandRoom.layers) do
      CommandRoom.park(layer)
    end
    return
  end
  local places = CommandRoom.places
  CommandRoom.places = {}
  for layer, at in pairs(places) do
    CommandRoom.set_place(layer, at[1], at[2], at[3])
  end
end

-- A place given to a parked layer: kept for its return, sent under the screen.
function CommandRoom.on_place(nxt, id, layer, x, y, z, ...)
  if not CommandRoom.parked or not CommandRoom.layers[layer] or type(y) ~= "number" then
    return nxt(id, layer, x, y, z, ...)
  end
  CommandRoom.places[layer] = { x, y, z }
  return nxt(id, layer, x, y - CommandRoom.park_y, z, ...)
end

-- The game asks for the special tactics mode itself: its own question tells when that menu opens and closes.
function CommandRoom.on_tactics(nxt, id, ...)
  local results = table.pack(nxt(id, ...))
  local open = results[1] == true
  if open ~= CommandRoom.tactics then
    CommandRoom.tactics = open
    CommandRoom.guard(VRFW.menu_event.emit, CommandRoom.TACTICS_EVENT, open)
  end
  CommandRoom.guard(CommandRoom.update)
  return table.unpack(results, 1, results.n)
end

function CommandRoom.heard(...)
  CommandRoom.panels = select("#", ...) > 0
  CommandRoom.guard(CommandRoom.update)
end

function CommandRoom.install()
  if CommandRoom.installed then
    return
  end
  CommandRoom.installed = true
  CommandRoom.park_y = VRFW.host.config("VRFW", "local_panels.park_y", "number")
  for _, name in ipairs({ VRFW.host.config("VRFW", "local_panels.command_layers", "string") }) do
    CommandRoom.layers[VRFW.crc32(name)] = true
  end
  VRFW.host.hook_command(VRFW.commands.SET_LAYER_LOCAL_POS, CommandRoom.on_place, CommandRoom.TAG,
    { menu = true, priority = VRFW.host.INNERMOST })
  VRFW.host.hook_command(CommandRoom.TACTICS_MODE, CommandRoom.on_tactics, CommandRoom.TAG)
  if not VRFW.menu_event.listen(CommandRoom.FEED, CommandRoom.TAG, CommandRoom.heard) then
    VRFW.logger.new(CommandRoom.TAG)("no menu feed reaches this menu: the command buttons keep their place")
  end
end

wrap_when_hosted("OnInitSoccerCommandActionMenu", function(retail)
  return function(...)
    CommandRoom.guard(CommandRoom.install)
    return retail(...)
  end
end, { id = CommandRoom.TAG .. ".OnInit" })

-- A layer that opens while the buttons are parked starts on its own place.
wrap_when_hosted("OnSetupSoccerCommandActionMenuLayer", function(retail)
  return function(layer, ...)
    CommandRoom.places[layer] = nil
    local results = table.pack(retail(layer, ...))
    if CommandRoom.parked and CommandRoom.layers[layer] then
      CommandRoom.guard(CommandRoom.park, layer)
    end
    return table.unpack(results, 1, results.n)
  end
end, { id = CommandRoom.TAG .. ".OnSetupLayer" })
