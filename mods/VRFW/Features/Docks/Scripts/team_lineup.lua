-- vrfw: order = 970
-- Team lineup: who of a team's players play its next match (docs/framework/team-lineup.md).

TeamLineup = TeamLineup or {}

local Rows = VRFW.table_files
local TeamConfig = VRFW.teams.config
local MemberMoves = VRFW.teams.member_moves
local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text
local info, _, _, debug = VRFW.logger("team_lineup")

local MEMBER_CARD, MEMBER_SLOT = MemberMoves.MEMBER_CARD, MemberMoves.MEMBER_SLOT   -- the member row's card and slot

local rd = VRFW.memory.read

local wr = VRFW.memory.write

-- CMND_VRFW_TEAM_LINEUP(team, card…): the cards take roster slots 0..
function TeamLineup.Set(team, ...)
  team = u32(team)
  local want = {}
  for _, c in ipairs({ ... }) do
    want[#want + 1] = u32(c)
  end
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then return false, why end
  local rows = {}
  for k, a in ipairs(slice.rows) do
    local card, slot = rd("u32", a + MEMBER_CARD), rd("u8", a + MEMBER_SLOT)
    if card == nil or slot == nil then return false, "member row " .. k .. " unreadable" end
    if not TeamConfig.is_staff(slot) then rows[#rows + 1] = { addr = a, card = card, slot = slot } end
  end
  table.sort(rows, function(a, b) return a.slot < b.slot end)
  local order, used = {}, {}
  for _, c in ipairs(want) do
    for _, r in ipairs(rows) do
      if r.card == c and not used[r] then
        used[r] = true
        order[#order + 1] = r
        break
      end
    end
  end
  for _, r in ipairs(rows) do
    if not used[r] then order[#order + 1] = r end
  end
  local slots = {}
  for _, r in ipairs(rows) do slots[#slots + 1] = r.slot end
  local wrote = 0
  for k, r in ipairs(order) do
    if r.slot ~= slots[k] then
      if not wr("u8", r.addr + MEMBER_SLOT, slots[k]) then return false, "write failed" end
      wrote = wrote + 1
    end
  end
  debug(string.format("team 0x%08X: %d card(s) first, %d row(s) moved", team, #want, wrote))
  return true, wrote
end

function TeamLineup.Kit(team)
  local rec = TeamConfig.find(u32(team))
  if not rec then return 0 end
  local rv = VRFW.memory.read_struct("RandomTeamRecord", rec)
  local ok = rv ~= nil
  return ok and type(rv) == "table" and tonumber(rv.Uniform) or 0
end

local DATA_OFFSET = {}   -- member row address -> its offset as the data had it
local LEVEL_TEAM = {}    -- member row address -> the team that CMND_VRFW_TEAM_LEVEL last wrote it under
local LEVELLED = {}      -- team -> the level CMND_VRFW_TEAM_LEVEL last gave it, until it is restored
function TeamLineup.Level(team, game, difficulty, level)
  team = u32(team)
  game = u32(game)
  difficulty = math.floor(tonumber(difficulty) or 0)
  local want = math.floor(tonumber(level) or 0)
  if want < 1 then return false, "no level" end
  local base = Rows.level(game, difficulty)
  if not base then return false, string.format("game 0x%08X has no difficulty %d row", game, difficulty) end
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then return false, why end
  local n = 0
  -- a player with a level of his own keeps it: his offset already gives it at the row's level
  local fixed = VRFW.fixed_level_places(team)
  for _, a in ipairs(slice.rows) do
    if not fixed[rd("u8", a + MEMBER_SLOT)] then
      if DATA_OFFSET[a] == nil then
        DATA_OFFSET[a] = rd("i16", a + 0x44) or 0
      end
      local ms = VRFW.memory.struct("RandomTeamMember", a)
      local v = math.max(-998, math.min(998, DATA_OFFSET[a] + want - base))
      if pcall(function() ms.LevelOffset = v end) then n = n + 1; LEVEL_TEAM[a] = team end
    end
  end
  LEVELLED[team] = want
  debug(string.format("team 0x%08X: level %d (game 0x%08X difficulty %d row level %d): %d row(s)", team, want, game,
    difficulty, base, n))
  return true, n
end

-- CMND_VRFW_TEAM_ROW_LEVEL(game, difficulty) -> true, the rival level of the match row | false (no such row, or it gives none).
function TeamLineup.RowLevel(game, difficulty)
  local level = Rows.level(game, math.floor(tonumber(difficulty) or 0))
  if level == nil then return false end
  return true, level
end

-- CMND_VRFW_TEAM_LEVEL_RESTORE(team, 0 = every team): the member rows CMND_VRFW_TEAM_LEVEL wrote get their data offsets back.
function TeamLineup.LevelRestore(team)
  team = u32(team)
  local n = 0
  for a, t in pairs(LEVEL_TEAM) do
    if team == 0 or t == team then
      local ms = VRFW.memory.struct("RandomTeamMember", a)
      if pcall(function() ms.LevelOffset = DATA_OFFSET[a] end) then n = n + 1 end
      LEVEL_TEAM[a] = nil
    end
  end
  if team == 0 then LEVELLED = {} else LEVELLED[team] = nil end
  debug(string.format("level restore %s: %d row(s)", team == 0 and "every team" or string.format("team 0x%08X", team), n))
  return true, n
end

-- CMND_VRFW_TEAM_MEMBER_MOVES(team, roster slot) -> true, move1..6, level1..6 | false, why (VRFW.teams.member_moves.read)
function TeamLineup.MemberMoves(team, slot)
  local set, why = MemberMoves.read(team, math.floor(tonumber(slot) or -1))
  if not set then return false, why end
  local out = {}
  for i = 1, MemberMoves.SLOTS do
    out[i], out[MemberMoves.SLOTS + i] = set.moves[i], set.levels[i]
  end
  return true, table.unpack(out, 1, 2 * MemberMoves.SLOTS)
end

-- CMND_VRFW_TEAM_MEMBER_SET_MOVES(team, roster slot, loadout id, move1..6, level1..6): the member plays that set
-- from the loadout row `id` the mod declared for him; loadout 0 puts his own set back. Answer true | false, why.
function TeamLineup.MemberSetMoves(team, slot, id, ...)
  slot = math.floor(tonumber(slot) or -1)
  if u32(id) == 0 then return MemberMoves.release(team, slot) end
  local values = { ... }
  local moves, levels = {}, {}
  for i = 1, MemberMoves.SLOTS do
    moves[i], levels[i] = values[i], values[MemberMoves.SLOTS + i]
  end
  return MemberMoves.set(team, slot, id, moves, levels)
end

-- CMND_VRFW_MATCH_MEMBER(chara handle) -> true, team, slot of the member row a match player plays from; false, why.
local RIVAL_LEVEL = 8   -- the block's u32 after the two team ids: the level the rival shows (0 = the game's average)
local MATCH_TEAMS_KEY = "VRFW.team_lineup.match_teams"
local MATCH = { block = nil, on = false }
do
  local block = VRFW.memory.buffer("tl_match_teams", 12)
  local ok = block ~= nil
  if ok and type(block) == "number" and pcall(VRFW.state.set, MATCH_TEAMS_KEY, block) then
    MATCH.block = block
    wr("u64", block, 0)
    wr("u32", block + RIVAL_LEVEL, 0)
  else
    VRFW.warn("team_lineup: the match teams block is not set up: a match player's page shows his card's set")
  end
end
VRFW.on("match:start", function() MATCH.on = true return nil end)
VRFW.on("match:end", function() MATCH.on = false return nil end)
VRFW.on("game:reset", function() MATCH.on = false return nil end)

-- The level the rival of a match shows: the one CMND_VRFW_TEAM_LEVEL gave it, else a free-match class row's own; 0 = the
-- game's average of its players.
local function rival_level(game, difficulty, rival)
  if rival == 0 then rival = Rows.team(game, difficulty) end
  local given = LEVELLED[u32(rival)]
  if given then return given end
  return VRFW.match.difficulty.exists("free_match", difficulty) and Rows.level(game, difficulty) or 0
end

-- The team level of the VS screens and the scoreboard (Features/Stats/Code/level_sync.toml, LevelSync.ShownTeamLevel).
if MATCH.block then
  local ok, done, why = pcall(VRFW.hook.apply, "LevelSync.ShownTeamLevel")
  if not (ok and done == true) then
    VRFW.warn(string.format("team_lineup: the shown team level is not hooked (%s): a rival shows its players' average",
      tostring(ok and why or done)))
  end
  VRFW.on("match:start_request", function(ev)
    local request = ev.args and ev.args[2]
    wr("u32", MATCH.block + RIVAL_LEVEL, 0)
    if type(request) ~= "number" then return nil end
    local game = rd("u32", request + VRFW.game.field("MatchStartRequest.Game"))
    local difficulty = rd("u8", request + VRFW.game.field("MatchStartRequest.DifficultyRow"))
    local rival = rd("u32", request + VRFW.game.field("MatchStartRequest.RivalTeam"))
    if rd("u8", request + VRFW.game.field("MatchStartRequest.RivalIsTeamSet")) == 1 then
      return nil      -- one of the player's own teams: its players' average
    end
    if not (game and difficulty and rival) then
      VRFW.warn("team_lineup: match request not readable: the rival shows its players' average level")
      return nil
    end
    wr("u32", MATCH.block + RIVAL_LEVEL, rival_level(game, difficulty, rival))
    return nil
  end)
  VRFW.on("game:reset", function() wr("u32", MATCH.block + RIVAL_LEVEL, 0) return nil end)
end

-- the roster slot of card `card` in team `team` (staff slots left out); nil when he is not a member
local function member_slot(team, card)
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then return nil end
  for _, a in ipairs(slice.rows) do
    local slot = rd("u8", a + MEMBER_SLOT)
    if slot and not TeamConfig.is_staff(slot) and rd("u32", a + MEMBER_CARD) == card then return slot end
  end
  return nil
end

function TeamLineup.MatchMember(hdl)
  hdl = u32(hdl)
  if not MATCH.on or not MATCH.block then return false, "no match" end
  if hdl == 0 then return false, "no character" end
  local okw, own = pcall(VRFW.character.user_owned, hdl)
  if okw and own ~= nil then return false, "the user's own player" end
  local okr, r = pcall(VRFW.character.record, hdl)
  local card = okr and type(r) == "table" and tonumber(r.param) or nil
  if not card or card == 0 then return false, "not a character" end
  card = u32(card)
  for _, at in ipairs({ 0, 4 }) do
    local team = rd("u32", MATCH.block + at)
    if team and team ~= 0 then
      local slot = member_slot(team, card)
      if slot then return true, team, slot end
    end
  end
  return false, string.format("card 0x%08X is in neither team of the match", card)
end

-- member row address -> { team, card, uid, skill } as the data had it (kept from the first write until restored)
local ROSTER_DATA = {}

-- the team's player rows (staff slots left out) by roster slot: { [slot] = row address }; nil, why
local function player_rows(team)
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then return nil, why end
  local rows = {}
  for k, a in ipairs(slice.rows) do
    local slot = rd("u8", a + MEMBER_SLOT)
    if slot == nil then return nil, "member row " .. k .. " unreadable" end
    if not TeamConfig.is_staff(slot) then rows[slot] = a end
  end
  return rows
end

-- one member row plays `card` (its card, uid and loadout 0: the card's own learn list)
local function write_member(a, card, uid, skill)
  local ms = VRFW.memory.struct("RandomTeamMember", a)
  local ok = pcall(function()
    ms.Param = card
    ms.Uid = uid
    ms.Skill = skill
  end)
  return ok and rd("u32", a + MEMBER_CARD) == card
end

function TeamLineup.Roster(team, ...)
  team = u32(team)
  local args = { ... }
  local rows, why = player_rows(team)
  if not rows then return false, why end
  local wrote, skipped = 0, 0
  for i = 1, #args - 1, 2 do
    local slot = math.floor(tonumber(args[i]) or -1)
    local card = u32(args[i + 1])
    local a = rows[slot]
    if a == nil or card == 0 then
      skipped = skipped + 1
    else
      if ROSTER_DATA[a] == nil then
        local m = VRFW.memory.read_struct("RandomTeamMember", a)
        local okm = m ~= nil
        if not okm or type(m) ~= "table" or m.Param == nil or m.Uid == nil or m.Skill == nil then
          return false, "member row of slot " .. slot .. " unreadable"
        end
        ROSTER_DATA[a] = { team = team, card = m.Param, uid = m.Uid, skill = m.Skill }
      end
      if rd("u32", a + MEMBER_CARD) ~= card then
        if not write_member(a, card, card, 0) then return false, "write failed (slot " .. slot .. ")" end
        wrote = wrote + 1
      end
    end
  end
  debug(string.format("team 0x%08X: roster of %d slot(s), %d row(s) written, %d skipped", team, math.floor(#args / 2),
    wrote, skipped))
  return true, wrote
end

function TeamLineup.RosterRestore(team)
  team = u32(team)
  local n = 0
  for a, d in pairs(ROSTER_DATA) do
    if team == 0 or d.team == team then
      if d.card and d.uid and d.skill and write_member(a, d.card, d.uid, d.skill) then n = n + 1 end
      ROSTER_DATA[a] = nil
    end
  end
  info(string.format("roster restore %s: %d row(s)", team == 0 and "every team" or string.format("team 0x%08X", team), n))
  return true, n
end

local RECORD_STRIDE = 0x50              -- team_config record array stride
local REC_FIRST, REC_COUNT = 0x28, 0x2C -- the record's member slice
local LOOK_FIELDS = { "Level", "NameText", "Formation", "Uniform", "Emblem" }
local STAND_IN = {}

-- the team's record, container and member slice: { rec, cont, base, first, count, rows = { { addr, slot, card, words } } }
local function read_slice(team)
  local slice, why = VRFW.catalogue.member_rows(team)
  if not slice then return nil, why end
  local cv = VRFW.memory.read_struct("RandomTeamConfig", slice.container)
  local okc = cv ~= nil
  if not okc or type(cv) ~= "table" then return nil, "member slice unreadable" end
  local row_words = math.floor(slice.row_size / 4)
  local rows = {}
  for k, a in ipairs(slice.rows) do
    local words = VRFW.memory.read_array("u32", a, row_words)
    local okw = words ~= nil
    local slot = rd("u8", a + MEMBER_SLOT)
    if not okw or type(words) ~= "table" or #words ~= row_words or slot == nil then
      return nil, "member row " .. k .. " unreadable"
    end
    rows[#rows + 1] = { addr = a, slot = slot, words = words, card = words[math.floor(MEMBER_CARD / 4) + 1] }
  end
  return { rec = slice.record, cont = cv, base = slice.base, first = slice.first, count = slice.count, row_size = slice.row_size, rows = rows }
end

-- true when no other team_config record uses rows of this slice (a stand-in write must touch one team only)
local function own_rows(team, sl)
  local recs, nrec = sl.cont.Records, sl.cont.RecordCount
  if not recs or recs < 0x10000 or not nrec or nrec <= 0 then return false, "record table unreadable" end
  local done = 0
  while done < nrec do
    local take = math.min(4096, nrec - done)
    local at = recs + done * RECORD_STRIDE
    local ids = VRFW.memory.read_array("u32", at, take, RECORD_STRIDE)
    local ok1 = ids ~= nil
    local fs = VRFW.memory.read_array("u32", at + REC_FIRST, take, RECORD_STRIDE)
    local ok2 = fs ~= nil
    local cs = VRFW.memory.read_array("u32", at + REC_COUNT, take, RECORD_STRIDE)
    local ok3 = cs ~= nil
    if not (ok1 and ok2 and ok3) or type(ids) ~= "table" or type(fs) ~= "table" or type(cs) ~= "table" then
      return false, "record table unreadable"
    end
    for k = 1, take do
      if recs + (done + k - 1) * RECORD_STRIDE ~= sl.rec and ids[k] ~= team then
        local f2, c2 = fs[k] % 65536, cs[k]
        if c2 > 0 and f2 < sl.first + sl.count and sl.first < f2 + c2 then
          return false, "member rows shared with team " .. hex(ids[k])
        end
      end
    end
    done = done + take
  end
  return true
end

local function stand_in_data(team)
  local s = STAND_IN[team]
  local sl, why = read_slice(team)
  if not sl then return nil, why end
  if s and s.rec == sl.rec and s.first == sl.first then return s end
  local ok, why2 = own_rows(team, sl)
  if not ok then return nil, why2 end
  local r = VRFW.memory.struct("RandomTeamRecord", sl.rec)
  local look = {}
  for _, f in ipairs(LOOK_FIELDS) do look[f] = r[f] end
  local players, staff = {}, {}
  for _, x in ipairs(sl.rows) do
    if TeamConfig.is_staff(x.slot) then staff[#staff + 1] = x else players[#players + 1] = x end
  end
  table.sort(players, function(a, b) return a.slot < b.slot end)
  s = { rec = sl.rec, base = sl.base, first = sl.first, count = sl.count, row_size = sl.row_size, rows = sl.rows, players = players,
    staff = staff, look = look }
  STAND_IN[team] = s
  return s
end

local function put_row(a, words)
  return (VRFW.memory.write_array("u32", a, words))
end

function TeamLineup.StandIn(team, source, ...)
  team = u32(team)
  source = u32(source)
  local s, why = stand_in_data(team)
  if not s then return false, "slot team " .. hex(team) .. ": " .. tostring(why) end
  local src, why2 = read_slice(source)
  if not src then return false, "source team " .. hex(source) .. ": " .. tostring(why2) end
  local cards = {}
  for _, c in ipairs({ ... }) do
    c = u32(c)
    if c ~= 0 and #cards < #s.players then cards[#cards + 1] = c end
  end
  if #cards == 0 then return false, "no card" end
  local listed, by_card, by_slot = {}, {}, {}
  for _, c in ipairs(cards) do listed[c] = true end
  for _, x in ipairs(src.rows) do
    if not TeamConfig.is_staff(x.slot) then
      if by_card[x.card] == nil then by_card[x.card] = x end
      by_slot[x.slot] = x
    end
  end
  local copied, other = 0, 0
  for k, c in ipairs(cards) do
    local slot = k - 1
    local own = by_card[c]
    local vacated = by_slot[slot]
    if vacated and listed[vacated.card] then vacated = nil end
    local tpl = own or vacated or s.players[k]
    local words = {}
    for i = 1, #tpl.words do words[i] = tpl.words[i] end
    local a = s.base + (s.first + slot) * s.row_size
    if not put_row(a, words) or not wr("u8", a + MEMBER_SLOT, slot) then
      return false, "write failed (slot " .. slot .. ")"
    end
    if own then
      copied = copied + 1
    else
      local ms = VRFW.memory.struct("RandomTeamMember", a)
      local ok = pcall(function()
        ms.Param = c
        ms.Uid = c
        ms.Skill = 0
        ms.LevelOffset = 0
      end)
      if not ok or rd("u32", a + MEMBER_CARD) ~= c then return false, "write failed (slot " .. slot .. ")" end
      other = other + 1
    end
  end
  for i, x in ipairs(s.staff) do
    if not put_row(s.base + (s.first + #cards + i - 1) * s.row_size, x.words) then
      return false, "staff row write failed"
    end
  end
  if not wr("u32", s.rec + REC_COUNT, #cards + #s.staff) then return false, "slice count write failed" end
  s.placed = #cards
  local r = VRFW.memory.struct("RandomTeamRecord", s.rec)
  local sr = VRFW.memory.struct("RandomTeamRecord", src.rec)
  local okl = pcall(function()
    for _, f in ipairs(LOOK_FIELDS) do r[f] = sr[f] end
  end)
  if not okl then VRFW.warn("team_lineup: team " .. hex(team) .. ": record look not written") end
  debug(string.format("team %s stands in for %s: %d player(s) (%d copied rows, %d other cards), %d staff row(s)",
    hex(team), hex(source), #cards, copied, other, #s.staff))
  return true, #cards
end

function TeamLineup.StandInFormation(team, formation)
  team = u32(team)
  formation = u32(formation)
  local s = STAND_IN[team]
  if not s then return false, "slot team " .. hex(team) .. " stands in for no team" end
  if formation == 0 then return false, "no formation" end
  local r = VRFW.memory.struct("RandomTeamRecord", s.rec)
  if not pcall(function() r.Formation = formation end) then return false, "formation write failed" end
  debug(string.format("team %s plays formation %s", hex(team), hex(formation)))
  return true
end

function TeamLineup.StandInLook(team, kit, emblem, coach)
  team = u32(team)
  local s = STAND_IN[team]
  if not s or not s.placed then return false, "slot team " .. hex(team) .. " stands in for no team" end
  kit = u32(kit)
  emblem = u32(emblem)
  coach = u32(coach)
  local r = VRFW.memory.struct("RandomTeamRecord", s.rec)
  if kit ~= 0 and not pcall(function() r.Uniform = kit end) then return false, "kit write failed" end
  if emblem ~= 0 and not pcall(function() r.Emblem = emblem end) then return false, "emblem write failed" end
  local coached = false
  if coach ~= 0 then
    for i, x in ipairs(s.staff) do
      if x.slot == TeamConfig.COACH_SLOT and not coached then
        local a = s.base + (s.first + s.placed + i - 1) * s.row_size
        local ms = VRFW.memory.struct("RandomTeamMember", a)
        local ok = pcall(function()
          ms.Param = coach
          ms.Uid = coach
          ms.Skill = 0
        end)
        if not ok or rd("u32", a + MEMBER_CARD) ~= coach then return false, "coach write failed" end
        coached = true
      end
    end
    if not coached then return false, "slot team " .. hex(team) .. " has no coach row" end
  end
  debug(string.format("team %s look: kit %s, emblem %s, coach %s", hex(team), hex(kit), hex(emblem), hex(coach)))
  return true
end

-- the team looks written by CMND_VRFW_TEAM_LOOK_SET: team id -> { NameText, Uniform, Emblem } as the data has them
local OWN_LOOK = {}
local OWN_LOOK_FIELDS = { "NameText", "Uniform", "Emblem" }

function TeamLineup.Look(team)
  team = u32(team)
  local sl, why = read_slice(team)
  if not sl then return false, "team " .. hex(team) .. ": " .. tostring(why) end
  local rv = VRFW.memory.read_struct("RandomTeamRecord", sl.rec)
  local ok = rv ~= nil
  if not ok or type(rv) ~= "table" then return false, "team " .. hex(team) .. ": record unreadable" end
  local coach = 0
  for _, x in ipairs(sl.rows) do
    if x.slot == TeamConfig.COACH_SLOT and coach == 0 then coach = x.card or 0 end
  end
  local own = OWN_LOOK[team] or rv
  return true, math.floor(tonumber(rv.Level) or 0), u32(rv.Formation),
    u32(rv.Uniform), u32(rv.Emblem), coach,
    u32(own.Uniform), u32(own.Emblem),
    u32(own.NameText)
end

function TeamLineup.LookSet(team, name, kit, emblem)
  team = u32(team)
  local want = { NameText = u32(name),
    Uniform = u32(kit), Emblem = u32(emblem) }
  local function put(id, values)
    local rec, why = TeamConfig.find(id)
    if not rec then return false, why end
    local r = VRFW.memory.struct("RandomTeamRecord", rec)
    local ok = pcall(function()
      for _, f in ipairs(OWN_LOOK_FIELDS) do r[f] = values[f] end
    end)
    return ok, ok and nil or "record write failed"
  end
  if team == 0 then
    local n = 0
    for id, own in pairs(OWN_LOOK) do
      if put(id, own) then n = n + 1 end
      OWN_LOOK[id] = nil
    end
    if n > 0 then info(string.format("team looks restored: %d team(s)", n)) end
    return true, n
  end
  local own = OWN_LOOK[team]
  if own == nil then
    local rec, why = TeamConfig.find(team)
    if not rec then return false, "team " .. hex(team) .. ": " .. tostring(why) end
    local rv = VRFW.memory.read_struct("RandomTeamRecord", rec)
    local ok = rv ~= nil
    if not ok or type(rv) ~= "table" then return false, "team " .. hex(team) .. ": record unreadable" end
    own = {}
    for _, f in ipairs(OWN_LOOK_FIELDS) do own[f] = u32(rv[f]) end
  end
  local values, changed = {}, false
  for _, f in ipairs(OWN_LOOK_FIELDS) do
    values[f] = want[f] ~= 0 and want[f] or own[f]
    if want[f] ~= 0 then changed = true end
  end
  local ok, why = put(team, values)
  if not ok then return false, "team " .. hex(team) .. ": " .. tostring(why) end
  OWN_LOOK[team] = changed and own or nil
  debug(string.format("team %s look: name %s, kit %s, emblem %s", hex(team), hex(values.NameText), hex(values.Uniform),
    hex(values.Emblem)))
  return true, 1
end

-- CMND_VRFW_TEAM_MEMBER_LEVELS(team, base, level…): the member rows in roster slots 0..
local MEMBER_LEVEL = {}   -- member row address -> { card, offset } as first written over

function TeamLineup.MemberLevels(team, base, ...)
  team = u32(team)
  base = math.floor(tonumber(base) or 0)
  local sl, why = read_slice(team)
  if not sl then return false, "team " .. hex(team) .. ": " .. tostring(why) end
  local rv = VRFW.memory.read_struct("RandomTeamRecord", sl.rec)
  local ok = rv ~= nil
  local record = ok and type(rv) == "table" and math.floor(tonumber(rv.Level) or 0) or 0
  if base <= 0 then base = record end
  if base <= 0 then return false, "team " .. hex(team) .. ": no level to count from" end
  local by_slot = {}
  for _, x in ipairs(sl.rows) do
    if not TeamConfig.is_staff(x.slot) and by_slot[x.slot] == nil then by_slot[x.slot] = x end
  end
  local levels = { ... }
  local function own(x)
    local m = MEMBER_LEVEL[x.addr]
    if m == nil or m.card ~= x.card then
      m = { card = x.card, offset = rd("i16", x.addr + 0x44) or 0 }
      MEMBER_LEVEL[x.addr] = m
    end
    return m
  end
  local n, lo, hi = 0, nil, nil
  local function put(x, v)
    local ms = VRFW.memory.struct("RandomTeamMember", x.addr)
    if pcall(function() ms.LevelOffset = math.max(-998, math.min(998, v)) end) then n = n + 1 end
  end
  if #levels == 0 then
    for _, x in pairs(by_slot) do
      local m = MEMBER_LEVEL[x.addr]
      if m and m.card == x.card then put(x, m.offset) end
    end
    debug(string.format("team %s: member levels back: %d row(s)", hex(team), n))
    return true, n
  end
  for k, v in ipairs(levels) do
    local x = by_slot[k - 1]
    v = math.floor(tonumber(v) or 0)
    if x then
      local m = own(x)
      if v > 0 then
        put(x, v - base)
        lo, hi = lo and math.min(lo, v) or v, hi and math.max(hi, v) or v
      else
        put(x, m.offset)
      end
    end
  end
  debug(string.format("team %s: member levels %s..%s from base %d (record level %d): %d row(s)", hex(team),
    tostring(lo or "-"), tostring(hi or "-"), base, record, n))
  return true, n
end

-- CMND_VRFW_TEAM_STAND_IN_RESTORE(slot team, 0 = every one): the slot team's rows, slice and record back
function TeamLineup.StandInRestore(team)
  team = u32(team)
  local n = 0
  for id, s in pairs(STAND_IN) do
    if team == 0 or id == team then
      for _, x in ipairs(s.rows) do
        put_row(x.addr, x.words)
        MemberMoves.forget_row(x.addr)
      end
      wr("u32", s.rec + REC_COUNT, s.count)
      local r = VRFW.memory.struct("RandomTeamRecord", s.rec)
      pcall(function()
        for _, f in ipairs(LOOK_FIELDS) do r[f] = s.look[f] end
      end)
      STAND_IN[id] = nil
      n = n + 1
    end
  end
  info(string.format("stand-in restore %s: %d team(s)", team == 0 and "every team" or hex(team), n))
  return true, n
end
