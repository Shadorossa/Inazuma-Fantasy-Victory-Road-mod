-- vrfw: order = 470
-- Match EXP, script side (docs/framework/match-exp.md).

MatchExp = MatchExp or {}
-- The finished match's result (signal VRFW.match_result) is scripts\match_result.lua's, on the same hook.

local Memory = VRFW.memory
local Exp = VRFW.match.exp
local ExpTable = VRFW.experience

local function info(text) VRFW.log("match_exp: " .. text) end
local function warn(text) VRFW.warn("match_exp: " .. text) end

local HOOK = "MatchExp.Result"

-- result block (MatchExpResultBlock): the players' EXP entries (+0 match handle), the total EXP and its cap, the result flags
local ENTRIES, ENTRY_SIZE = VRFW.game.field("Match.ResultExpEntries"), VRFW.game.field("MatchResultExpEntry")
local ENTRY_COUNT, ENTRY_EXP = VRFW.game.field("Match.ResultExpEntryCount"), VRFW.game.field("MatchResultExpEntry.Exp")
local TOTAL_EXP, EXP_MAX = VRFW.game.field("Match.ResultExpTotal"), VRFW.game.field("Match.ResultExpMax")
-- the judge (Match.EndPrizes): +0xDE8 won, +0xDE9 lost, +0xDEA drawn; bit 0 of +0xD74 set = +0xD75 / +0xD76 / +0xD77
local RESULT_OVERRIDE_FLAGS, RESULT_OVERRIDE_WON, RESULT_WON = 0xD74, 0xD75, 0xDE8
local RESULT_OVERRIDE_LOST, RESULT_OVERRIDE_DRAWN, RESULT_LOST, RESULT_DRAWN = 0xD76, 0xD77, 0xDE9, 0xDEA
-- match info (MatchExpInfo)
local INFO_GAME, INFO_DIFFICULTY = VRFW.game.field("MatchInfo.Game"), VRFW.game.field("MatchInfo.Difficulty")
local INFO_SCORES, INFO_SCORE_SIDE = VRFW.game.field("MatchInfo.Score"), VRFW.game.field("MatchInfo.UserTeam")
-- The match info's own user team field has no game profile name.
local INFO_USER_TEAM = 0x4C
local TEAMS, TEAM_SIZE = VRFW.game.field("Party.MatchTeams"), VRFW.game.field("PartyMatchTeam")
local MEMBERS_FROM, MEMBER_SIZE = VRFW.game.field("PartyMatchTeam.Members"), VRFW.game.field("PartyMatchMember")
local MEMBERS_TO = MEMBERS_FROM + VRFW.game.field("Party.MatchTeamMemberCount") * MEMBER_SIZE
-- character record (VRFW.character.record(hdl).addr): the EXP inside the current level
local RECORD_EXP = 8
-- save flag block (MatchExpFlags): one clear status byte per statusFlagIndex; bit 1 + the difficulty's place in the
-- board difficulties (VRFW.achievement_sources, shared with the achievements)
local Board = VRFW.achievement_sources

local GAME_NAME = nil     -- game id -> name
local PIECE_SLOT = nil    -- pieceId -> statusFlagIndex
local LIVE = false
local LAST = nil

local function int(v) return VRFW.value.integer(v, 0) end

local Id = VRFW.ids
-- the champions' celebration (signal VRFW.trophy, CMND_VRFW_TROPHY_INFO) runs in this VM, next to the result builder hook
Trophy = VRFW.trophy
local u32 = Id.unsigned

local hex = Id.hex_text

local rd = Memory.read

local global = VRFW.game.global

