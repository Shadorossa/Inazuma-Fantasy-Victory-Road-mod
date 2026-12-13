-- vrfw: read_order = "KitDirt", if_option = "kit_dirt"
-- Dirty kits (row kit_dirt, docs/framework/kit-dirt.md): every hit a player takes in a match counts; at the counts of
-- [config.kit_dirt] stage_hits his kit gets dirtier (stage 1, then stage 2) at the next stop of play and stays so
-- for the rest of the match. Visual only; none in an online match (VRFW.kit_dirt does nothing there). The twins and their textures are VRFW's (VRFW.kit_dirt); this is the rule.

local info = VRFW.logger("kit_dirt")
local Dirt = VRFW.kit_dirt

local LOST_SUFFIX = ":lost"

-- the type each tunable of [config.kit_dirt] must have (the values live only in options.toml)
local SETTING_TYPES = { stage_hits = "table", duel_lost = "number", contact_lost = "number", apply_states = "table" }

-- The settings of [config.kit_dirt]; nil (and one warning per bad key) when one is missing or of the wrong type.
local function read_settings()
  local c, problems = VRFW.settings.section("kit_dirt", SETTING_TYPES)
  for _, why in ipairs(problems or {}) do VRFW.warn("kit_dirt: " .. why .. ": every kit stays clean") end
  return c
end

local SETTINGS = read_settings()
if not SETTINGS or type(Dirt) ~= "table" then
  return
end

local hits = {}  -- player handle -> hits taken this match

-- Player `handle` takes `amount` hits: the stages whose count he reaches are asked for.
local function hit(handle, amount)
  if not handle or amount <= 0 then
    return
  end
  local n = (hits[handle] or 0) + amount
  hits[handle] = n
  for stage, needed in ipairs(SETTINGS.stage_hits) do
    if n >= needed then
      Dirt.set(handle, stage)
    end
  end
end

VRFW.on("match:start", function()
  hits = {}
  Dirt.reset()
  Dirt.prepare()
  return nil
end)

-- a focus duel lost: the actor is the loser. A knockdown is the loss status of a focus duel's loser, given inside the
-- same Duel.ExecResult whose result is this event, so a knocked-down player counts once, here.
VRFW.on("match:duel_lost", function(ev)
  hit(ev.actor and ev.actor.handle, SETTINGS.duel_lost)
  return nil
end)

-- a contact duel lost (arg <key>:lost): the actor is the loser
VRFW.on("match:contact_duel", function(ev)
  local arg = ev.arg or ""
  if arg:sub(-#LOST_SUFFIX) == LOST_SUFFIX then
    hit(ev.actor and ev.actor.handle, SETTINGS.contact_lost)
  end
  return nil
end)

-- the stops of play: the asked stages are put on
for _, state in ipairs(SETTINGS.apply_states) do
  VRFW.on("match:state_enter:" .. math.floor(state), function()
    Dirt.prepare()
    local n = Dirt.apply()
    if n > 0 then
      info(string.format("%d kit(s) dirtier at state %d", n, state))
    end
    return nil
  end)
end
