-- vrfw: order = 750

RivalPlayers = RivalPlayers or {}

local Rivals = VRFW.rivals
local ME = VRFW.match.equipment
local Id = VRFW.ids
local Places = VRFW.formation
local Rows = VRFW.table_files
local TeamConfig = VRFW.teams.config
local info, warn = VRFW.logger("rival_players")

local T_SLOT, T_SET, T_ADD = "VRFW.RivalPassiveSlot", "VRFW.RivalStatSet", "VRFW.RivalStatAdd"
local REQUEST_RIVAL_TEAM = 0xA8
local MEMBER_CARD, MEMBER_SLOT = 0x20, 0x47   -- team_config member row (scripts\team_lineup.lua)
-- the flags and the signal the rule shares with the training mods (library VRFW.rival_players)
local FLAG = VRFW.rival_players.FLAG
local TRAINED_SIGNAL = VRFW.rival_players.TRAINED_SIGNAL

local u32 = Id.unsigned
local ENTRY = 0                        -- requests seen this session (a word of the draw)
local CUR = nil
local VIEW = {}

local rd = VRFW.memory.read

-- The stat ceiling in effect ([limits] stat_max of the framework and the mods), read on first use.
local STAT_MAX = nil
local function stat_max()
  if not STAT_MAX then
    local ok, value = pcall(VRFW.state.get, "VRFW.limits.stat_max")
    if ok and tonumber(value) then
      STAT_MAX = tonumber(value)
    else
      warn("VRFW.limits.stat_max not readable (" .. tostring(value) .. "): rival stats are not capped")
      STAT_MAX = math.huge
    end
  end
  return STAT_MAX
end

-- the rival team of the match: the request's own id, else the game's difficulty row (its first row as a fallback)
local function rival_team(request, game, diff)
  local id = u32(rd("u32", request + REQUEST_RIVAL_TEAM) or 0)
  if id ~= 0 then return id, "request" end
  local team, from = Rows.team(game, diff)
  return team, team ~= 0 and ("game " .. from) or from
end

