-- The game's input controllers in the order its input update walks them (highest priority first): which are on, which
-- the update heard this frame and which block the ones below them. Structs in Features/Prematch/prematch.toml; used by
-- cutin_skip.lua's press check (docs/mods/basicqol.md, B14).
local input_controllers = {}

-- A controller of the game's controller table takes this many bytes, one link entry this many.
local CONTROLLER_SIZE = VRFW.memory.size_of("InputController")
local LINK_SIZE = VRFW.memory.size_of("MenuInputLink")
-- More controllers than this means the list is not read right: the walk stops.
local WALK_MAX = 64

-- The block mask of `controller`: the override set's when it is on, else the action set's bindings'.
local function block_of(controller)
  local override = controller.Override ~= 0 and VRFW.memory.struct("InputOverride", controller.Override)
  if override and override.Enabled ~= 0 then
    return override.Block
  end
  local actions = controller.Actions ~= 0 and VRFW.memory.struct("InputActionSet", controller.Actions)
  local bindings = actions and actions.Bindings ~= 0 and VRFW.memory.struct("InputBindings", actions.Bindings)
  return bindings and bindings.Block or 0
end

-- { name, on, heard, exclusive, priority, block } of the controller at `address`, or nil when it cannot be read.
local function read(address)
  local controller = VRFW.memory.struct("InputController", address)
  if not controller then
    return nil
  end
  return {
    name = controller.Name,
    on = controller.Enabled ~= 0,
    heard = controller.Heard ~= 0,
    exclusive = controller.Exclusive ~= 0,
    priority = controller.Priority,
    block = block_of(controller),
  }
end

-- The controllers in walk order, or nil and why when the table cannot be read.
function input_controllers.list()
  local table_address = VRFW.game["Input.ControllerSets"]()
  if type(table_address) ~= "number" or table_address == 0 then
    return nil, "no controller table"
  end
  if not CONTROLLER_SIZE or not LINK_SIZE then
    return nil, "the game profile has no InputController / MenuInputLink size"
  end
  local sets = VRFW.memory.struct("InputControllerTable", table_address)
  if not sets or sets.Entries == 0 or sets.First >= sets.Count then
    return nil, "controller table empty"
  end
  local out = {}
  local index = sets.First
  while #out < WALK_MAX do
    local controller = read(sets.Entries + index * CONTROLLER_SIZE)
    if not controller then
      return nil, "controller " .. index .. " not readable"
    end
    out[#out + 1] = controller
    local link = VRFW.memory.struct("MenuInputLink", sets.Entries + sets.Links + index * LINK_SIZE)
    if not link or link.Next >= sets.Count then
      return out
    end
    index = link.Next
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
