-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save", "flags", "effects"], after = "battle_bay_active_team.lua"
-- The Draft: the Draft tile's 16 picks written over its member rows (with «Random special moves», each with a drawn set
-- of moves), the drafted squad kept in the save slot while its Campaign runs, and the Draft tile's decide in the free
-- match; it tells the Tournament script when a run's drafted squad is lost (a signal); in «Chaos mode» it gives each
-- drafted player his drawn element and spirit in the match (effects: the spirit slot's set_move)
-- Victory Road Deluxe, Battle Bay part: the Estadio BB Draft. The Draft tile's 16 places are filled one at a time, each from
-- five candidates of the Battle Bay squads (and of the persons in no squad); the picks are written over the Draft tile's
-- member rows in memory, so the drafted squad plays the Campaign (kept in the save slot while it runs) or a free match.
-- After the players the draft takes its loadout (lib/battle_bay/draft/loadout.lua): the kit among the
-- kits the player owns and the special tactics, each drafted from a pack of its own; the match built for the Draft team
-- wears and equips them.
-- Its parts are in lib/battle_bay/draft/ (they share one context table); the screen is the graft
-- victoryroaddeluxe_battle_bay_draft, which asks through the commands of Code/battle_bay_draft.toml. This file holds
-- the Draft tile's decide on the grid, the free match's decide of a drafted squad and the top menu sync.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Shared = require "lib/battle_bay/draft/context"
require "lib/battle_bay/draft/setup"
require "lib/battle_bay/draft/pool"
require "lib/battle_bay/draft/rows"
require "lib/battle_bay/draft/moves"
require "lib/battle_bay/draft/picks"
require "lib/battle_bay/draft/session"
require "lib/battle_bay/draft/filters"
require "lib/battle_bay/draft/commands"
require "lib/battle_bay/draft/loadout"
require "lib/battle_bay/draft/open_draft"
require "lib/battle_bay/draft/screen"
local Grid = require "lib/battle_bay/grid"
local Block = require "lib/battle_bay/campaign_block"
local Keys = require "lib/battle_bay/state_keys"

local Draft = Shared.D
local info, warn = Shared.info, Shared.warn

-- Where the Draft tile can be played ([config.draft] modes): "campaign" and "free_match".
local MODES = {}
local modes = VRFW.config("draft.modes", {})
for _, mode in ipairs(type(modes) == "table" and modes or { modes }) do
  MODES[VRFW.strings.trim(tostring(mode))] = true
end

-- The free match grid whose campaign flag a Decide borrowed: { menu, was }.
local borrowed = nil
-- The free match grid and slot of the open Draft screen, decided once the squad is drafted: { menu, slot }.
local free_screen = nil
-- The Campaign grid whose start button was decided with the Draft tile's squad complete (the start is checked after it).
local campaign_start = nil

-- The campaign flag of the borrowed grid back as it was.
local function give_back(why)
  local held = borrowed
  borrowed = nil
  if held and not Grid.hand_back(held) then
    warn("free match: the grid's campaign flag NOT put back (" .. why .. ")")
  end
end

-- What a Decide of the Draft tile on a free match grid does: "refuse", "pass" (the drafted squad plays) or "open" (the
-- Draft screen opens); nil when the decide is not the Draft tile's.
local function gate(menu, layer_pointer, index)
  local team = Draft.team()
  if team == 0 or index >= Grid.SLOTS or Grid.decided_layer(layer_pointer) ~= Grid.GRID_LAYER then
    return nil
  end
  local slot = Grid.slot(menu, index)
  if Grid.is_campaign(menu) or not slot or slot.Team ~= team then
    return nil
  end
  local why = nil
  if not MODES.free_match then
    why = '[config.draft] modes has no "free_match"'
  elseif VRFW.online_play() then
    why = "online play"
  end
  if why then
    info("the Draft tile (slot " .. index .. ") outside the Campaign refused (" .. why .. ")")
    return "refuse"
  end
  if Draft.finished() then
    info("free match: the Draft tile (slot " .. index .. ") decided with the drafted squad")
    return "pass"
  end
  return "open"
end

VRFW.on("hook:BattleBayDecide", function(ev)
  local menu, layer_pointer, index = ev.args[1], ev.args[2], ev.args[3]
  if borrowed then
    give_back("a post-phase that never ran")
  end
  campaign_start = nil
  if type(index) ~= "number" then
    return nil
  end
  if Grid.decided_layer(layer_pointer) == Grid.CAMPAIGN_START_BUTTON and Grid.is_campaign(menu) and Draft.team() ~= 0 then
    if Draft.ready_to_play() then
      Draft.before_campaign()
    end
    campaign_start = menu
    return nil
  end
  local ok, answer = pcall(gate, menu, layer_pointer, index)
  if not ok then
    warn("Draft tile check failed: " .. tostring(answer))
    return nil
  end
  if answer == "refuse" then
    return { skip = true, ret = 0 }
  end
  if answer == "open" then
    borrowed = Grid.hand_to_menu(menu)
    if borrowed == nil then
      warn("free match: the grid's campaign flag not writable: the Draft tile refused")
      return { skip = true, ret = 0 }
    end
    free_screen = { menu = menu, slot = index }
    info("free match: the Draft tile (slot " .. index .. ") opens the Draft screen")
  end
  return nil
end)

VRFW.on("hook:BattleBayDecide:post", function(ev)
  local menu = ev.args[1]
  if borrowed and borrowed.menu == menu then
    give_back("post-phase")
  end
  if campaign_start == menu then
    campaign_start = nil
    local block = Block.read()
    if block and Block.alive(block) and block.player == Draft.team() then
      Draft.run_started("campaign")
    end
  end
  return nil
end)

-- (slot) -> true when the free match's Draft tile was decided with the drafted squad (the game's own Decide).
function VictoryRoadDeluxe.BattleBayDraftDecide(slot)
  slot = Shared.int(slot, -1)
  local screen = free_screen
  free_screen = nil
  if not screen or (slot >= 0 and slot ~= screen.slot) then
    warn("free match: no Draft screen to decide (slot " .. tostring(slot) .. ")")
    return false
  end
  local team = Draft.team()
  if team == 0 or not Draft.ready_to_play() then
    warn("free match: the draft is not complete: nothing decided")
    return false
  end
  local grid_slot = Grid.slot(screen.menu, screen.slot)
  if Grid.is_campaign(screen.menu) or not grid_slot or grid_slot.Team ~= team then
    warn("free match: the grid changed (slot " .. screen.slot .. " no longer the Draft tile): nothing decided")
    return false
  end
  local ok, why = Grid.decide_tile(screen.menu, screen.slot)
  if not ok then
    warn("free match: the game's decide failed: " .. why)
    return false
  end
  info("free match: the drafted Draft team decided (slot " .. screen.slot .. ")")
  return true