-- level -> needExp and rarity -> rate (the served chara_exp_table_config: the mods' levels included)
local function exp_tables()
  local need, rates = ExpTable.tables()
  if need == nil then warn(tostring(rates) .. ": the game's match EXP") end
  return need, rates
end

local function game_name(id)
  if GAME_NAME == nil then
    GAME_NAME = {}
    local ok, rows = pcall(VRFW.table.rows, "soccer/soccer_game_info")
    if ok and type(rows) == "table" then
      for _, r in ipairs(rows) do
        local name = r.name or r[2]
        if type(name) == "string" then GAME_NAME[u32(r.id or r[1])] = name end
      end
    else
      warn("soccer_game_info is not readable (" .. tostring(rows) .. "): no match is named")
    end
  end
  return GAME_NAME[id]
end

local function piece_slot(piece)
  if PIECE_SLOT == nil then
    PIECE_SLOT = {}
    local ok, pieces = pcall(VRFW.table.rows, "vsroute/vs_route_piece")
    if ok and type(pieces) == "table" then
      for _, p in ipairs(pieces) do
        local id, sfi = u32(p.pieceId or p[2]), int(tonumber(p.statusFlagIndex or p[4]) or 0)
        if id ~= 0 and sfi > 0 then PIECE_SLOT[id] = sfi end
      end
    else
      warn("the board's pieces are not readable (" .. tostring(pieces) .. "): no piece counts as cleared")
    end
  end
  return PIECE_SLOT[u32(piece)]
end

local function piece_cleared(piece, difficulty)
  local sfi = piece_slot(piece)
  if sfi == nil or sfi >= Board.CHRONICLE_STATUS_SIZE then return nil end
  local bit = nil
  for i, d in ipairs(Board.CHRONICLE_DIFFICULTIES) do
    if d == difficulty then bit = i end
  end
  local flags = global("MatchExpFlags")
  if bit == nil or flags == nil then return nil end
  local b = rd("u8", flags + Board.CHRONICLE_STATUS_OFFSET + sfi)
  if b == nil then return nil end
  return math.floor(b / 2 ^ bit) % 2 == 1
end

-- the members of a match team: { { match = handle, saved = handle }, … }
local function members(party, team)
  local teams = rd("u64", party + TEAMS)
  if not teams or teams < 0x10000 then return {} end
  local base = teams + team * TEAM_SIZE
  local out = {}
  for at = base + MEMBERS_FROM, base + MEMBERS_TO - 1, MEMBER_SIZE do
    local h, alt = rd("u32", at), rd("u32", at + 4)
    if h and h ~= 0 then out[#out + 1] = { match = h, saved = (alt and alt ~= 0) and alt or h } end
  end
  return out
end

-- the team's level as the game counts it: the rounded-up average level of its members
local function team_level(list)
  local sum, n = 0, 0
  for _, m in ipairs(list) do
    local ok, rec = pcall(VRFW.character.record, m.match)
    if ok and type(rec) == "table" and tonumber(rec.level) then
      sum, n = sum + rec.level, n + 1
    end
  end
  if n == 0 then return nil end
  return math.ceil(sum / n)
end

local function rewrite()
  local minfo, block, party = global("MatchExpInfo"), global("MatchExpResultBlock"), global("MatchExpParty")
  if not minfo or not block or not party then return end
  local game, difficulty = u32(rd("u32", minfo + INFO_GAME)), int(rd("u8", minfo + INFO_DIFFICULTY) or -1)
  local name = game_name(game) or hex(game)
  local rule = Exp.rule_for(name, difficulty, piece_cleared)
  if not rule then
    info(string.format("match %s (difficulty %d): no rule, the game's EXP", name, difficulty))
    return
  end
  -- the same result written again (a second build of the same block): already done
  if LAST and LAST.block == block and LAST.game == game then
    local same = true
    for addr, exp in pairs(LAST.written) do
      if rd("u32", addr) ~= exp then same = false break end
    end
    if same then return end
  end
  local need, rates = exp_tables()
  if not need then return end
  local user = int(rd("u8", minfo + INFO_USER_TEAM) or 255)
  if user > 1 then
    warn(string.format("match %s: the user's team is unknown (%d): the game's EXP", name, user))
    return
  end
  local side = int(rd("u8", minfo + INFO_SCORE_SIDE) or user)
  if side > 1 then side = user end
  local f, a = int(rd("u8", minfo + INFO_SCORES + side) or 0), int(rd("u8", minfo + INFO_SCORES + 1 - side) or 0)
  local override = int(rd("u8", block + RESULT_OVERRIDE_FLAGS) or 0) % 2 == 1
  local won = int(rd("u8", block + (override and RESULT_OVERRIDE_WON or RESULT_WON)) or 0) ~= 0
  if rule.win_only and not won then
    info(string.format("match %s (difficulty %d), rule %s: not won %d-%d, the game's EXP (wins only)", name, difficulty, rule.key, f, a))
    return
  end
  local rank = Exp.rank_of(won, f, a, VRFW.match.unranked.on())
  local rank_rate = Exp.rank_rate(rule, rank)
  local rival = team_level(members(party, 1 - user))
  if not rival then
    warn(string.format("match %s: the rival team's level is not readable: the game's EXP", name))
    return
  end
  -- the user's entries: match handle -> { address, game EXP }
  local entry = {}
  for i = 0, ENTRY_COUNT - 1 do
    local at = block + ENTRIES + i * ENTRY_SIZE
    local h = rd("u32", at)
    if h and h ~= 0 then entry[h] = { at = at + ENTRY_EXP, exp = rd("u32", at + ENTRY_EXP) or 0 } end
  end
  local list, top = {}, 0
  for _, m in ipairs(members(party, user)) do
    local e = entry[m.match]
    if e then
      list[#list + 1] = { m = m, e = e }
      if e.exp > top then top = e.exp end
    end
  end
  local written, lines, total, old_total = {}, {}, 0, 0
  local cap = rule.to_level_cap and Exp.level_cap(need) or nil
  for _, p in ipairs(list) do
    local ok, rec = pcall(VRFW.character.record, p.m.saved)
    local exp = p.e.exp
    old_total = old_total + p.e.exp
    if ok and type(rec) == "table" and tonumber(rec.level) and rec.addr then
      local line
      exp, line = Exp.player_exp(rule, need, { level = int(rec.level), exp = u32(rd("u32", rec.addr + RECORD_EXP) or 0),
        rate = (rates and rates[int(rec.rarity or -1)]) or 1, game_exp = p.e.exp, top = top, rival = rival,
        rank_rate = rank_rate, cap = cap }, EXP_MAX)
      exp = int(exp)
      lines[#lines + 1] = hex(p.m.saved) .. " " .. line
    else
      lines[#lines + 1] = string.format("%s: record not readable, the game's %d EXP", hex(p.m.saved), exp)
    end
    if exp ~= p.e.exp and not VRFW.memory.write("u32", p.e.at, exp) then
      warn(string.format("%s: EXP not writable: the game's %d EXP", hex(p.m.saved), p.e.exp))
      exp = p.e.exp
    end
    written[p.e.at] = exp
    total = total + exp
  end
  VRFW.memory.write("u32", block + TOTAL_EXP, math.min(cap and Exp.EXP_MAX_TO_CAP or EXP_MAX, total))
  LAST = { block = block, game = game, written = written }
  info(string.format("match %s (difficulty %d), rule %s: rival Lv %d, %s %d-%d, rank %s (rate %.2f): %d player(s), EXP %d -> %d",
    name, difficulty, rule.key, rival, won and "won" or "not won", f, a, rank or "none", rank_rate, #list, old_total, total))
  for _, l in ipairs(lines) do info("  " .. l) end
end

-- the passives' match EXP rates (match:exp_gain): every match, after the rule's own EXP
local function rate_passives()
  local ok, rated, why = pcall(VRFW.match.rate_result_exp)
  if not ok or rated == nil then warn("the match EXP rates are not applied (" .. tostring(ok and why or rated) .. ")") end
end

-- a watched match (VRFW.match.watched) teaches the player's team nothing: every entry and the total are 0
local function clear_exp()
  local block = global("MatchExpResultBlock")
  if not block then
    warn("watched match: the result is not readable: the game's match EXP")
    return
  end
  for i = 0, ENTRY_COUNT - 1 do
    Memory.write("u32", block + ENTRIES + i * ENTRY_SIZE + ENTRY_EXP, 0)
  end
  Memory.write("u32", block + TOTAL_EXP, 0)
  info("watched match: no EXP")
end

VRFW.on("hook:" .. HOOK .. ":post", function(ev)
  if VRFW.match.watched.on() then
    clear_exp()
    return nil
  end
  local ok, e = pcall(rewrite)
  if not ok then warn("rewrite failed (" .. tostring(e) .. "): the game's EXP") end
  rate_passives()
  return nil
end)

local function start()
  local ok, done, e = pcall(VRFW.hook.apply, HOOK)
  LIVE = ok and done == true
  if not LIVE then
    warn(string.format("detour %s not installed (%s): the game's match EXP", HOOK, tostring(ok and e or done)))
  else
    info(string.format("on: %d rule(s), the result builder hooked for the match results", #Exp.rules()))
  end
end

pcall(start)
