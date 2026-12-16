-- Advanced: Team kit items in a save: the kit list the game loads and a pass that takes chosen kit items out of a save tree.
-- remove: `by_item[item id] = entry` names the kit items to take out.

local SaveTree = VRFW.save_tree
local Id = VRFW.ids

local u32, hex = Id.unsigned, Id.hex_text

local SaveKits = {}

local BLOCK_INVENTORY, BLOCK_TEAMS = 4, 7

--- Advanced: The kit items of the game: { by_key, by_id }; nil, why when unreadable.
function SaveKits.items()
  local out = { by_key = {}, by_id = {} }
  local ok, rows = pcall(VRFW.table.rows, "item/item_fashion")
  if not ok or type(rows) ~= "table" then return nil, "item/item_fashion unreadable: " .. tostring(rows) end
  for _, row in ipairs(rows) do
    local key, id = row.key, u32(row.id or 0)
    if type(key) == "string" and key ~= "" and id ~= 0 and out.by_key[key] == nil then
      local kit = { key = key, id = id, uniform = u32(row.uniform or 0) }
      out.by_key[key] = kit
      if out.by_id[id] == nil then out.by_id[id] = kit end
    end
  end
  return out
end

--- Advanced: The home kit item of away kit `key`; nil when it is none.
function SaveKits.home_of(items, key)
  local home_key = type(key) == "string" and key:match("^(.+)_%d+$") or nil
  if not home_key or home_key == key then return nil end
  return items.by_key[home_key]
end

--- Advanced: The removal entry of kit `key`; nil when unknown.
function SaveKits.entry(items, key)
  local kit = items.by_key[key]
  if not kit then return nil end
  return { key = kit.key, id = kit.id, uniform = kit.uniform, home = SaveKits.home_of(items, key) }
end

-- every team of block 7 (every team set, every team)
local function teams(tree)
  local out = {}
  local permanent = SaveTree.unwrap(tree, "block7", "m_InfoPermanent")
  local sets, set_count = SaveTree.array(tree, SaveTree.kids(tree, permanent, "teamSetList"), "m_buffer")
  for s = 0, (set_count or 0) - 1 do
    local team_list, team_count = SaveTree.array(tree, SaveTree.at(sets, s), "teamInfoList")
    for k = 0, (team_count or 0) - 1 do out[#out + 1] = { path = SaveTree.at(team_list, k), label = s .. "/" .. k } end
  end
  return out
end

--- Advanced: Takes the kits of `by_item` out of `tree`: report; false, why.
function SaveKits.remove(tree, by_item)
  for _, id in ipairs({ BLOCK_INVENTORY, BLOCK_TEAMS }) do
    if not SaveTree.has_block(tree, id) then return false, "block " .. id .. " not found" end
  end
  local P = SaveTree.patches(tree)
  local report = { teams = 0, stacks = 0, removed = 0, bytes_patched = 0, lines = {} }

  local inventory = SaveTree.unwrap(tree, "block4", "m_Permanent")
  local stacks, stack_count = SaveTree.array(tree, inventory, "invFashion")
  if not stacks then return false, "invFashion not found in block 4" end
  local item_of, owned, removed = {}, {}, {}
  for i = 0, stack_count - 1 do
    local stack = SaveTree.at(stacks, i)
    local handle, item = SaveTree.number(tree, stack, "handle"), SaveTree.number(tree, stack, "item_id")
    if handle and handle ~= 0 and item then
      item_of[handle] = item
      if owned[item] == nil then owned[item] = handle end
      if by_item[item] then removed[#removed + 1] = { stack, item } end
    end
  end

  for _, team in ipairs(teams(tree)) do
    local handle, uniform = SaveTree.number(tree, team.path, "uniformInvHdl"), SaveTree.number(tree, team.path, "uniformId")
    local kit = handle and handle ~= 0 and by_item[item_of[handle] or 0] or nil
    if kit then
      local home = kit.home
      local new_handle = home and owned[home.id] or 0
      local new_uniform = home and home.uniform ~= 0 and home.uniform or uniform
      if new_handle ~= handle then P:set(team.path .. ".uniformInvHdl", handle, new_handle) end
      if uniform and new_uniform ~= uniform then P:set(team.path .. ".uniformId", uniform, new_uniform) end
      report.teams = report.teams + 1
      report.lines[#report.lines + 1] = string.format("team %s: %s -> %s (item stack %s)", team.label, kit.key,
        home and home.key or "its uniform, no item", hex(new_handle or 0))
    end
  end

  for _, entry in ipairs(removed) do
    P:zero(entry[1])
    report.stacks = report.stacks + 1
    report.lines[#report.lines + 1] = string.format("invFashion %s: stack of %s emptied", entry[1], by_item[entry[2]].key)
  end

  report.removed = report.teams + report.stacks
  report.bytes_patched = P:apply()
  return report
end

--- Advanced: One line of text for `report`.
function SaveKits.summary(report)
  return string.format("%d teams back to their home kit, %d invFashion stacks emptied; %d bytes patched", report.teams, report.stacks, report.bytes_patched)
end

return SaveKits
