-- vrfw: memory_kb = 32768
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
local STORE = nil         -- { slot, file, unreadable }: the training file of the active slot; unreadable = why its read
                          -- failed (file is then empty and is never written over the slot's file)

-- The walk that brings the save's trained players to the capacity the rules in force give them, once per applied save.
local FIT_JOB = "fit trained players"
local FIT_STARTED = false  -- the walk of the save in memory started (the game's apply or the boot's slot load)
-- The print of the capacity rules in force (Rules.rules_print, made at script load); a slot whose training file holds
-- the same print was fitted to these rules already and is not walked. Nil: not made, every load walks.
local PRINT = nil
local PENDING_PRINT = nil  -- { slot, print }: the walk changed players; the print is written with the game's next save

-- a reader of trained points runs the rest of the load's walk first, so no command sees a player above his capacity
local function fit_now()
  if VRFW.job.running(FIT_JOB) then VRFW.job.finish(FIT_JOB) end
end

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

-- the training file of the active slot, read by its first reader after a slot load or change (the training screen,
-- the player page's luck, a match's luck, a miximax's stat transfer): its text is decoded, each player read on his use.
-- A failed read leaves an empty file in memory (luck deltas read 0) and blocks every write of the slot's training file
-- until a slot load reads it well: the file on disk is never replaced by the empty one.
local function store()
  local slot = VRFW.slots.active()
  if not STORE or STORE.slot ~= slot then
    local file, why = Store.load(slot)
    local unreadable = nil
    if not file then
      unreadable = tostring(why)
      err(string.format("slot %d: %s unreadable (%s): luck deltas read 0 and the file is not written until a load reads it",
        slot, Store.DOCUMENT, unreadable))
      file = Store.empty()
    end
    STORE = { slot = slot, file = file, unreadable = unreadable }
  end
  return STORE.file, STORE.slot
end

-- the main and sub position codes of a card (sub nil when he has none or it is his main), from the character index:
-- one card's row, never a walk of every card (a Lua walk of the whole store is more than a call budget)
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
  -- the rules read the stats without the equipment (owner 2026-12-10); its points are kept apart for the menus only
  local base, bonus, equipment = {}, {}, {}
  for i = 0, Rules.GAME_STATS - 1 do
    local b, sum, own = Player.param_stat(p, i)
    if b == nil then return nil, "stats not readable" end
    base[i] = b
    bonus[i] = math.max(own, 1) - b
    equipment[i] = math.max(sum, 1) - math.max(own, 1)
  end
  base[Rules.LUCK] = Rules.card_luck(p.card, p.level, base)
  bonus[Rules.LUCK], equipment[Rules.LUCK] = 0, 0
  p.points = Player.trained_points(p)
  if not p.points then return nil, "trained points not readable" end
  p.ctx = Rules.context(RULES, main, base, bonus, Rules.free_points(RULES, p.card, p.level, base), equipment)
  return p
end

local function forget_player() LOADED = nil end

-- the player of `handle`, read again when `fresh` or another player was read last
local function loaded_player(handle, fresh)
  fit_now()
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

-- whether a record's trained points may hold training (unreadable counts: the player is read again in full)
local function maybe_trained(points)
  if type(points) ~= "table" then return true end
  for i = 1, Rules.GAME_STATS do
    if (points[i] or 0) ~= 0 then return true end
  end
  return false
end

-- Brings player `handle` to his capacity now: his record and the file's luck entry rewritten when his committed
-- training passes it. Answers nil when he is within it, else the log text of the change and the points freed;
-- false and the reason when he could not be read or written.
local function fit_player(file, handle)
  local p, why = load_player(handle)
  if not p then return false, why end
  local committed = committed_of(p)
  local fitted, moved = Rules.fit(p.ctx, committed)
  if not moved then return nil end
  local points = {}
  for i = 0, Rules.GAME_STATS - 1 do points[i + 1] = fitted[i] end
  local pos = Store.position(file, handle, p.card, p.points)
  local text = string.format("%s (card %s, level %d) %s -> %s", hex(handle), hex(p.card), p.level, list_text(committed), list_text(fitted))
  if not Player.write_trained_points(p, points) then return false, text .. ": the record was not written" end
  Store.record(file, handle, p.card, points, fitted[Rules.LUCK], pos)
  return text, Rules.spent(committed) - Rules.spent(fitted)
end

-- writes training file `file` of slot `slot`: true, or false with an error line when it is not written (its read
-- failed: the file on disk is kept, or the write failed)
local function save_store(file, slot)
  if STORE and STORE.slot == slot and STORE.unreadable then
    err(string.format("slot %d: %s not written: its read failed (%s), the file on disk is kept", slot, Store.DOCUMENT,
      STORE.unreadable))
    return false
  end
  local saved, where = Store.save(file, slot)
  if not saved then err(string.format("slot %d: %s not written: %s", slot, Store.DOCUMENT, tostring(where))) end
  return saved == true
end

-- The load's walk, only when the rules changed since the slot's last fit (the print in its training file): every
-- saved player who holds training (trained points in his record or an entry in the slot's training file) is brought
-- to the capacity the rules in force give him (Rules.fit); one summary line per load. Not a save migration: a
-- migration runs once per save version with data steps on files, while this runs whenever the rules' print changes (a
-- mod or option change, no version bump), and each capacity comes from the rules in force and the player's record in
-- game memory, written back through Player.write_trained_points.
local function fit_saved_players()
  if not RULES then return end
  local slot = VRFW.slots.active()
  local ok_locked, locked = pcall(VRFW.slots.locked)
  if ok_locked and locked == slot then return end
  local rules_now = PRINT
  local file, file_slot = store()
  if rules_now and file.rules == rules_now then
    info(string.format("load fit: slot %d: fitted to these rules already (print %s): nothing to do", slot, rules_now))
    return
  end
  local ok, cols = pcall(VRFW.character.saved_columns, { "handle", "addr" })
  if not ok or type(cols) ~= "table" or type(cols.handle) ~= "table" then
    warn(string.format("load fit: slot %d: the saved players were not read (%s)", slot, tostring(cols)))
    return
  end
  local in_file = Store.handles(file)
  local checked, freed, changed, failed = 0, 0, {}, {}
  for k, raw in ipairs(cols.handle) do
    local handle = unsigned(raw)
    if in_file[handle] or maybe_trained(Player.trained_points_at(cols.addr[k])) then
      checked = checked + 1
      local text, points = fit_player(file, handle)
      if text == false then
        failed[#failed + 1] = hex(handle) .. " " .. tostring(points)
      elseif text then
        changed[#changed + 1] = text
        freed = freed + points
      end
    end
    VRFW.job.step()
  end
  -- the print says «fitted» only once the save holds the fitted players: at once when none changed, else with the
  -- game's next save of the slot (a game closed unsaved keeps the old points, and the next load fits them again);
  -- a player not read leaves it unset, so the next load tries him again
  local done = #failed == 0 and rules_now or nil
  if #changed > 0 then
    forget_player()
    SESSIONS = {}
    PENDING_PRINT = done and { slot = file_slot, print = done } or nil
    save_store(file, file_slot)
  elseif done and file.rules ~= done then
    file.rules = done
    save_store(file, file_slot)
  end
  local line = string.format("load fit: slot %d: rules changed (print %s): %d trained player(s) checked, %d brought to their capacity (%d point(s) back to their Freedom)",
    slot, tostring(rules_now), checked, #changed, freed)
  if #changed > 0 then line = line .. ": " .. table.concat(changed, "; ") end
  info(line)
  if #failed > 0 then warn(string.format("load fit: slot %d: %d trained player(s) not checked: %s", slot, #failed, table.concat(failed, "; "))) end
end

-- starts the walk of the save the game holds now (a walk of the save before it is dropped)
local function start_fit()
  FIT_STARTED = true
  VRFW.job.start(FIT_JOB, fit_saved_players)
end

-- drops the walk: the game's save in memory is about to change or is gone
local function stop_fit()
  FIT_STARTED = false
  PENDING_PRINT = nil
  VRFW.job.cancel(FIT_JOB)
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
  return true, Rules.shown(c, s.working, i), c.base[i], c.bonus[i] + c.equipment[i], s.working[i], s.committed[i], min, max,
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
    save_store(file, slot)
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
--- goes to the record and the training file through the commit; a split the card cannot hold now is fitted to him (training_rules.fit).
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
  -- a split saved under older rules is brought to what the card holds now, as at a load (owner 2026-12-10)
  local fitted, moved = Rules.fit(p.ctx, d)
  if moved then
    info(string.format("write %s (card %s, level %d): split %s is above what the card holds now: %s worn", hex(handle), hex(p.card),
      p.level, split_text(d), split_text(fitted)))
  end
  s.working, s.pos = fitted, code
  return Training.Commit(handle)
end

--- The luck delta match actor `handle` playing card `card` has from this match's rival training (0 for any other player).
--- Read by Features/Training/Scripts/stat_effects.lua through VRFW.call_script: the rivals are trained in this VM only.
function Training.RivalLuckDelta(handle, card)
  return RivalTraining.luck_delta(handle, card)
end

--- CMND_VICTORYROADDELUXE_TRAINING_LUCK_DELTA(handle) -> the committed luck delta of a saved player (a match copy: its saved owner's) or a rival match player (0 = none).
function Training.LuckDelta(handle)
  if not RULES then return 0 end
  handle = handle_arg(handle)
  if handle == 0 then return 0 end
  fit_now()
  local r = VRFW.character.record(handle)
  if type(r) ~= "table" or type(r.param) ~= "number" then return 0 end
  local rival = RivalTraining.view_luck(handle, r.param)
  if rival then return rival end
  handle = VRFW.card_moves.book.saved_handle(handle)
  local p = Player.read(handle)
  local points = p and Player.trained_points(p)
  if not points then return 0 end
  local ok, file = pcall(store)
  if not ok then return 0 end
  return Store.luck(file, handle, p.card, points)
end

--- The own stats of saved player `handle`, without his equipment's points ({ [0] kick … [8] luck }: base, own bonuses,
--- trained points and, while the training runs, the trained luck), or nil and the reason when he can not be read. Read by
--- the miximax stat transfer for the partner's stats (his equipment gives a miximax nothing, owner 2026-12-30) and,
--- exported, by the equipment list for the items his stats cannot pay (Features/Equipment/Menus/equip_stat_floor.toml). `split` (a training split "d0,...,d8", "" = untrained) stands for the
--- training of one of his builds instead of the one his record wears now (the partner set a miximax locks).
function Training.OwnStats(handle, split)
  handle = handle_arg(handle)
  if handle == 0 then return nil, "no player" end
  if not Player.ready() then return nil, "training player reader not ready" end
  local d = nil
  if type(split) == "string" then
    d = split == "" and Rules.zeros() or split_of(split)
    if not d then return nil, "bad training split " .. split end
  end
  fit_now()
  local p, why = Player.read(handle)
  if not p then return nil, why end
  local base, shown = {}, {}
  for i = 0, Rules.GAME_STATS - 1 do
    local b, _, own = Player.param_stat(p, i)
    if b == nil then return nil, "stat " .. i .. " not readable" end
    base[i], shown[i] = b, math.max(own, 1)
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
  local print_made, why_not = Rules.rules_print(rules)
  if print_made then PRINT = print_made else err("the capacity rules print was not made (every load checks the trained players): " .. tostring(why_not)) end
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

VRFW.on("match:start_request", function()
  fit_now()
  return nil
end)

VRFW.on("game:reset", stop_fit)
-- the game saves the slot the walk fitted: its training file takes the print of the rules the players now fit
VRFW.on("save:before", function()
  local pending = PENDING_PRINT
  if not pending or VRFW.slots.active() ~= pending.slot then return nil end
  PENDING_PRINT = nil
  local file, slot = store()
  if slot ~= pending.slot then return nil end
  file.rules = pending.print
  save_store(file, slot)
  return nil
end)
-- a framework restore replaced the game in memory: the records the walk listed may be gone
VRFW.on("save:in_memory", function(ev)
  local running = VRFW.job.running(FIT_JOB)
  stop_fit()
  if running and ev and (tonumber(ev.slot) or 0) ~= 0 then start_fit() end
  return nil
end)
-- the game is about to apply a save, then has applied it: its trained players are fitted to the rules in force
VRFW.on("save:loaded", function()
  stop_fit()
  return nil
end)
VRFW.on("save:loaded:post", function()
  start_fit()
  return nil
end)

VRFW.on("save:slot_load", function(ev)
  forget_player()
  SESSIONS = {}
  -- every load reads the training file of its slot again, a reload of the same slot too
  STORE = nil
  -- a switch fires before the game reads the slot (its apply starts the walk); the boot's load was applied before
  -- the scripts ran, so its slot load starts the walk (a later load's apply already started it)
  if ev and ev.after_load == true then
    if not FIT_STARTED then start_fit() end
  else
    stop_fit()
  end
  return nil
end)

start()
