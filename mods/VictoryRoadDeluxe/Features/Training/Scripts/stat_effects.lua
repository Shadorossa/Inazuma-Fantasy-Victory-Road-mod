-- vrfw: memory_kb = 32768
-- What luck does in a match: a keeper's critical catch rate and a special move's critical chance (options.toml [config.stat_effects]).

local Rules = require "lib/training_rules"
local Player = require "lib/training_player"

local info, warn = VRFW.logger("stat_effects")
local hex = VRFW.ids.hex_text
local unsigned = VRFW.ids.unsigned

-- the training script's committed luck delta of a saved player (Features/Training/Scripts/training.lua; another script VM, so it is
-- reached through VRFW.call_script)
local LUCK_DELTA = "VictoryRoadDeluxe.Training.LuckDelta"
-- the rival training's luck delta of a match actor (the rivals are trained in the training script's VM only)
local RIVAL_LUCK_DELTA = "VictoryRoadDeluxe.Training.RivalLuckDelta"
-- the game global the keeper's critical catch roll starts from (criticalCatchPercentage, i32 percent; Features/Training/Code/training.toml)
local CATCH_GLOBAL = "Shot.CriticalCatchPercent"

local SETTINGS = nil       -- the config values, read once (false when one is missing or out of range)
local LUCK = {}            -- character handle -> luck, this match
local LUCK_UNREAD = {}     -- actor handle -> true once his failed reading was logged, this match

-- the config values: the script name, the config key and the lowest value it takes (the luck cap of the critical
-- chance is [config.critical]'s, beside the chance's base, multiplier and overall cap)
local SETTING_KEYS = {
  { "catch_base", "stat_effects.critical_catch_base_percent", 1 },
  { "catch_per_luck", "stat_effects.critical_catch_per_luck", 0 },
  { "catch_cap", "stat_effects.critical_catch_cap_percent", 0 },
  { "crit_per_luck", "stat_effects.move_critical_per_luck", 0 },
  { "crit_luck_cap", "critical.luck_cap", 0 },
}

-- the config values, or nil when one is missing or out of range (logged once)
local function settings()
  if SETTINGS == nil then
    SETTINGS = {}
    for _, k in ipairs(SETTING_KEYS) do
      local name, key, lowest = k[1], k[2], k[3]
      local v = VRFW.config(key)
      if type(v) ~= "number" or v ~= v or v < lowest then
        warn(string.format("[config] %s = %s is missing or below %s: luck has no match effect", key, tostring(v), tostring(lowest)))
        SETTINGS = false
        break
      end
      SETTINGS[name] = v
    end
  end
  return SETTINGS or nil
end

-- the character handle match actor `handle` plays (0 when the actor or his match unit is not readable)
local function actor_character(handle)
  local actor = VRFW.players.of(handle, { chara = true })
  return actor and unsigned(actor.chara or 0) or 0
end

-- the untrained luck of a player: his card's own luck, else the average of his param block's base values
local function card_luck(p)
  local base = {}
  for i = 0, Rules.GAME_STATS - 1 do base[i] = Player.param_stat(p, i) or 0 end
  return Rules.card_luck(p.card, p.level, base)
end

-- the luck of match actor `handle`: his card's luck at his level, his saved owner's committed training and his rival training
local function luck_of(handle)
  handle = unsigned(handle or 0)
  if handle == 0 then return 0 end
  local chara = actor_character(handle)
  if LUCK[chara] then return LUCK[chara] end
  local p, why = nil, "no character on the actor's match unit"
  if chara ~= 0 then p, why = Player.read(chara) end
  if not p then
    if not LUCK_UNREAD[handle] then
      LUCK_UNREAD[handle] = true
      warn(string.format("luck of actor %s not read (character %s: %s): 0 used", hex(handle), hex(chara), tostring(why)))
    end
    return 0
  end
  local own = card_luck(p)
  local ok, owner = pcall(VRFW.character.owner, chara)
  local trained = 0
  if ok and owner then
    local called, delta = pcall(VRFW.call_script, LUCK_DELTA, owner)
    trained = called and tonumber(delta) or 0
    if not called then warn(string.format("trained luck of character %s not read (%s): 0 used", hex(owner), tostring(delta))) end
  end
  local got, rival_delta = pcall(VRFW.call_script, RIVAL_LUCK_DELTA, handle, p.card)
  local rival = got and tonumber(rival_delta) or 0
  if not got then warn(string.format("rival luck of actor %s not read (%s): 0 used", hex(handle), tostring(rival_delta))) end
  local value = math.max(0, own + trained + rival)
  LUCK[chara] = value
  info(string.format("luck of actor %s (character %s, card %s, level %d): card %d + training %d + rival training %d = %d",
    hex(handle), hex(chara), hex(p.card), p.level, own, trained, rival, value))
  return value
end

-- the critical catch rate in percent luck gives keeper `handle`, at most the configured cap
local function catch_percent(s, handle)
  return math.min(s.catch_cap, s.catch_base + luck_of(handle) * s.catch_per_luck)
end

-- Writes the base percent of the game's critical catch roll.
local function write_catch_base(s)
  -- The global holds the value itself, so its own address is written (VRFW.game.global would read it as a pointer).
  local at = VRFW.memory.global_addr(CATCH_GLOBAL)
  if not at then
    warn(CATCH_GLOBAL .. " is not resolved: the catch rate keeps the game's base")
    return
  end
  if not VRFW.memory.write("i32", at, math.floor(s.catch_base + 0.5)) then warn(CATCH_GLOBAL .. " not written") end
end

VRFW.on("match:start", function()
  LUCK, LUCK_UNREAD = {}, {}
  local s = settings()
  if s then write_catch_base(s) end
  return nil
end)

-- The keeper's catch rate multiplier: with no other multiplier his rate is the base plus his luck's share, at most the cap.
VRFW.on("match:catch_check", function(ev)
  local s = settings()
  local a = ev.actor
  if not s or not a or not a.handle then return nil end
  return { catch_mult = catch_percent(s, a.handle) / s.catch_base }
end)

-- The critical stage of a special move's execution (docs/framework/rules.md section 3.7): the player's luck adds chance
-- points (Features/CriticalArchetype/Scripts/critical.lua answers the base, the multiplier and the overall cap).
VRFW.on("match:crit_check", function(ev)
  local s = settings()
  local a = ev.actor
  if not s or not a or not a.handle then return nil end
  return { crit_chance = math.max(0, math.min(s.crit_luck_cap, luck_of(a.handle) * s.crit_per_luck)) }
end)

-- the own stats of every card, read here at load (kept between starts by VRFW.character.stats) so that the first catch or
-- critical check of a match does not build them inside a frame
Rules.warm()
