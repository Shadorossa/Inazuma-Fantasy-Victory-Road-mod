-- The player training commands (Features/Training/Code/training.toml): a working copy per player, committed to his record's trained points.

local Rules = require "lib/training_rules"
local Store = require "lib/training_store"
local Player = require "lib/training_player"
local RivalTraining = require "lib/rival_training"
RivalTraining.listen()

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.Training = VictoryRoadDeluxe.Training or {}
local Training = VictoryRoadDeluxe.Training

local info, warn, err = VRFW.logger("training")
local hex = VRFW.ids.hex_text
local unsigned = VRFW.ids.unsigned
local POSITION_KEY = VRFW.rivals.POSITION_KEY
local ANY_POSITION_ROW = "train_any_position"   -- options.toml cheat row: every position can be trained

-- the state the match stat formulas of Features/Training/Code/training.toml read
local STATE_KEY = "VictoryRoadDeluxe.training_active"

local RULES = nil         -- the config's rules; nil while the training is off
local SESSIONS = {}       -- "<handle>:<card>" -> { handle, card, committed, working, pos, committed_pos }
local LOADED = nil        -- { handle, player }: the last player a command read
local STORE = nil         -- { slot, file }: the training file of the active slot

local function integer(v) return VRFW.value.integer(v, nil) end

local function handle_arg(v) return unsigned(VRFW.value.number(v, 0)) end

local function stat_arg(v)
  local i = integer(v)
  if i and i >= 0 and i < Rules.COUNT then return i end
  return nil
end