end

-- The runs that play the Draft team: mode -> true, false when the run is not readable now.
local function runs_of(team)
  local runs = {}
  for _, mode in ipairs(Keys.MODES) do
    local run_team = Keys.run_team(mode)
    if run_team == nil then
      runs[mode] = false
    elseif run_team == team then
      runs[mode] = true
    end
  end
  return runs
end

-- -> the Draft's phase: the top menu sync. A saved run with the Draft team gets its drafted squad back on the rows, or
-- ends when the squad is not stored; without one the placeholders go back.
function VictoryRoadDeluxe.BattleBayDraftSync()
  local phase, lost = Draft.sync(runs_of(Draft.team()))
  -- the pool is built over the next frames while the player is still on the top menu: the Draft opens without it
  Draft.prepare()
  for _, mode in ipairs(lost) do
    if mode ~= "campaign" then
      -- a running Tournament or League ends in its own script
      pcall(VRFW.signal, Keys.draft_lost(mode))
    elseif not Block.lent() then
      if Block.clear() then
        info("top menu sync: the saved Campaign with the Draft team ended (its drafted squad is not stored)")
      else
        warn("top menu sync: the saved Campaign with the Draft team could not be ended")
      end
    end
  end
  return phase
end

-- The Draft hears of every mode's run: started with the Draft team (the complete draft is its squad from now on), and
-- about to use its squad (its match, its pages): that squad on the rows.
for _, mode in ipairs(Keys.MODES) do
  VRFW.on("script:signal:" .. Keys.draft_run_started(mode), function()
    Draft.run_started(mode)
    return nil
  end)
  VRFW.on("script:signal:" .. Keys.draft_run_squad(mode), function()
    Draft.before_run_match(mode .. " match", mode)
    return nil
  end)
end

-- A match built with the Draft team ends the open draft it plays (a free match).
VRFW.on("hook:VictoryRoadDeluxe.BattleBayDraftLoadout", function(ev)
  local request = ev.args and ev.args[2]
  if type(request) == "number" and VRFW.memory.is_pointer(request) and Draft.team() ~= 0
      and VRFW.ids.unsigned(VRFW.memory.read("u32", request) or 0) == Draft.team() then
    Draft.match_built()
  end
  return nil
end)
