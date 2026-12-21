-- The grades the game reads follow the store: every skill_list the game builds, every saved list it rebuilds and every
-- move a match installs takes the stored grade, never the rank the game counts from board copies (owner 2026-11-16:
-- retail levels are ignored; a move with no entry is at +0). A player's moves first take the grades his card starts them
-- at (Store.take_starting), when his list is built, rebuilt or loaded: on signing, on learning and on a save's load.

local S = require("hissatsu_levels/settings")
local Grades = require("hissatsu_levels/grades")
local Store = require("hissatsu_levels/store")
local GradeTable = require("hissatsu_levels/grade_table")
local Records = require("hissatsu_levels/records")
local Recast = require("hissatsu_levels/recast")
local Rules = require("hissatsu_levels/rules")

local info = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

local M = {}

local GRADE_MAX_WORD = "max"
-- the slot argument of a match install is one byte
local BYTE_MASK = 0xFF

local match_epoch, last_install = 1, 0
local rival_logged, rival_listed = 0, {}
-- the chosen powers of the rivals of the match `epoch`: [chara] = { [move] = power }
local rival_powers = {}
local request_rule = nil
local install_logged = 0

--- The grade a match move level rule gives, nil when the rule names none.
function M.grade_of_rule(rule)
  if type(rule) ~= "table" then return nil end
  local g = rule.grade == GRADE_MAX_WORD and S.rank_max or tonumber(rule.grade)
  if not g then return nil end
  return Grades.clamp(g)
end

--- The grade move `move` of rival card `card` takes under match move level rule `rule`: the grade his team gives him for
--- it (`cards`), else the rule's own grade; nil when the rule names none.
function M.move_grade(rule, card, move)
  if type(rule) ~= "table" then return nil end
  local own = type(rule.cards) == "table" and card and rule.cards[card] and rule.cards[card][u32(move)]
  if own then return Grades.clamp(own) end
  return M.grade_of_rule(rule)
end

--- The match move level rule of the opponents' moves in the running match, nil when none holds.
function M.rival_rule()
  local ok, rule = pcall(VRFW.match.move_level.running, "rival")
  if not ok or type(rule) ~= "table" then return nil end
  if rival_logged ~= match_epoch then
    rival_logged = match_epoch
    info(string.format("match move level: rival moves at %s for this match, %s (rule of %s)",
      rule.grade and ("+" .. tostring(M.grade_of_rule(rule))) or "the game's grade",
      rule.cards and "their team's own grades first" or "no own grades", tostring(rule.source)))
  end
  return rule
end

-- the card (chara_param id) of character `hdl`, nil when his record is not readable
local function card_of(hdl)
  local ok, r = pcall(VRFW.character.record, hdl)
  return ok and type(r) == "table" and r.param and u32(r.param) or nil
end

--- The technique power rival `hdl` plays move `move` at: the one his team gives him for it (a team file carries the one
--- its player chose, powers.lua), else the one the match rule gives every move, only while the match rule has that move at
--- the last grade; nil when none. Read once per rival and match.
function M.rival_power(hdl, move)
  if rival_powers.epoch ~= match_epoch then rival_powers = { epoch = match_epoch } end
  local mine = rival_powers[hdl]
  if not mine then
    local rule, card = M.rival_rule(), card_of(hdl)
    mine = { rule = rule, card = card, own = {}, played = {} }
    for s, n in pairs(rule and rule.powers and rule.powers[card or 0] or {}) do mine.own[u32(s)] = n end
    rival_powers[hdl] = mine
  end
  local power = mine.played[move]
  if power == nil then
    power = mine.rule and (mine.own[move] or (Records.levelable(move) and mine.rule.power)) or false
    if power and M.move_grade(mine.rule, mine.card, move) ~= S.rank_max then power = false end
    mine.played[move] = power
  end
  return power or nil
end

-- the rule a non-saved character's list shows: the rival rule in a match, the requested match's rule before it
local function rival_list_rule(hdl)
  if Records.saved_owner(hdl) then return nil end
  local ok, in_match = pcall(VRFW.in_match)
  if not ok or not in_match then return request_rule end
  return M.rival_rule()
