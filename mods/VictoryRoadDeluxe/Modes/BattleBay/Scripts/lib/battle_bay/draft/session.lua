-- The Draft's session: its phase, building and applying the squad, restoring the rows and the campaign hooks.
local Shared = require "lib/battle_bay/draft/context"
local Grid = require "lib/battle_bay/grid"
local D = Shared.D
local floor = math.floor
local NONE = Shared.NONE
local COMPLETE = Shared.COMPLETE
local PICKING = Shared.PICKING
local CAMPAIGN = Shared.CAMPAIGN
local Keys = require "lib/battle_bay/state_keys"
local Rows = require "lib/battle_bay/member_rows"
local KEY_PHASE = Shared.KEY_PHASE
local info = Shared.info
local warn = Shared.warn
local err = Shared.err
local fail = Shared.fail
local CFG = Shared.CFG
local DECL = Shared.DECL
local TEAM = Shared.TEAM
local eligible = Shared.eligible
local pool_from = Shared.pool_from
local unlisted = Shared.unlisted
local staff_from = Shared.staff_from
local static_tables = Shared.static_tables
local left_out = Shared.left_out
local index_players = Shared.index_players
local validate = Shared.validate
local read_rows = Shared.read_rows
local write_row = Shared.write_row
local plan_writes = Shared.plan_writes
local draft_slots = Shared.draft_slots
local draft_from_picks = Shared.draft_from_picks
local filled = Shared.filled
local draft_roster = Shared.draft_roster
local use_players = Shared.use_players
local squad_picks = Shared.squad_picks
local drafted = Shared.drafted
local keep_drafted = Shared.keep_drafted
local squad_of = Shared.squad_of
local save_squad = Shared.save_squad
local release_moves = Shared.release_moves
local give_moves = Shared.give_moves

-- { pool, draft, phase, written, src }: the draft on the Draft tile's rows; `mode` = the run whose squad it is (phase
-- CAMPAIGN); `played` = a complete draft a free match was built with (it is over, its packs are not dealt again)
Shared.RT = nil
Shared.FAILED = false
Shared.BEGUN = 0

