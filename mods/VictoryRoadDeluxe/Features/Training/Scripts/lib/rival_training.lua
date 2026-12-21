--- Library: the rival players' training for one match: a split by hand, else the CPU's spread of each rival's free points on his position's stats.

local Rules = require "lib/training_rules"
local Stats = VRFW.character.stats
local Rivals = VRFW.rivals
-- the rival rules are built (or read from the start cache) at load, so the training signal stays short
Rivals.prepare()

local info, warn = VRFW.logger("rival_training")
local unsigned = VRFW.ids.unsigned
local POSITION_KEY = Rivals.POSITION_KEY

local M = {}

local CPU = nil        -- how the CPU trains the rivals ([config.rival_training], VRFW.training cpu), false when off
local RULES = nil      -- the training rules of the config (nil: rivals are not trained)
local RIVAL_LUCK = {}  -- [card] = luck delta of the trained rivals, this match

-- the CPU's settings and the rules, read once; nil when the training or the rival settings are off
local function settings()
  if CPU == nil then
    local why
    RULES, why = Rules.read_config()
    if RULES and not Rules.publish_highest() then RULES, why = nil, Rules.LIMITS_TABLE .. " not written" end
    if RULES then CPU, why = VRFW.training.cpu(VRFW.config("rival_training") or {}) end
    if not CPU then
      warn("rival players are not trained: " .. tostring(why))
      CPU = false
    end
  end
  return CPU or nil, RULES
end

-- the card's untrained values at `level` [0..8] (speed 0)
local function base_of(card, level)
  local base = {}
  for i = 0, Rules.COUNT - 1 do
    base[i] = (i == Rules.SPEED) and 0 or (Stats.at(card, i, level) or 0)
  end
  return base
end