end

--- The saved skill_list of character `hdl` (record at `addr` when known) takes the stored grades; answers the change texts.
function M.sync_saved(hdl, addr)
  local st = Store.current()
  if not st or not hdl or not Records.is_chara(hdl) then return {} end
  if not addr then
    local r = Records.record(hdl)
    addr = r and r.addr
  end
  if not Records.is_address(addr) then return {} end
  if Records.record_head(addr) ~= hdl then return {} end
  local rival = rival_list_rule(hdl)
  local own = Records.saved_owner(hdl)
  -- a list of nobody with no rival rule keeps the game's grades
  if not own and not rival then return {} end
  local card = card_of(own or hdl)
  local entries = Records.list_entries(addr)
  if own and card then Store.take_starting(st, own, card, entries) end
  local grades = own and Store.grades_of(st, own) or nil
  local changes = {}
  for _, e in ipairs(entries) do
    if Records.has_grades(e.skill) then
      local want = rival and M.move_grade(rival, card, e.skill) or nil
      if want == nil and grades then
        want = grades[e.skill] or 0
      end
      -- a rival move no rule grades keeps the game's grade
      if want ~= nil then
        want = Records.grade_for(e.skill, want)
        if want ~= e.rank and Records.write_entry_rank(e.at, want) then
          changes[#changes + 1] = string.format("(%s, %d, %d)", hex(e.skill), e.rank, want)
        end
      end
    end
  end
  return changes
end

--- The game builds a character's skill_list from his board: every entry takes the stored grade.
function M.on_build(ev)
  local st = Store.current()
  local rec = Records.object_record(ev.args[1] or 0)
  local view = ev.args[2] or 0
  if not st or not rec or not Records.is_address(view) then return end
  local hdl, card = Records.record_head(rec)
  if not Records.is_chara(hdl) then return end
  local own = Records.saved_owner(hdl)
  if not own then return end
  -- the native answer (hissatsu_levels.toml) takes the next builds once the slot's cards are read
  GradeTable.ensure(st)
  -- every entry takes the stored grade, +0 when the store holds none (the game's own rank from board copies is never
  -- kept): the player's grades read once, a byte written only where it differs
  local entries = Records.view_entries(view, Records.list_slots())
  Store.take_starting(st, own, card, entries)
  local grades = Store.grades_of(st, own)
  for _, e in ipairs(entries) do
    if e.flag == 0 and Records.has_grades(e.skill) then
      local g = Records.grade_for(e.skill, grades[e.skill] or 0)
      if g ~= e.rank then Records.write_entry_rank(e.at, g) end
    end
  end
end

-- the store whose players' lists were all synced since it was read, nil when none. It outlives a game reset: a return to
-- the menus keeps the store and the table, a slot load reads a new store
local complete = nil

-- Whether every list the game just rebuilt or a hold just wrote must be read. Not once all of them follow the store and
-- the list builds take their grades from the native table (grade_table.lua): a player with no stored move is at +0
-- there already (until 2026-12-15 each return to the menus read all 3564 again, 0 changed). Asked before the store:
-- Store.current() fills the table of a slot that comes back.
local function every_list()
  local ready = GradeTable.ready(VRFW.slots.active())
  local st = Store.current()
  return not (ready and st ~= nil and st == complete)
end

-- whether the list of character `hdl` with card `card` may differ from a list at +0: he has stored moves or his card
-- starts some at a grade; a character that is no saved player always
local function may_differ(hdl, card)
  local st = Store.current()
  return st == nil or Store.holds(st, hdl) ~= false or next(VRFW.move_grades.starting(card)) ~= nil
end

-- the job that writes one line for the lists that took stored grades since the last line (VRFW.job)
local WRITTEN_JOB = "hissatsu_levels written lists line"
-- lists and grades changed since the last line, and the first character changed
local written = { players = 0, moves = 0, first = nil }

local function log_written()
  info(string.format("lists written: %d player(s) took %d stored grade(s) (first %s)", written.players, written.moves, hex(written.first or 0)))
  written.players, written.moves, written.first = 0, 0, nil
end

-- counts the grades list `changes` of character `hdl` took for the next «lists written» line
local function note_written(hdl, changes)
  if #changes == 0 then return end
  -- one line at the next frame for every list written in this one (a load writes dozens)
  written.players, written.moves, written.first = written.players + 1, written.moves + #changes, written.first or hdl
  if not VRFW.job.running(WRITTEN_JOB) then VRFW.job.start(WRITTEN_JOB, log_written) end
end

--- The game rebuilt a character's move list, or a mod's held list wrote it (the card moves' hold re-writes the held
--- lists at every load, a move outside the board starting at +0): his saved list takes the stored grades.
function M.on_moves(ev)
  local rec = Records.object_record(ev.args and ev.args[1] or 0)
  if not rec then return end
  local hdl = Records.record_head(rec)
  note_written(hdl, M.sync_saved(hdl, Records.is_saved(hdl) and rec or nil))
end

-- the job that brings the lists a framework hold wrote to the stored grades, a slice per frame (VRFW.job): the book's
-- walk after a load writes thousands in one chara:moves_written call, and syncing them inside it held the frame (owner
-- log 2026-12-06 17:04:32, 89-129 ms on the game thread queue, which runs its events whole)
local WRITTEN_SYNC_JOB = "hissatsu_levels written lists"
-- character handles still to sync (a handle stays valid between frames, an object may not), and the set of them
local written_queue, written_queued = {}, {}

local function sync_written()
  local index = 1
  while index <= #written_queue do
    local hdl = written_queue[index]
    written_queued[hdl] = nil
    note_written(hdl, M.sync_saved(hdl))
    index = index + 1
    VRFW.job.step()
  end
  written_queue = {}
end

--- The lists a framework hold wrote (chara:moves_written, every list written until then in one call): each takes the
--- stored grades over the next frames, as after its own rebuild. A game save does not wait for them: the grades persist
--- only in the store (skill_uses.json), and every load rebuilds the saved lists from the board and syncs them again.
function M.on_moves_written(ev)
  local all = every_list()
  for _, obj in ipairs(ev.objects or {}) do
    local rec = Records.object_record(obj)
    local hdl, card
    if rec then hdl, card = Records.record_head(rec) end
    if hdl and not written_queued[hdl] and (all or may_differ(hdl, card)) then
      written_queued[hdl] = true
      written_queue[#written_queue + 1] = hdl
    end
  end
  if #written_queue > 0 and not VRFW.job.running(WRITTEN_SYNC_JOB) then VRFW.job.start(WRITTEN_SYNC_JOB, sync_written) end
end

-- the job that brings the rebuilt lists of a save apply to the stored grades, a slice per frame (VRFW.job)
local REBUILT_JOB = "hissatsu_levels rebuilt lists"

-- every list of `objects` (character objects) takes the stored grades, one list per job step; `all` false = only the
-- lists that may differ are read
local function sync_rebuilt(objects, all)
  local st = Store.current()
  local players, moves, seen = 0, 0, 0
  for i = 1, #objects do
    local rec = Records.object_record(objects[i])
    local hdl, card
    if rec then hdl, card = Records.record_head(rec) end
    if hdl and (all or may_differ(hdl, card)) then
      seen = seen + 1
      local changed = #M.sync_saved(hdl, Records.is_saved(hdl) and rec or nil)
      if changed > 0 then players, moves = players + 1, moves + changed end
    end
    VRFW.job.step()
  end
  if all and st ~= nil and st == Store.current() then complete = st end
  info(string.format("save apply: %d rebuilt list(s) follow the store (%d read, %d grade(s) changed on %d player(s))", #objects, seen, moves, players))
end

--- Drops the rebuilt lists still to sync (a game reset frees their objects).
function M.forget_pending()
  VRFW.job.cancel(REBUILT_JOB)
  VRFW.job.cancel(WRITTEN_SYNC_JOB)
  written_queue, written_queued = {}, {}
end

--- The game rebuilt the move lists of a save it applied (one call for all of them): every saved list takes the stored
--- grades over the next frames, never in the load's own frame (a later apply replaces the job with its own lists).
function M.on_moves_rebuilt(ev)
  local objects, all = ev.objects or {}, every_list()
  VRFW.job.start(REBUILT_JOB, function() sync_rebuilt(objects, all) end)
end

--- CMND_SET_SKILL wrote a move: the player's saved list takes the stored grades.
function M.after_set_skill(args)
  local hdl = u32(type(args) == "table" and tonumber(args[1]) or 0)
  local changes = M.sync_saved(hdl)
  if #changes > 0 then
    info(string.format("CMND_SET_SKILL on chara %s: saved grades follow the store [%s]", hex(hdl), table.concat(changes, ", ")))
  end
  return nil
end

-- a move install: a long gap since the last one starts a new match
local function note_install()
  local now = math.max(VRFW.now_ms(), 1)
  if last_install == 0 or now - last_install > S.match_gap_ms then
    match_epoch = match_epoch + 1
    local off = Rules.no_rank_up()
    if off then info("levels by use off this match while " .. off .. " is on (no_rank_up_modes / no_rank_up_states)") end
  end
  last_install = now
end

-- the rival's move at `slot` of `unit` takes the match rule's grade and what it gives, and his list the same once per match;
-- a rival with no rule keeps the game's grade
local function install_rival(unit, slot, chara, cur, id)
  local g = M.move_grade(M.rival_rule(), card_of(chara), id)
  if not g then return end
  g = Records.grade_for(id, g)
  if g ~= cur then Records.write_unit_rank(unit, slot, g) end
  Recast.apply(unit, slot, id, M.rival_power(chara, id))
  if chara == 0 then return end
  if rival_listed.epoch ~= match_epoch then rival_listed = { epoch = match_epoch } end
  if rival_listed[chara] then return end
  rival_listed[chara] = true
  local changes = M.sync_saved(chara)
  if #changes > 0 then info(string.format("match install: rival chara %s list follows the rule [%s]", hex(chara), table.concat(changes, ", "))) end
end

--- A match installs a move in a unit: its live grade is the stored one (the last grade while a max grade state is on), its recast and TP cost follow.
function M.on_install(ev)
  local st = Store.current()
  if not st then return end
  note_install()
  local unit = ev.args[1] or 0
  if not Records.is_address(unit) then return end
  local slot = bit32.band(ev.args[2] or 0, BYTE_MASK)
  local id, cur = Records.unit_move(unit, slot)
  if id and id ~= 0 and cur and Records.has_grades(id) then
    local chara = Records.unit_chara(unit)
    local own = Records.saved_owner(chara)
    if not own then
      install_rival(unit, slot, chara, cur, id)
    else
      -- a move his miximax lends him (a plate press installs it here) has the partner's grade
      local from = Records.level_owner(own, id)
      local _, g = Store.get(st, from, id)
      local want = Records.grade_for(id, Rules.state_on("max_grade_states") and S.rank_max or g)
      if want ~= cur and Records.write_unit_rank(unit, slot, want) then
        install_logged = install_logged + 1
        if from ~= own then
          info(string.format("match install: chara %s (owner %s) miximax move %s at partner %s's grade %d -> %d", hex(chara), hex(own), hex(id), hex(from), cur, want))
        elseif install_logged <= S.log_lines then
          info(string.format("match install: chara %s (owner %s) move %s live grade %d -> %d", hex(chara), hex(own), hex(id), cur, want))
        end
      end
      Recast.apply(unit, slot, id, Recast.chosen(from, id))
    end
  end
end

--- A match was asked for: the rival lists the menus show before it take the requested match's move level.
function M.on_start_request(ev)
  request_rule = nil
  local request = ev.args and ev.args[2]
  local off = VRFW.game.field("Match.StartRequestInfo")
  if type(off) ~= "number" or not Records.is_address(request) then return end
  local ok, rule = pcall(VRFW.match.move_level.for_match_info, request + off, "rival")
  request_rule = ok and type(rule) == "table" and rule or nil
  if request_rule then
    info(string.format("match move level: requested match, rival lists follow the rule of %s", tostring(rule.source)))
  end
end

--- The match ended: the requested match's grade is gone.
function M.on_match_end() request_rule = nil end

return M
