--- Advanced: Library: series, eras, teams and crest ranks from the game tables.

local Id = VRFW.ids

local M = {}

local u32 = Id.unsigned
local STEP = 100000
--- Internal: Size of one rank band (100000) in the sort ranks.
M.STEP = STEP
--- Internal: Sort rank answered when an item has no rank; sorts after every ranked item.
M.NO_RANK = 10 * STEP + STEP - 1

-- the declarations this library reads, each by its type wherever it sits
local CREST_TYPE, TAG_TYPE, EMBLEM_COLOUR_TYPE = "VRFW.Team.Crest", "VRFW.Team.Tag", "VRFW.Team.EmblemColour"
local SERIES_TABLE, BELONG_TABLE, EMBLEM_TABLE, TEAM_TABLE, CHARA_TABLE = "character/chara_series", "character/belong_team",
  "item/item_emblem", "team/team", "character/chara_base"
-- The team and emblem tables are read on a worker thread from the first script that loads this library, so a screen's
-- first answer finds them parsed (until 2026-12-11 the first kit crest read the team table in its frame: KitCrest
-- 34.6 ms, 24.1 of them team/team; BattleBayPersonalDocks 14.7 ms of it, owner log 2026-12-11).
VRFW.table.read_ahead(TEAM_TABLE)
VRFW.table.read_ahead(EMBLEM_TABLE)
--- Advanced: The game's character table (one row per character), as VRFW.table reads it.
M.CHARA_TABLE = CHARA_TABLE

local function crc(s)
  local f = VRFW.crc32 or (VRFW.ui and VRFW.crc32)
  return f and f(s) or 0
end