-- The Draft team plays under `name` ("" = the active team's) -> the active team's name now, "" when unknown.
local function play_as(name)
  local asked, live = pcall(VRFW.call_script, "VictoryRoadDeluxe.BattleBayDraftName", name)
  if not asked then
    warn("the Draft team's match name not set: " .. tostring(live))
    return ""
  end
  return type(live) == "string" and live or ""
end

-- A run's squad (phase CAMPAIGN) plays under the name its run started with, any other draft under the active team's.
local function set_phase(r, p)
  r.phase = p
  pcall(VRFW.state.set, KEY_PHASE, p)
  play_as(p == CAMPAIGN and r.draft and r.draft.team_name or "")
end

local function bb_squads(draft)
  local rows, why = Grid.enjoy_rows()
  if not rows then
    fail(why)
  end
  local seen, out, conds, unread = {}, {}, {}, 0
  for _, row in ipairs(rows) do
    local t = row.team
    if t ~= 0 then
      local c = conds[t]
      if not c then
        c = {}
        conds[t] = c
      end
      c[#c + 1] = row.cond
    end
    if t ~= 0 and t ~= draft and not seen[t] then
      seen[t] = true
      local r = D.roster(t)
      if r then
        out[#out + 1] = { team = t, members = r }
      else
        unread = unread + 1
      end
    end
  end
  return out, conds, unread
end

-- the pool and a fresh session (phase NONE). In a job (D.prepare) the frame may end between its pieces
-- (VRFW.job.step); its tables are locals until the whole session is answered.
local function build(quiet)
  if not DECL or D.team() == 0 then
    return nil
  end
  local t0 = VRFW.now_ms()
  local ok, res = pcall(function()
    local sx = static_tables()
    local slots, params = sx.slots, sx.params
    local t1 = VRFW.now_ms()
    local squads, conds, unread = bb_squads(TEAM)
    VRFW.job.step()
    local t2 = VRFW.now_ms()
    local rule = { special = CFG.special, exclude = CFG.exclude, left_out = left_out(params, sx.order) }
    local st = { squads = #squads, members = 0, staff = 0, unknown = 0, special = 0, no_position = 0, excluded = 0,
      left_out = {} }
    local lists = {}
    for i, sq in ipairs(squads) do
      lists[i] = eligible(sq.members, params, rule, st)
      lists[i].team = sq.team
      sq.elig = lists[i]
      VRFW.job.step()
    end
    local free = unlisted(lists, params, sx.order, rule)
    lists[#lists + 1] = free
    local players, persons = pool_from(lists, params, sx.keys)
    info(string.format("pool derived: %d player cards of %d persons from %d Battle Bay squads (%d members; left out: "
      .. "staff %d, not in chara_param %d, special cards %d, no position %d, excluded %d) and %d cards in no squad, %d "
      .. "slots, formation %s", #players, persons, st.squads, st.members, st.staff, st.unknown, st.special,
      st.no_position, st.excluded, #free, #slots, VRFW.ids.hex_text(DECL.formation)))
    local by_why = {}
    for _, why in pairs(rule.left_out) do
      by_why[why] = (by_why[why] or 0) + 1
    end
    info(string.format("pool cards left out by card data (every card / squad members): form %d / %d, no_face %d / %d, "
      .. "no_player_body %d / %d, no_profile %d / %d", by_why.form or 0, st.left_out.form or 0, by_why.no_face or 0,
      st.left_out.no_face or 0, by_why.no_player_body or 0, st.left_out.no_player_body or 0, by_why.no_profile or 0,
      st.left_out.no_profile or 0))
    info(string.format("pool build%s: tables %d ms, squads %d ms (%d team(s) without readable member rows), pool %d ms",
      quiet and (" (" .. quiet .. ")") or "", t1 - t0, t2 - t1, unread, VRFW.now_ms() - t2))
    local staff = staff_from(params, sx.keys, sx.order, rule)
    info(string.format("staff pool: %d coach / manager cards", #staff))
    local pool = { team = TEAM, formation = DECL.formation, level = DECL.level, slots = slots, players = players,
      staff = staff }
    index_players(pool)
    local bad = validate(pool)
    if bad then
      fail(bad)
    end
    local written = {}
    for _, sl in ipairs(slots) do
      written[sl.slot] = sl.placeholder
    end
    return { pool = pool, draft = nil, phase = NONE, written = written,
      src = { squads = squads, free = free, conds = conds, params = params, keys = sx.keys, all = players,
        open = nil } }
  end)
  if ok then
    return res
  end
  if quiet then
    info("pool not prepared at the " .. quiet .. " (" .. tostring(res) .. "): derived by the first Draft command")
    return nil
  end
  err("the pool cannot be derived (" .. tostring(res) .. "): the Draft tile does nothing this session")
  Shared.FAILED = true
  return nil
end

-- the job that builds the pool ahead (VRFW.job), a slice per frame, started by the top menu sync while the Draft is not
-- open yet (owner 2026-12-06: no build at the save load, the pool waits for its first use)
local POOL_JOB = "battle bay draft pool"

--- Starts building the pool over the next frames, when it is not built, not failed and not being built already.
function D.prepare()
  if Shared.RT ~= nil or Shared.FAILED or VRFW.job.running(POOL_JOB) or D.team() == 0 then
    return
  end
  VRFW.job.start(POOL_JOB, function()
    local r = build("top menu")
    if r and Shared.RT == nil then
      Shared.RT = r
    end
  end)
end

-- the pool and its session, built now when it is not: a build the job started runs to its end in this call first, so
-- no caller ever sees half a pool (Shared.RT is set only once the build is whole)
local function with()
  if Shared.RT == nil and not Shared.FAILED then
    VRFW.job.finish(POOL_JOB)
  end
  if Shared.RT == nil and not Shared.FAILED then
    Shared.RT = build()
  end
  return Shared.RT
end

if DECL then
  local t0 = VRFW.now_ms()
  local ok, e = pcall(static_tables)
  if ok then
    info(string.format("pool tables read at load in %d ms (%d slots)", VRFW.now_ms() - t0, #e.slots))
  else
    info("pool tables not read at load (" .. tostring(e) .. "): read by the first build")
  end
end

-- the pool is built at its first use (the top menu's job, the Draft's first command, or the roster of a slot that holds
-- a draft run), never at the save load itself
VRFW.on("save:slot_load", function(ev)
  -- the running draft run's roster of the loaded slot back on the rows (D.slot_roster, below)
  local ok, e = pcall(D.slot_roster, type(ev) == "table" and ev.slot or nil)
  if not ok then
    err("slot_load: roster not restored: " .. tostring(e))
  end
end)

-- a reset frees the game rows a pool build half way reads: the next first use builds it again
VRFW.on("game:reset", function()
  VRFW.job.cancel(POOL_JOB)
  return nil
end)

-- the captain rows of the tile's own members, { [slot] = flag }, read before the first draft is written over them
local OWN_CAPTAIN = {}

-- The draft's captain is the captain of `rows` (just read, `want` written over them); without one, the tile's own.
local function mark_captain(r, rows, want)
  local captain = r.draft and r.draft.captain or nil
  local on_rows = false
  for _, row in ipairs(rows) do
    on_rows = on_rows or (captain ~= nil and want[row.slot] == captain)
  end
  for _, row in ipairs(rows) do
    if OWN_CAPTAIN[row.slot] == nil then
      OWN_CAPTAIN[row.slot] = row.captain or 0
    end
    local on = OWN_CAPTAIN[row.slot] == 1
    if on_rows then
      on = want[row.slot] == captain
    end
    if not Rows.write_captain(row, on) then
      warn("slot " .. row.slot .. ": captain not written")
    end
  end
end

local function apply(r, want)
  -- the drawn sets off first: the plan below sees each row with its own loadout
  release_moves(r)
  local now, why = read_rows(r.pool.team)
  if not now then
    return nil, why
  end
  local plan, perr = plan_writes(now, r.pool, r.written, want)
  if not plan then
    return nil, perr
  end
  for _, w in ipairs(plan) do
    if not write_row(w.row, w.id, w.loadout) then
      return nil, "write of row at " .. VRFW.ids.hex_text(w.row.address) .. " failed"
    end
  end
  mark_captain(r, now, want)
  -- the team plays the draft's formation (the team's own when it has none / without a draft)
  local fm = (r.draft and r.draft.formation) or r.pool.formation
  local rec = now.record and VRFW.memory.struct("TeamRecord", now.record)
  if rec and fm and fm ~= 0 and rec.Formation ~= fm then
    if not pcall(function()
      rec.Formation = fm
    end) then
      return nil, "formation write failed"
    end
  end
  for _, s in ipairs(r.pool.slots) do
    r.written[s.slot] = want[s.slot] or s.placeholder
  end
  give_moves(r, want)
  -- the draft's kit and tactics for the match (none without a draft)
  Shared.loadout.publish(r)
  return #plan
end

-- placeholders back, no draft, the whole pool (a draft's filters end with it)
local function restore(r)
  r.draft, r.mode, r.played = nil, nil, nil
  use_players(r, r.src.all)
  set_phase(r, NONE)
  return apply(r, {})
end

local function session_slots(r)
  local out = {}
  for k, s in ipairs(draft_slots(r.draft, r.pool)) do
    out[k] = { spec = s, pick = r.draft and r.draft.picks[k] or nil }
  end
  return out
end

-- Whether the draft on the rows is one the player still makes or has not played yet.
local function is_open(r)
  return r.phase == PICKING or r.phase == COMPLETE
end

-- The complete draft on the rows is the squad of the run of `mode` from now on.
local function run_started(r, mode)
  if r.draft == nil or r.phase ~= COMPLETE then
    return false
  end
  drafted().open = nil
  r.mode, r.played = mode, nil
  local name = play_as("")
  r.draft.team_name = name ~= "" and name or nil
  set_phase(r, CAMPAIGN)
  save_squad(r, mode)
  return true
end

-- The open draft leaves the rows and waits in the save slot (one that was played is over); the placeholders come back.
local function park(r)
  local doc = drafted()
  if r.played then
    doc.open = nil
    keep_drafted(doc, "the drafted squad was played: the draft is over")
  else
    doc.open = Shared.open_doc(r)
    keep_drafted(doc, string.format("open draft kept (%d picks)", filled(r.draft)))
  end
  return restore(r)
end

-- The card the Draft tile shows: the draft's captain while he is on the rows, else the member of slot 0.
local function leader_of(rows)
  local pick = rows[1]
  local captain = Shared.RT and Shared.RT.draft and Shared.RT.draft.captain
  for _, r in ipairs(rows) do
    if captain and r.param == captain then
      return captain
    end
  end
  for _, r in ipairs(rows) do
    if r.slot == 0 then
      pick = r
      break
    end
  end
  if pick and pick.param ~= 0 then
    return pick.param
  end
  return nil
end

local function sync_leader(why)
  local team = D.team()
  if team == 0 then
    return nil
  end
  local rows, rerr = read_rows(team)
  if not rows then
    warn("leader not checked (" .. why .. "): roster rows of " .. VRFW.ids.hex_text(team) .. ": " .. tostring(rerr))
    return nil
  end
  local lead = leader_of(rows)
  if not lead then
    return nil
  end
  local row = Grid.enjoy_row(team)
  local er = row and VRFW.memory.struct("BattleBayEnjoyRow", row)
  if not er then
    warn("leader not checked (" .. why .. "): no enjoy row of " .. VRFW.ids.hex_text(team) .. " in memory")
    return nil
  end
  local old = er.Leader or 0
  if old == lead then
    return lead
  end
  if pcall(function()
    er.Leader = lead
  end) then
    info(string.format("Draft row leader %s -> %s (%s)", VRFW.ids.hex_text(old), VRFW.ids.hex_text(lead), why))
    return lead
  end
  err(string.format("Draft row leader NOT written (%s): %s stays, not a member", why, VRFW.ids.hex_text(old)))
  return nil
end

-- The drafted squad only lives on the team's rows in memory.

local function rows_sane(r)
  local rows, why = read_rows(r.pool.team)
  if not rows then
    return false, why
  end
  local ph, ids = {}, {}
  for _, s in ipairs(r.pool.slots) do
    ph[s.placeholder] = true
  end
  for _, row in ipairs(rows) do
    local known = ph[row.param] or r.pool.by[row.param] or (r.src and r.src.params and r.src.params[row.param])
    if row.param == 0 or row.param ~= row.uid or not known then
      return false, string.format("slot %d holds %08X/%08X", row.slot, row.param, row.uid)
    end
    ids[row.param] = true
  end
  local er = Grid.enjoy_row(r.pool.team)
  local view = er and VRFW.memory.struct("BattleBayEnjoyRow", er)
  local lead = view and view.Leader or nil
  if lead ~= nil and not ids[lead] then
    return false, "enjoy row leader " .. VRFW.ids.hex_text(lead) .. " is no member"
  end
  return true
end

-- Puts the drafted squad of the run of `mode` on the rows -> the rows written; nil, why and the placeholders on the rows,
-- and true when the stored squad can never be used (it is of another team or another number of places).
local function restore_run(r, why, mode, slot)
  local n, e
  local unusable = false
  if r.phase == CAMPAIGN and r.mode == mode and r.draft then
    n, e = apply(r, draft_roster(r.draft, r.pool))
  else
    restore(r)
    local squad = squad_of(mode, slot)
    local picks = nil
    if squad then
      picks, e = squad_picks(squad, r)
      unusable = picks == nil
    else
      e = "none stored"
    end
    if picks then
      local d = draft_from_picks(picks, r.pool, type(squad.formation) == "number" and VRFW.ids.unsigned(squad.formation) or nil,
        squad.random_moves)
      Shared.loadout.from_doc(d, squad.loadout)
      d.captain = type(squad.captain) == "number" and VRFW.ids.unsigned(squad.captain) or nil
      d.team_name = type(squad.team_name) == "string" and squad.team_name or nil
      r.draft, r.mode = d, mode
      set_phase(r, CAMPAIGN)
      n, e = apply(r, draft_roster(d, r.pool))
    end
  end
  sync_leader(why)
  local sane, serr = true, nil
  if n then
    sane, serr = rows_sane(r)
  end
  if n and sane then
    info(string.format("%s: the drafted squad of the %s on the rows (%d rows written)", why, mode, n))
    return n
  end
  e = n and ("check failed: " .. tostring(serr)) or e
  local back = restore(r)
  sync_leader(why .. ", fallback")
  err(string.format("%s: the drafted squad of the %s NOT restored (%s): %s", why, mode, tostring(e),
    back and "placeholders on the rows" or "placeholders not written either"))
  return nil, e, unusable
end

local SLOT_DONE = nil

function D.slot_roster(slot)
  if D.team() == 0 or Shared.FAILED then
    return
  end
  local n = slot or VRFW.slots.active()
  SLOT_DONE = n
  local mode = nil
  for _, m in ipairs(Keys.MODES) do
    if mode == nil and squad_of(m, n) then
      mode = m
    end
  end
  if mode == nil and Shared.RT == nil then
    return
  end
  local r = with()
  if not r then
    return
  end
  -- the squads of THIS slot, never what the last slot / session left in memory
  local was = r.phase
  local back = was ~= NONE and restore(r) or 0
  if mode then
    restore_run(r, "save load (slot " .. n .. ")", mode, n)
  elseif was ~= NONE then
    sync_leader("save load")
    info("save load (slot " .. n .. "): no draft run stored, placeholders back (" .. tostring(back) .. " rows)")
  end
end

local function ensure_slot()
  local ok, n = pcall(VRFW.slots.active)
  if not ok or type(n) ~= "number" or n == 0 then
    return
  end
  n = floor(n)
  if SLOT_DONE ~= n then
    local ok2, e = pcall(D.slot_roster, n)
    if not ok2 then
      err("first use of slot " .. n .. ": roster not restored: " .. tostring(e))
      SLOT_DONE = n
    end
  end
end

-- The run of `mode` needs its drafted squad on the rows (its match, its squad page): the squad of another run or an open
-- draft gives way.
function D.before_run_match(why, mode)
  local team = D.team()
  if team == 0 then
    return true
  end
  ensure_slot()
  local r = with()
  if not r then
    return true
  end
  -- a run that started unseen takes the complete draft
  if squad_of(mode) or not run_started(r, mode) then
    if is_open(r) then
      park(r)
    end
  end
  if r.phase == CAMPAIGN and r.mode == mode and r.draft and rows_sane(r) then
    sync_leader(why)
    return true
  end
  restore_run(r, why, mode)
  return true
end

-- a complete draft is on the rows: a run may start with it, a free match may play it (a run's own squad, phase CAMPAIGN,
-- is not one: the free match beside a run starts a draft of its own)
function D.ready_to_play()
  local r = with()
  return r ~= nil and r.phase == COMPLETE
end

-- the draft on the rows needs nothing more: its players and its tactics are picked
function D.finished()
  return D.ready_to_play() and Shared.loadout.tactics_done(with().draft)
end

-- a match was built with the Draft team: an open draft it played is over once the player is back on the top menu
function D.match_built()
  local r = Shared.RT
  if r and r.phase == COMPLETE and not r.played then
    r.played = true
    local doc = drafted()
    if doc.open ~= nil then
      doc.open = nil
      keep_drafted(doc, "the open draft is played: it does not come back")
    end
  end
end

function D.before_campaign()
  local team = D.team()
  if team == 0 then
    return
  end
  local lead = sync_leader("campaign start")
  local rows, why = read_rows(team)
  if not rows then
    err("campaign start: roster rows of " .. VRFW.ids.hex_text(team) .. " unreadable: " .. tostring(why))
    return
  end
  local list, member = {}, false
  for _, r in ipairs(rows) do
    list[#list + 1] = string.format("%d:%08X", r.slot, r.param)
    if lead and r.param == lead then
      member = true
    end
  end
  local row = Grid.enjoy_row(team)
  local view = row and VRFW.memory.struct("BattleBayEnjoyRow", row)
  local leader = view and view.Leader or 0
  info(string.format("campaign start with %s: %d rows [%s], enjoy leader %s (member: %s)", VRFW.ids.hex_text(team), #rows,
    table.concat(list, " "), VRFW.ids.hex_text(leader), tostring(member)))
end

-- a run of `mode` really started with the Draft team (the Campaign: the Decide post-phase saw the session block filled)
function D.run_started(mode)
  local r = with()
  if r and run_started(r, mode) then
    info("the " .. mode .. " started with the drafted team")
  end
end

-- (mode) -> the name the Draft team of the run of `mode` started with, "" when none is kept; asked by the Tournament's
-- script for its screens.
function VictoryRoadDeluxe.BattleBayDraftRunName(mode)
  local squad = squad_of(mode)
  return squad and type(squad.team_name) == "string" and squad.team_name or ""
end

function VictoryRoadDeluxe.BattleBayDraftInfo()
  ensure_slot()
  local r = with()
  if not r then
    -- The screen still learns the Draft tile's team id when no pool could be built (the tile then does nothing).
    return false, D.team()
  end
  -- the grid asks: the draft that waits in the save slot is on the rows again
  Shared.take_open(r)
  local n = r.draft and filled(r.draft) or 0
  return true, r.pool.team, r.phase, n, #r.pool.slots
end

-- The names the later parts of the Draft read.
Shared.set_phase = set_phase
Shared.with = with
Shared.apply = apply
Shared.restore = restore
Shared.session_slots = session_slots
Shared.run_started = run_started
Shared.is_open = is_open
Shared.park = park
Shared.sync_leader = sync_leader
Shared.restore_run = restore_run
Shared.ensure_slot = ensure_slot
