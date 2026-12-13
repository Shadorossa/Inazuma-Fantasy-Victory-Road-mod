-- vrfw: memory_kb = 65536
-- BasicQOL's scripts of the career stats (docs/mods/basicqol.md).
-- Career stats: the match HUD and result feed each player's career and the club history (lib/career_store).

local S = require "lib/career_store"
local Actors = VRFW.players
local OwnerChain = VRFW.match.owner_chain

BasicQOL = BasicQOL or {}
BasicQOL.Career = BasicQOL.Career or {}

local PROFILE_NAMES = {
  info_type = "MatchInfo.MatchType", info_half_length = "MatchInfo.HalfLength", info_teams = "MatchInfo.Teams",
  info_goal_lists = "MatchInfo.GoalLists", info_actor_records = "MatchInfo.ActorRecords",
  info_score = "MatchInfo.Score", info_user_team = "MatchInfo.UserTeam", info_game = "MatchInfo.Game",
  info_difficulty = "MatchInfo.Difficulty", info_stadium = "MatchInfo.Stadium",
  team_size = "MatchTeam", team_members = "MatchTeam.Members", team_on_pitch = "MatchTeam.OnPitch",
  member_slots = "Match.TeamMemberSlots", member_size = "MatchTeamMember", member_chara = "MatchTeamMember.Chara",
  member_position = "MatchTeamMember.Position", member_flags = "MatchTeamMember.Flags",
  goal_list_size = "MatchGoalList", goal_list_goals = "MatchGoalList.Goals", goals_max = "Match.GoalListMax",
  goal_size = "MatchGoal", goal_actor = "MatchGoal.Actor",
  record_size = "MatchActorRecord", record_shots = "MatchActorRecord.Shots",
  record_balls_won = "MatchActorRecord.BallsWon", record_keeper_blocks = "MatchActorRecord.KeeperBlocks",
  record_technique_uses = "MatchActorRecord.TechniqueUses",
  ball_owner = "Ball.Owner", ball_owner_team = "Ball.OwnerTeam",
}
local P = nil
local P_MISSING = nil
local RECORD_FIELDS = nil -- shots, balls won, keeper blocks, technique uses
local STATE_RESULT_EVENT, STATE_RESULT_MENU = 6, 7

local Memory = VRFW.memory
local read_memory, game_global = Memory.read, VRFW.game.global

local hex = VRFW.ids.hex_text

local info, warn = VRFW.logger("career")

local function profile()
  if P ~= nil or P_MISSING ~= nil then return P end
  local out = {}
  for key, name in pairs(PROFILE_NAMES) do
    local v = VRFW.game.field(name)
    if type(v) ~= "number" then
      P_MISSING = name
      warn("the game profile has no " .. name .. ": matches are not recorded")
      return nil
    end
    out[key] = v
  end
  P = out
  RECORD_FIELDS = { P.record_shots, P.record_balls_won, P.record_keeper_blocks, P.record_technique_uses }
  return P
end

local function match_info()
  local m = game_global("match_info")
  if m and VRFW.memory.is_pointer(m) then return m end
  return nil
end

local function soccer_state()
  local ok, m = pcall(VRFW.match)
  if ok and m then return m.soccer_state or 0 end
  return 0
end

local function result_state()
  local st = soccer_state()
  return st == STATE_RESULT_EVENT or st == STATE_RESULT_MENU
end

-- scene states of a match under way (in play, restarts, goal, half time, duels, zone, out of play, menu, replay)
local function live_state(st)
  return (st >= 9 and st <= 17) or st == 20 or st == 26
end

-- (character handle, team) an actor plays
local function actor_chara(hdl)
  local a = Actors.of(hdl, { chara = true })
  if not a or a.chara == 0 then return nil end
  return a.chara, a.team
end

local current_slot = VRFW.save.doc.slot

local function is_reserved(slot) return VRFW.slots.reserved(slot) end

local function owner(hdl)
  if not hdl or hdl == 0 then return nil end
  local ok, o = pcall(VRFW.character.owner, hdl)
  if ok then return o end
  return nil
end

-- param, get_order, record of a saved character
local function ident(hdl)
  local ok, r = pcall(VRFW.character.record, hdl)
  if ok and r then return r.param, r.get_order, r end
  return nil
end