-- the first present value of `row` among `names` (schema name, then the file's own field name)
local function col(row, ...)
  for i = 1, select("#", ...) do
    local v = row[select(i, ...)]
    if v ~= nil then return v end
  end
  return nil
end

local trim = VRFW.strings.trim

--- Advanced: A number, "0x..." text or name (its crc32) as an id; nil when unusable.
function M.id_value(v)
  return Id.parse(v, { hash_names = true })
end

local function rows_of(tbl)
  local ok, rows = pcall(VRFW.table.rows, tbl)
  return ok and type(rows) == "table" and rows or {}
end

local SERIES = nil
--- Advanced: The series table, read once.
function M.series()
  if SERIES then return SERIES end
  SERIES = {}
  for _, r in ipairs(rows_of(SERIES_TABLE)) do
    local id = u32(col(r, "chara_series_id", "charaSeriesId"))
    if id ~= 0 then
      SERIES[#SERIES + 1] = { id = id, ty = u32(col(r, "chara_series_type", "charaSeriesType")),
        name_text = u32(col(r, "chara_series_name_text_id", "charaSeriesNameTextId")) }
    end
  end
  return SERIES
end

-- the belong table's layout and rows, read once
local B = nil
local function belong()
  if B then return B end
  B = { types = {}, eras = {}, rows = {}, by_id = {}, type_era = {}, era_type = {} }
  local nums, emblem_cols, kit_cols = {}, {}, {}
  local ok_cols, cols = pcall(VRFW.table.columns, BELONG_TABLE)
  for i, n in ipairs(ok_cols and type(cols) == "table" and cols or {}) do
    local x = n:match("^teamNumber_(.+)$") or n:match("^team_number_(.+)$")
    if x then
      nums[#nums + 1] = i
      B.types[#B.types + 1] = { name = x:lower() }
    end
    local e = n:match("^team_emblem_id_(.+)$") or n:match("^teamEmblemId_(.+)$")
    if e then
      emblem_cols[#emblem_cols + 1] = i
      B.eras[#B.eras + 1] = { name = e:lower() }
    end
    local k = n:match("^team_kit_(.+)$") or n:match("^teamKit_(.+)$")
    if k then kit_cols[#kit_cols + 1] = { era = k:lower(), col = i } end
  end
  for k, t in ipairs(B.types) do
    for ei, e in ipairs(B.eras) do
      if t.name:sub(1, #e.name) == e.name or (#t.name >= 3 and e.name:find(t.name:sub(1, 3), 1, true)) then
        B.type_era[k] = ei
        t.era = ei
        if B.era_type[ei] == nil then B.era_type[ei] = k end
        break
      end
    end
  end
  for ei, e in ipairs(B.eras) do e.first_type = B.era_type[ei] end
  local era_index = {}
  for ei, e in ipairs(B.eras) do era_index[e.name] = ei end
  for _, r in ipairs(rows_of(BELONG_TABLE)) do
    local id = u32(col(r, "belong_team_id", "belongTeamId"))
    if id ~= 0 then
      local numbers, emblems, kits = {}, {}, {}
      for k, i in ipairs(nums) do
        local v = r[i]
        numbers[k] = type(v) == "number" and v > 0 and v or 0
      end
      for ei, i in ipairs(emblem_cols) do emblems[ei] = u32(r[i]) end
      for _, c in ipairs(kit_cols) do
        local ei = era_index[c.era]
        if ei then kits[ei] = u32(r[c.col]) end
      end
      local row = { id = id, name_text = u32(col(r, "team_name_text_id", "teamNameTextId")), numbers = numbers,
        emblems = emblems, kits = kits }
      B.rows[#B.rows + 1] = row
      if B.by_id[id] == nil then B.by_id[id] = row end
    end
  end
  return B
end

--- Advanced: The series types of the belong table.
function M.series_types() return belong().types end
--- Internal: The eras of the belong table.
function M.eras() return belong().eras end
--- Advanced: The era of series type `k`.
function M.era_of_type(k) return belong().type_era[k] end
--- Advanced: The first series type of era `era`.
function M.first_type_of_era(era) return belong().era_type[era] end
--- Advanced: Every row of the belong table.
function M.teams() return belong().rows end
--- Advanced: The belong row of team `id`; nil when it has none.
function M.team(id) return belong().by_id[u32(id)] end

--- Internal: The sort rank of team `team` in series type `k`.
function M.team_rank(team, k)
  local row = belong().by_id[u32(team)]
  local n = row and k and row.numbers[k]
  if not k then return M.NO_RANK end
  if n and n > 0 then return k * STEP + math.min(n, STEP - 1) end
  return k * STEP
end

-- a crest ranks by the earliest series of its own era the team exists in, else by the team's earliest series
local CREST_RANK = nil
--- Internal: The sort rank of crest `emblem`; `M.NO_RANK` when it has none.
function M.crest_rank(emblem)
  if not CREST_RANK then
    CREST_RANK = {}
    local b = belong()
    for _, row in ipairs(b.rows) do
      for ei, e in ipairs(row.emblems) do
        if e ~= 0 and CREST_RANK[e] == nil then
          local best, any
          for k = 1, #b.types do
            local n = row.numbers[k]
            if n > 0 then
              local rank = k * STEP + math.min(n, STEP - 1)
              if not any then any = rank end
              if b.type_era[k] == ei and not best then best = rank end
            end
          end
          CREST_RANK[e] = best or any or M.NO_RANK
        end
      end
    end
  end
  return CREST_RANK[u32(emblem)] or M.NO_RANK
end

local CHARA_RANK = {}
--- Advanced: The sort rank of character `base`.
function M.character_rank(base)
  base = u32(base)
  local r = CHARA_RANK[base]
  if r then return r end
  r = M.NO_RANK
  local ok, c = pcall(VRFW.character.character, base)
  if ok and type(c) == "table" then
    local k = math.floor(tonumber(c.series) or 0)
    if k > 0 then
      local n = STEP - 1
      for _, t in ipairs(c.teams or {}) do
        local row = belong().by_id[u32(t)]
        local v = row and row.numbers[k]
        if v and v > 0 and v < n then n = v end
      end
      r = k * STEP + n
    end
  end
  CHARA_RANK[base] = r
  return r
end

local EMBLEMS = nil
local function emblem_table()
  if EMBLEMS then return EMBLEMS end
  EMBLEMS = { keys = {}, by_key = {} }
  local ok, rows = pcall(VRFW.table.rows, EMBLEM_TABLE)
  if not ok or type(rows) ~= "table" then return EMBLEMS end
  local ids, n = {}, 0
  for _, r in ipairs(rows) do
    local id = u32(col(r, "id"))
    if id ~= 0 then
      ids[id] = true
      n = n + 1
      if type(r.key) == "string" and r.key ~= "" then
        EMBLEMS.keys[id] = r.key
        EMBLEMS.by_key[r.key] = id
      end
    end
  end
  if n > 0 then EMBLEMS.ids = ids end
  return EMBLEMS
end

--- Advanced: Every emblem the player can have, as a set (emblem id -> true), without the ones the mods take out of the
--- game (VRFW.item.hidden); nil when the emblem table is not readable.
function M.emblem_ids()
  local t = emblem_table()
  if t.ids and not t.shown then
    local hidden = VRFW.item.hidden_set()
    t.shown = {}
    for id in pairs(t.ids) do
      if not hidden[id] then t.shown[id] = true end
    end
  end
  return t.shown
end
--- Advanced: The key name of emblem `emblem`; nil when unknown.
function M.emblem_key(emblem) return emblem_table().keys[u32(emblem)] end

local function usable(id)
  local ids = emblem_table().ids
  return (id or 0) ~= 0 and (ids == nil or ids[id] == true)
end
--- Internal: True when `id` is a nonzero emblem id known to the emblem table.
M.usable_emblem = usable

--- Internal: The crest of team `team` in every era, as a table.
function M.era_crests(team)
  local row = belong().by_id[u32(team)]
  return row and row.emblems or {}
end

local DECLARED = nil
local function declared()
  if DECLARED then return DECLARED end
  DECLARED = {}
  local ok, files = pcall(VRFW.files.declarations, CREST_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local list = type(f.data) == "table" and f.data.add or nil
    for _, c in ipairs(type(list) == "table" and list or {}) do
      local t = type(c) == "table" and M.id_value(c.team) or nil
      local e = type(c) == "table" and M.id_value(c.emblem) or nil
      if t and e and t ~= 0 and usable(e) and DECLARED[t] == nil then DECLARED[t] = e end
    end
  end
  return DECLARED
end

local NAMED = nil
local function named()
  if NAMED then return NAMED end
  NAMED = { crest = {}, team_ja = {} }
  local texts = VRFW.names.texts("team_text", "ja") or {}
  local function ja(text)
    local s = text ~= 0 and texts[text] or nil
    if type(s) ~= "string" then return nil end
    s = VRFW.names.without_furigana(s)
    return s ~= "" and s or nil
  end
  for _, r in ipairs(rows_of(TEAM_TABLE)) do
    local e = u32(col(r, "emblem") or r[7])
    if usable(e) then
      local nm = ja(u32(col(r, "name_text") or r[4]))
      if nm and NAMED.crest[nm] == nil then NAMED.crest[nm] = e end
    end
  end
  for _, row in ipairs(belong().rows) do
    if NAMED.team_ja[row.id] == nil then NAMED.team_ja[row.id] = ja(row.name_text) or false end
  end
  return NAMED
end

--- Advanced: The crest of team `team` in era `era` (0 = none).
function M.crest(team, era)
  team = u32(team)
  local d = declared()[team]
  if d then return d end
  local e = M.era_crests(team)
  if era and usable(e[era]) then return e[era] end
  local n = named()
  local nm = n.team_ja[team]
  if nm and n.crest[nm] then return n.crest[nm] end
  if era then
    for i = #e, 1, -1 do
      if usable(e[i]) then return e[i] end
    end
  else
    for i = 1, #e do
      if usable(e[i]) then return e[i] end
    end
  end
  return 0
end

local MATCH_TEAMS = nil
-- id -> { crest, name_text, formation } of the team table's teams (the teams a match is played against), read once
local function match_teams()
  if MATCH_TEAMS then return MATCH_TEAMS end
  MATCH_TEAMS = {}
  for _, r in ipairs(rows_of(TEAM_TABLE)) do
    local id = u32(col(r, "id") or r[1])
    if id ~= 0 and MATCH_TEAMS[id] == nil then
      local e = u32(col(r, "emblem") or r[7])
      MATCH_TEAMS[id] = { crest = usable(e) and e or 0, name_text = u32(col(r, "name_text") or r[4]),
                         formation = u32(col(r, "formation") or r[5]) }
    end
  end
  return MATCH_TEAMS
end

--- Advanced: The crest of team `team` of the team table (its emblem; 0 = none).
function M.match_team_crest(team)
  local t = match_teams()[u32(team)]
  return t and t.crest or 0
end

local UNIFORM_CRESTS = nil
-- kit (uniform id) -> the crest of the first team of the team table that wears it (a mod's declared crest of that team
-- first, else the team's emblem), read once
local function uniform_crests()
  if UNIFORM_CRESTS then return UNIFORM_CRESTS end
  UNIFORM_CRESTS = {}
  for _, r in ipairs(rows_of(TEAM_TABLE)) do
    local uniform = u32(col(r, "uniform") or 0)
    if uniform ~= 0 and UNIFORM_CRESTS[uniform] == nil then
      local team = u32(col(r, "id") or r[1])
      local e = declared()[team] or u32(col(r, "emblem") or r[7])
      if usable(e) then UNIFORM_CRESTS[uniform] = e end
    end
  end
  return UNIFORM_CRESTS
end

--- Advanced: The crest of the team that wears kit `uniform` (a uniform id): the first team of the team table (game
--- and mod teams) with that kit and a crest; 0 = no team wears it.
function M.uniform_crest(uniform)
  return uniform_crests()[u32(uniform or 0)] or 0
end

--- Advanced: The team_text id of the name of team `team` of the team table (0 = none).
function M.match_team_name_text(team)
  local t = match_teams()[u32(team)]
  return t and t.name_text or 0
end

--- Advanced: The formation id of team `team` of the team table (0 = none).
function M.match_team_formation(team)
  local t = match_teams()[u32(team)]
  return t and t.formation or 0
end

local ITEM_SERIES = nil
--- Advanced: Item id -> { [series type] = true } of every kit and emblem, from item_config's series rows.
function M.item_series()
  if ITEM_SERIES then return ITEM_SERIES end
  ITEM_SERIES = {}
  local okk, key = pcall(VRFW.table.source, "item/item_fashion")
  local ok, ents = pcall(VRFW.table.entries, okk and key or VRFW.table_files.file_name("data/common/gamedata/item/item_config"),
    { "ITEM_FASHION_INFO", "ITEM_FASHION_INFO_SERIES", "ITEM_EMBLEM_INFO", "ITEM_EMBLEM_INFO_SERIES" }, true)
  if not ok or type(ents) ~= "table" then
    VRFW.warn("item_config series rows not readable (" .. tostring(ents) .. ")")
    return ITEM_SERIES
  end
  local cur = nil
  for _, e in ipairs(ents) do
    if e.name == "ITEM_FASHION_INFO" or e.name == "ITEM_EMBLEM_INFO" then
      cur = u32(e[1])
    elseif e.name == "ITEM_FASHION_INFO_SERIES" or e.name == "ITEM_EMBLEM_INFO_SERIES" then
      if cur and ITEM_SERIES[cur] == nil then
        local types = {}
        for k = 1, 9 do
          local v = e[k]
          if v == true or (type(v) == "number" and v ~= 0) then types[k] = true end
        end
        if next(types) ~= nil then ITEM_SERIES[cur] = types end
      end
      cur = nil
    end
  end
  return ITEM_SERIES
end

-- the [saga] of every active mod's mod.toml, in load order: { mod, text, name }
local function mod_sagas()
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, "mod.toml")
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local data = type(f.data) == "table" and f.data or {}
    local saga = type(data.saga) == "table" and data.saga or {}
    local id = tostring(f.mod)
    out[#out + 1] = { mod = id, text = type(saga.text) == "string" and saga.text or "",
      name = type(data.name) == "string" and data.name ~= "" and data.name or id }
  end
  return out
end

-- move id -> the id of the mod that adds it (the moves of the game are absent)
local function technique_owners()
  local ok, owners = pcall(VRFW.ids.owners, "technique")
  return ok and type(owners) == "table" and owners or {}
end

local SAGAS = nil
--- Advanced: The sagas of every technique, read once: { list = { { key, series, mod, text, name } }, of = { [move id] =
--- saga key } }. The list holds the series rows in table order (the game's, then the mods' `VRFW.Series`; key = the
--- series id, named by the series name), then one saga per active mod in load order (key = the mod id; text = the text
--- key of its mod.toml [saga] text, name = its display name). A move is in the series its skill table cell
--- series_id_crc names (a mod's move: its `series`); a mod's move with `series = "mod"` (cell 0) is in its mod's saga.
--- A game move without a series is absent from `of`.
function M.sagas()
  if SAGAS then return SAGAS end
  SAGAS = { list = {}, of = {} }
  local known = {}
  for _, s in ipairs(M.series()) do
    known[s.id] = true
    SAGAS.list[#SAGAS.list + 1] = { key = s.id, series = s.id, name_text = s.name_text }
  end
  for _, m in ipairs(mod_sagas()) do
    SAGAS.list[#SAGAS.list + 1] = { key = m.mod, mod = m.mod, text = m.text, name = m.name }
  end
  local owners = technique_owners()
  for _, r in ipairs(rows_of("skill/skill")) do
    local id = u32(col(r, "skill_id", "skillID"))
    if id ~= 0 then
      local series = u32(col(r, "series_id_crc", "seriesIdCrc"))
      if known[series] then
        SAGAS.of[id] = series
      elseif owners[id] then
        SAGAS.of[id] = owners[id]
      end
    end
  end
  return SAGAS
end

--- Advanced: The rank of every move in the move lists' default order (docs/framework/move-list-order.md), smaller
--- first: the place of its saga in `M.sagas().list` (a move of no saga after every saga), then the place of its row in
--- the served skill table. The game's own rows keep the game's catalogue order (its manuals are numbered in row order)
--- and come before the mods' rows, which follow in the order the build adds them (load order, then `order`, then
--- name). { [move id] = rank }.
function M.move_order()
  local s = M.sagas()
  local place = {}
  for i, g in ipairs(s.list) do place[g.key] = i end
  local rows = rows_of("skill/skill")
  local band = #rows + 1
  local out = {}
  for i, r in ipairs(rows) do
    local id = u32(col(r, "skill_id", "skillID"))
    if id ~= 0 then
      local p = s.of[id] ~= nil and place[s.of[id]] or #s.list + 1
      out[id] = p * band + i
    end
  end
  return out
end

local COLOURS = nil
local function colours()
  if COLOURS then return COLOURS end
  COLOURS = {}
  local ok, files = pcall(VRFW.files.declarations, EMBLEM_COLOUR_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local list = type(f.data) == "table" and f.data.add or nil
    for _, c in ipairs(type(list) == "table" and list or {}) do
      if type(c) == "table" and type(c.emblem) == "string" and c.emblem ~= "" then
        local key = trim(c.emblem)
        local id = key:match("^0[xX]%x+$") and M.id_value(key) or crc(key)
        COLOURS[id] = { hue = tonumber(c.hue), strength = tonumber(c.strength) or 0, share = tonumber(c.share) or 0,
          value = tonumber(c.value) or 0 }
      end
    end
  end
  return COLOURS
end

--- Internal: The colour of emblem `emblem`; nil when unknown.
function M.emblem_colour(emblem)
  local id = type(emblem) == "string" and M.id_value(emblem) or u32(emblem)
  return id and colours()[id] or nil
end

--- Internal: The word of `rule` matching the colour of emblem `emblem`; nil when unknown.
function M.colour_name(emblem, rule)
  local c = M.emblem_colour(emblem)
  if not c or type(rule) ~= "table" then return nil end
  local weak = c.hue == nil or c.strength < (tonumber(rule.min_strength) or 0) or c.share < (tonumber(rule.min_share) or 0)
  if not weak then
    local best, dist = nil, 361
    for _, h in ipairs(type(rule.hues) == "table" and rule.hues or {}) do
      local name, hue = h.name or h[1], tonumber(h.hue or h[2])
      if name and hue then
        local d = math.abs(c.hue - hue) % 360
        d = math.min(d, 360 - d)
        if d < dist then best, dist = name, d end
      end
    end
    if best then return best end
  end
  if rule.dark and c.value < (tonumber(rule.dark_below) or 0) then return rule.dark end
  return rule.light or rule.neutral
end

local STRIP_RULE = nil

--- Advanced: The bracket strip rule: VRFW's [defaults.bracket_strips] (names, hues, min_strength, min_share, dark, dark_below, light).
function M.strip_rule()
  if STRIP_RULE then return STRIP_RULE end
  local found = VRFW.declarations.defaults("bracket_strips", "VRFW")
  STRIP_RULE = found[1] and found[1].data or {}
  return STRIP_RULE
end

--- Advanced: The bracket strip of emblem `emblem` (1-based, in the strip rule's names): the strip of its colour, else one
--- picked by the emblem's id; nil for no emblem.
function M.strip_of(emblem)
  local id = type(emblem) == "string" and M.id_value(emblem) or u32(emblem)
  if not id or id == 0 then return nil end
  local rule = M.strip_rule()
  local names = type(rule.names) == "table" and rule.names or {}
  local colour = M.colour_name(id, rule)
  for index, name in ipairs(names) do
    if name == colour then return index end
  end
  return id % math.max(#names, 1) + 1
end

-- the team tag files: [[add]] tag = "<name>", teams = [game keys, 0x… ids or "<mod>.<name>"]
local TAGS = nil
local function tags()
  if TAGS then return TAGS end
  TAGS = {}
  local ok, files = pcall(VRFW.files.declarations, TAG_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local list = type(f.data) == "table" and f.data.add or nil
    for _, d in ipairs(type(list) == "table" and list or {}) do
      if type(d) == "table" and type(d.tag) == "string" and type(d.teams) == "table" then
        local set = TAGS[d.tag] or {}
        TAGS[d.tag] = set
        for _, t in ipairs(d.teams) do
          local id = nil
          if type(t) == "string" and t:find(".", 1, true) then id = VRFW.teams.ids.of(t) end
          id = id or M.id_value(t)
          if id and id ~= 0 then set[id] = true end
        end
      end
    end
  end
  return TAGS
end

--- Advanced: The teams with tag `tag`, as an array.
function M.tagged(tag) return tags()[tag] or {} end

--- Internal: True when team `team` has tag `tag`.
function M.has_tag(team, tag)
  local id = team
  if type(team) == "string" then
    id = (team:find(".", 1, true) and VRFW.teams.ids.of(team)) or M.id_value(team)
  end
  return (tags()[tag] or {})[u32(id)] == true
end

local function scalar(v)
  if type(v) == "table" then return v[1] end
  return v
end

local TEAM_ROWS = nil
--- Advanced: The rows of the team table; nil, why when unreadable.
function M.team_rows()
  if TEAM_ROWS then return TEAM_ROWS end
  local ok, rows = pcall(VRFW.table.rows, TEAM_TABLE)
  if not ok or type(rows) ~= "table" then return nil, tostring(rows) end
  if #rows > 0 then TEAM_ROWS = rows end
  return rows
end

local MAX_TEAM_MEMBER_ROWS = 64
-- the member ranges of the team rows (first row of each id) and the member rows' cards, slots, shirt numbers and
-- captain marks as flat arrays (row k = index k): the prebuilt table `team_rosters`, built in Rust from the team table
local ROSTER = nil
local ROSTER_WARNED = false
local function roster()
  if ROSTER then return ROSTER end
  local ok, r = pcall(VRFW.prebuilt, "team_rosters")
  local why = ok and r.missing or (not ok and r)
  if why then
    if not ROSTER_WARNED then
      ROSTER_WARNED = true
      VRFW.warn("game catalogue: team members not readable (" .. tostring(why) .. ")")
    end
    return nil
  end
  ROSTER = r
  return r
end

--- Advanced: The team ids of the team table in table order, each once (the same array on every call: read only); nil, why when unreadable.
function M.team_ids()
  local r = roster()
  if not r then return nil, "team members not readable" end
  return r.ids
end

--- Advanced: The members of team `team` in the game data: a new array of { card, slot, number, captain } ({} when unreadable).
function M.members(team)
  local r = roster()
  if not r then return {} end
  team = u32(team)
  -- built from the flat arrays on each call: a cache of every team's list would hold the whole roster again as tables
  local list = {}
  local first, count = r.firsts[team], r.counts[team]
  if first and count then
    for k = first + 1, first + count do
      local card = r.cards[k]
      if card then
        list[#list + 1] = { card = card, slot = r.slots[k], number = r.numbers[k], captain = r.captains[k] == true }
      end
    end
  end
  return list
end

local MEMBER_ROW_LAYOUT = nil
local function member_row_layout()
  if MEMBER_ROW_LAYOUT then return MEMBER_ROW_LAYOUT end
  local field = VRFW.game.field
  local layout = { first = field("TeamRecord.First"), count = field("TeamRecord.Count"), members = field("TeamConfig.Members"),
    total = field("TeamConfig.MemberCount"), row_size = field("MemberRow") }
  for name, value in pairs(layout) do
    if type(value) ~= "number" then return nil, "the game profile has no member row field " .. name end
  end
  MEMBER_ROW_LAYOUT = layout
  return layout
end

--- Advanced: The live member rows of team `team`: { record, container, base, first, count, row_size, rows = row addresses }; nil, why.
function M.member_rows(team)
  local layout, missing = member_row_layout()
  if not layout then return nil, missing end
  local record, container = VRFW.teams.config.find(team)
  if not record then return nil, container end
  local Memory = VRFW.memory
  local first, count = Memory.read("u32", record + layout.first), Memory.read("u32", record + layout.count)
  local base, total = Memory.read_pointer(container + layout.members), Memory.read("i32", container + layout.total)
  if not first or not count or not base or not total then return nil, "member slice unreadable" end
  first = first % 65536
  if count == 0 or count > MAX_TEAM_MEMBER_ROWS or first + count > total then
    return nil, string.format("member slice %d+%d of %d rows", first, count, total)
  end
  local rows = {}
  for index = 0, count - 1 do rows[index + 1] = base + (first + index) * layout.row_size end
  return { record = record, container = container, base = base, first = first, count = count, row_size = layout.row_size, rows = rows }
end

local CLASS_GAMES = {}   -- class -> game id -> { team, stadium }
--- Advanced: The matches of the game table that have a row of difficulty `class`: { [game id] = { team = the row's rival,
--- stadium = the match's stadium map (0 = none) } }, read once per class; nil, why when unreadable.
function M.class_games(class)
  if CLASS_GAMES[class] then return CLASS_GAMES[class] end
  -- the call answers the matches, or nil and the reason
  local ok, out, why = pcall(function()
    local key = VRFW.table.source("soccer/soccer_game_info")
    -- columns 1 (id) and 4 (stadium_map) of schemas/soccer/soccer_game_info.toml
    local info = VRFW.table.raw(key, "SOCCER_GAME_INFO", { 1, 4 })
    local refs = VRFW.table.raw(key, "SOCCER_GAME_INFO_REF_DIFFICULTY", { 1, 2 })
    local classes = VRFW.table.raw(key, "SOCCER_GAME_DIFFICULTY", { 1, 2 })
    if type(info) ~= "table" or type(refs) ~= "table" or type(classes) ~= "table" or #refs ~= #info then
      return nil, "game rows / class refs do not match"
    end
    local games = {}
    for i, g in ipairs(info) do
      local first, count = tonumber(scalar(refs[i][1])), tonumber(scalar(refs[i][2]))
      for k = (first or 0) + 1, (first or 0) + (count or 0) do
        local row = classes[k]
        if row and tonumber(scalar(row[1])) == class then
          games[u32(scalar(g[1]))] = { team = u32(scalar(row[2])), stadium = u32(tonumber(scalar(g[2])) or 0) }
          break
        end
      end
    end
    return games
  end)
  if not ok or not out then return nil, tostring(why or out) end
  if next(out) ~= nil then CLASS_GAMES[class] = out end
  return out
end

local FREE_MATCH = {}   -- class -> team ids
local FREE_MATCH_MAPS = {}   -- class -> team id -> the stadium map of its first listed game (0 = none)
--- Advanced: The team ids of free match class `class` in list order; nil, why when unreadable.
function M.free_match_teams(class)
  local cached = FREE_MATCH[class]
  if cached then return cached end
  -- the call answers the teams and their maps, or nil and the reason
  local ok, out, second = pcall(function()
    local games, why = M.class_games(class)
    if games == nil then return nil, why end
    local teams, seen, maps = {}, {}, {}
    for _, row in ipairs(VRFW.table.rows("soccer/soccer_opponent_info")) do
      local game = u32(scalar(col(row, "battleId", 2)) or 0)
      local team = games[game] and games[game].team or 0
      if team ~= 0 and not seen[team] then
        seen[team] = true
        teams[#teams + 1] = team
        maps[team] = games[game].stadium
      end
    end
    return teams, maps
  end)
  if not ok or not out then return nil, tostring(second or out) end
  if #out > 0 then
    FREE_MATCH[class] = out
    FREE_MATCH_MAPS[class] = second
  end
  return out
end

--- Advanced: The stadium map of the first listed free-match game in which `team` is the rival of class `class` (0 = none or unreadable).
function M.free_match_stadium(class, team)
  if not M.free_match_teams(class) then return 0 end
  local maps = FREE_MATCH_MAPS[class]
  return maps and maps[u32(team)] or 0
end

local COLUMN_ROWS = {}   -- column list -> the team rows with only those columns
-- the team rows with only the named columns (by name), read once per column list; nil, why when unreadable
local function team_column_rows(columns)
  local list_key = table.concat(columns, ",")
  if COLUMN_ROWS[list_key] then return COLUMN_ROWS[list_key] end
  local ok, rows = pcall(VRFW.table.rows, TEAM_TABLE, columns)
  if not ok or type(rows) ~= "table" then return nil, tostring(rows) end
  if #rows > 0 then COLUMN_ROWS[list_key] = rows end
  return rows
end

local POOLS = {}   -- rule key -> rows
--- Advanced: The team rows matching `rule`; `rule.columns` (column names) reads only those columns, plus the ones the rule tests.
function M.pool(rule)
  rule = rule or {}
  local exclude, excluded_ids = {}, {}
  for _, v in ipairs(type(rule.exclude) == "table" and rule.exclude or {}) do
    local id = M.id_value(v)
    if id and not exclude[id] then
      exclude[id] = true
      excluded_ids[#excluded_ids + 1] = id
    end
  end
  table.sort(excluded_ids)
  local rule_key = table.concat({ tostring(rule.level), tostring(rule.key_prefix), tostring(rule.min_members),
    tostring(rule.unique == true), tostring(rule.order), table.concat(excluded_ids, ","),
    type(rule.columns) == "table" and table.concat(rule.columns, ",") or "" }, "|")
  local cached = POOLS[rule_key]
  if cached then return cached end
  local prefix, level, unique = rule.key_prefix, rule.level, rule.unique
  local rows, why
  if type(rule.columns) == "table" then
    local columns, listed = { "id" }, { id = true }
    for _, c in ipairs(rule.columns) do
      if not listed[c] then listed[c] = true; columns[#columns + 1] = c end
    end
    if prefix and not listed.key then columns[#columns + 1] = "key" end
    if level ~= nil and not listed.level then columns[#columns + 1] = "level" end
    rows, why = team_column_rows(columns)
  else
    rows, why = M.team_rows()
  end
  if not rows then return nil, "team table not readable (" .. tostring(why) .. ")" end
  local r = nil
  if rule.min_members then
    r = roster()
    if not r then return nil, "team members not readable" end
  end
  local prefix_len = prefix and #prefix or 0
  local out, seen, index = {}, {}, {}
  -- one pass over the team table: the cheap key test first, the cells read in place (row.name or its position)
  for i, row in ipairs(rows) do
    local pass = true
    if prefix then
      local key = row.key or row[2]
      pass = type(key) == "string" and key:sub(1, prefix_len) == prefix
    end
    local id = pass and u32(row.id or row[1] or 0) or 0
    pass = pass and id ~= 0 and not exclude[id] and not (unique and seen[id])
    if pass and level ~= nil then pass = (row.level or row[9]) == level end
    if pass and r then
      pass = (r.counts[id] or -1) >= rule.min_members
    end
    if pass then
      seen[id] = true
      out[#out + 1] = row
      index[row] = i
    end
  end
  if rule.order == "id" then
    table.sort(out, function(a, b)
      local ia, ib = u32(col(a, "id", 1) or 0), u32(col(b, "id", 1) or 0)
      if ia ~= ib then return ia < ib end
      return index[a] < index[b]
    end)
  end
  POOLS[rule_key] = out
  return out
end

return M
