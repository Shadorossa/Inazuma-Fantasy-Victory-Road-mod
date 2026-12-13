-- vrfw: order = 390
-- Level-use items: the declared VRFW.Item.LevelUse items, one winner per item (docs/framework/item-level-use.md).

--- Internal: The declared level-use items of the script VM, answered by CMND_VRFW_ITEM_LEVEL_USE.
VRFW.item_level_uses = VRFW.item_level_uses or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("item_level_uses")

local LEVELS = {}  -- item id -> levels one unit gives
local ORDER = {}   -- the level-use items, fewest levels per unit first (then by id)

-- the winning declaration of each item: the higher `priority`, then the later declaration
local function winners(decls)
  local won = {}
  for _, d in ipairs(decls) do
    local item = VRFW.ids.unsigned_or(D.id_of(d.v.item), nil)
    if item == nil then
      warn(string.format("%s: `item` must name a game item: left out", d.key))
    else
      local priority = math.floor(tonumber(d.v.priority) or 0)
      local current = won[item]
      if current == nil or priority >= current.priority then
        if current ~= nil and current.levels ~= d.v.levels then
          warn(string.format("%s: item %s was declared by %s: %s wins (priority %d >= %d)", d.key, d.v.item, current.key,
            d.key, priority, current.priority))
        end
        won[item] = { levels = d.v.levels, priority = priority, key = d.key, name = d.v.item }
      else
        warn(string.format("%s: item %s stays declared by %s (priority %d > %d)", d.key, d.v.item, current.key,
          current.priority, priority))
      end
    end
  end
  return won
end

local function start()
  local schema, why = D.schema("VRFW.Item.LevelUse")
  if not schema then
    warn(why .. ": every item keeps its retail use")
    return
  end
  local parts = {}
  for item, w in pairs(winners(D.load(schema, warn))) do
    LEVELS[item] = w.levels
    ORDER[#ORDER + 1] = item
    parts[#parts + 1] = string.format("%s (%s +%d)", w.key, w.name, w.levels)
  end
  table.sort(ORDER, function(a, b)
    if LEVELS[a] ~= LEVELS[b] then return LEVELS[a] < LEVELS[b] end
    return a < b
  end)
  if #parts == 0 then
    info("off: no mod declares a level-use item")
  else
    table.sort(parts)
    info("on: " .. table.concat(parts, ", "))
  end
end

--- Internal: CMND_VRFW_ITEM_LEVEL_USE(item) -> the levels one unit of `item` gives; 0 = a retail item.
function VRFW.item_level_uses.levels(item)
  local id = VRFW.ids.unsigned_or(item, nil)
  return id ~= nil and LEVELS[id] or 0
end

--- Internal: CMND_VRFW_ITEM_LEVEL_USE_AT(k) -> the k-th level-use item (from 1, fewest levels per unit first) and the levels one unit gives; nothing past the last.
function VRFW.item_level_uses.at(k)
  local item = ORDER[math.floor(tonumber(k) or 0)]
  if item == nil then
    -- no value at all: a returned nil reaches the game's VM as 0 (native/cmd.rs push_all), a number the caller would
    -- take for an item (the skill board's orb list read a 4th orb, item 0)
    return
  end
  return item, LEVELS[item]
end

start()