-- the career file of a slot, staged with the game's next save of the slot
local DOC = VRFW.save.doc.new(S.BLOB, {
  text = true,
  decode = S.decode,
  encode = S.encode,
  default = S.new_file,
  stage = true,
  log = "career",
  loaded = function(f, slot, state)
    if state == "bad" then return end
    local n = 0
    for _ in pairs(f.players) do n = n + 1 end
    local wm = "not set yet"
    if f.watermark then wm = "get_order " .. f.watermark .. " (since " .. f.since .. ")" end
    info("slot " .. slot .. ": " .. n .. " players, " .. f.recorded .. " matches recorded, watermark " .. wm)
    if f.club_upgraded then
      local c = f.club
      local modes = 0
      for _ in pairs(c.modes) do modes = modes + 1 end
      info("slot " .. slot .. ": club file version " .. S.FILE_VERSION .. ": clean sheet run "
        .. (c.clean_run and ("rebuilt from the history (best " .. c.best_clean_run .. ")") or "unknown (counts from the next match)")
        .. ", " .. modes .. " mode total(s) rebuilt from the history; written with the next change")
    end
    if f.club_reconciled then
      local c = f.club
      info("slot " .. slot .. ": club totals taken from the players' records (" .. c.matches .. " match(es), "
        .. c.wins .. "-" .. c.draws .. "-" .. c.losses .. ", goals " .. c.goals_for .. "-" .. c.goals_against
        .. ", since " .. c.since .. "); written with the next change")
    end
  end,
})

local store = nil
local last_scan = nil

-- options.toml [config.<table>].<key> as a whole number of at least 1; an error names a missing key
local function config_count(table_name, key)
  local c = VRFW.config(table_name)
  local n = type(c) == "table" and VRFW.value.integer(c[key], nil) or nil
  if n == nil then
    error("options.toml [config." .. table_name .. "] lacks " .. key)
  end
  return math.max(1, n)
end

-- the newest matches the club history keeps
local function history_max()
  return config_count("club_stats", "history_max")
end

local timing = nil
-- { pitch_every_ms = real ms between two pitch samples (never frames: the match loop runs at any frame rate),
--   scan_every_ms = ms between two scans of the slot's store }
local function career_timing()
  if timing == nil then
    timing = { pitch_every_ms = config_count("career_stats", "pitch_every_ms"),
               scan_every_ms = config_count("career_stats", "scan_every_ms") }
  end
  return timing
end

-- the active slot's store (nil in a mod's reserved slot)
local function ensure_store()
  local slot = current_slot()
  if is_reserved(slot) then return nil end
  local f = DOC:get(slot)
  if f ~= store then
    if store and store.dirty and store.slot ~= slot then warn("slot " .. store.slot .. " -> " .. slot .. ": dropping numbers not saved by the game") end
    store = f
    last_scan = nil
  end
  return store
end

local function commit(why)
  if not store or not store.dirty then return end
  local ok, where = DOC:write(store, store.slot)
  if ok then
    store.dirty = false
  else
    VRFW.error("career: cannot write slot " .. store.slot .. ": " .. tostring(where) .. " (" .. why .. ")")
  end
end

