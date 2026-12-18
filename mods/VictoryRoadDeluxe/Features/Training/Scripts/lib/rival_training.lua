--- Library: the rival players' training: the free points of each rival card spent on his position's stats for one match.

local Rules = require "lib/training_rules"
local Stats = VRFW.character.stats
local Rivals = VRFW.rivals
-- the rival rules are built (or read from the start cache) at load, so the training signal stays short
Rivals.prepare()

local info, warn = VRFW.logger("rival_training")
local unsigned = VRFW.ids.unsigned
local POSITION_KEY = Rivals.POSITION_KEY

local M = {}

local SETTINGS = nil   -- { spread, useful_floor, kept = { i, ... }, [position code] = { stats = { i, ... }, set = { [i] = true } }, useless = { [code] = set } }
local RULES = nil      -- the training rules of the config (nil: rivals are not trained)
local RIVAL_LUCK = {}  -- [card] = luck delta of the trained rivals, this match

-- the stat indices of a config list of stat names and their set, or nil and the first bad name
local function stat_list(names)
  local out, set = {}, {}
  for _, name in ipairs(type(names) == "table" and names or {}) do
    local i = Stats.INDEX[tostring(name):lower()]
    if i == nil or i == Rules.SPEED or set[i] then return nil, tostring(name) end
    out[#out + 1], set[i] = i, true
  end
  return out, set
end

-- the rival settings of the mod's options.toml [config.rival_training], or nil and the reason
local function read_settings()
  local spread = VRFW.config("rival_training.spread")
  if spread ~= "priority" and spread ~= "even" then
    return nil, string.format("spread = %s is not \"priority\" or \"even\"", tostring(spread))
  end
  local floor = VRFW.config("rival_training.useful_floor")
  if type(floor) ~= "number" or floor < 0 then return nil, "useful_floor is not a number of 0 or more" end
  local kept, bad = stat_list(VRFW.config("rival_training.kept"))
  if not kept then return nil, string.format("kept: stat %s unknown, speed or repeated", bad) end
  local s = { spread = spread, useful_floor = math.floor(floor), kept = kept, useless = {} }
  for code, key in pairs(POSITION_KEY) do
    local stats, set = stat_list(VRFW.config("rival_training." .. key))
    if not stats then return nil, string.format("%s: stat %s unknown, speed or repeated", key, set) end
    if #stats > 0 then s[code] = { stats = stats, set = set } end
    local useless_list, useless_set = stat_list(VRFW.config("rival_training.useless." .. key))
    if not useless_list then return nil, string.format("useless.%s: stat %s unknown, speed or repeated", key, useless_set) end
    s.useless[code] = useless_set
  end
  return s
end

-- the settings and rules, read once; nil when the training or the rival settings are off
local function settings()
  if SETTINGS == nil then
    local why
    RULES, why = Rules.read_config()
    if RULES and not Rules.publish_highest() then RULES, why = nil, Rules.LIMITS_TABLE .. " not written" end
    if RULES then SETTINGS, why = read_settings() end
    if not SETTINGS then
      warn("rival players are not trained: " .. tostring(why))
      SETTINGS = false
    end
  end
  return SETTINGS or nil, RULES
end

-- the card's untrained values at `level` [0..8] (speed 0)
local function base_of(card, level)
  local base = {}
  for i = 0, Rules.COUNT - 1 do
    base[i] = (i == Rules.SPEED) and 0 or (Stats.at(card, i, level) or 0)
  end
  return base
end

-- the deltas of a rival card trained for position `pos` with stat priorities `wanted`, or nil and the reason
local function train(card, pos, level, wanted, known)
  local s, rules = settings()
  if not s then return nil, "the rival settings are off" end
  if not Stats.has(card) then return nil, "no own stats" end
  if not Rules.has_position(rules, pos) then return nil, "no training pairs for the position" end
  if not wanted then return nil, "no stats for the position" end
  local base, bonus = known or base_of(card, level), Rules.zeros()
  local c = Rules.context({ rule = "trade", floor_percent = rules.floor_percent, max_value = rules.max_value, pairs = rules.pairs },
    pos, base, bonus, Rules.free_points(rules, card, level, base))
  local d = Rules.zeros()
  if s.useful_floor > 0 then
    local useless = s.useless[pos] or {}
    for i = 0, Rules.COUNT - 1 do
      if i ~= Rules.SPEED and not wanted.set[i] and not useless[i] then
        c.lo[i] = math.max(c.lo[i], math.min(s.useful_floor - base[i], 0))
      end
    end
  end
  for _, i in ipairs(s.kept) do c.lo[i] = 0 end
  if wanted.spread == "even" then
    local n = #wanted.stats
    local share, rest = math.floor(c.total / n), c.total % n
    for k, i in ipairs(wanted.stats) do
      local want = share + ((k <= rest) and 1 or 0)
      Rules.set(c, d, i, d[i] + math.min(want, c.hi[i] - d[i]))
    end
  end
  for _, i in ipairs(wanted.stats) do
    local free = Rules.available(c, d)
    if free > 0 then Rules.set(c, d, i, d[i] + math.min(free, c.hi[i] - d[i])) end
  end
  for _, i in ipairs(wanted.stats) do
    local drains = false
    for _, partner in ipairs(Rules.partners(c, i)) do
      if not wanted.set[partner] then drains = true end
    end
    if drains and Rules.available(c, d) <= 0 then Rules.set(c, d, i, c.hi[i]) end
  end
  return d, nil, base, c.lo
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

-- the training a rival's team member row asks for (stat indices, first to last; speed and repeats left out), or nil
local function own_wish(list)
  local stats, set = {}, {}
  for _, i in ipairs(list or {}) do
    if i ~= Rules.SPEED and not set[i] then
      stats[#stats + 1], set[i] = i, true
    end
  end
  return #stats > 0 and { stats = stats, set = set, spread = "priority" } or nil
end

-- trains the rivals that VRFW's rival players rule set up for a match whose difficulty has the key Trained and answers
-- with its signal: each one's stats are his archetype's, else the rule's training_stats, else the settings' own list
-- of his position ([config.rival_training])
local function train_rival_players()
  RIVAL_LUCK = {}
  local set_up = VRFW.rival_players.applied()
  if not set_up then return end
  local game, diff, mode = set_up.game, set_up.difficulty, set_up.play_mode
  local rp = (game and diff) and Rivals.rule(game, diff, mode, "rival") or nil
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
      rows[#rows + 1] = { card = card, pos = POSITION_KEY[place] and place or own, own = own, base = values, wish = rival.training }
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
    -- his team member row's own list (member key `training`) first, then his archetype's, the rule's, the settings'
    local wanted = own_wish(row.wish) or (st and { stats = st.list, set = st.set, spread = "priority" })
      or (s[pos] and { stats = s[pos].stats, set = s[pos].set, spread = s.spread }) or nil
    if wanted and #wanted.stats > 0 then
      local d, why, base, lowest = train(card, pos, level, wanted, known[card])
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
        lines[#lines + 1] = (pick and (pick.name .. " ") or "") .. describe(card, pos, level, base, d, row.own)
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
