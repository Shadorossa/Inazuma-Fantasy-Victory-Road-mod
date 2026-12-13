-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save", "flags"], after = "battle_bay_draft.lua"
-- The Tournament and the League: the run (draw, rounds, simulated matches, standings) kept in the save slot, its matches
-- played on the Campaign's fields, the options and team picks of the grid and the League team's line-up
-- Victory Road Deluxe, Battle Bay part: the Tournament (knockout, or groups then knockout) and the League (round robin) of
-- the Estadio BB. A run is armed from the grid's mode selector or the Modes hub, drawn when the Campaign grid's start is
-- decided, and its matches are played on the Campaign's fields (lent and given back); the rounds the player does not play are
-- simulated with VRFW's strength model. Its parts are in lib\battle_bay\tournament\ (they share one context table); the
-- screens are the graft victoryroaddeluxe_battle_bay_tournament, which asks through the commands of
-- Features\battle_bay_tournament.toml.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Shared = require "lib/battle_bay/tournament/context"
require "lib/battle_bay/tournament/setup"
require "lib/battle_bay/tournament/opponents"
require "lib/battle_bay/tournament/run_store"
require "lib/battle_bay/tournament/pools"
require "lib/battle_bay/tournament/start"
require "lib/battle_bay/tournament/match_events"
require "lib/battle_bay/tournament/scorers"
require "lib/battle_bay/tournament/commands"
require "lib/battle_bay/tournament/view"
local U = require "lib/battle_bay/tournament/util"
local Grid = require "lib/battle_bay/grid"
local Pool = require "lib/battle_bay/campaign_pool"
local Tiles = require "lib/battle_bay/tiles"

local Tn = Shared.Tn
local info, warn = Shared.info, Shared.warn

-- The state keys other scripts read (Features\battle_bay_tournament.toml): 1 while a run is armed, and the running run's
-- player team (0 = none).
local Keys = require "lib/battle_bay/state_keys"
local ARMED_KEY, PLAYER_TEAM_KEY = Keys.TOURNAMENT_ARMED, Keys.TOURNAMENT_PLAYER_TEAM

-- The Tournament starts drawn this session (a word of each draw's seed).
local draws = 0

-- The menu feed the Tournament grid listens to (VRFW.feed:<key>): armed, configured, pending, failed starts; sent only
-- when one of them changed, so the grid asks the run's INFO again only then.
local STATE_FEED = "VictoryRoadDeluxe.battle_bay_tournament_state"

-- Writes the armed flag and the running run's player team for the Campaign and Draft scripts, and the grid's feed.
local function publish()
  pcall(VRFW.state.set, ARMED_KEY, Tn.armed() and 1 or 0)
  local ok, team = pcall(Tn.player_team)
  pcall(VRFW.state.set, PLAYER_TEAM_KEY, ok and team or 0)
  local armed = Shared.ARMED
  pcall(VRFW.menu_feed.set, STATE_FEED, { armed ~= nil and 1 or 0, armed ~= nil and armed.configured == true and 1 or 0,
    Shared.PENDING ~= nil and 1 or 0, Shared.failures })
end

-- Every command of the Tournament publishes the states after it answered.
for name, handler in pairs(VictoryRoadDeluxe) do
  if type(handler) == "function" and (name:find("^BattleBayTournament") or name:find("^BattleBayLeagueSquad")) then
    VictoryRoadDeluxe[name] = function(...)
      local answer = table.pack(handler(...))
      publish()
      return table.unpack(answer, 1, answer.n)
    end
  end
end

VRFW.on("save:slot_load", function()
  publish()
  return nil
end)

-- A run started with the Draft team keeps the drafted squad for the run (the Draft script's own store).
Tn.on_started = function(run)
  if run.player_team == Tiles.draft_team() then
    pcall(VRFW.signal, "VictoryRoadDeluxe.battle_bay_draft_run_started")
  end
end

-- Before a run's match with the Draft team, the drafted squad goes back on the Draft tile's rows.
Tn.before_match = function(run)
  local team = Tiles.draft_team()
  if team ~= 0 and run.player_team == team then
    pcall(VRFW.signal, "VictoryRoadDeluxe.battle_bay_draft_run_match")
  end
end

-- The Draft script lost a drafted squad that is not stored: a running run with the Draft team ends.
VRFW.on("script:signal:VictoryRoadDeluxe.battle_bay_draft_lost", function()
  local team = Tiles.draft_team()
  if team ~= 0 and Tn.player_team() == team then
    VictoryRoadDeluxe.BattleBayTournamentAbandon()
    info("top menu sync: the running Tournament with the Draft team ended (its drafted squad is not stored)")
  end
  return nil
end)

-- The decide of the Campaign grid's start button while a run is armed: the run is drawn from every unlocked team instead of
-- the Campaign's rivals, and the game's own start is skipped (the grid starts the run's first match after the difficulty).
local function decide_start(menu, layer_pointer)
  if not Tn.armed() or Grid.decided_layer(layer_pointer) ~= Grid.CAMPAIGN_START_BUTTON or not Grid.is_campaign(menu) then
    return nil
  end
  local start, why = Pool.at_start(menu, Tn.picked_player())
  if not start then
    warn("tournament not started (" .. tostring(why) .. "): the start refused")
    Tn.fail(why)
    return { skip = true, ret = 0 }
  end
  Tn.note_pool(#start.pool, start.pool, start.player)
  draws = draws + 1
  local h, l = U.entropy(menu, draws)
  l = bit32.bxor(l, start.player)
  local run, refused = Tn.begin(start.pool, start.player, h, l)
  if not run then
    warn("tournament not started (" .. tostring(refused) .. "): the start refused")
    Tn.fail(refused)
  else
    Tn.pend(run)
  end
  publish()
  return { skip = true, ret = 0 }
end

VRFW.on("hook:BattleBayDecide", function(ev)
  local ok, answer = pcall(decide_start, ev.args[1], ev.args[2])
  if not ok then
    warn("start check failed: " .. tostring(answer))
    return nil
  end
  return answer
end)

publish()

return Tn