local function list_text(d)
  local t = {}
  for i = 0, Rules.COUNT - 1 do t[#t + 1] = tostring(d[i]) end
  return "[" .. table.concat(t, ", ") .. "]"
end

-- the slot load's warm-up (the training file of the slot), a job of the frames after the load
local WARM_UP_JOB = "training.slot_warm_up"

-- a reader's warm-up: the rest of the slot load's warm-up runs now when it has not ended yet
local function warmed()
  if VRFW.job.running(WARM_UP_JOB) then VRFW.job.finish(WARM_UP_JOB) end
end

-- the training file of the active slot (read on first use and after a slot change)
local function read_store()
  local slot = VRFW.slots.active()
  if not STORE or STORE.slot ~= slot then
    local file, why = Store.load(slot)
    if not file then
      err(string.format("slot %d: %s unreadable (%s): luck deltas start at 0 until the next commit writes it", slot, Store.DOCUMENT, tostring(why)))
      file = Store.empty()
    end
    STORE = { slot = slot, file = file }
  end
  return STORE.file, STORE.slot
end

local function store()
  warmed()
  return read_store()
end

-- the main and sub position codes of a card (sub nil when he has none or it is his main), from the character index:
-- one card's row, never a walk of every card (a Lua walk of ~6000 cards is a whole call budget)
local SUB_POSITION_COLUMNS = { columns = { "sub_position" } }
local function positions(card)
  local c = VRFW.character.card(card, SUB_POSITION_COLUMNS)
  if type(c) ~= "table" then return nil, nil end
  local main = POSITION_KEY[c.position] and c.position or nil
  local sub = type(c.cols) == "table" and c.cols.sub_position or nil
  if not POSITION_KEY[sub] or sub == main then sub = nil end
  return main, sub
end

-- the positions a player may train under: his main and his sub; while the cheat row ANY_POSITION_ROW is on, every
-- position the config has pairs for (as CharacterReforged's unlock_all_positions). Read at each command: no restart.
-- A chosen position the list no longer holds (row turned off) reads as his main; the saved one stays until the next save.
local function allowed_positions(card)
  if RULES and (tonumber(VRFW.option(ANY_POSITION_ROW)) or 0) ~= 0 then return Rules.positions(RULES) end
  local main, sub = positions(card)
  return { main, sub }
end

local function index_of(list, pos)
  for i, p in ipairs(list) do
    if p == pos then return i end
  end
  return nil
end

-- the allowed position after `pos` and the one before it, or 0 for both when no other one is allowed
local function neighbour_positions(card, pos)
  local list = allowed_positions(card)
  local i = index_of(list, pos)
  if not i or #list < 2 then return 0, 0 end
  return list[i % #list + 1], list[(i - 2) % #list + 1]
end

-- everything a command needs about one player, or nil and the reason
local function load_player(handle)
  if handle == 0 then return nil, "no player" end
  local p, why = Player.read(handle)
  if not p then return nil, why end
  local main = positions(p.card)
  if not main or not Rules.has_position(RULES, main) then return nil, "no training pairs for the card's position" end
  local base, bonus = {}, {}
  for i = 0, Rules.GAME_STATS - 1 do
    local b, sum = Player.param_stat(p, i)
    if b == nil then return nil, "stats not readable" end
    base[i] = b
    bonus[i] = math.max(sum, 1) - b
  end
  base[Rules.LUCK] = Rules.card_luck(p.card, p.level, base)
  bonus[Rules.LUCK] = 0
  p.points = Player.trained_points(p)
  if not p.points then return nil, "trained points not readable" end
  p.ctx = Rules.context(RULES, main, base, bonus, Rules.free_points(RULES, p.card, p.level, main, base))
  return p
end

local function forget_player() LOADED = nil end

-- the player of `handle`, read again when `fresh` or another player was read last
local function loaded_player(handle, fresh)
  if not fresh and LOADED and LOADED.handle == handle then return LOADED.player end
  local p, why = load_player(handle)
  VRFW.time.mark_step("training: player load")
  LOADED = p and { handle = handle, player = p } or nil
  return p, why
end

-- the committed deltas of a player: his trained points and the luck the file keeps for them
local function committed_of(p)
  local c = {}
  for i = 0, Rules.GAME_STATS - 1 do c[i] = p.points[i + 1] end
  c[Rules.LUCK] = Store.luck(store(), p.handle, p.card, p.points)
  return c
end

local function session_key(handle, card) return hex(handle) .. ":" .. hex(card) end

-- the player and his training session (a new one when `fresh`, none yet, or his record changed under it)
local function session(handle, fresh)
  local p, why = loaded_player(handle, fresh)
  if not p then return nil, why end
  local key = session_key(handle, p.card)
  local s = SESSIONS[key]
  local stale = false
  if s then
    for i = 0, Rules.GAME_STATS - 1 do
      if s.committed[i] ~= p.points[i + 1] then stale = true end
    end
  end
  if fresh or stale or not s then
    if stale and not fresh then
      warn(string.format("%s (card %s): trained points changed under an open session (load or slot switch): working copy dropped", hex(handle), hex(p.card)))
    end
    local committed = committed_of(p)
    local pos = Store.position(store(), handle, p.card, p.points)
    if not index_of(allowed_positions(p.card), pos) then pos = (positions(p.card)) end
    s = { handle = handle, card = p.card, committed = committed, working = Rules.copy(committed), pos = pos, committed_pos = pos }
    SESSIONS[key] = s
  end
  Rules.at_position(p.ctx, RULES, s.pos)
  return p, s
end

--- CMND_VICTORYROADDELUXE_TRAINING_INFO(handle, fresh) -> true, free points, available, level, position, dirty, rule | false, reason.
function Training.Info(handle, fresh)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local p, s = session(handle, (integer(fresh) or 0) ~= 0)
  if not p then return false, s end
  local c = p.ctx
  local dirty = not Rules.equal(s.working, s.committed) or s.pos ~= s.committed_pos
  return true, c.total, Rules.available(c, s.working), p.level, c.pos, dirty, RULES.rule
end

--- CMND_VICTORYROADDELUXE_TRAINING_STAT(handle, stat) -> true, value, base, bonus, delta, committed, min, max, partner 1, partner 2 (-1 = none) | false, reason.
function Training.Stat(handle, stat)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local i = stat_arg(stat)
  if not i then return false, "bad stat" end
  local p, s = session(handle, false)
  VRFW.time.mark_step("training stat: player session")
  if not p then return false, s end
  local c = p.ctx
  local min, reach = Rules.range(c, s.working, i)
  local max = math.max(Rules.cap(c, s.working, i), reach)
  local partners = Rules.partners(c, i)
  return true, Rules.value(c, s.working, i), c.base[i], c.bonus[i], s.working[i], s.committed[i], min, max,
    partners[1] or -1, partners[2] or -1
end

--- CMND_VICTORYROADDELUXE_TRAINING_SET(handle, stat, target) -> reached target, stop word, delta reached, available, deltas 0..8 | false, reason.
function Training.Set(handle, stat, target)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local i, t = stat_arg(stat), integer(target)
  if not i or not t then return false, "bad arguments" end
  local p, s = session(handle, false)
  if not p then return false, s end
  local reached, stop = Rules.set(p.ctx, s.working, i, t)
  local d = s.working
  return stop == "none", stop, reached, Rules.available(p.ctx, d), d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8]
end

--- CMND_VICTORYROADDELUXE_TRAINING_COMMIT(handle) -> true | false, reason: the working copy goes to the record and the training file.
function Training.Commit(handle)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local p, s = session(handle, false)
  if not p then return false, s end
  local points = {}
  for i = 0, Rules.GAME_STATS - 1 do points[i + 1] = s.working[i] end
  if not Player.write_trained_points(p, points) then
    err(string.format("commit %s: the trained points were not written", hex(handle)))
    return false, "record not written"
  end
  local file, slot = store()
  local main = positions(p.card)
  if Store.record(file, handle, p.card, points, s.working[Rules.LUCK], s.pos ~= main and s.pos or nil) then
    local ok, where = Store.save(file, slot)
    if not ok then err(string.format("slot %d: %s not written: %s", slot, Store.DOCUMENT, tostring(where))) end
  end
  info(string.format("commit %s (card %s): %s -> %s, free points %d of %d, position %s", hex(handle), hex(p.card),
    list_text(s.committed), list_text(s.working), Rules.available(p.ctx, s.working), p.ctx.total, POSITION_KEY[s.pos]))
  s.committed = Rules.copy(s.working)
  s.committed_pos = s.pos
  forget_player()
  return true
end

--- CMND_VICTORYROADDELUXE_TRAINING_CANCEL(handle) -> true: drops the working copies of that player (0 = of every player).
function Training.Cancel(handle)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  forget_player()
  for k, s in pairs(SESSIONS) do
    if handle == 0 or s.handle == handle then SESSIONS[k] = nil end
  end
  return true
end

--- CMND_VICTORYROADDELUXE_TRAINING_RESET(handle) -> true, available | false, reason: the working copy goes back to no training.
function Training.Reset(handle)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local p, s = session(handle, false)
  if not p then return false, s end
  s.working = Rules.zeros()
  return true, Rules.available(p.ctx, s.working)
end

--- CMND_VICTORYROADDELUXE_TRAINING_POSITION(handle) -> true, chosen, main, sub (0 = none), trained, next, previous (0 = none) | false, reason.
function Training.Position(handle)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local p, s = session(handle, false)
  if not p then return false, s end
  local main, sub = positions(p.card)
  local zero = Rules.zeros()
  local trained = not Rules.equal(s.working, zero) or not Rules.equal(s.committed, zero)
  local following, previous = neighbour_positions(p.card, s.pos)
  return true, s.pos, main, sub or 0, trained, following, previous
end

--- CMND_VICTORYROADDELUXE_TRAINING_SET_POSITION(handle, position) -> true, available | false, reason: the working copy restarts at zero.
function Training.SetPosition(handle, pos)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local code = integer(pos)
  local p, s = session(handle, false)
  if not p then return false, s end
  if not index_of(allowed_positions(p.card), code) or not Rules.has_position(RULES, code) then return false, "position not allowed" end
  s.pos = code
  s.working = Rules.zeros()
  Rules.at_position(p.ctx, RULES, code)
  forget_player()
  info(string.format("position %s (card %s): %s, working training dropped", hex(handle), hex(p.card), POSITION_KEY[code]))
  return true, Rules.available(p.ctx, s.working)
end

-- a split text "d0,...,d8" as a delta table, or nil when it does not hold one whole number per stat
local function split_of(text)
  local d, i = {}, 0
  for word in tostring(text or ""):gmatch("[^,]+") do
    local v = integer(tonumber(word))
    if v == nil or i >= Rules.COUNT then return nil end
    d[i], i = v, i + 1
  end
  return i == Rules.COUNT and d or nil
end

local function split_text(d)
  local t = {}
  for i = 0, Rules.COUNT - 1 do t[#t + 1] = tostring(d[i]) end
  return table.concat(t, ",")
end

--- CMND_VICTORYROADDELUXE_TRAINING_POINTS(handle) -> true, committed split "d0,...,d8", chosen position (0 = his main) | false, reason.
function Training.Points(handle)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local p, s = session(handle, false)                -- an open session keeps its working copy
  if not p then return false, s end
  local main = positions(p.card)
  return true, split_text(s.committed), s.committed_pos ~= main and s.committed_pos or 0
end

--- CMND_VICTORYROADDELUXE_TRAINING_WRITE(handle, split "d0,...,d8", position | 0 = his main) -> true | false, reason: the split
--- goes to the record and the training file through the commit; a split the card cannot hold at its level now is refused.
function Training.Write(handle, text, pos)
  if not RULES then return false, "training off" end
  handle = handle_arg(handle)
  local d = split_of(text)
  if not d then return false, "bad split" end
  local p, s = session(handle, true)
  if not p then return false, s end
  local code = integer(pos) or 0
  if code == 0 then code = positions(p.card) end
  if not index_of(allowed_positions(p.card), code) or not Rules.has_position(RULES, code) then return false, "position not allowed" end
  Rules.at_position(p.ctx, RULES, code)
  local fits = Rules.available(p.ctx, d) >= 0
  for i = 0, Rules.COUNT - 1 do
    if d[i] < p.ctx.lo[i] or d[i] > p.ctx.hi[i] then fits = false end
  end
  if not fits then
    Rules.at_position(p.ctx, RULES, s.pos)
    warn(string.format("write %s (card %s): split %s does not fit the card now: kept %s", hex(handle), hex(p.card), split_text(d), list_text(s.committed)))
    return false, "split does not fit"
  end
  s.working, s.pos = d, code
  return Training.Commit(handle)
end

--- The luck delta match actor `handle` playing card `card` has from this match's rival training (0 for any other player).
--- Read by Features/Training/Scripts/stat_effects.lua through VRFW.call_script: the rivals are trained in this VM only.
function Training.RivalLuckDelta(handle, card)
  return RivalTraining.luck_delta(handle, card)
end

--- CMND_VICTORYROADDELUXE_TRAINING_LUCK_DELTA(handle) -> the committed luck delta of a saved player or a rival match player (0 = none).
function Training.LuckDelta(handle)
  if not RULES then return 0 end
  handle = handle_arg(handle)
  if handle == 0 then return 0 end
  local r = VRFW.character.record(handle)
  if type(r) ~= "table" or type(r.param) ~= "number" then return 0 end
  local rival = RivalTraining.view_luck(handle, r.param)
  if rival then return rival end
  local p = Player.read(handle)
  local points = p and Player.trained_points(p)
  if not points then return 0 end
  local ok, file = pcall(store)
  if not ok then return 0 end
  return Store.luck(file, handle, p.card, points)
end

--- The stats saved player `handle` shows ({ [0] kick … [8] luck }: base, bonuses, trained points and, while the training runs,
--- the trained luck), or nil and the reason when he can not be read. Read by the miximax stat transfer (the Spirit folders
--- (`<kind>/Spirit/`)) for the partner's stats. `split` (a training split "d0,...,d8", "" = untrained) stands for the
--- training of one of his builds instead of the one his record wears now (the partner set a miximax locks).
function Training.ShownStats(handle, split)
  handle = handle_arg(handle)
  if handle == 0 then return nil, "no player" end
  if not Player.ready() then return nil, "training player reader not ready" end
  local d = nil
  if type(split) == "string" then
    d = split == "" and Rules.zeros() or split_of(split)
    if not d then return nil, "bad training split " .. split end
  end
  local p, why = Player.read(handle)
  if not p then return nil, why end
  local base, shown = {}, {}
  for i = 0, Rules.GAME_STATS - 1 do
    local b, sum = Player.param_stat(p, i)
    if b == nil then return nil, "stat " .. i .. " not readable" end
    base[i], shown[i] = b, math.max(sum, 1)
  end
  shown[Rules.LUCK] = Rules.card_luck(p.card, p.level, base)
  if d then
    for i = 0, Rules.COUNT - 1 do shown[i] = shown[i] + d[i] end
    return shown
  end
  local points = Player.trained_points(p)
  if points then
    for i = 0, Rules.GAME_STATS - 1 do shown[i] = shown[i] + (points[i + 1] or 0) end
    if RULES then
      local ok, file = pcall(store)
      if ok then shown[Rules.LUCK] = shown[Rules.LUCK] + Store.luck(file, handle, p.card, points) end
    end
  end
  return shown
end

--- Whether the training runs (its config is valid and the game pieces it reads are there).
function Training.active()
  return RULES ~= nil
end

local function start()
  local rules, why = Rules.read_config()
  if not rules then
    err("the training is off: " .. why)
    return
  end
  if not Player.ready() then
    err("the training is off: Chara.HumanGetLevel or the CharaStatus profile fields are not there")
    return
  end
  if not Rules.publish_highest() then
    err("the training is off: " .. Rules.LIMITS_TABLE .. " not written")
    return
  end
  RULES = rules
  -- the own stats of every card, read here at load (kept between starts by VRFW.character.stats) so that no command
  -- builds them inside a frame
  Rules.warm()
  local ok, e = pcall(VRFW.state.set, STATE_KEY, 1)
  if not ok then err(STATE_KEY .. ": " .. tostring(e)) end
  info(string.format("commands active (rule %s, floor %d %% of the untrained base, max value %d); %s per slot; the match copies get the trained points (VictoryRoadDeluxe.TrainedPoints %s)",
    rules.rule, rules.floor_percent, rules.max_value, Store.DOCUMENT, VRFW.is_on("VictoryRoadDeluxe.TrainedPoints") and "on" or "OFF"))
end

VRFW.on("match:end", forget_player)
VRFW.on("game:reset", forget_player)

VRFW.on("save:slot_load", function()
  forget_player()
  SESSIONS = {}
  -- every load reads the training file of its slot again, a reload of the same slot too
  STORE = nil
  if not RULES then return nil end
  -- the slot's training file, read in the frames after the load instead of on the first training view; a command
  -- before the job ends runs its rest first (warmed)
  VRFW.job.start(WARM_UP_JOB, function()
    local ok, e = pcall(read_store)
    if not ok then warn("slot load: " .. Store.DOCUMENT .. ": " .. tostring(e)) end
  end)
  return nil
end)

start()