local function live_cards(id)
  local slice, why = VRFW.catalogue.member_rows(id)
  if not slice then return nil, why end
  local rv = VRFW.memory.read_struct("RandomTeamRecord", slice.record)
  local okR = rv ~= nil
  if not okR or type(rv) ~= "table" then return nil, "team record unreadable" end
  local by_slot = {}
  for _, a in ipairs(slice.rows) do
    local slot, card = rd("u8", a + MEMBER_SLOT), rd("u32", a + MEMBER_CARD)
    if slot and card and card ~= 0 and not TeamConfig.is_staff(slot) and not by_slot[slot] then by_slot[slot] = u32(card) end
  end
  local slots = {}
  for s in pairs(by_slot) do slots[#slots + 1] = s end
  table.sort(slots)
  local out, slot_of = {}, {}
  for _, s in ipairs(slots) do
    out[#out + 1] = by_slot[s]
    slot_of[by_slot[s]] = s
  end
  return out, nil, slot_of, rv.Formation
end

-- { [card] = position of his place in the formation } (players without a place are left out)
local function field_positions(slot_of, formation)
  local out = {}
  local classes = (formation and formation ~= 0) and Places.classes(u32(formation)) or nil
  if classes then
    for card, slot in pairs(slot_of) do out[card] = classes[slot] end
  end
  return out
end

local function clear_flags()
  if not CUR then return end
  for k = 1, CUR.flagged or 0 do
    local card = VRFW.flag(FLAG .. ".card." .. k)
    pcall(VRFW.clear_flag, FLAG .. ".card." .. k)
    pcall(VRFW.clear_flag, FLAG .. ".place." .. k)
    for i = 0, 8 do
      pcall(VRFW.clear_flag, string.format("%s.trained.%d.%d", FLAG, u32(card or 0), i))
      pcall(VRFW.clear_flag, string.format("%s.floor.%d.%d", FLAG, u32(card or 0), i))
    end
  end
  for _, k in ipairs({ "count", "game", "difficulty", "play_mode", "level" }) do pcall(VRFW.clear_flag, FLAG .. "." .. k) end
  for _, card in ipairs(CUR.cards or {}) do
    pcall(VRFW.clear_flag, string.format("%s.archetype.%d", FLAG, card))
    pcall(VRFW.clear_flag, string.format("%s.slots.%d", FLAG, card))
  end
  CUR.flagged = nil
end

local function clear()
  clear_flags()
  if CUR then
    for _, t in ipairs({ T_SLOT, T_SET, T_ADD }) do pcall(VRFW.native.table_clear, t) end
  end
  CUR, VIEW = nil, {}
end

-- [card] = the card's own special (chara_param col 61, the first own passive), read once from the served table
local SPECIALS = nil
local COL_SPECIAL = 61

-- [card] = special of every chara_param row that has one
local function read_specials()
  local out = {}
  local rows = VRFW.table.raw(Rows.file_name("data/common/gamedata/character/chara_param"), "CHARA_PARAM_INFO", { 1, COL_SPECIAL + 1 })
  if type(rows) ~= "table" then error("CHARA_PARAM_INFO not a table") end
  for _, r in ipairs(rows) do
    local id, own = r[1], r[COL_SPECIAL + 1]
    if type(id) == "number" and type(own) == "number" and own ~= 0 then out[u32(id)] = u32(own) end
  end
  return out
end

-- the specials, built once per VM and kept between starts (game data only)
local function prepare_specials()
  if SPECIALS then return SPECIALS end
  local ok, t = pcall(VRFW.derived, "rival_specials", nil, read_specials)
  if ok and type(t) == "table" then
    SPECIALS = t
  else
    SPECIALS = {}
    warn("chara_param not readable: the rival players' specials are not kept (" .. tostring(t) .. ")")
  end
  return SPECIALS
end

local function special_of(card)
  return prepare_specials()[card]
end

-- the position whose list fills a player's slots: his place in the formation, else his card's
local function position_of(card)
  return CUR.field[card] or Rivals.position(card)
end

local function archetype_slots(card, rule, arch)
  local pos, out, used = Rivals.position(card), {}, {}
  local tail = (arch and arch.passives[pos]) or {}
  for k = 1, math.min(#tail, Rivals.SLOTS) do used[tail[k]] = true end
  local room = Rivals.SLOTS - math.min(#tail, Rivals.SLOTS)
  local special = rule.keep_special and special_of(card) or nil
  if special and not used[special] then
    out[1], used[special] = special, true
  end
  for _, id in ipairs((rule.positions and rule.positions[position_of(card)]) or {}) do
    if #out >= room then break end
    if not used[id] then out[#out + 1] = id end
  end
  for k = 1, math.min(#tail, Rivals.SLOTS) do out[#out + 1] = tail[k] end
  return out
end

-- the passives of one card: its own list, else the position passives first and the drawn set's last
local function passives_of(card, rule, set_ids, gen)
  local own = rule.players[card] and rule.players[card].passives
  if own then
    local out = {}
    for k = 1, math.min(#own, Rivals.SLOTS) do out[k] = own[k] end
    return out
  end
  local picks, used = {}, {}
  if set_ids and rule.set_count > 0 then
    local pool = {}
    for k, id in ipairs(set_ids) do pool[k] = id end
    gen:shuffle(pool)
    for k = 1, math.min(rule.set_count, #pool, Rivals.SLOTS) do
      picks[#picks + 1], used[pool[k]] = pool[k], true
    end
  end
  local out = {}
  local room = Rivals.SLOTS - #picks
  for _, id in ipairs((rule.positions and rule.positions[position_of(card)]) or {}) do
    if #out >= room then break end
    if not used[id] then out[#out + 1] = id end
  end
  for _, id in ipairs(picks) do out[#out + 1] = id end
  return out
end

local function write_stats()
  local set_rows, add_rows = {}, {}
  for card, m in pairs(CUR.stat_set) do
    for i, v in pairs(m) do set_rows[#set_rows + 1] = { { card, i }, v } end
  end
  for card, m in pairs(CUR.add) do
    for i, v in pairs(m) do
      if v ~= 0 then add_rows[#add_rows + 1] = { { card, i }, v } end
    end
  end
  local ok1, e1 = pcall(VRFW.native.table_replace, T_SET, nil, set_rows)
  local ok2, e2 = pcall(VRFW.native.table_replace, T_ADD, nil, add_rows)
  if not ok1 then warn(T_SET .. ": " .. tostring(e1)) end
  if not ok2 then warn(T_ADD .. ": " .. tostring(e2)) end
end

local function add_points(card, i, n)
  CUR.add[card] = CUR.add[card] or {}
  CUR.add[card][i] = (CUR.add[card][i] or 0) + n
end

-- The passive slots of rival card `card` under `rule` (his own list, else the rule's archetype / sets / position lists),
-- as slot rows into `slot_rows`; answers his log line.
local function write_card_slots(card, rule, own, fallback, slot_rows)
  local arch = CUR.picks[card] or (fallback and fallback[card]) or nil
  local list
  if rule.archetypes and not own then
    list = archetype_slots(card, rule, arch)
  else
    list = passives_of(card, rule, CUR.set and CUR.set.ids, CUR.gen)
  end
  -- the slot rules of the passive configuration place them: each passive in a slot of its kind, the archetype slots
  -- left filled from the archetype's list, a slot of no use empty (the rule's list as it is while the service is off)
  local service = VRFW.passive_config_service
  local placed, dropped = nil, 0
  if service and service.rival_slots then placed, dropped = service.rival_slots(card, list) end
  if placed then
    list = placed
    if dropped > 0 and not rule.drop_warned then
      rule.drop_warned = true
      warn(string.format("rule %s/%s: %d passive(s) of 0x%08X have no slot of their kind under the slot rules (left out; so are the same of the other players)",
        rule.source, rule.name, dropped, card))
    end
  end
  CUR.slots[card] = {}
  for k, id in ipairs(list) do
    slot_rows[#slot_rows + 1] = { { card, k - 1 }, { id = id, open = id ~= 0 and 1 or 0 } }
    CUR.slots[card][k - 1] = id
  end
  pcall(VRFW.set_flag, string.format("%s.slots.%d", FLAG, card), 1)
  local ids = {}
  for _, id in ipairs(list) do ids[#ids + 1] = string.format("0x%08X", id) end
  return string.format("0x%08X %s%s: passives [%s]", card, Rivals.POSITION_KEY[position_of(card)],
    arch and (" " .. arch.name) or "", table.concat(ids, ", "))
end

-- the slot tables of the running rule (a rule of the rival team's own members alone changes only the cards it names).
local function write_slots()
  local rule, slot_rows, lines = CUR.rule, {}, {}
  local fallback = nil
  if rule.archetypes and next(CUR.picks) == nil then
    local rows = {}
    for _, card in ipairs(CUR.cards) do rows[#rows + 1] = { card = card, pos = Rivals.position(card) } end
    fallback = Rivals.choose(rule, rows)
  end
  for _, card in ipairs(CUR.cards) do
    local own = rule.players[card] and rule.players[card].passives
    if own or not rule.members_only then
      lines[#lines + 1] = write_card_slots(card, rule, own, fallback, slot_rows)
    end
  end
  local ok, e = pcall(VRFW.native.table_replace, T_SLOT, nil, slot_rows)
  if not ok then warn(T_SLOT .. ": " .. tostring(e)) end
  if not CUR.flagged then pcall(VRFW.set_flag, FLAG .. ".count", #CUR.cards) end
  for _, l in ipairs(lines) do info(l) end
end

-- the position code (VRFW.rivals.POSITION_KEY) of a position word, or nil
local function position_code(word)
  for code, key in pairs(Rivals.POSITION_KEY) do
    if key == word then return code end
  end
  return nil
end

-- What the members of team `team` carry as rivals (VRFW.rival_members: the team declaration's member keys
-- `passives`, `training`): { [card] = { passives = { ids }, split = { position = code or nil, level = n or nil, [stat index] = points } } },
-- nil when the team has none (a split position that is no position is left out with a warning).
local function team_members(team)
  local ok, rows = pcall(VRFW.rival_members, u32(team or 0))
  if not ok then
    warn("VRFW.rival_members: " .. tostring(rows))
    return nil
  end
  local out = nil
  for card, row in pairs(type(rows) == "table" and rows or {}) do
    local split = nil
    if type(row.training) == "table" and type(row.training.split) == "table" then
      split = {}
      for i, n in pairs(row.training.split) do split[i] = n end
      local word = row.training.position
      split.position = word and position_code(word) or nil
      split.level = row.training.level
      if word and not split.position then
        warn(string.format("team 0x%08X card 0x%08X: training position %s is no position: his own is used", u32(team), u32(card), tostring(word)))
      end
    end
    out = out or {}
    out[u32(card)] = { passives = (type(row.passives) == "table" and #row.passives > 0) and row.passives or nil, split = split }
  end
  return out
end

-- `rule` with the players of the rival team's own members on top (their passives win over the rule's
-- [[player]] rows, their split by hand goes to the training); a rule of their own when no rule fits the match (members_only: a card without passives of his own
-- keeps the game's).
local function with_members(rule, team, members)
  local out = {}
  for k, v in pairs(rule or { name = "members", source = string.format("team 0x%08X", u32(team)), sets = {}, set_count = 0,
    training = { stats = {} } }) do out[k] = v end
  out.players = {}
  for card, p in pairs(rule and rule.players or {}) do out.players[card] = p end
  for card, m in pairs(members) do
    local p = {}
    for k, v in pairs(out.players[card] or {}) do p[k] = v end
    p.passives = m.passives or p.passives
    p.split = m.split
    out.players[card] = p
  end
  out.training_only = nil
  out.members_only = rule == nil
  return out
end

-- the free miximax and mode change pairs of rival team `team`'s members (team member keys mix_partner / mix_moves) for the Mix slot;
-- 0 drops them
local function name_mix_pairs(team)
  local ok, done, n = pcall(VRFW.extra_slot.rival_mix, u32(team or 0))
  if not ok then
    warn("VRFW.extra_slot.rival_mix: " .. tostring(done))
  elseif done and (n or 0) > 0 then
    info(string.format("team 0x%08X: %d miximax or mode change pair(s) of its members", u32(team), n))
  end
end

-- reads the passive tables over the next frames (defined with the tables below)
local read_passives_ahead

local function apply(request)
  local off = select(2, pcall(VRFW.game.field, "Match.StartRequestInfo"))
  local at = (type(off) == "number" and request and request >= 0x10000) and (request + off) or nil
  local game, diff, mode = ME.match_of(at)
  if not game then
    clear()
    name_mix_pairs(0)
    return
  end
  local team, from = rival_team(request, game, diff)
  local rule = Rivals.rule(game, diff, mode, "rival", u32(team or 0))
  VRFW.time.mark_step("rule")
  clear()
  name_mix_pairs(team)
  -- the generic key Trained of the match's difficulty row (or of its rival team there): the rival comes trained
  local trained = VRFW.rival_keys(u32(game), diff, team)
  -- the rival team's own members (a team made from a team file: their passives and their training split by hand)
  local members = team_members(team)
  local by_hand = false
  for _, m in pairs(members or {}) do
    if m.split then by_hand = true end
  end
  if members then rule = with_members(rule, team, members) end
  if not rule and not trained then return end
  -- a match trained by its difficulty alone: the training, no passives or stats of a rule
  rule = rule or { name = "trained", source = string.format("difficulty %d", diff), players = {}, sets = {}, set_count = 0,
    training = { stats = {} }, training_only = true }
  local cards, why, slot_of, formation = live_cards(team)
  VRFW.time.mark_step("rival team")
  if not cards or #cards == 0 then
    warn(string.format("rule %s/%s: the rival team 0x%08X (%s) of game 0x%08X gives no players (%s): nothing applied",
      rule.source, rule.name, team, from, u32(game), tostring(why or "no member rows")))
    return
  end
  ENTRY = ENTRY + 1
  local gen = VRFW.random("VRFW.rival_players", { game, diff, ENTRY, VRFW.random.int(0, 2147483646) })
  local set = (#rule.sets > 0) and rule.sets[gen:below(#rule.sets) + 1] or nil
  CUR = { rule = rule, cards = cards, set = set, add = {}, stat_set = {}, slots = {}, picks = {}, gen = gen,
    field = field_positions(slot_of, formation) }
  read_passives_ahead()
  for _, card in ipairs(cards) do
    local p = rule.players[card]
    if p and p.stats then CUR.stat_set[card] = p.stats end
    if p and p.points then
      for i, n in pairs(p.points) do add_points(card, i, n) end
    end
  end
  write_stats()
  VRFW.time.mark_step("stats")
  -- the match trains its rivals (key Trained: the CPU spreads every free point) or a member has a split by hand
  local level = (trained or by_hand) and Rows.level(game, diff) or nil
  info(string.format("rule %s/%s applied: game 0x%08X, rival team 0x%08X (%s), %d rival player(s), passive set %s%s",
    rule.source, rule.name, u32(game), team, from, #cards,
    set and set.name or "none", level and (", training Lv " .. level) or ""))
  -- the training: Player Training answers through flags (signal VRFW.rival_players.trained, in this call)
  if level then
    for k, card in ipairs(cards) do
      pcall(VRFW.set_flag, FLAG .. ".card." .. k, card)
      pcall(VRFW.set_flag, FLAG .. ".place." .. k, CUR.field[card] or 0)
      VRFW.rival_players.put_split(k, rule.players[card] and rule.players[card].split)
    end
    pcall(VRFW.set_flag, FLAG .. ".count", #cards)
    pcall(VRFW.set_flag, FLAG .. ".cpu", trained and 1 or 0)
    pcall(VRFW.set_flag, FLAG .. ".game", game)
    pcall(VRFW.set_flag, FLAG .. ".difficulty", diff)
    pcall(VRFW.set_flag, FLAG .. ".play_mode", mode or -1)
    pcall(VRFW.set_flag, FLAG .. ".level", level)
    pcall(VRFW.set_flag, FLAG .. ".team", u32(team))
    CUR.flagged = #cards
    pcall(VRFW.signal, "VRFW.rival_players.training")
    VRFW.time.mark_step("training")
  elseif trained or by_hand then
    warn(string.format("rule %s/%s: game 0x%08X has no class level for difficulty %d: no training", rule.source, rule.name, u32(game), diff))
  end
  if not rule.training_only then write_slots() end
end

-- a stat drained to its floor: its absolute value, on a copy of what the rule's own [[player]] row holds
local function set_floor(card, i, value)
  local m = {}
  for k, v in pairs(CUR.stat_set[card] or {}) do m[k] = v end
  m[i] = value
  CUR.stat_set[card] = m
end

local function take_training()
  if not CUR or not CUR.flagged then return end
  local n = 0
  for _, card in ipairs(CUR.cards) do
    for i = 0, 7 do
      local at_floor = tonumber(VRFW.flag(string.format("%s.floor.%d.%d", FLAG, card, i)))
      local d = tonumber(VRFW.flag(string.format("%s.trained.%d.%d", FLAG, card, i))) or 0
      if at_floor and at_floor > 0 then   -- a missing flag reads 0; a floor is at least 1
        set_floor(card, i, at_floor)
        n = n + 1
      elseif d ~= 0 then
        add_points(card, i, d)
        n = n + 1
      end
    end
    local a = tonumber(VRFW.flag(string.format("%s.archetype.%d", FLAG, card)))
    if a and CUR.rule.archetypes then CUR.picks[card] = CUR.rule.archetypes[a] end
  end
  if CUR.trained then return end
  CUR.trained = true
  write_stats()
  info(string.format("rule %s/%s: training added to %d stat(s)", CUR.rule.source, CUR.rule.name, n))
end

local COPY = {}

local function copy_of(hdl)
  local c = COPY[hdl]
  if c ~= nil then return c or nil end
  local okO, owner = pcall(VRFW.character.owner, hdl)
  if not okO or owner ~= nil then
    COPY[hdl] = false
    return nil
  end
  local ok, stats = pcall(VRFW.native.match_copy_stats, hdl)
  if ok and type(stats) == "table" then
    COPY[hdl] = stats
    return stats
  end
  return nil
end

function RivalPlayers.PageStat(hdl, idx)
  hdl, idx = tonumber(hdl), tonumber(idx)
  if not hdl or not idx or idx < 0 or idx > 6 then return -1 end
  local c = copy_of(hdl)
  if not c then return -1 end
  if not CUR or CUR.view_logged then return c[idx + 1] end
  CUR.view_logged = true
  info(string.format("datos view: chara 0x%08X stat %d shows %d (the match copy)", u32(hdl), idx, c[idx + 1]))
  return c[idx + 1]
end

-- [passive id] = { value, def }, [def] = its archetype (build type), read once: by a job when a rule applies to a
-- match (PASSIVES_JOB: the two files are parsed on a worker thread and walked a stretch per frame), else at the first
-- view. Until 2026-12-11 the first view of a rival player read them in its frame (RivalPlayers.Status 65.9 ms, 49.4 of
-- them the skill/passive file, owner log 21:45:14).
local PASSIVES = nil
local PASSIVES_JOB = "rival players passives"

-- Reads the passive tables into a new table; VRFW.job.step between entries (a job's slice ends there; elsewhere nothing).
local function read_passives()
  local out = {}
  local ok, err = pcall(function()
    local key = Rows.file_name("data/common/gamedata/skill/passive_skill_config")
    local ids, effects, n = {}, {}, 0
    for _, e in ipairs(VRFW.table.entries(key, { "PASSIVE_SKILL_INFO", "PASSIVE_SKILL_INFO_REF_EFFECT", "PASSIVE_SKILL_EFFECT" }, true)) do
      if e.name == "PASSIVE_SKILL_INFO" then
        n = n + 1
        ids[n] = u32(e[1])
      elseif e.name == "PASSIVE_SKILL_INFO_REF_EFFECT" then
        out[ids[n]] = { first = tonumber(e[1]) or 0 }
      elseif e.name == "PASSIVE_SKILL_EFFECT" then
        effects[#effects + 1] = { u32(e[1]), tonumber(e[2]) or 0 }
      end
      VRFW.job.step()
    end
    for _, p in pairs(out) do
      local x = effects[p.first + 1]
      if x then p.def, p.value = x[1], x[2] end
    end
    local defs, cur = {}, nil
    key = Rows.file_name("data/common/gamedata/soccer/passive_skill_effect_config")
    for _, e in ipairs(VRFW.table.entries(key, { "PASSIVE_SKILL_EFFECT_INFO", "PASSIVE_SKILL_EFFECT_INFO_GRAND_TOTAL_INFO_BUILD_TYPE_ICON_DATA" }, true)) do
      if e.name == "PASSIVE_SKILL_EFFECT_INFO" then
        cur = u32(e[1])
      elseif cur then
        defs[cur] = tonumber(e[1])
      end
    end
    for _, p in pairs(out) do p.build = p.def and defs[p.def] or nil end
  end)
  if not ok then warn("passive tables not readable: " .. tostring(err)) end
  return out
end

local function passives_table()
  if not PASSIVES and VRFW.job.running(PASSIVES_JOB) then VRFW.job.finish(PASSIVES_JOB) end
  if not PASSIVES then PASSIVES = read_passives() end
  return PASSIVES
end

-- the tables the rule's players will show are read over the next frames (a static read: kept for the session)
function read_passives_ahead()
  if PASSIVES or VRFW.job.running(PASSIVES_JOB) then return end
  VRFW.job.start(PASSIVES_JOB, function()
    local t = read_passives()
    if not PASSIVES then PASSIVES = t end
  end)
end

-- the slots of a rival player of the running rule, nil for any other character (cached per handle, this match)
local function view_slots(hdl)
  if not CUR then return nil end
  local card = VIEW[hdl]
  if card == nil then
    card = false
    local okR, rec = pcall(VRFW.character.record, hdl)
    local c = okR and rec and rec.param and u32(rec.param) or 0
    if CUR.slots[c] then
      local okO, owner = pcall(VRFW.character.owner, hdl)
      if not (okO and owner) then card = c end
    end
    VIEW[hdl] = card
  end
  return card and CUR.slots[card] or nil
end

function RivalPlayers.PlateInfo(hdl, slot, field)
  hdl, slot, field = tonumber(hdl), tonumber(slot), tonumber(field)
  if not hdl or not slot or not field or slot >= Rivals.SLOTS then return false end
  local slots = view_slots(hdl)
  if not slots then return false end
  local id = slots[slot]
  if field == 2 then return true, true, id ~= nil end
  if not id then return true, true, 0 end
  if field == 0 then return true, true, id end
  local p = passives_table()[id]
  return true, true, p and p.value or 0
end

-- his archetype, as the game counts it: the build type of his first archetype passive (general passives have none),
-- nil = the game's
local function view_build(hdl)
  local slots = view_slots(hdl)
  if not slots then return nil end
  for slot = 0, Rivals.SLOTS - 1 do
    local p = slots[slot] and passives_table()[slots[slot]]
    if p and p.build then return p.build end
  end
  return nil
end

-- 0x4375DC93(hdl, 36) (the filter's `answers`): the archetype icon of a rival player of the rule
function RivalPlayers.Status(hdl)
  hdl = tonumber(hdl)
  if not hdl then return false end
  local b = view_build(hdl)
  if b == nil then return false end
  return true, b
end

-- 0x2B16FA30(hdl, ...) -> ok, build type: the same answer
function RivalPlayers.Build(hdl)
  hdl = tonumber(hdl)
  if not hdl then return false end
  local b = view_build(hdl)
  if b == nil then return false end
  return true, true, b
end

-- CMND_GET_CHARA_INFO(hdl, 14..21) and 0x4375DC93(hdl, 14..20) after the game (the filters' `answers`): a rival
-- player's stats as the menus read them.
function RivalPlayers.CharaInfo(args, results)
  local hdl, field = tonumber(args and args[1]), tonumber(args and args[2])
  if not hdl or not field then return nil end
  local built = field < 21 and copy_of(hdl) or nil
  if built then
    local k = (type(results[1]) == "boolean") and 2 or 1
    if tonumber(results[k]) then return { [k] = built[field - 13] } end
    return nil
  end
  if not CUR then return nil end
  local card = VIEW[hdl]
  if card == nil then
    card = false
    local okR, rec = pcall(VRFW.character.record, hdl)
    local c = okR and rec and rec.param and u32(rec.param) or 0
    if (CUR.stat_set[c] or CUR.add[c] or CUR.slots[c]) then
      local okO, owner = pcall(VRFW.character.owner, hdl)
      if not (okO and owner) then card = c end
    end
    VIEW[hdl] = card
  end
  if not card then return nil end
  local k = (type(results[1]) == "boolean") and 2 or 1
  local v = tonumber(results[k])
  if not v then return nil end
  local i = field - 14
  local base = (CUR.stat_set[card] and CUR.stat_set[card][i]) or v
  local add = (CUR.add[card] and CUR.add[card][i]) or 0
  local out = math.max(1, math.min(stat_max(), math.floor(base + add)))
  if out ~= v and not CUR.view_logged then
    CUR.view_logged = true
    info(string.format("datos view: chara 0x%08X (card 0x%08X) stat %d %d -> %d (first change of this match)", u32(hdl),
      card, i, v, out))
  end
  return { [k] = out }
end


-- the tables a start_request reads that do not depend on the request: built (or read from the start cache) at load
Rivals.prepare()
Rows.prepare_games()
Places.prepare()
prepare_specials()

VRFW.on("match:start_request", function(ev)
  pcall(VRFW.native.match_copies_clear)
  COPY = {}
  local ok, e = pcall(apply, ev.args and ev.args[2])
  if not ok then warn(tostring(e)) end
end)

VRFW.on("script:signal:" .. TRAINED_SIGNAL, function()
  local ok, e = pcall(take_training)
  if not ok then warn(tostring(e)) end
end)

local function forget_match()
  pcall(VRFW.native.match_copies_clear)
  COPY = {}
  clear()
  name_mix_pairs(0)
end

VRFW.on("match:end", forget_match)
VRFW.on("game:reset", forget_match)