local function scan_and_date(force)
  local now = VRFW.now_ms()
  if not force and last_scan and now - last_scan < career_timing().scan_every_ms then return end
  local st = ensure_store()
  if not st then return end
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "get_order" })
  if not ok or not columns or #columns.handle == 0 then return end -- no save loaded yet (title screen): later
  last_scan = now
  local day = VRFW.ui.today()
  local max = 0
  for _, order in ipairs(columns.get_order) do if order > max then max = order end end
  if S.set_watermark(st, max, day) then
    st.dirty = true
    info("slot " .. st.slot .. ": watermark get_order " .. max .. " (" .. #columns.handle .. " saved characters): they show «Fichado antes del " .. day .. "»; players signed later are dated when they are first seen")
  end
  local new = {}
  for n, handle in ipairs(columns.handle) do
    if S.observe(st, handle, columns.param[n], columns.get_order[n], day) then new[#new + 1] = hex(handle) end
  end
  if #new > 0 then
    st.dirty = true
    info("slot " .. st.slot .. ": " .. #new .. " new player(s) dated " .. day .. ": " .. table.concat(new, " "))
  end
  commit("signing dates")
end

local positions = {}
local index_warned = false
local function position_of(param)
  if not param then return nil end
  local p = positions[param]
  if p ~= nil then return p or nil end
  local ok, c = pcall(VRFW.character.card, param)
  if not ok then
    if not index_warned then
      index_warned = true
      warn("character index not readable (" .. tostring(c) .. "): players show the forward row of the page")
    end
    return nil
  end
  p = c and c.position
  positions[param] = p or false
  return p
end

local t = { phase = "idle", match_no = 0 }

local function new_tracker(match_no)
  return {
    phase = "idle", match_no = match_no, excluded = nil, slot = 0, user = 0xFF, mi = 0, ticks = 0, pitch_at = nil,
    chain = OwnerChain.new(), last_owner = 0, seen = { 0, 0 }, goals = {}, own_goals_for = 0,
    pitch = {}, logged_pitch = false, mode = S.MODE_FREE, rec = S.rec_new(), keeper_now = 0, rival = 0,
    rival_rec = S.rec_new(), goal_log = {}, poss = { 0, 0 }, owner_team = 0xFF, stadium = 0,
  }
end

local function score(mi, team) return read_memory("u8", mi + P.info_score + team) or 0 end

local function begin(why)
  local mi = match_info()
  if not mi or not profile() then
    t.phase = "idle"
    return
  end
  if t.phase == "tracking" then info("match #" .. t.match_no .. " dropped: a new match started before its result (retry / quit)") end
  t = new_tracker(t.match_no + 1)
  t.phase = "tracking"
  t.mi = mi
  t.user = read_memory("u8", mi + P.info_user_team) or 0xFF
  local typ = read_memory("u8", mi + P.info_type) or 0
  local half = read_memory("u16", mi + P.info_half_length) or 0
  local slot = current_slot()
  t.slot = slot
  t.excluded = S.exclusion(typ, half, t.user, is_reserved(slot))
  -- the rival team: the team of the match's game row at its difficulty (0 when the game has none)
  local game, diff = read_memory("u32", mi + P.info_game), read_memory("u8", mi + P.info_difficulty)
  VRFW.time.mark_step("career begin: match info")
  local ok_team, team = pcall(VRFW.table_files.team, game, diff)
  if not ok_team then warn("rival team of game " .. tostring(game) .. " not read: " .. tostring(team)) end
  t.rival = (ok_team and type(team) == "number") and team or 0
  t.stadium = read_memory("u32", mi + P.info_stadium) or 0
  VRFW.time.mark_step("career begin: rival team")
  t.mode = S.mode_index(function(key)
    local ok, holds = pcall(VRFW.mode_is, key)
    return ok and holds == true
  end)
  -- goals already on the board (scripted starting score) belong to nobody
  t.seen = { score(mi, 0), score(mi, 1) }
  local note = ""
  if t.excluded then note = ": NOT COUNTED (" .. t.excluded .. ")" end
  info("match #" .. t.match_no .. " start (" .. why .. "): slot " .. slot .. ", type " .. typ .. ", mode "
    .. S.MODES[t.mode] .. ", half " .. half .. " s, user team " .. t.user .. ", score " .. t.seen[1] .. "-" .. t.seen[2] .. note)
end

-- on-pitch members of the user's team (the engine's test)
local function sample_pitch()
  if t.user > 1 then return end
  local team = t.mi + P.info_teams + t.user * P.team_size
  local on = read_memory("u32", team + P.team_on_pitch) or 0
  local added = {}
  local keeper = 0
  for k = 0, P.member_slots - 1 do
    local m = team + P.team_members + k * P.member_size
    local pos = read_memory("u8", m + P.member_position) or 0xFF
    local flags = read_memory("u16", m + P.member_flags) or 0x800
    if S.member_on_pitch(pos, on, flags) then
      local c = read_memory("u32", m + P.member_chara)
      if c and c ~= 0 then
        if pos == 0 then
          keeper = c
          S.per_of(t.rec, c).keeper = true
        end
        if not t.pitch[c] then
          t.pitch[c] = true
          added[#added + 1] = hex(c)
        end
      end
    end
  end
  t.keeper_now = keeper
  if #added > 0 then
    if not t.logged_pitch then
      t.logged_pitch = true
      info("match #" .. t.match_no .. ": on the pitch (" .. on .. " on-pitch slots): " .. table.concat(added, " "))
    else
      info("match #" .. t.match_no .. ": entered the pitch: " .. table.concat(added, " "))
    end
  end
end

-- game seconds since the kick-off now (the running period's clock after the halves before it); -1 when no period runs
local function match_second()
  local ok, p = pcall(VRFW.match.period)
  if not ok or type(p) ~= "table" then return -1 end
  return (p.half - 1) * p.length + math.floor(p.clock)
end

local function check_goals()
  for team = 0, 1 do
    local n = score(t.mi, team)
    if n < t.seen[team + 1] then
      t.seen[team + 1] = n -- the score went down (reset): follow it
    else
      while t.seen[team + 1] < n do
        local i = t.seen[team + 1]
        t.seen[team + 1] = i + 1
        local entry = t.mi + P.info_goal_lists + team * P.goal_list_size + P.goal_list_goals
          + math.min(i, P.goals_max - 1) * P.goal_size
        local actor = read_memory("u32", entry + P.goal_actor) or 0
        local second = match_second()
        if team ~= t.user then
          local c, tm = actor_chara(actor)
          local own = c ~= nil and tm ~= team
          t.goal_log[#t.goal_log + 1] = { side = 2, second = second, scorer = (c and not own) and c or nil, own = own }
          if t.keeper_now ~= 0 then
            local e = S.per_of(t.rec, t.keeper_now)
            e.keeper = true
            e.conceded = e.conceded + 1
          end
        else
          local s, own = 0, false
          local c, tm = actor_chara(actor)
          if c then
            if tm == team then s = c else own = true end
          end
          local assist_actor = OwnerChain.assist(t.chain, actor, team)
          local a = 0
          if assist_actor then
            local ac, at = actor_chara(assist_actor)
            if ac and at == team then a = ac end
          end
          if own then t.own_goals_for = t.own_goals_for + 1 end
          local as = "none"
          if assist_actor then as = "actor " .. string.format("0x%X", assist_actor) .. " -> chara " .. hex(a) end
          local og = ""
          if own then og = ", own goal of the rival" end
          info("match #" .. t.match_no .. ": GOAL " .. t.seen[team + 1] .. " (actor " .. string.format("0x%X", actor) .. " -> chara " .. hex(s) .. og .. "), assist " .. as)
          t.goals[#t.goals + 1] = { s, a }
          t.goal_log[#t.goal_log + 1] = { side = 1, second = second, scorer = s ~= 0 and s or nil,
            assist = a ~= 0 and a or nil, own = own }
        end
      end
    end
  end
end

-- the per-actor match records of both teams' actors into the tracker (the user's per player, the rival's per side)
local function sample_records()
  if t.user > 1 then return end
  for _, a in ipairs(Actors.list()) do
    local idx = a.index
    if bit32.band(a.handle, 0xFF) == idx and a.team <= 1 then
      local chara = actor_chara(a.handle)
      if chara then
        local r = t.mi + P.info_actor_records + idx * P.record_size
        local vals = {}
        for k, off in ipairs(RECORD_FIELDS) do vals[k] = read_memory("u8", r + off) or 0 end
        S.rec_sample(a.team == t.user and t.rec or t.rival_rec, idx, chara, vals)
      end
    end
  end
end

-- a new ball owner `o` of team `owner_team`: the assist chain and the team that has the ball
local function set_owner(o, owner_team)
  if o == t.last_owner then return end
  t.last_owner = o
  t.owner_team = (o ~= 0 and owner_team <= 1) and owner_team or 0xFF
  if t.owner_team <= 1 then OwnerChain.push(t.chain, o, owner_team) end
end

-- the ball owner read once: at the match's first tick and after a goal (match:possession fires on a change of owner
-- only, and not for the first owner of a match)
local function read_owner()
  local ball = game_global("ball")
  if not ball or not VRFW.memory.is_pointer(ball) then return end
  local o = read_memory("u32", ball + P.ball_owner) or 0
  set_owner(o, read_memory("u8", ball + P.ball_owner_team) or 0xFF)
end

-- every later owner comes with match:possession (a loose ball or a ball in flight is no owner: the team that had it
-- keeps the possession time until another player has the ball)
VRFW.on("match:possession", function(ev)
  if t.phase ~= "tracking" then return nil end
  local a = ev.actor
  if a and a.handle and a.team then set_owner(a.handle, a.team) end
  return nil
end)

-- the frame's real seconds go to the ball owner's team while the ball is in play (the frame event's own numbers)
local function count_possession(m)
  if type(m) ~= "table" or t.owner_team > 1 or type(m.dt) ~= "number" then return end
  if S.POSSESSION_STATES[m.soccer_state] then t.poss[t.owner_team + 1] = t.poss[t.owner_team + 1] + m.dt end
end

-- the sum of per-player field `key` of a tracker record
local function side_total(rec, key)
  local n = 0
  for _, e in pairs(rec.per) do n = n + e[key] end
  return n
end

-- whether the tracked match is still the game's match; a new match info (retry, quit) drops the tracking, and the
-- next tick begins the new match
local function same_match()
  if t.phase ~= "tracking" then return false end
  if match_info() ~= t.mi then
    t.phase = "idle"
    return false
  end
  return true
end

-- a recorded match whose score went down: the same match is played again (rematch), a new tracker starts
local function check_rematch()
  if t.phase == "done" and match_info() == t.mi and score(t.mi, 0) + score(t.mi, 1) < t.seen[1] + t.seen[2] then
    begin("score reset (rematch)")
  end
end

-- the score's new goals (or its reset); after a change the assist chain starts again from the ball owner now
local function follow_score()
  local b1, b2 = t.seen[1], t.seen[2]
  check_goals()
  if t.seen[1] ~= b1 or t.seen[2] ~= b2 then
    t.chain = OwnerChain.new()
    t.last_owner = 0
    read_owner()
  end
end

-- each frame: begins a match at its first tick, adds the frame's possession time and takes the timed pitch and
-- records sample; goals, the result and the match identity come from the match events below
local function tick(ev)
  if t.phase == "idle" then begin("first tick") end
  if t.phase ~= "tracking" then return end
  t.ticks = t.ticks + 1
  if t.excluded then return end
  if t.ticks == 1 then read_owner() end
  count_possession(ev and ev.match)
  -- the first ticks of a match (its starting players), then every pitch_every_ms of real time
  local now = VRFW.now_ms()
  if t.ticks <= 3 or t.pitch_at == nil or now - t.pitch_at >= career_timing().pitch_every_ms then
    if not same_match() then return end
    t.pitch_at = now
    VRFW.time.mark_step("career tick: match identity")
    sample_pitch()
    VRFW.time.mark_step("career tick: pitch")
    sample_records()
    VRFW.time.mark_step("career tick: records")
  end
end

-- record the match (once)
local function finalize(why)
  if t.phase ~= "tracking" then return end
  if match_info() == t.mi then
    check_goals()
    sample_pitch()
    sample_records()
  end
  t.phase = "done"
  if t.excluded then
    info("match #" .. t.match_no .. " over (" .. why .. "): not counted (" .. t.excluded .. ")")
    return
  end
  local u = t.user
  local gf, ga = t.seen[u + 1], t.seen[2 - u]
  local unresolved = {}
  local function map(h)
    if not h or h == 0 then return nil end
    local o = owner(h)
    if not o then unresolved[#unresolved + 1] = hex(h) end
    return o
  end
  local players = {}
  for c in pairs(t.pitch) do
    local o = map(c)
    if o then players[o] = true end
  end
  local goals = {}
  for _, g in ipairs(t.goals) do goals[#goals + 1] = { scorer = map(g[1]), assist = map(g[2]) } end
  local per = {}
  local numbers = {}
  for c, pm in pairs(t.rec.per) do
    local o = map(c)
    if o then
      local e = per[o]
      if not e then
        e = S.new_per()
        per[o] = e
      end
      for _, k in ipairs(S.PER_FIELDS) do e[k] = e[k] + pm[k] end
      e.keeper = e.keeper or pm.keeper
    end
  end
  for o, p in pairs(per) do
    if p.shots + p.steals + p.saves + p.skill_uses + p.hiper_uses + p.conceded > 0 or p.keeper then
      local gk = ""
      if p.keeper then gk = " GK -" .. p.conceded end
      numbers[#numbers + 1] = hex(o) .. " " .. p.shots .. "T " .. p.steals .. "R " .. p.saves .. "P " .. p.skill_uses .. "S " .. p.hiper_uses .. "H" .. gk
    end
  end
  local outcome = "draw"
  if gf > ga then outcome = "win" elseif gf < ga then outcome = "loss" end
  info("match #" .. t.match_no .. " numbers (shots T, balls won R, saves P, hissatsu S, hiper H, keeper -conceded): "
    .. (#numbers > 0 and table.concat(numbers, ", ") or "-"))
  local st = ensure_store()
  if not st then
    info("match #" .. t.match_no .. " over (" .. why .. "): a mod's reserved slot, not counted")
    return
  end
  local day = VRFW.ui.today()
  local goal_log = {}
  for _, g in ipairs(t.goal_log) do
    -- the user's scorers and assistants by their saved card, the rival's by the match character
    local scorer = g.scorer
    if scorer and g.side == 1 then scorer = map(scorer) end
    goal_log[#goal_log + 1] = { side = g.side, second = g.second, scorer = scorer, assist = map(g.assist), own = g.own }
  end
  local them = 1 - u
  local poss = { math.floor(t.poss[u + 1] + 0.5), math.floor(t.poss[them + 1] + 0.5) }
  local match = { outcome = outcome, gf = gf, ga = ga, players = players, goals = goals, mode = t.mode, per = per, rival = t.rival,
    stadium = t.stadium, goal_log = goal_log, poss = poss,
    shots = { side_total(t.rec, "shots"), side_total(t.rival_rec, "shots") },
    techs = { side_total(t.rec, "skill_uses"), side_total(t.rival_rec, "skill_uses") } }
  local n, mvp, contrib = S.apply_match(st, match,
    function(o)
      local param, order = ident(o)
      return param, order
    end, day)
  S.history_push(st, S.history_entry(match, contrib, mvp, ident, st.recorded, day), history_max())
  st.dirty = true
  local scorers = {}
  for p, c in pairs(contrib) do scorers[#scorers + 1] = hex(p) .. " " .. c[1] .. "G " .. c[2] .. "A" end
  table.sort(scorers)
  local tail = ""
  if #unresolved > 0 then tail = "; no saved owner (not counted): " .. table.concat(unresolved, " ") end
  info("match #" .. t.match_no .. " RECORDED (" .. why .. ") slot " .. st.slot .. ", " .. S.MODES[t.mode] .. ": " .. outcome .. " " .. gf .. "-" .. ga
    .. ", " .. n .. " player(s) credited, goals [" .. table.concat(scorers, ", ") .. "], own goals of the rival " .. t.own_goals_for
    .. ", jugador del partido " .. (mvp and hex(mvp) or "-") .. tail)
  commit("match")
  scan_and_date(true)
end

function BasicQOL.Career.Match(mode)
  mode = tonumber(mode) or 0
  if mode == 1 then
    -- a replay HUD (soccer_menu_replay) or a reopened HUD during a live match must not restart it
    if not (t.phase == "tracking" and match_info() == t.mi and live_state(soccer_state())) then
      begin("kick-off")
    end
  elseif mode == 2 then
    if t.phase == "tracking" and match_info() == t.mi then
      check_goals()
      sample_pitch()
    end
  elseif mode == 3 then
    if t.phase == "tracking" then finalize("result screen") end
  else
    -- the whole check at once: a rematch, a begin, the frame step, the score and the result
    check_rematch()
    tick()
    if same_match() then
      if not t.excluded then follow_score() end
      if result_state() then finalize("result state") end
    end
  end
  if t.phase == "tracking" then return 1 elseif t.phase == "done" then return 2 end
  return 0
end

-- The tracker's clock: each frame of a match's actor loop, in this VM (the match HUD announces only the kick-off,
-- mode 1, and the result screen, mode 3; it no longer asks the tracker every frame through the command).
VRFW.on("frame:tick", function(ev)
  tick(ev)
  return nil
end)

-- a goal: its scorer, assist and second (the frame poll of the score sends it)
VRFW.on("match:goal", function()
  if same_match() and not t.excluded then follow_score() end
  return nil
end)

-- a soccer state change: a rematch after the result, a score reset, and the result state (6 event, 7 menu) that
-- records the match once
VRFW.on("match:state_enter", function(ev)
  check_rematch()
  if not same_match() then return nil end
  if not t.excluded then follow_score() end
  local st = tonumber(ev and ev.arg)
  if st == STATE_RESULT_EVENT or st == STATE_RESULT_MENU then finalize("result state") end
  return nil
end)

-- the game enters or leaves a match: a different match info ends the tracking of the old one
for _, event in ipairs({ "match:start", "match:end" }) do
  VRFW.on(event, function()
    same_match()
    return nil
  end)
end

local function plate_player(hdl)
  hdl = tonumber(hdl) or 0
  if hdl == 0 then return nil end
  local o = owner(hdl)
  if not o then return nil end
  local param, order, rec = ident(o)
  if not param then return nil end
  return o, param, order, rec
end

local function empty(n)
  local r = { false }
  for i = 1, n do r[i + 1] = 0 end
  return table.unpack(r)
end

function BasicQOL.Career.Get(hdl)
  local o, param, order = plate_player(hdl)
  if not o then return empty(11) end
  scan_and_date(false)
  local st = ensure_store()
  if not st then return empty(11) end
  local day = VRFW.ui.today()
  if st.watermark and S.observe(st, o, param, order, day) then
    st.dirty = true
    info("slot " .. st.slot .. ": player " .. hex(o) .. " dated " .. day .. " (first seen on the plate)")
    commit("signing date")
  end
  local v = S.view(st, o, param, order)
  return true, v.signed, v.before, v.matches, v.wins, v.draws, v.losses, v.goals, v.assists, v.mvp, 0, 0
end

function BasicQOL.Career.Ex(hdl, group)
  group = tonumber(group) or 0
  local o, param, order, rec = plate_player(hdl)
  if not o then return empty(24) end
  if group == 1 then return true, 0, 0, 0, 0, 0, 0 end
  scan_and_date(false)
  local st = ensure_store()
  if not st then return empty(24) end
  local s = S.get(st, o, param, order)
  if group >= 10 and group < 10 + #S.MODES then
    local m = s and s.modes[S.MODES[group - 9]]
    if not m then return true, 0, 0, 0, 0, 0, 0, 0, 0 end
    return true, m.matches, m.wins, m.draws, m.losses, m.goals, m.assists, m.mvp, m.saves
  end
  if group == 2 then
    local today = VRFW.ui.today()
    if not s then return true, 0, 0, 1, 0, 0, 1, 0, today end
    return true, s.first_mvp, s.best_goals, s.best_goals_exact, s.best_goals_day, s.best_saves, s.best_saves_exact,
      s.best_saves_day, today
  end
  local v = S.view(st, o, param, order)
  local x = s or { signed = 0, matches = 0, wins = 0, draws = 0, losses = 0, goals = 0, assists = 0, mvp = 0, shots = 0,
    steals = 0, saves = 0, conceded = 0, clean_sheets = 0, gk_matches = 0, skill_uses = 0, hiper_uses = 0, first_goal = 0,
    last = { day = 0, result = 0, gf = 0, ga = 0 } }
  local signed = x.signed
  if signed == 0 then signed = v.signed end
  return true, signed, v.before, S.source_kind(rec.add_source or 0), S.role(position_of(param), x.matches, x.gk_matches),
    x.matches, x.wins, x.draws, x.losses, x.goals, x.assists, x.mvp, x.shots, x.steals, x.saves, x.conceded,
    x.clean_sheets, x.gk_matches, x.skill_uses, x.hiper_uses, x.first_goal, x.last.day, x.last.result, x.last.gf, x.last.ga
end

function BasicQOL.Career.Params(slot)
  slot = math.floor(tonumber(slot) or current_slot())
  local f = store
  if not f or f.slot ~= slot then
    local text, err = VRFW.save.doc.read_text(S.BLOB, slot)
    if err or not text then return "" end
    f = S.decode(text, slot)
    if not f then return "" end
  end
  local out = {}
  for _, s in pairs(f.players) do
    local p = type(s) == "table" and tonumber(s.param)
    if p and p ~= 0 then out[#out + 1] = string.format("%.0f", p) end
  end
  return table.concat(out, ",")
end

local club_rows = {}
local history_rows = {}
-- the names of the params the last BasicQOL.Career.Club call shows (VRFW.names.card_names), and each param's base
local club_names = {}
local club_bases = {}

local function club_base_of(param)
  local b = club_bases[param]
  if b == nil then
    local ok, c = pcall(VRFW.character.base_of, param)
    b = (ok and type(c) == "number") and c or false
    club_bases[param] = b
  end
  return b or nil
end

-- the character params a history row names (man of the match, scorers, the goal list's scorers)
local function history_params(e)
  local out = {}
  if e.mvp ~= 0 then out[#out + 1] = e.mvp end
  for _, sc in ipairs(e.scorers) do out[#out + 1] = sc[1] end
  for _, g in ipairs(e.goals or {}) do
    if g.scorer ~= 0 then out[#out + 1] = g.scorer end
  end
  return out
end

local function name_of_param(param)
  if not param or param == 0 then return "" end
  return club_names[param] or ""
end

-- the crest key of a team of the team table ("" when it has none), kept per team
local crest_keys = {}
local function crest_key(team)
  if team == 0 then return "" end
  local k = crest_keys[team]
  if k == nil then
    local ok, id = pcall(VRFW.catalogue.match_team_crest, team)
    local ok_key, key = false, nil
    if ok and type(id) == "number" and id ~= 0 then ok_key, key = pcall(VRFW.catalogue.emblem_key, id) end
    k = (ok_key and type(key) == "string") and key or ""
    crest_keys[team] = k
  end
  return k
end

-- the mode keys (S.MODES) that have club totals or history matches, in S.MODES order
local function modes_with_data(st)
  local has = {}
  for name, c in pairs((st.club and st.club.modes) or {}) do
    if c.matches > 0 then has[name] = true end
  end
  for _, e in ipairs(st.history or {}) do
    local name = S.MODES[e.mode]
    if name then has[name] = true end
  end
  local out = {}
  for _, name in ipairs(S.MODES) do
    if has[name] then out[#out + 1] = name end
  end
  return out
end

function BasicQOL.Career.Club(code)
  club_rows = {}
  local today = VRFW.ui.today()
  scan_and_date(false)
  local st = ensure_store()
  if not st then return false, 0, 0, today, 0 end
  local params, live = {}, VRFW.save.card_keys.handles()
  -- the players of the club now: each entry's card (its key is the card id) still in the bank
  for k, s in pairs(st.players) do
    if live[k] and s.matches > 0 then
      club_rows[#club_rows + 1] = { base = club_base_of(s.param) or 0, param = s.param, s = s }
      params[#params + 1] = s.param
    end
  end
  local hist = st.history or {}
  local teams, team_seen = {}, {}
  for _, e in ipairs(hist) do
    for _, param in ipairs(history_params(e)) do
      params[#params + 1] = param
    end
    if e.rival ~= 0 and not team_seen[e.rival] then
      team_seen[e.rival] = true
      teams[#teams + 1] = e.rival
    end
  end
  local lang = VRFW.names.language(code)
  local ok_names, names = pcall(VRFW.names.card_names, params, lang)
  club_names = (ok_names and type(names) == "table") and names or {}
  for _, r in ipairs(club_rows) do
    r.name = name_of_param(r.param)
  end
  local ok_teams, team_names = pcall(VRFW.names.shown_team_names, teams, lang)
  if not ok_teams or type(team_names) ~= "table" then team_names = {} end
  history_rows = {}
  for i = #hist, 1, -1 do
    local e = hist[i]
    history_rows[#history_rows + 1] = { e = e, rival = team_names[e.rival] or "", crest = crest_key(e.rival),
      mvp = name_of_param(e.mvp), mvp_base = (e.mvp ~= 0 and club_base_of(e.mvp)) or 0 }
  end
  table.sort(club_rows, function(a, b)
    if a.s.goals ~= b.s.goals then return a.s.goals > b.s.goals end
    if a.s.matches ~= b.s.matches then return a.s.matches > b.s.matches end
    return a.name < b.name
  end)
  local c = st.club or S.club_new()
  local modes = modes_with_data(st)
  info("club stats: " .. #club_rows .. " player(s), club totals since " .. c.since .. " (" .. c.matches .. " match(es)), "
    .. #history_rows .. " match(es) in the history, modes with data: " .. (#modes > 0 and table.concat(modes, " ") or "-"))
  return true, #club_rows, st.since, today, #history_rows, table.unpack(modes)
end

-- CMND_BASICQOL_CLUB_TOTALS(mode): the club totals of mode key `mode` ("" = every mode)
function BasicQOL.Career.ClubTotals(mode)
  local st = ensure_store()
  local c = st and st.club
  if c and mode ~= nil and mode ~= "" then c = c.modes and c.modes[mode] end
  if not c then return false end
  return true, c.since, c.matches, c.wins, c.draws, c.losses, c.goals_for, c.goals_against, c.clean_sheets,
    c.best_win_for, c.best_win_against, c.best_win_day, c.best_win_run, c.best_unbeaten_run, c.best_clean_run or -1
end

-- the newest-first history row `i` of the last BasicQOL.Career.Club call
local function history_row(i)
  return history_rows[math.floor(tonumber(i) or 0)]
end

function BasicQOL.Career.ClubHistoryRow(i)
  local r = history_row(i)
  if not r then return "" end
  local e = r.e
  local scorers = {}
  for _, sc in ipairs(e.scorers) do
    local name = name_of_param(sc[1])
    if name ~= "" then
      scorers[#scorers + 1] = name
      scorers[#scorers + 1] = sc[2]
    end
  end
  return e.number, e.day, S.MODES[math.min(math.max(e.mode, 1), #S.MODES)], r.rival, e.gf, e.ga, e.result, r.mvp,
    r.mvp_base, r.crest, table.unpack(scorers)
end

-- a { user team, rival } pair of a history entry as two numbers (-1 for a match recorded without it)
local function pair_values(p)
  if not p then return -1, -1 end
  return p[1], p[2]
end

-- CMND_BASICQOL_CLUB_HISTORY_DETAIL(i) -> stadium map (0 unknown), possession seconds, shots and techniques of both
-- sides (-1 unknown), then per goal: side (1 club, 2 rival), game second from kick-off (-1 unknown), scorer name, own goal
-- (0 / 1), assist name ("" none or unknown)
function BasicQOL.Career.ClubHistoryDetail(i)
  local r = history_row(i)
  if not r then return "" end
  local e = r.e
  local out = { e.stadium or 0 }
  for _, k in ipairs(S.HISTORY_PAIRS) do
    local a, b = pair_values(e[k])
    out[#out + 1], out[#out + 2] = a, b
  end
  if e.goals then
    for _, g in ipairs(e.goals) do
      out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4] = g.side, g.second, name_of_param(g.scorer), g.own and 1 or 0
      out[#out + 1] = (g.assist ~= nil and g.assist ~= 0) and name_of_param(g.assist) or ""
    end
  else
    -- a match recorded before the goal list: the club's scorers without their minutes
    for _, sc in ipairs(e.scorers) do
      local name = name_of_param(sc[1])
      for _ = 1, sc[2] do
        out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4], out[#out + 5] = 1, -1, name, 0, ""
      end
    end
  end
  return table.unpack(out)
end

-- CMND_BASICQOL_CLUB_STATS_ROW(i, mode): a player of the last BasicQOL.Career.Club call, his numbers in mode key `mode`
-- ("" = every mode)
function BasicQOL.Career.ClubRow(i, mode)
  local r = club_rows[math.floor(tonumber(i) or 0)]
  if not r then return "" end
  local s = r.s
  local m = s
  if mode ~= nil and mode ~= "" then
    m = s.modes[mode] or { matches = 0, wins = 0, draws = 0, losses = 0, goals = 0, assists = 0, mvp = 0 }
  end
  return r.base, r.name, m.matches, m.wins, m.draws, m.losses, m.goals, m.assists, m.mvp, s.signed
end

-- the game rows of soccer_game_info are read once at the script load (off the game thread), so a kick-off only looks one up
pcall(VRFW.table_files.team, 0, 0)

info("active; store blob " .. S.BLOB .. " per slot")
