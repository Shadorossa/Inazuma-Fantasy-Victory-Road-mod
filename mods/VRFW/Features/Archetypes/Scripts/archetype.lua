-- vrfw: order = 20
-- VRFW's scripts of Characters Archetypes: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Which archetypes a team plays with (one, or up to three at once: [[VRFW.ArchetypeRules]]), the charge and the rank of
-- each of a mod's, and what the other readers ask of them (docs/framework/archetype.md).

Archetype = Archetype or {}

local info, warn = VRFW.logger("archetype")

local INVALID = 0xC4DC849A
local N_SLOTS = 5
local N_GAME = 6                     -- the game's builds 0-5; 6 = "Libertad" (Freedom)
local FREEDOM = 6
local MAX_NUMBER = 63

local Id = VRFW.ids
local u32 = Id.unsigned
local Actors = VRFW.players
local Live = VRFW.match.live

local Memory = VRFW.memory
local TableFiles = VRFW.table_files

-- "0x…" / decimal / a number → the number, any other text → crc32 of it
local function id_of(v)
  return Id.parse(v, { hash_names = true })
end

local rd = Memory.read

local DECL = {}          -- number -> archetype
local LIST = {}          -- archetypes in declaration order (the game's six, whose files only say what they do, are not here)
local NUMBERS = nil       -- the listed numbers, ascending (CMND_VRFW_ARCHETYPE_LIST): a mode's own (pick_state) is not

-- the declarations, read by their type wherever they sit
local TYPE = "VRFW.Character.Archetype"

local ARCH_KEYS = { id = true, number = true, label = true, description = true, icon = true, icon_large = true,
  gauge_icon = true, passives = true, rank_charges = true, start_charge = true, pick_state = true,
  pick_value = true, rank_state = true, charge_resource = true, rank_up_text = true, rank_down_text = true,
  effects_text = true }

-- how many archetypes a team plays with ([[VRFW.ArchetypeRules]]); nil = one, picked as the game does
local RULES = nil

local function read_decl(mod, file, a, i)
  local where = string.format("mods/%s/%s: [[add]] #%d", tostring(mod), tostring(file), i)
  for k in pairs(a) do
    if not ARCH_KEYS[k] then return nil, where .. ": unknown key `" .. tostring(k) .. "`" end
  end
  if type(a.id) ~= "string" or not a.id:match("^[a-z0-9_]+$") then return nil, where .. ": id = \"a-z 0-9 _\" is required" end
  local n = tonumber(a.number)
  if not n or n ~= math.floor(n) or n < 0 or n == FREEDOM or n > MAX_NUMBER then
    return nil, string.format("%s %s: number = %s: 7..%d (6 is «Libertad»)", where, a.id, tostring(a.number), MAX_NUMBER)
  end
  if n < N_GAME then return false end
  local pick = nil
  if a.pick_state ~= nil then
    local v = tonumber(a.pick_value)
    if type(a.pick_state) ~= "string" or a.pick_state == "" or not v then
      return nil, where .. " " .. a.id .. ": pick_state = \"<game_state key>\" needs pick_value = <number>"
    end
    pick = { state = a.pick_state, value = v }
  elseif a.pick_value ~= nil then
    return nil, where .. " " .. a.id .. ": pick_value without pick_state"
  end
  if a.rank_state ~= nil and (type(a.rank_state) ~= "string" or a.rank_state == "") then
    return nil, where .. " " .. a.id .. ": rank_state = \"<game_state key>\""
  end
  if a.charge_resource ~= nil and (type(a.charge_resource) ~= "string" or a.charge_resource == "") then
    return nil, where .. " " .. a.id .. ": charge_resource = \"<per = team match resource key>\""
  end
  local ranks = {}
  local charges = a.rank_charges
  if charges == nil and a.rank_state ~= nil then charges = { 1, 2, 3, 4, 5 } end
  if type(charges) ~= "table" or #charges == 0 then return nil, where .. " " .. a.id .. ": rank_charges = [ … ] (ascending charges of ranks 1, 2, …) is required" end
  for j, c in ipairs(charges) do
    c = tonumber(c)
    if not c or c < 0 or (j > 1 and c <= ranks[j - 1]) then return nil, where .. " " .. a.id .. ": rank_charges must be 0 or more, and ascending" end
    ranks[j] = c
  end
  local x = {
    key = tostring(mod) .. "." .. a.id, mod = mod, number = n,
    label = a.label and id_of(a.label) or 0, description = a.description and id_of(a.description) or 0,
    icon = a.icon and id_of(a.icon) or 0, icon_large = a.icon_large and id_of(a.icon_large) or 0,
    gauge_icon = a.gauge_icon and id_of(a.gauge_icon) or 0,
    rank_up_text = a.rank_up_text and id_of(a.rank_up_text) or 0,
    rank_down_text = a.rank_down_text and id_of(a.rank_down_text) or 0,
    effects_text = a.effects_text and id_of(a.effects_text) or 0,
    passives = {}, ranks = ranks, max_charge = ranks[#ranks], start = math.max(0, tonumber(a.start_charge) or 0),
    pick = pick, rank_state = a.rank_state, charge_resource = a.charge_resource,
  }
  x.start = math.min(x.start, x.max_charge)
  for _, p in ipairs(type(a.passives) == "table" and a.passives or {}) do
    local id = id_of(p)
    if id then x.passives[#x.passives + 1] = id end
  end
  return x
end

local function load_decls()
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not ok or type(files) ~= "table" then return end
  local schema = VRFW.declarations.schema(TYPE)
  for _, f in ipairs(files) do
    local d = f.data or {}
    local arr = type(d.add) == "table" and d.add or {}
    for i, a in ipairs(arr) do
      local x, why = read_decl(f.mod, f.file, a, i)
      if x == false then
        -- one of the game's six: the passive engine has its lines, the game its name and its charge
      elseif not x then
        warn(why .. ": left out")
      elseif DECL[x.number] then
        warn(string.format("%s: number %d is %s's already: left out", x.key, x.number, DECL[x.number].key))
      else
        DECL[x.number] = x
        LIST[#LIST + 1] = x
      end
    end
    for _, r in ipairs(schema and VRFW.declarations.records(schema, f, "ArchetypeRules") or {}) do
      if RULES then
        warn(string.format("mods/%s/%s: [[VRFW.ArchetypeRules]]: %s has them already: left out", tostring(f.mod), tostring(f.file), RULES.mod))
      else
        RULES = { mod = f.mod, most = r.most or 1, captain = r.captain_points or 1, least = r.least_points or 1,
          part = r.least_part or 0, option = (r.option or "") ~= "" and (tostring(f.mod) .. "." .. r.option) or nil }
      end
    end
  end
end

load_decls()

local ROWS = {}          -- passive id -> { { def, value } }
local BUILDS = {}        -- effect definition -> { the game's builds it counts for }
local BY_DEF = {}        -- effect definition -> the number of the mod's archetype it counts for

local function number(v)
  if type(v) ~= "number" then return nil end
  if v == math.floor(v) and u32(v) == INVALID then return nil end
  return v
end

local function load_tables()
  local pk = TableFiles.file_name("data/common/gamedata/skill/passive_skill_config")
  local ents = VRFW.table.entries(pk, { "PASSIVE_SKILL_EFFECT", "PASSIVE_SKILL_INFO", "PASSIVE_SKILL_INFO_REF_EFFECT" }, true)
  local rows = {}
  for _, e in ipairs(ents) do
    if e.name == "PASSIVE_SKILL_EFFECT" then rows[#rows + 1] = { u32(e[1]), number(e[2]) or 0 } end
  end
  for i, e in ipairs(ents) do
    if e.name == "PASSIVE_SKILL_INFO" and type(e[1]) == "number" then
      for j = i + 1, math.min(i + 2, #ents) do
        local r = ents[j]
        if r.name == "PASSIVE_SKILL_INFO_REF_EFFECT" then
          local off, cnt = tonumber(r[1]) or 0, tonumber(r[2]) or 0
          local v = {}
          for k = 0, cnt - 1 do
            if rows[off + k + 1] then v[#v + 1] = rows[off + k + 1] end
          end
          if #v > 0 then ROWS[u32(e[1])] = v end
          break
        end
      end
    end
  end
  ents, rows = nil, nil
  local ek = TableFiles.file_name("data/common/gamedata/soccer/passive_skill_effect_config")
  local P = "PASSIVE_SKILL_EFFECT_INFO"
  local ee = VRFW.table.entries(ek, { P, P .. "_GRAND_TOTAL_INFO_BUILD_TYPE_ICON_DATA" }, true)
  local cur
  for _, e in ipairs(ee) do
    if e.name == P then
      cur = {}
      BUILDS[u32(e[1])] = cur
    elseif cur and number(e[1]) then
      cur[#cur + 1] = e[1]
    end
  end
  for _, x in ipairs(LIST) do
    local n = 0
    for _, p in ipairs(x.passives) do
      local r = ROWS[p]
      if r and r[1] then
        BY_DEF[r[1][1]] = x.number
        n = n + 1
      else
        warn(string.format("%s: passive 0x%08X is not in the installed passive_skill_config: it scores nothing", x.key, p))
      end
    end
    x.n_passives = n
  end
end

local PENDING = nil      -- the selector of the pick being counted: { key, side, set, kind }
local PICK = {}          -- selector key -> { { number, points }, … } (the principal first)
local LAST_MENU = nil    -- the last menu pick's key
local logs = 0

local function sel_key(addr)
  local b0, b1, b2, b3 = rd("u8", addr), rd("u8", addr + 1), rd("u8", addr + 2), rd("u8", addr + 3)
  if not b0 then return nil end
  if b3 ~= 0 then return { key = "m" .. tostring(b2), side = b2 } end
  return { key = "d" .. b0 .. "_" .. b1, set = b0, kind = b1 }
end

local function forced_pick(sel)
  if not sel then return nil end
  if sel.side ~= nil then
    local okm, m = pcall(VRFW.match)
    local u = okm and type(m) == "table" and m.user_team or nil
    if u ~= sel.side then return nil end
  end
  for _, x in ipairs(LIST) do
    if x.pick then
      local ok, v = pcall(VRFW.state.get, x.pick.state)
      if ok and tonumber(v) == x.pick.value then return x.number end
    end
  end
  return nil
end

-- the states of VRFW.native_online.state() in an online match
local ONLINE = { host = true, guest = true, observer = true }

-- whether a team plays with more than one archetype now: the option on, and no online match (each PC would pick its own)
local function several()
  if not RULES or RULES.most <= 1 or ONLINE[VRFW.native_online.state()] then return false end
  if RULES.option == nil then return true end
  local v = VRFW.option(RULES.option)
  return v == true or (tonumber(v) or 0) ~= 0
end

local F = VRFW.game.fields({
  captain = "TeamInfo.CaptainHandle", teams = "MatchInfo.Teams", team_size = "MatchTeam", members = "MatchTeam.Members",
  member_count = "Match.TeamMemberSlots", member_size = "MatchTeamMember", member_chara = "MatchTeamMember.Chara",
  member_marks = "MatchTeamMember.Marks", member_position = "MatchTeamMember.Position", archetype_rank = "MatchTeam.ArchetypeRank", archetype_effects = "MatchTeam.ArchetypeEffects",
  table_records = "ArchetypeTable.Records", table_count = "ArchetypeTable.Count", record_size = "ArchetypeRecord",
  record_number = "ArchetypeRecord.Number", up = "ArchetypeRecord.Up", up_count = "ArchetypeRecord.UpCount",
  down = "ArchetypeRecord.Down", down_count = "ArchetypeRecord.DownCount", row_size = "ArchetypeChargeRow",
  row_kind = "ArchetypeChargeRow.Kind", row_seconds = "ArchetypeChargeRow.Seconds", row_seconds_kind = "ArchetypeChargeRow.SecondsKind",
  root_table = "Game.RootArchetypes",
})
if F == nil then warn("the game profile lacks a match team field: the captain counts as any other player") end

-- MatchTeamMember.Marks bit 4: the team's captain.
local CAPTAIN_MARK = 0x10

-- the character handles of the members of match side `side` that `wanted(address of the member)` takes
local function match_charas(side, wanted)
  local out = {}
  local info_at = F and Archetype.match_info()
  if not info_at then return out end
  local members = info_at + F.teams + side * F.team_size + F.members
  for m = 0, F.member_count - 1 do
    local member = members + m * F.member_size
    local chara = rd("u32", member + F.member_chara) or 0
    if chara ~= 0 and wanted(member) then out[#out + 1] = chara end
  end
  return out
end

local function is_staff(member) return VRFW.teams.config.is_staff(rd("u8", member + F.member_position) or 0) end

-- the character handle of the captain of the team the selector names; nil when it has none
local function captain_of(sel)
  if F == nil or sel == nil then return nil end
  if sel.side == nil then
    local team = VRFW.squads.stored_team(sel.set, sel.kind)
    return team and rd("u32", team + F.captain)
  end
  return match_charas(sel.side, function(member) return math.floor((rd("u8", member + F.member_marks) or 0) / CAPTAIN_MARK) % 2 == 1 end)[1]
end

-- The archetypes a team plays with: { { number, points }, … }, the principal first; {} = «Libertad». With more than one
-- at once, `needed` = the points another one needs and `waiting` = the first one that is not in, where there is room.
-- `counts` = the points of each; `own` = those of them its captain carries.
local function pick_of(counts, own)
  local all = {}
  for n, points in pairs(counts) do
    if points > 0 then all[#all + 1] = { number = n, points = points + (own and (own[n] or 0) * (RULES.captain - 1) or 0), captain = own and own[n] or 0 } end
  end
  table.sort(all, function(a, b)
    if a.points ~= b.points then return a.points > b.points end
    if a.captain ~= b.captain then return a.captain > b.captain end
    return a.number < b.number
  end)
  if not own then
    -- one archetype, as the game picks it: a tie is «Libertad»
    if #all == 0 or (all[2] and all[2].points == all[1].points) then return {} end
    return { all[1] }
  end
  local out = { all[1] }
  if #all == 0 then return out end
  out.needed = math.max(RULES.least, math.ceil(all[1].points * RULES.part))
  for i = 2, math.min(#all, RULES.most) do
    if all[i].points >= out.needed then out[i] = all[i] else out.waiting = out.waiting or all[i] end
  end
  return out
end

-- the match part (below) gets the match sides' picks
local MATCH = {}

-- Always on, with or without a mod's archetype: the exec conditions 910 and 16 (archetype.toml) read the sides from here.
do
  VRFW.on("hook:ArchBuildSelector", function(ev)
    local rdi = ev.regs and ev.regs.rdi
    PENDING = rdi and sel_key(rdi) or nil
    return nil
  end)

  VRFW.on("hook:ArchBuildCounts", function(ev)
    local sel = PENDING
    PENDING = nil
    local regs = ev.regs or {}
    local list, rbp = regs.r13, regs.rbp
    if not list or not rbp then return nil end
    local counts = {}
    for b = 0, N_GAME - 1 do counts[b] = rd("u32", rbp + 7 + 4 * b) or 0 end
    local n = rd("u32", list + 8) or 0
    for i = 0, math.min(n, 256) - 1 do
      local e = rd("ptr", list + 0x10 + 8 * i)
      if e and e >= 0x10000 then
        local a = BY_DEF[rd("u32", e) or 0]
        if a then counts[a] = (counts[a] or 0) + (rd("u32", e + 0xC) or 0) end
      end
    end
    local forced = forced_pick(sel)
    local pick = forced and { { number = forced, points = counts[forced] or 0 } } or pick_of(counts, several() and Archetype.carried_points(captain_of(sel)) or nil)
    -- the game takes the first as its own pick: the only count left; a mod's leaves none, which is «Libertad»
    local first = pick[1] and pick[1].number or FREEDOM
    for b = 0, N_GAME - 1 do
      if b ~= first then Memory.write("u32", rbp + 7 + 4 * b, 0) end
    end
    if sel then
      PICK[sel.key] = pick
      if sel.side ~= nil then
        MATCH.set_side(sel.side, pick)
      else
        LAST_MENU = sel.key
        VRFW.signal("VRFW.archetype.rank")
      end
      if logs < 40 and (first > FREEDOM or #pick > 1) then
        logs = logs + 1
        local parts, picked = {}, {}
        for b = 0, MAX_NUMBER do
          if counts[b] and counts[b] > 0 then parts[#parts + 1] = b .. "=" .. counts[b] end
        end
        for _, p in ipairs(pick) do picked[#picked + 1] = string.format("%d%s (%d)", p.number, DECL[p.number] and (" " .. DECL[p.number].key) or "", p.points) end
        info(string.format("pick %s: points {%s} -> %s", sel.key, table.concat(parts, " "), table.concat(picked, ", ")))
      end
    end
    return nil
  end)
end

-- side -> the archetypes it plays with: { number, points, share, charge, rank, gained }, the principal first
local SIDE = {}

-- A game archetype that is a side's first one is the game's own: it keeps the charge. Any other one is counted here, with
-- the game's charge rows and its own counting function.
local GAME_TOP = 5                                            -- the highest rank of a game archetype
local TIMED = { [1] = true, [5] = true, [9] = true, [15] = true }  -- the kinds of charge row that a clock counts

-- the match block of side `side`; nil without a match
local function side_block(side)
  local info_at = F and Archetype.match_info()
  return info_at and info_at + F.teams + side * F.team_size or nil
end

-- the charge rows of game archetype `number`: { up = { at, count }, down = { at, count }, clocks = { { kind, seconds, at } } }
local function charge_rows(number)
  local root = F and rd("ptr", VRFW.game.symbol("Game.Root"))
  local tab = Memory.is_pointer(root) and rd("ptr", root + F.root_table)
  local records = Memory.is_pointer(tab) and rd("ptr", tab + F.table_records)
  if not Memory.is_pointer(records) then return nil end
  for i = 0, rd("u32", tab + F.table_count) - 1 do
    local record = records + i * F.record_size
    if rd("u32", record + F.record_number) == number then
      local out = { up = { at = rd("ptr", record + F.up), count = rd("u32", record + F.up_count) },
        down = { at = rd("ptr", record + F.down), count = rd("u32", record + F.down_count) }, clocks = {} }
      for _, way in ipairs({ out.up, out.down }) do
        for r = 0, way.count - 1 do
          local row = way.at + r * F.row_size
          local kind = rd("u32", row + F.row_kind)
          if TIMED[kind] then
            local form = rd("u8", row + F.row_seconds_kind) == 3 and "f32" or "i32"
            out.clocks[#out.clocks + 1] = { kind = kind, seconds = rd(form, row + F.row_seconds), at = 0 }
          end
        end
      end
      return out
    end
  end
  return nil
end

local function rank_of(x, charge)
  -- a rank given by a game_state key: that value (0..the declared ranks), whatever the charge
  if x.rank_state then
    local ok, v = pcall(VRFW.state.get, x.rank_state)
    v = ok and tonumber(v) or 0
    return math.max(0, math.min(#x.ranks, math.floor(v)))
  end
  local r = 0
  for _, c in ipairs(x.ranks) do
    if charge >= c then r = r + 1 end
  end
  return r
end

-- The charge and the rank archetype `s` starts a match with.
local function kick_off(s, side)
  local x = DECL[s.number]
  if not x then
    s.charge, s.rank = 0, 1
    if s.is_game_own then
      local block = side_block(side)
      s.rank = block and math.max(1, math.min(GAME_TOP, rd("u32", block + F.archetype_rank) or 1)) or 1
    else
      s.rows = charge_rows(s.number)
      -- the three counters of each way
      s.counters = VRFW.memory.buffer(string.format("arch_count_%d_%d", side, s.number), 24)
      for at = 0, 20, 4 do Memory.write("u32", s.counters + at, 0) end
    end
    s.gained = s.rank - 1
    return
  end
  s.charge = x.start
  s.rank = rank_of(x, x.start)
  s.gained = x.rank_state and s.rank or 0
end

-- The state keys of a side (other mods and the native readers), by place in its list.
local PLACES = { "VRFW.archetype.team", "VRFW.archetype.second", "VRFW.archetype.third" }
local RANKS = { "VRFW.archetype.rank", "VRFW.archetype.second_rank", "VRFW.archetype.third_rank" }

local IN_TABLE = { [0] = {}, [1] = {} }   -- side -> { table, key } of its entries in the native tables

-- the bits of the whole number `n` as a f32
local function float_bits(n)
  if n == 0 then return 0 end
  local exponent = 0
  while n >= 2 ^ (exponent + 1) do exponent = exponent + 1 end
  return math.floor((exponent + 127 + n / 2 ^ exponent - 1) * 2 ^ 23)
end

local function publish(side)
  local list = SIDE[side] or {}
  for i, key in ipairs(PLACES) do
    VRFW.state.set(key .. side, list[i] and list[i].number or (i == 1 and SIDE[side] and FREEDOM or nil))
    VRFW.state.set(RANKS[i] .. side, list[i] and list[i].rank or nil)
  end
  for _, entry in ipairs(IN_TABLE[side]) do VRFW.native.table_set(entry[1], entry[2], nil) end
  IN_TABLE[side] = {}
  local function put(name, key, value)
    table.insert(IN_TABLE[side], { name, key })
    VRFW.native.table_set(name, key, value)
  end
  for _, s in ipairs(list) do
    -- the exec conditions 910 and 16 (ArchIsTeamBuild) find the side and the number, as an integer or as a float
    for _, held in ipairs({ s.number, float_bits(s.number) }) do put("Archetype.Team", { side, held }, 1) end
    -- the game's rank-scaled effects (rank_effects.toml) of a game archetype the side block does not hold
    if s.number < N_GAME and not s.is_game_own then put("Archetype.Rank", { side, s.number }, s.rank) end
  end
  -- the readers of the rank (the passive engine's archetype blocks, the menus) work their answers out again
  VRFW.signal("VRFW.archetype.rank")
end

--- What side `side` has of archetype `number`: { number, points, share, charge, rank, gained } (`share` = its part of the
--- team effect, `gained` = the ranks it went up since kick-off); nil when it does not play with it.
function Archetype.of(side, number)
  for _, s in ipairs(SIDE[side] or {}) do
    if s.number == number then return s end
  end
  return nil
end

-- With more than one, the lines of each give its part (game_archetypes.toml): the level effects the game wrote for its
-- own first one into side block `block` are taken out. At the pick (the match preparation may set its level before it)
-- and after each level the game sets (read_own).
local function drop_game_effects(side, block)
  local list = SIDE[side]
  if block and list and #list > 1 and list[1].is_game_own then Memory.write("u32", block + F.archetype_effects, 0) end
end

MATCH.set_side = function(side, pick)
  if side ~= 0 and side ~= 1 then return end
  local now, same = SIDE[side], SIDE[side] ~= nil and #SIDE[side] == #pick
  for i, p in ipairs(pick) do same = same and now[i].number == p.number end
  if same then
    for i, p in ipairs(pick) do now[i].points = p.points end
    return
  end
  local list = {}
  for i, p in ipairs(pick) do
    list[i] = { number = p.number, points = p.points, share = 1 / #pick, charge = 0, rank = 0, gained = 0, is_game_own = i == 1 and p.number < N_GAME }
    kick_off(list[i], side)
  end
  SIDE[side] = list
  drop_game_effects(side, side_block(side))
  VRFW.signal("VRFW.archetype.pick")
  publish(side)
end

--- Adds `amount` to the charge of archetype `number` of side `side` (what `why` says did it).
function Archetype.charge(side, number, amount, why)
  local s, x = Archetype.of(side, number), DECL[number]
  if not s or not x or x.rank_state then return end
  local c = math.max(0, math.min(x.max_charge, s.charge + amount))
  if c == s.charge then return end
  s.charge = c
  local r = rank_of(x, c)
  if r ~= s.rank then
    info(string.format("side %d %s: %s -> charge %g, rank %d -> %d", side, x.key, why, c, s.rank, r))
    s.rank, s.gained = r, math.max(0, r - rank_of(x, x.start))
    publish(side)
  end
end

-- The rank of game archetype `s` of side `side` is now `rank`.
local function set_game_rank(side, s, rank, why)
  rank = math.max(1, math.min(GAME_TOP, rank))
  if rank == s.rank then return end
  info(string.format("side %d game archetype %d: %s, rank %d -> %d", side, s.number, why, s.rank, rank))
  s.rank, s.gained = rank, rank - 1
  publish(side)
end

-- `amount` (x 10000) more of the charge kind `kind` for the game archetype `s`, as the game counts it for a side's own:
-- the rows up below the highest rank, the rows down above the first.
local function count_charge(side, s, kind, amount)
  if not s.rows then return end
  local ask = VRFW.memory.buffer("arch_ask", 0x28)
  local function steps(way, counters)
    Memory.write("u32", ask + 0x10, kind)
    Memory.write("i32", ask + 0x14, amount)
    Memory.write("ptr", ask, ask + 0x10)
    Memory.write("ptr", ask + 8, ask + 0x14)
    Memory.write("ptr", ask + 0x18, way.at)
    Memory.write("u32", ask + 0x20, way.count)
    return VRFW.call("ArchChargeSteps", ask, counters, ask + 0x18)
  end
  local change = 0
  if s.rank < GAME_TOP then change = change + steps(s.rows.up, s.counters) end
  if s.rank > 1 then change = change - steps(s.rows.down, s.counters + 12) end
  if change ~= 0 then set_game_rank(side, s, s.rank + change, string.format("its charge rule %d gives %+d", kind, change)) end
end

-- the game archetypes of side `side` that are counted here
local function counted(side)
  local out = {}
  for _, s in ipairs(SIDE[side] or {}) do
    if not DECL[s.number] and not s.is_game_own then out[#out + 1] = s end
  end
  return out
end

-- the rank the game's charge gave to the first archetype of side `side`, from its block at `block`
local function read_own(side, block)
  local list = SIDE[side]
  if not block or not list or not list[1] or not list[1].is_game_own then return end
  set_game_rank(side, list[1], rd("u32", block + F.archetype_rank), "the game's charge")
  drop_game_effects(side, block)
end

-- `amount` (x 10000) of charge kind `kind` for every game archetype of side `side` that is counted here
local function count_all(side, kind, amount)
  for _, s in ipairs(counted(side)) do count_charge(side, s, kind, amount) end
end

-- the clocks of kind `kind` of side `side` start again
local function restart_clocks(side, kind)
  for _, s in ipairs(counted(side)) do
    for _, clock in ipairs(s.rows and s.rows.clocks or {}) do
      if clock.kind == kind then clock.at = 0 end
    end
  end
end

-- The charge kinds of «Breach»: a breach or a save happened, and the seconds without one.
local BREACH, NO_BREACH = 7, 5
local ONE = 10000
local IS_TELLING = false   -- the hooks below are answered here

-- What the game does when a side breaks through or saves, for a mod's event that stands for it: the same charge rows and
-- clocks, for its own archetype and for the ones counted here.
local function breach(side)
  if side ~= 0 and side ~= 1 then return end
  local amount = VRFW.memory.buffer("arch_amount", 4)
  Memory.write("i32", amount, ONE)
  IS_TELLING = true
  local ok, why = pcall(function()
    VRFW.call("ArchCharge", side, BREACH, amount)
    VRFW.call("ArchTimerRestart", side, NO_BREACH)
  end)
  IS_TELLING = false
  if not ok then warn("breach: " .. tostring(why)) end
  read_own(side, side_block(side))
  count_all(side, BREACH, ONE)
  restart_clocks(side, NO_BREACH)
end

-- A side whose archetype takes its charge from a team gauge (charge_resource): the charge is the gauge's value of that
-- side (read through one of its players), within 0..the last rank charge.
local function charge_from_resource(side, x)
  for _, a in ipairs(Actors.list()) do
    if a.team == side then
      local ok, v = pcall(VRFW.resource.get, x.charge_resource, a.handle)
      if ok and type(v) == "table" and type(v.cur) == "number" then
        local s = Archetype.of(side, x.number)
        local c = math.max(0, math.min(x.max_charge, v.cur))
        if s and math.abs(c - s.charge) > 1e-6 then Archetype.charge(side, x.number, c - s.charge, x.charge_resource) end
      end
      return
    end
  end
end

local function reset_match()
  for side = 0, 1 do
    if SIDE[side] then
      for _, s in ipairs(SIDE[side]) do kick_off(s, side) end
      publish(side)
    end
  end
end

local BUF_ID, BUF_VER, BUF_OUT

-- the passives a match player carries (5 slots, 0 = none), read as the match builder does
local function slot_ids(chara)
  if not chara or chara == 0 then return nil end
  local rec = VRFW.character.record(chara)
  if not rec then return nil end
  if not BUF_ID then
    BUF_ID = VRFW.memory.buffer("arch_pid", 4)
    BUF_VER = VRFW.memory.buffer("arch_pver", 4)
    BUF_OUT = VRFW.memory.buffer("arch_pout", 8)
  end
  local out = {}
  for k = 0, N_SLOTS - 1 do
    out[k + 1] = 0
    local ok, unlocked = pcall(VRFW.call, "ArchPassiveUnlocked", chara, k, 1)
    if ok and unlocked ~= 0 then
      VRFW.memory.write("u32", BUF_ID, 0)
      if pcall(VRFW.call, "ArchPassiveId", BUF_ID, chara, k, 1) then
        local id = rd("u32", BUF_ID) or 0
        if id ~= 0 then
          local v = id
          VRFW.memory.write("u32", BUF_VER, id)
          VRFW.memory.write("ptr", BUF_OUT, 0)
          if pcall(VRFW.call, "ArchPassiveRarity", BUF_OUT, BUF_VER, rec.rarity or 0) then
            local p = rd("ptr", BUF_OUT) or 0
            local x = p >= 0x10000 and (rd("u32", p) or 0) or 0
            if x ~= 0 then v = x end
          end
          out[k + 1] = v
        end
      end
    end
  end
  return out
end

--- The points character `chara` (a handle) gives each archetype with the passives he carries: [number] = points.
function Archetype.carried_points(chara)
  local out = {}
  for _, id in ipairs(slot_ids(chara) or {}) do
    for _, row in ipairs(ROWS[id] or {}) do
      local own = BY_DEF[row[1]]
      for _, n in ipairs(own and { own } or BUILDS[row[1]] or {}) do out[n] = (out[n] or 0) + 1 end
    end
  end
  return out
end

--- Both sides of the running match for the passive engine, which asks with VRFW.call_script: { side 0, side 1 }, each with
--- `captain`, the character handle of its captain (0 without one), and `list`, its archetypes, the first one first: { number,
--- rank, gained, share, gives } (`gained` = the ranks it went up since kick-off, `share` = its part of the team effect,
--- `gives` = whether its lines count: a game archetype on its own gives what the game says, and its lines
--- (Features/Archetypes/game_archetypes.toml) are for a side with several).
function Archetype.sides()
  local out = {}
  for side = 0, 1 do
    local own, list = SIDE[side] or {}, {}
    for i, s in ipairs(own) do
      list[i] = { number = s.number, rank = s.rank, gained = s.gained, share = s.share, gives = DECL[s.number] ~= nil or #own > 1 }
    end
    out[side + 1] = { captain = captain_of({ side = side }) or 0, list = list }
  end
  return out
end

--- The character handles of the managers and the coach of match side `side` (0 / 1), empty while there are none.
function Archetype.staff(side)
  return match_charas(side, is_staff)
end

--- The address of the running match's info; nil without one.
function Archetype.match_info()
  local at = VRFW.game.MatchExpInfo()
  return Memory.is_pointer(at) and at or nil
end

local function start()
  local ok, e = pcall(load_tables)
  if not ok then warn("passive tables not readable: " .. tostring(e) .. " (no points)") end
  local names = {}
  for _, x in ipairs(LIST) do
    names[#names + 1] = string.format("%s = %d (%d passive(s), ranks %s%s)", x.key, x.number, x.n_passives or 0,
      table.concat(x.ranks, "/"), x.charge_resource and (", charge = team gauge " .. x.charge_resource) or "")
  end
  info(string.format("%d archetype(s): %s; pick hooks %s; %s", #LIST, table.concat(names, "; "),
    (VRFW.is_on("ArchBuildSelector") and VRFW.is_on("ArchBuildCounts")) and "on" or "OFF (not installed)",
    RULES and string.format("up to %d at once per team (%s), the captain's passives count x%g", RULES.most, RULES.mod, RULES.captain) or "one per team"))
end

-- A shared empty list for loops over a missing one (read only; no new table per frame).
local EMPTY = {}

-- Always on: the sides are tracked in every match (the exec conditions 910 and 16 read them).
do
  start()
  VRFW.on("match:start", reset_match)

  VRFW.on("match:end", function()
    for side = 0, 1 do
      SIDE[side] = nil
      publish(side)
    end
  end)

  if RULES and F then
    VRFW.on("hook:ArchGameRank:post", function(ev)
      for side = 0, 1 do
        local block = side_block(side)
        if block == ev.args[1] then read_own(side, block) end
      end
      return nil
    end)

    VRFW.on("hook:ArchGameCharge:post", function(ev)
      if not IS_TELLING then count_all(ev.args[1] % 256, ev.args[2], rd("i32", ev.args[3]) or 0) end
      return nil
    end)

    VRFW.on("hook:ArchGameTimer:post", function(ev)
      if not IS_TELLING then restart_clocks(ev.args[1] % 256, ev.args[2]) end
      return nil
    end)

    -- another mod's event that stands for a breach or a save of the team of its player
    VRFW.on("script:signal:VRFW.archetype.breach", function(ev)
      if ev.actor then breach(ev.actor.team) end
    end)
  end

  -- The charge clocks of the rank rules (sides with more than one staff member) for `dt` live seconds.
  local function run_clocks(dt)
    if not (SIDE[0] and #SIDE[0] > 1) and not (SIDE[1] and #SIDE[1] > 1) then return end
    for side = 0, 1 do
      for _, s in ipairs(SIDE[side] or EMPTY) do
        for _, clock in ipairs(s.rows and s.rows.clocks or EMPTY) do
          clock.at = clock.at + dt
          if clock.at >= clock.seconds then
            clock.at = 0
            count_charge(side, s, clock.kind, math.floor(clock.seconds * 10000))
          end
        end
      end
    end
  end

  local clocks = RULES and F
  local by_resource = {}
  for _, x in ipairs(LIST) do
    if x.charge_resource and not x.rank_state then by_resource[#by_resource + 1] = x end
  end
  -- One frame subscriber for both jobs: the clocks and the charges from a resource, only on live frames.
  if clocks or #by_resource > 0 then
    VRFW.on("frame:tick", function(ev)
      local dt = Live.live_time_step(ev.match)
      if dt <= 0 then return end
      if clocks then run_clocks(dt) end
      for side = 0, 1 do
        for _, x in ipairs(by_resource) do
          if Archetype.of(side, x.number) then charge_from_resource(side, x) end
        end
      end
    end)
  end
end

local E = VRFW.entries

local EXEC_ENTRY = "Passive.ResolveExecCondition"
local EXEC_TABLE = "Passive.ExecCondition"
local PASSIVE_ENTRIES = {
  { "Passive.TeamPassiveId", { "Passive.SlotsOff", "Passive.SlotChoice", "Passive.OwnSlot" } },
  { "Passive.TeamPassiveUnlocked", { "Passive.SlotsOff", "Passive.SlotUnlock", "Passive.AllOpen", "Passive.OwnOpen" } },
  { "Passive.SignatureSlotId", { "Passive.SignatureSlot", "Passive.SignatureOnly" } },
  { "Passive.SignaturePieceOpen", { "Passive.SignatureOpen", "Passive.SignatureOnly" } },
  { "Passive.RarityVersion", { "Passive.RarityTwin", "Chara.EffectiveRarity" } },
  { "Passive.RarityValue", { "Chara.EffectiveRarity" } },
}

local function shared_entries()
  local owner, parts = {}, {}
  local function take(label, ids)
    local shown = {}
    for _, id in ipairs(ids) do
      shown[#shown + 1] = tostring(id)
      if owner[id] then
        warn(string.format("exec condition %d: answered by %s and by %s: %s runs first and wins (one subscriber per id)",
          id, owner[id], label, owner[id]))
      else
        owner[id] = label
      end
    end
    return #shown > 0 and table.concat(shown, ", ") or "ids set by its scripts"
  end
  local own = nil
  -- the mods' own detours (not migrated yet) run first, then VRFW's detour
  for _, s in ipairs(E.run_order(E.declarers(EXEC_ENTRY))) do
    if s.mod == VRFW.mod then
      own = s
    else
      parts[#parts + 1] = string.format("%s [%s] (own detour%s)", E.label(s), take(E.label(s), E.answered_values(s.decl, 1)),
        s.decl.game == nil and ", inline signature" or "")
    end
  end
  for _, m in ipairs(E.exporters(EXEC_TABLE)) do
    local label = m .. "/" .. EXEC_TABLE
    parts[#parts + 1] = string.format("%s [%s]", label, take(label, E.table_keys(m, EXEC_TABLE)))
  end
  if own then parts[#parts + 1] = string.format("%s [%s]", E.label(own), take(E.label(own), E.answered_values(own.decl, 1))) end
  info(string.format("exec conditions (%s), run order: %s > game%s", EXEC_ENTRY, table.concat(parts, " > "),
    E.reference() and "" or " (reference profile not readable: inline declarations not matched)"))
  for _, e in ipairs(PASSIVE_ENTRIES) do
    local name, tables = e[1], e[2]
    local others = {}
    for _, s in ipairs(E.run_order(E.declarers(name))) do
      if s.mod ~= VRFW.mod then others[#others + 1] = E.label(s) end
    end
    local data = {}
    for _, t in ipairs(tables) do
      local ex = E.exporters(t)
      if #ex > 0 then data[#data + 1] = t .. " <- " .. table.concat(ex, ", ") end
    end
    info(string.format("passive entry %s: %s%s; exported data: %s", name,
      #others > 0 and (table.concat(others, " > ") .. " (own detour, before VRFW's) > ") or "",
      "VRFW", #data > 0 and table.concat(data, "; ") or "none (the game's answer)"))
  end
end

do
  local ok, e = pcall(shared_entries)
  if not ok then warn("shared passive entries not reported: " .. tostring(e)) end
end

-- the pick of team `party` of set `dock`, or of the last team a menu asked for
local function menu_pick(dock, party)
  local key = LAST_MENU
  if dock ~= nil and party ~= nil then key = "d" .. math.floor(tonumber(dock) or 0) .. "_" .. math.floor(tonumber(party) or 0) end
  return key and PICK[key]
end

-- The rank of archetype `number` at kick-off (a game's: its rank 1).
local function first_rank(number)
  local x = DECL[number]
  return x and (x.rank_state and 0 or rank_of(x, x.start)) or 1
end

-- n, share, then number, points, rank of each place: -1, 0, 0 for an empty one
local function list_answer(list, rank)
  local out = { #list, math.max(1, #list) }
  for i = 1, #PLACES do
    local s = list[i]
    out[#out + 1] = s and s.number or -1
    out[#out + 1] = s and s.points or 0
    out[#out + 1] = s and rank(s) or 0
  end
  return table.unpack(out)
end

-- CMND_VRFW_ARCHETYPE_TEAM(dock, party) -> the principal's number (-1 = not picked yet), its points
function Archetype.CmdTeam(dock, party)
  local p = menu_pick(dock, party)
  if not p then return -1, 0 end
  return p[1] and p[1].number or FREEDOM, p[1] and p[1].points or 0
end

-- CMND_VRFW_ARCHETYPE_TEAM_LIST(dock, party): the archetypes of a team in the menus, with their rank at kick-off
function Archetype.CmdTeamList(dock, party)
  return list_answer(menu_pick(dock, party) or {}, function(s) return first_rank(s.number) end)
end

-- CMND_VRFW_ARCHETYPE_TEAM_POINTS(dock, party) -> the points a whole team can have, the points a second or a third
-- archetype needs (0: one at most), then the first archetype that is not in yet: its number (-1 = none) and points
function Archetype.CmdTeamPoints(dock, party)
  local p = menu_pick(dock, party)
  if not p or not p.needed then return 0, 0, -1, 0 end
  local starters, captain, staff = VRFW.call_script("VRFW.passive_config_service.archetype_slots")
  local most = starters + captain * (RULES.captain - 1) + staff
  return most, p.needed, p.waiting and p.waiting.number or -1, p.waiting and p.waiting.points or 0
end

-- CMND_VRFW_ARCHETYPE_MATCH(side) -> the principal's number, rank, charge, highest charge
function Archetype.CmdMatch(side)
  local list = SIDE[math.floor(tonumber(side) or -1)]
  if not list then return -1, 0, 0, 0 end
  local s = list[1]
  if not s then return FREEDOM, 0, 0, 0 end
  local x = DECL[s.number]
  return s.number, s.rank, s.charge, x and x.max_charge or 0
end

-- CMND_VRFW_ARCHETYPE_MATCH_LIST(side): the archetypes of a match side, with their rank now
function Archetype.CmdMatchList(side)
  return list_answer(SIDE[math.floor(tonumber(side) or -1)] or {}, function(s) return s.rank end)
end

-- CMND_VRFW_ARCHETYPE_INFO(build) -> ok, name text id, description text id, icon, large icon, gauge icon, rank-up text
-- id, rank-down text id, effects text id, ranks, rank at kick-off
function Archetype.CmdInfo(build)
  local x = DECL[math.floor(tonumber(build) or -1)]
  if not x then return false, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 end
  return true, x.label, x.description, x.icon, x.icon_large, x.gauge_icon, x.rank_up_text, x.rank_down_text,
    x.effects_text, #x.ranks, first_rank(x.number)
end

-- CMND_VRFW_ARCHETYPE_MOST() -> how many archetypes a team can play with now (1: a single one)
function Archetype.CmdMost()
  return several() and RULES.most or 1
end

-- CMND_VRFW_ARCHETYPE_LIST(i) -> the number of the i-th listed archetype (1-based, ascending numbers), -1 past the last.
-- An archetype its mode picks itself (pick_state) is not listed: no team plays it by its players (archetype.md §6).
function Archetype.CmdList(i)
  if not NUMBERS then
    NUMBERS = {}
    for _, x in ipairs(LIST) do
      if not x.pick then NUMBERS[#NUMBERS + 1] = x.number end
    end
    table.sort(NUMBERS)
  end
  return NUMBERS[math.floor(tonumber(i) or 0)] or -1
end