-- the deltas of a rival card of position code `pos` at `level`, or nil and the reason: his split by hand `split`
-- (the player's rule of [config.training], scaled from the level it was trained at and fitted), else the CPU's spread of his
-- free points on `wanted` = { stats = { i, ... }, spread } (always the "trade" rule, the kept stats never drained)
local function train(card, pos, level, split, wanted, known)
  local cpu, rules = settings()
  if not cpu then return nil, "the rival settings are off" end
  local own = Stats.card(card)
  if not own then return nil, "no own stats" end
  local key = POSITION_KEY[pos]
  if not Rules.has_position(rules, pos) then return nil, "no training pairs for the position" end
  local base = known or base_of(card, level)
  local total = Rules.free_points(rules, card, level, base)
  if split then
    local d, lowest, fitted = rules.native:by_hand(key, base, total, split, own.growth, level, split.level)
    return d, nil, base, lowest, fitted
  end
  if not wanted then return nil, "no stats for the position" end
  local d, lowest = rules.native:cpu(cpu, key, base, total, wanted.stats, wanted.spread)
  return d, nil, base, lowest
end

local function describe(card, pos, level, base, d, card_pos)
  local parts = {}
  for i = 0, Rules.COUNT - 1 do
    if d[i] ~= 0 then
      parts[#parts + 1] = string.format("%s %d->%d (%+d)", Rivals.STAT_NAME[i], base[i], base[i] + d[i], d[i])
    end
  end
  local plays = POSITION_KEY[pos] .. ((card_pos and card_pos ~= pos) and (" (card " .. POSITION_KEY[card_pos] .. ")") or "")
  return string.format("%s %s Lv %d: %s", VRFW.ids.hex_text(card), plays, level, table.concat(parts, ", "))
end

-- trains the rivals that VRFW's rival players rule set up and answers with its signal: a rival with a split by hand
-- (team member key `training`) gets it; on a match whose difficulty has the key Trained every other rival gets the
-- CPU's spread on his archetype's stats, else the rule's training_stats, else the settings' list of his position
-- ([config.rival_training])
local function train_rival_players()
  RIVAL_LUCK = {}
  local set_up = VRFW.rival_players.applied()
  if not set_up then return end
  local game, diff, mode = set_up.game, set_up.difficulty, set_up.play_mode
  -- the rule the rival team takes its passives from; a team that takes none is trained as the match's rule says
  local rp = (game and diff) and (Rivals.rule(game, diff, mode, "rival", set_up.team) or Rivals.rule(game, diff, mode, "rival")) or nil
  local by = rp and string.format("rule %s/%s", rp.source, rp.name) or string.format("difficulty %s", tostring(diff))
  local level = set_up.level
  local s = settings()
  if not s then
    warn(string.format("rival training (%s): nothing trained, the rival settings are off", by))
    return
  end
  if not level then
    warn(string.format("rival training (%s): nothing trained, the match names no level", by))
    return
  end
  -- (the steps name where a slow training went in the start_request line of rival_players.lua; log only)
  VRFW.time.mark_step("training: rule")
  local rows, known = {}, {}
  for _, rival in ipairs(set_up.cards) do
    local card = rival.card
    local c = VRFW.character.card(card)
    local own = type(c) == "table" and POSITION_KEY[c.position] and c.position or nil
    if own then
      local values = Stats.has(card) and base_of(card, level) or nil
      known[card] = values
      local place = rival.place
      local split = rival.split
      local plays = POSITION_KEY[place] and place or own
      rows[#rows + 1] = { card = card, pos = (split and split.position) or plays, own = own, base = values, split = split }
    end
  end
  VRFW.time.mark_step("training: cards and base stats")
  local picks = rp and Rivals.choose(rp, rows) or {}
  VRFW.time.mark_step("training: archetypes")
  local lines = {}
  for _, row in ipairs(rows) do
    local card, pos = row.card, row.pos
    local pick = picks[card]
    if pick then VRFW.rival_players.set_training(card, pick.index) end
    local st = (pick and pick.stats[pos]) or (rp and rp.training.stats[pos])
    -- the archetype's stats, the rule's, the settings' of his position
    local wanted = (st and { stats = st.list, spread = "priority" })
      or { stats = s:stats(POSITION_KEY[pos]), spread = s:spread() }
    if row.split or (set_up.cpu and #wanted.stats > 0) then
      local d, why, base, lowest, fitted = train(card, pos, level, row.split, wanted, known[card])
      if d then
        local floors, points = {}, {}
        for i = 0, Rules.GAME_STATS - 1 do
          if d[i] < 0 and d[i] <= lowest[i] then
            floors[i] = base[i] + d[i]
          elseif d[i] ~= 0 then
            points[i] = d[i]
          end
        end
        VRFW.rival_players.set_training(card, nil, floors, points)
        if d[Rules.LUCK] ~= 0 then RIVAL_LUCK[card] = d[Rules.LUCK] end
        local how = row.split and ("by hand" .. (fitted and ", fitted" or "") .. ": ") or ""
        lines[#lines + 1] = how .. (pick and (pick.name .. " ") or "") .. describe(card, pos, level, base, d, row.own)
      else
        lines[#lines + 1] = string.format("%s %s not trained (%s)", VRFW.ids.hex_text(card), POSITION_KEY[pos], why)
      end
    end
  end
  VRFW.time.mark_step("training: points spent")
  info(string.format("rival training (%s): %d rival player(s) trained for this match", by, #lines))
  table.sort(lines)
  for _, l in ipairs(lines) do info("rival training: " .. l) end
  VRFW.rival_players.trained()
end

-- the luck delta of a rival card this match, or nil
local function rival_luck(card)
  if VRFW.rival_players.applied() == nil then return nil end
  return RIVAL_LUCK[unsigned(card or 0)]
end

--- The luck delta of match actor `handle` playing card `card` when he is a trained rival (0 for any other player).
function M.luck_delta(handle, card)
  local delta = rival_luck(card)
  if not delta then return 0 end
  local ok, a = pcall(VRFW.actor, handle)
  if ok and a and a.side == "rival" then return delta end
  return 0
end

--- The luck delta of character `handle` (card `card`) when nobody owns him and he is a trained rival, else nil.
function M.view_luck(handle, card)
  local delta = rival_luck(card)
  if not delta then return nil end
  local ok, owner = pcall(VRFW.character.owner, handle)
  if ok and owner == nil then return delta end
  return nil
end

--- Trains the rivals of every match in this script's VM: call it at load from the one script that owns the training
--- (Features/Training/Scripts/training.lua). Another script reads a rival's luck through that script (Training.RivalLuckDelta), so
--- the training runs once per match, not once per VM that loads this library.
function M.listen()
  VRFW.on("script:signal:VRFW.rival_players.training", function()
    local ok, e = pcall(train_rival_players)
    if not ok then warn("rival training: " .. tostring(e)) end
  end)

  VRFW.on("match:end", function()
    RIVAL_LUCK = {}
  end)

  VRFW.on("game:reset", function()
    RIVAL_LUCK = {}
  end)
end

return M
