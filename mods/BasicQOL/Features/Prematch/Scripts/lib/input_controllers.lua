-- The game's input controllers in the order its input update walks them (highest priority first): which are on, which
-- the update heard this frame and which block the ones below them. Structs in Features/Prematch/Patches/prematch.toml; used by
-- cutin_skip.lua's press check (docs/mods/basicqol.md, B14).
local input_controllers = {}

-- A controller of the game's controller table takes this many bytes, one link entry this many.
local CONTROLLER_SIZE = 0x60
local LINK_SIZE = 6
-- More controllers than this means the list is not read right: the walk stops.
local WALK_MAX = 64

-- The block mask of `controller`: the override set's when it is on, else the action set's bindings'.
local function block_of(controller)
  local override = controller.override ~= 0 and VRFW.memory.struct("BasicQOL.InputOverride", controller.override)
  if override and override.on ~= 0 then
    return override.block
  end
  local actions = controller.actions ~= 0 and VRFW.memory.struct("BasicQOL.InputActions", controller.actions)
  local bindings = actions and actions.bindings ~= 0 and VRFW.memory.struct("BasicQOL.InputBindings", actions.bindings)
  return bindings and bindings.block or 0
end

-- { name, on, heard, exclusive, priority, block } of the controller at `address`, or nil when it cannot be read.
local function read(address)
  local controller = VRFW.memory.struct("BasicQOL.InputController", address)
  if not controller then
    return nil
  end
  return {
    name = controller.name,
    on = controller.on ~= 0,
    heard = controller.heard ~= 0,
    exclusive = controller.exclusive ~= 0,
    priority = controller.priority,
    block = block_of(controller),
  }
end

-- The controllers in walk order, or nil and why when the table cannot be read.
function input_controllers.list()
  local table_address = VRFW.game["Input.ControllerSets"]()
  if type(table_address) ~= "number" or table_address == 0 then
    return nil, "no controller table"
  end
  local sets = VRFW.memory.struct("BasicQOL.InputControllers", table_address)
  if not sets or sets.entries == 0 or sets.first >= sets.count then
    return nil, "controller table empty"
  end
  local out = {}
  local index = sets.first
  while #out < WALK_MAX do
    local controller = read(sets.entries + index * CONTROLLER_SIZE)
    if not controller then
      return nil, "controller " .. index .. " not readable"
    end
    out[#out + 1] = controller
    local link = VRFW.memory.struct("BasicQOL.InputLink", sets.entries + sets.links + index * LINK_SIZE)
    if not link or link.next >= sets.count then
      return out
    end
    index = link.next
  end
  return nil, "more than " .. WALK_MAX .. " controllers"
end

-- The controller names of `list` by their crc, for describe().
function input_controllers.names(list)
  local by_crc = {}
  for _, name in ipairs(list) do
    by_crc[VRFW.crc32(name)] = name
  end
  return by_crc
end

-- One controller for a log line: `NAME p<priority> on|off heard|blocked [excl] block 0x<mask>`.
function input_controllers.describe(controller, by_crc)
  local name = by_crc[controller.name] or string.format("0x%08X", controller.name)
  return string.format("%s p%d %s %s%s block 0x%X", name, controller.priority, controller.on and "on" or "off",
    controller.heard and "heard" or "blocked", controller.exclusive and " excl" or "", controller.block)
end

return input_controllers
