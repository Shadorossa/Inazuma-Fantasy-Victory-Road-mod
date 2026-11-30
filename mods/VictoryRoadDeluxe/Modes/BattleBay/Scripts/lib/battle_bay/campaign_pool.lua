-- Victory Road Deluxe, Battle Bay part: the teams a Battle Bay run may meet when the Campaign grid's start is decided: the
-- grid's slots, the cursor slot, how every enjoy-table row is locked and the unlocked teams of every page that are not the
-- player's team, a version of its club or a mode tile. Read by the Campaign and the Tournament scripts.
local Grid = require "lib/battle_bay/grid"
local Tiles = require "lib/battle_bay/tiles"

local Pool = {}

local _, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaignPool")

-- The teams of the enjoy table that may be rivals of `player`: unlocked, not the player's team, not a version of its club
-- and not a mode tile of the grid (the Draft, the Active team, the Personal Teams).
function Pool.rival_pool(rows, grid, player)
  local on_grid = {}
  for _, slot in ipairs(grid) do
    if on_grid[slot.team] == nil then
      on_grid[slot.team] = slot.unlocked
    end
  end
  local player_club = VRFW.teams.clubs.of_team(player)
  local pool, locked, versions, seen = {}, 0, 0, Tiles.all()
  for _, row in ipairs(rows) do
    if row.team ~= 0 and row.team ~= player and not seen[row.team] then
      seen[row.team] = true
      local unlocked = on_grid[row.team]
      if unlocked == nil then
        unlocked = row.lock == "free" or row.lock == "condition_holds"
      end
      if not unlocked then
        locked = locked + 1
      elseif VRFW.teams.clubs.of_team(row.team) == player_club then
        versions = versions + 1
      else
        pool[#pool + 1] = row.team
      end
    end
  end
  return pool, locked, versions
end

-- Every grid slot of `menu`: { team, unlocked_byte }; nil when one is not readable.
function Pool.read_grid(menu)
  local grid = {}
  for index = 0, Grid.SLOTS - 1 do
    local slot = Grid.slot(menu, index)
    local team, unlocked = slot and slot.Team, slot and slot.Unlocked
    if team == nil or unlocked == nil then
      warn("grid slot " .. index .. " not readable: the game's own Campaign draw (shown page only)")
      return nil
    end
    grid[index + 1] = { team = team, unlocked_byte = unlocked }
  end
  return grid
end

-- The cursor slot of the grid layer of `menu`; nil, why when it is not readable.
function Pool.cursor_slot(menu)
  local layer = VRFW.memory.buffer("battle_bay_campaign_layer", 4)
  if not layer or not VRFW.memory.write("u32", layer, Grid.GRID_LAYER) then
    return nil, "layer buffer not writable"
  end
  local found, child = pcall(VRFW.call, "BattleBay.FindChildByHash", menu, layer, 0)
  if not found or not child then
    return nil, "grid layer not found"
  end
  local view = VRFW.memory.struct("BattleBayGridChild", child)
  local cursor = view and view.Cursor
  if not cursor then
    return nil, "cursor slot not readable"
  end
  if cursor < 0 or cursor >= Grid.SLOTS then
    return nil, "cursor slot " .. cursor .. " out of range"
  end
  return cursor
end

-- How each enjoy row is locked: "free", "condition_holds", "condition_fails" or "unknown".
function Pool.row_locks(raw, grid)
  local under_rule, rule_count = {}, 0
  local function note_rule(team)
    if team ~= 0 and under_rule[team] == nil then
      under_rule[team] = Grid.under_unlock_rule(team) == true
      if under_rule[team] then
        rule_count = rule_count + 1
      end
    end
  end
  for _, row in ipairs(raw) do
    note_rule(row.team)
  end
  for _, slot in ipairs(grid) do
    note_rule(slot.team)
  end
  local free_rows = 0
  for _, row in ipairs(raw) do
    if row.cond == 0 or under_rule[row.team] then
      free_rows = free_rows + 1
    end
  end
  -- most rows of the retail table have no unlock condition; otherwise the conditions cannot be told apart
  local layout_known = free_rows > 0 and (#raw - free_rows) * 2 <= #raw
  if not layout_known then
    warn(string.format("%d of %d rows without unlock condition: the rows off the grid are taken as unlocked", free_rows, #raw))
  end
  local rows, holds, fails = {}, 0, 0
  for _, row in ipairs(raw) do
    local lock = "free"
    if row.cond ~= 0 and layout_known and not under_rule[row.team] then
      local value = Grid.condition_holds(row.cond)
      lock = value == nil and "unknown" or (value and "condition_holds" or "condition_fails")
    end
    if lock == "condition_holds" then
      holds = holds + 1
    elseif lock ~= "free" then
      fails = fails + 1
    end
    rows[#rows + 1] = { team = row.team, lock = lock }
  end
  local grid_slots = {}
  for index, slot in ipairs(grid) do
    grid_slots[index] = { team = slot.team, unlocked = slot.unlocked_byte ~= 0 or under_rule[slot.team] == true }
  end
  return rows, grid_slots, { free = free_rows, rule = rule_count, holds = holds, fails = fails }
end

-- The state key the Tournament script sets while a Tournament or League is armed (Features/battle_bay_tournament.toml).
local TOURNAMENT_ARMED_KEY = require("lib/battle_bay/state_keys").TOURNAMENT_ARMED

-- Whether a Tournament or League is armed: the next start of the Campaign grid draws its run, not the Campaign's rivals.
function Pool.tournament_armed()
  local ok, value = pcall(VRFW.state.get, TOURNAMENT_ARMED_KEY)
  return ok and value == 1
end

-- What the Campaign grid `menu` holds at its start: { cursor, grid, player, pool, counts } (the player is `player` when given,
-- else the cursor slot's team); nil, why when the grid or the enjoy table is not readable or no team is left.
function Pool.at_start(menu, player)
  local cursor, why = Pool.cursor_slot(menu)
  if not cursor then
    return nil, why
  end
  local grid = Pool.read_grid(menu)
  if not grid then
    return nil, "grid not readable"
  end
  player = player or grid[cursor + 1].team
  if player == 0 then
    return nil, "cursor slot " .. cursor .. " holds no team"
  end
  local raw, raw_why = Grid.enjoy_rows()
  if not raw then
    return nil, tostring(raw_why)
  end
  local rows, grid_slots, counts = Pool.row_locks(raw, grid)
  local pool, locked, versions = Pool.rival_pool(rows, grid_slots, player)
  if #pool == 0 then
    return nil, "no unlocked team besides the player's in " .. #rows .. " rows"
  end
  counts.rows, counts.locked, counts.versions = #rows, locked, versions
  return { cursor = cursor, grid = grid, player = player, pool = pool, counts = counts }
end

return Pool
