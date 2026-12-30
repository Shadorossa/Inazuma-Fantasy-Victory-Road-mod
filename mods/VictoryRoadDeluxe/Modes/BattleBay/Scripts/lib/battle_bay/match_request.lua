--- Library: what a match request of the Estadio BB asks for: the player's team it names and whether it is the Campaign's
--- next match.
local Grid = require "lib/battle_bay/grid"
local Block = require "lib/battle_bay/campaign_block"

local Request = {
  -- The native blocks the answers of Code/battle_bay_active_team.toml write: the last request of a tile, and its tile.
  MARK_KEY = "VictoryRoadDeluxe.battle_bay_active_team.request_mark",
  TILE_KEY = "VictoryRoadDeluxe.battle_bay_active_team.request_tile",
}

-- A request whose ExplicitTeams byte is this names both teams itself.
local EXPLICIT_TEAMS = 1

-- True while a Decide of the free match grid runs: its request is never the Campaign's.
local free_grid_decide = false

VRFW.on("hook:BattleBayDecide", function(ev)
  free_grid_decide = not Grid.is_campaign(ev.args[1])
  return nil
end)

VRFW.on("hook:BattleBayDecide:post", function()
  free_grid_decide = false
  return nil
end)

-- The value of `kind` in the native block whose address state key `key` holds; nil when there is none.
local function in_block(kind, key)
  local ok, address = pcall(VRFW.state.get, key)
  return ok and type(address) == "number" and address ~= 0 and VRFW.memory.read(kind, address) or nil
end

--- The player's team request `request` (its struct view `view`) was made for: a tile the native answer turned into the
--- player's own team set (PlayerTeam 0) is that tile.
function Request.player_team(request, view)
  local team = VRFW.ids.unsigned(view.PlayerTeam or 0)
  if team == 0 and in_block("ptr", Request.MARK_KEY) == request then
    return VRFW.ids.unsigned(in_block("u32", Request.TILE_KEY) or 0)
  end
  return team
end

--- The Campaign's fields when `request` asks for the Campaign's next match; nil for any other match.
function Request.campaign(request)
  if free_grid_decide or type(request) ~= "number" or not VRFW.memory.readable(request) then
    return nil
  end
  local view = VRFW.memory.struct("BattleBayMatchRequest", request)
  if not view or view.ExplicitTeams ~= EXPLICIT_TEAMS then
    return nil
  end
  local block = Block.read()
  if not Block.alive(block) or Block.lent() or type(block.index) ~= "number" or block.index >= Block.RIVALS then
    return nil
  end
  if VRFW.ids.unsigned(view.RivalTeam or 0) ~= VRFW.ids.unsigned(block.rivals[block.index + 1] or 0)
    or Request.player_team(request, view) ~= VRFW.ids.unsigned(block.player or 0) then
    return nil
  end
  return block
end

return Request
