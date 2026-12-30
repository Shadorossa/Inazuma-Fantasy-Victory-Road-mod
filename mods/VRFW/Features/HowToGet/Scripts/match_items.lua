-- vrfw: order = 836
-- vrfw: memory_kb = 2048
-- The kit and the crest a match can give (docs/framework/drops.md «The kit and the crest of a match»), from
-- VRFW.earned.items: the served prizes and drops of its row, so what a mod adds counts by itself. Read when a menu asks.

--- Internal: What a match gives, answered by CMND_VRFW_MATCH_ITEMS.
MatchItems = MatchItems or {}

local u32 = VRFW.ids.unsigned

local uniforms   -- kit item -> its uniform (every row of item/item_fashion), read at the first ask

local function uniform_of(item)
  if uniforms == nil then
    uniforms = {}
    for _, row in ipairs(VRFW.table.rows("item/item_fashion")) do
      local uniform = u32(row.uniform or 0)
      if uniform ~= 0 then uniforms[u32(row.id or 0)] = uniform end
    end
  end
  return uniforms[item]
end

-- `item` (nil = none) and whether the save holds it, as the command answers them.
local function answer(item)
  if item == nil then return 0, false end
  return item, (tonumber(VRFW.item.held(item)) or 0) > 0
end

--- Internal: CMND_VRFW_MATCH_ITEMS(game, difficulty, crest, uniform) -> kit item, owned, crest item, owned.
function MatchItems.KitAndCrest(game, difficulty, crest, uniform)
  local worn_crest, worn_uniform = u32(tonumber(crest) or 0), u32(tonumber(uniform) or 0)
  local crests = VRFW.catalogue.emblem_ids() or {}
  local kit, badge
  for _, given in ipairs(VRFW.earned.items(tonumber(game) or 0, tonumber(difficulty) or 0)) do
    local item = u32(given)
    local its_uniform = uniform_of(item)
    if its_uniform ~= nil then
      if kit == nil or its_uniform == worn_uniform then kit = item end
    elseif crests[item] and (badge == nil or item == worn_crest) then
      badge = item
    end
  end
  local kit_item, kit_owned = answer(kit)
  local crest_item, crest_owned = answer(badge)
  return kit_item, kit_owned, crest_item, crest_owned
end
