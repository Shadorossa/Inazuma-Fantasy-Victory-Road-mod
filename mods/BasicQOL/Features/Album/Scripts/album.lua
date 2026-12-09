
local Cat = require "lib/original_names_catalogue"
local Catalogue = VRFW.catalogue
local RealPlayers = VRFW.real_players
local T = require "lib/original_names_tables"
local GameText = VRFW.names
local Fold = VRFW.text_fold
local Unlocks = require "lib/album_unlocks"

BasicQOL = BasicQOL or {}
BasicQOL.Album = BasicQOL.Album or {}

local PLAYER_KIND = 10
local SEARCH_KIND = 4
local NO_RANK = math.huge
local GAME_PAGE = 1   -- the bar page of the game's series and of «Specials»
local GAME_ORDER = 0   -- a game series (never declared) keeps the series table's order on the first page
local SPECIAL_ORDER = math.huge   -- «Specials» closes the first page
local NO_DRESS_TEAM = 0   -- a row's plate keeps the card's own kit
local LAST_RARITY_VALUE = 15   -- chara_param column 41 holds the rarity values 0 to 15

local u32 = VRFW.ids.unsigned

-- the first UTF-8 character of s, nil when s is empty
local function first_char(s)
  return VRFW.text_fold.chars(s)[1]
end

-- v as a whole number, or nil
local function int(v)
  return VRFW.value.integer(v, nil)
end
local chars, fold = Fold.chars, Fold.fold_upper

local info, warn = VRFW.logger("album")

local roster = nil
local bases = {}         -- [lang] = language_base(lang)
local names = {}         -- [lang] = language(...)
local view = nil         -- the opening's language state
local view_owned = nil   -- the club's cards read at the opening
local view_level, view_rarity, view_counts = 1, 0, {}
local search_group = nil
local view_groups = nil   -- the opening's groups under the filter in force (nil: no filter)
local view_shown = nil    -- the opening's groups with the locked rows hidden (lib/album_unlocks)
local view_hidden = {}    -- [entry] = true: a locked row of the opening (no name, face, plate or team)
local view_hidden_name = "???"   -- a locked row's name (BasicQOL.Album.HiddenName)
local view_revealed_total = 0  -- the opening's named rows that are not locked (the filter window's total)
-- true while every saved club player is in the save's unlocks (set by record_club and the opening, cleared by a join)
local club_recorded = false
-- the save load's work (the language's names, the club into the unlocks) runs as this job in the frames after the load
local SLOT_LOAD_JOB = "album.slot_load"

-- a reader of the save load's work: the rest of the job runs now when it has not ended yet
local function slot_load_done()
  if VRFW.job.running(SLOT_LOAD_JOB) then VRFW.job.finish(SLOT_LOAD_JOB) end
end

-- options.toml [config.album]: every key the album reads, with its Lua type
local CONFIG_KEYS = { display_rarity = "number", game_level_cap = "number", special_icon = "string",
                      team_page_min_players = "number", tie_break = "string",
                      source_lines = "number" }
local config = nil

-- the [config.album] table; an error names the first key it lacks
local function album_config()
  if config == nil then
    local c = VRFW.config("album")
    for key, kind in pairs(CONFIG_KEYS) do
      if type(c) ~= "table" or type(c[key]) ~= kind then
        error("options.toml [config.album] lacks " .. key .. " (" .. kind .. ")")
      end
    end
    config = c
  end
  return config
end

local function first_team(teams)
  for _, t in ipairs(teams) do
    if t ~= 0 then
      return t
    end
  end
  return nil
end

local function count(list, have)
  local n = 0
  for _, e in ipairs(list) do
    if have[e] then
      n = n + 1
    end
  end
  return n
end

-- a chara_base row the album may list: a player with a serial number (0 = the avatars) and a name
local function is_album_player(r)
  return int(r.kind) == PLAYER_KIND and (int(r.serial_no) or 0) > 0 and u32(r.name_text) ~= 0
end

local GENDER_OTHER = 3
-- sets e.filter = { position, element, gender, facts = { [kind] = rows } } on every row from the served tables and the
-- player facts of every kind with rows per character (VRFW.chara_facts; mods' characters included): a set of rows each
local function set_filter_fields(lists)
  -- only the columns read below: whole rows of these four tables do not fit the script's memory together
  local function by_id(table_id, columns)
    local out = {}
    local ok, rows = pcall(VRFW.table.rows, table_id, columns)
    if ok and type(rows) == "table" then
      for _, r in ipairs(rows) do out[u32(r.id)] = r end
    else
      warn("table not read for the filter: " .. table_id .. ": " .. tostring(rows))
    end
    return out
  end
  local params, chara_bases = by_id("character/chara_param", { "id", "main_position", "element" }),
    by_id("character/chara_base", { "id", "gender" })
  local facts = {}
  for _, kind in ipairs(VRFW.chara_facts.kinds()) do
    local ok, bases = pcall(VRFW.chara_facts.bases, kind)
    if not ok then warn("player facts " .. kind .. " not read: " .. tostring(bases)) end
    if ok and bases ~= nil then facts[kind] = bases end
  end
  -- the archetype tag data was read only for these facts, so the collector frees it
  pcall(VRFW.passives.release_data)
  for _, list in ipairs(lists) do
    for _, e in ipairs(list) do
      local param, base = params[u32(e.param or 0)], chara_bases[u32(e.base or 0)]
      local gender = base and int(base.gender) or 0
      e.filter = { position = param and int(param.main_position) or 0, element = param and int(param.element) or 0,
                   gender = (gender == 1 or gender == 2) and gender or GENDER_OTHER, facts = {} }
      for kind, bases in pairs(facts) do e.filter.facts[kind] = bases[u32(e.base or 0)] end
    end
  end
end

-- [base] = the first card of each character whose rarity is at most `shown_rarity`
local function card_of_base(params, shown_rarity)
  local out = {}
  for _, pc in ipairs(params) do
    if pc[3] <= shown_rarity and out[pc[2]] == nil then
      out[pc[2]] = pc[1]
    end
  end
  return out
end

-- { [series id] = { page, order, icon, icon_off } } of the series the mods declare (VRFW.Series, docs/framework/series.md):
-- the bar page and the order of each one's tab, its bank tab icons ("" = none)
local function declared_tabs(declared_series)
  local out = {}
  for _, d in ipairs(declared_series) do
    out[u32(d.series)] = { page = int(d.page) or GAME_PAGE, order = int(d.order) or GAME_ORDER,
                           icon = d.icon ~= "" and d.icon or nil, icon_off = d.icon_off ~= "" and d.icon_off or nil }
  end
  return out
end

local ALBUM_TEAMS_TYPE = "BasicQOL.AlbumTeams"

-- [series id] = { { team, belong, name_text, emblem }, ... }: the «Equipo» teams of the series a BasicQOL.AlbumTeams
-- record names (docs/mods/basicqol.md, album team pages): `team` a new team (`<mod>.<id>`, VRFW.teams.records),
-- `belong` the belong team whose series members join its page (0 = none). The first record of a series wins; a series
-- no mod declares, or a team the build did not make, is left out with a warning.
local function series_album_teams(declared_series)
  local id_of_key = {}
  for _, d in ipairs(declared_series) do id_of_key[tostring(d.key)] = u32(d.series) end
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, ALBUM_TEAMS_TYPE)
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local own = type(f.data) == "table" and type(f.data.BasicQOL) == "table" and f.data.BasicQOL.AlbumTeams or nil
    for _, s in ipairs(type(own) == "table" and own or {}) do
      local sid = type(s) == "table" and id_of_key[tostring(s.series)] or nil
      if sid == nil then
        warn(string.format("%s/%s: album teams of series %s, which no mod declares: left out", tostring(f.mod),
                           tostring(f.file), tostring(type(s) == "table" and s.series)))
      elseif out[sid] == nil and type(s.teams) == "table" then
        local teams = {}
        for _, t in ipairs(s.teams) do
          local ref = type(t) == "table" and t.team or nil
          local okr, records = pcall(VRFW.teams.records, tostring(ref))
          local rec = okr and type(records) == "table" and records[1] or nil
          if rec and u32(rec.id or 0) ~= 0 then
            local tid = u32(rec.id)
            teams[#teams + 1] = { team = tid, belong = t.belong and Catalogue.id_value(t.belong) or 0,
                                  name_text = u32(rec.name_text or 0), emblem = Catalogue.match_team_crest(tid) }
          else
            warn(string.format("series %s: album team %s was not built: left out", tostring(s.series), tostring(ref)))
          end
        end
        out[sid] = teams
      end
    end
  end
  return out
end

-- The staff role of card `param`, from the game's chara_param staff flags (VRFW.character.card): "coach", "manager",
-- or "" for a player: the role filter, the page's face key (the face itself takes VRFW.face_icon's fixed role) and the
-- order inside a team (staff last).
local function row_staff(param)
  local card = VRFW.character.card(param)
  if card == nil then
    return ""
  end
  return (card.coach and "coach") or (card.manager and "manager") or ""
end

-- The order of a row inside a team (owner 2026-12-08): the players by the shirt number each has in that team, then the
-- players with no number there, then the staff. A key per row: class * TEAM_KEY_CLASS + shirt number.
local TEAM_KEY_CLASS = 100000
local NUMBERED, UNNUMBERED, STAFF = 1, 2, 3

-- [entry] = the shirt number of each row of `list` in the team table's teams `teams` (VRFW.catalogue.members): the team
-- holding the most rows of `list` first (then table order), each row his number in the first team that gives him one;
-- `entry_of(card)` = the row of a member card (nil = none). Two versions of a character are two rows, each his own number.
local function shirt_numbers(teams, list, entry_of)
  local wanted = {}
  for _, e in ipairs(list) do wanted[e] = true end
  local ranked = {}
  for i, t in ipairs(teams) do
    local members, held = Catalogue.members(t), 0
    for _, m in ipairs(members) do
      if wanted[entry_of(m.card)] then held = held + 1 end
    end
    if held > 0 then ranked[#ranked + 1] = { members = members, held = held, index = i } end
  end
  table.sort(ranked, function(a, b)
    if a.held ~= b.held then return a.held > b.held end
    return a.index < b.index
  end)
  local out = {}
  for _, r in ipairs(ranked) do
    for _, m in ipairs(r.members) do
      local e = entry_of(m.card)
      if e and wanted[e] and out[e] == nil and (m.number or 0) > 0 then out[e] = m.number end
    end
  end
  return out
end

-- The order key inside a team of row `e` (TEAM_KEY_CLASS): `numbers` from shirt_numbers, `is_staff(e)` true for staff.
local function team_key(e, numbers, is_staff)
  if is_staff(e) then return STAFF * TEAM_KEY_CLASS end
  local n = numbers[e]
  if n then return NUMBERED * TEAM_KEY_CLASS + n end
  return UNNUMBERED * TEAM_KEY_CLASS
end

-- Sorts the rows `list` of one team by team_key, rows of one key in the order they had; answers the keys, by position.
local function sort_in_team(list, numbers, is_staff)
  local key, place = {}, {}
  for i, e in ipairs(list) do
    key[e], place[e] = team_key(e, numbers, is_staff), i
  end
  table.sort(list, function(a, b)
    if key[a] ~= key[b] then return key[a] < key[b] end
    return place[a] < place[b]
  end)
  local keys = {}
  for i, e in ipairs(list) do keys[i] = key[e] end
  return keys
end

-- The «Equipo» groups of series `s` (index `si`) from its album teams: each team's rows of its cards and the series' rows
-- of its belong team, in team order (sort_in_team: shirt numbers in that team, then players with none, then staff), then
-- one group of the series' rows no team holds, under the series' own team, in the series' order (`keys` = [entry] = key;
-- `entry_of(card)` = the row of a card).
local function album_team_groups(si, s, list, teams, own_team, entry_of, keys, is_staff)
  local groups, placed = {}, {}
  for _, t in ipairs(teams) do
    local g = { team = t.team, ty = s.ty, si = si, list = {}, emblem = t.emblem, own = true }
    local in_team = {}
    local function add(e)
      if e and not in_team[e] then
        in_team[e] = true
        placed[e] = true
        g.list[#g.list + 1] = e
      end
    end
    for _, m in ipairs(Catalogue.members(t.team)) do add(entry_of(m.card)) end
    if t.belong ~= 0 then
      for _, e in ipairs(list) do
        for _, b in ipairs(e.teams) do
          if b == t.belong then add(e) break end
        end
      end
    end
    if #g.list > 0 then
      g.keys = sort_in_team(g.list, shirt_numbers({ t.team }, g.list, entry_of), is_staff)
      groups[#groups + 1] = g
    end
  end
  local rest = { team = own_team, ty = s.ty, si = si, list = {}, keys = {} }
  for _, e in ipairs(list) do
    if not placed[e] then
      rest.list[#rest.list + 1] = e
      rest.keys[#rest.keys + 1] = keys[e]
    end
  end
  if #rest.list > 0 then groups[#groups + 1] = rest end
  return groups
end

-- The roster: every player of chara_base with a card, in the series chara_series_config gives his chara_base row, or
-- in the exclusive series his belong team gives him (an exclusive VRFW.Series). A mod's player joins
-- his series with no file of the album; cards above the shown rarity go to "Specials".
local function build()
  local params, base_of, card_base = {}, {}, {}
  local shown_rarity = int(album_config().display_rarity)
  local special_cards = {}        -- { param, base, rarity } of the cards above the shown rarity
  local is_special = {}
  for _, c in ipairs(VRFW.character.cards()) do
    local p, b = u32(c.id), u32(c.base)
    card_base[p] = b
    local rar = int(c.rarity) or 0
    -- a card a mod hides (its rarity removed by the rarity engine, the card hidden by the card filter, or left out of
    -- the album alone: character `album_hidden`) is in no row, «Specials» or count; nor is a card above the shown
    -- rarity that the game uses at or below it (effective rarity): the player's row is his card
    local played_as_shown = rar > shown_rarity and VRFW.character.rarity_used(rar) <= shown_rarity
    local shown = VRFW.character.rarity_kept(rar) and not VRFW.character.hidden(p) and not VRFW.character.album_hidden(p)
    if p ~= 0 and b ~= 0 and shown and not played_as_shown then
      base_of[p] = b
      params[#params + 1] = { p, b, rar }
      if rar > shown_rarity then
        special_cards[#special_cards + 1] = { p, b, rar }
        is_special[p] = true
      end
    end
  end
  local card = card_of_base(params, shown_rarity)
  -- a declared series with a belong team keeps its series and its team in the catalogue, players or not
  local declared_series = VRFW.character.declared_series()
  -- a team series (VRFW.Series `teams`) keeps its series and its new teams in the catalogue too
  local tabs, declared, team_series = declared_tabs(declared_series), {}, {}
  for _, d in ipairs(declared_series) do
    if u32(d.team) ~= 0 then
      declared[#declared + 1] = { u32(d.series), u32(d.team) }
    end
    if type(d.teams) == "table" and #d.teams > 0 then
      team_series[u32(d.series)] = d.teams
      for _, t in ipairs(d.teams) do
        declared[#declared + 1] = { u32(d.series), u32(t.team) }
      end
    end
  end
  local cat = Cat.build(Cat.series_rows(), Cat.belong_rows(), Cat.charas(), declared)
  for _, teams in pairs(team_series) do
    for _, t in ipairs(teams) do
      cat.team_names[u32(t.team)] = cat.team_names[u32(t.team)] or u32(t.name_text)
    end
  end
  -- a series' «Equipo» teams (BasicQOL.AlbumTeams): their names join the catalogue's team names
  local album_teams, own_team_of = series_album_teams(declared_series), {}
  for _, d in ipairs(declared_series) do own_team_of[u32(d.series)] = u32(d.team) end
  for _, teams in pairs(album_teams) do
    for _, t in ipairs(teams) do
      cat.team_names[t.team] = cat.team_names[t.team] or t.name_text
    end
  end
  local series_of = {}
  for si, s in ipairs(cat.series) do
    series_of[s.id] = si
  end
  -- the roster position of a chara_base row's series: his exclusive series when the catalogue has it, else his own
  local function series_index(r)
    local exclusive = VRFW.character.exclusive_series(u32(r.id))
    return (exclusive ~= 0 and series_of[exclusive]) or series_of[u32(r.series)]
  end
  -- a player of the album: a member of a mod's exclusive series is one by that declaration (a mod's community player
  -- made from an avatar code has no face icon of his own yet), any other character by the one real-player rule
  local function album_real(b)
    return VRFW.character.exclusive_series(b) ~= 0 or RealPlayers.of_character(b) ~= false
  end
  -- only the columns read below (the whole table as Lua rows cost most of the build); the tie_break column when the
  -- table has it (tie_key names a missing one)
  local columns = { "id", "name", "name_text", "kind", "serial_no", "series", "team_1", "team_2", "team_3",
                    "sort_order", "voice_bank" }
  for _, c in ipairs(VRFW.table.columns("character/chara_base")) do
    if c == album_config().tie_break then columns[#columns + 1] = c break end
  end
  local rows = VRFW.table.rows("character/chara_base", columns)
  local listed, not_real = {}, 0
  for _, r in ipairs(rows) do
    local b = u32(r.id)
    if card[b] and is_album_player(r) and series_index(r) then
      if not album_real(b) then
        not_real = not_real + 1
      else
        listed[b] = true
      end
    end
  end
  -- the album's rows in the tie-break order of [config.album] tie_break (a chara_base column): the last key of every
  -- page's sort and the row that keeps a folded face, never the table position (the files of the mods can move)
  local tie_column = album_config().tie_break
  local function tie_key(r)
    local v = r[tie_column]
    if v == nil then error("options.toml [config.album] tie_break: chara_base has no column " .. tie_column) end
    return type(v) == "number" and u32(v) or tostring(v)
  end
  local album_rows = {}
  for _, r in ipairs(rows) do
    if listed[u32(r.id)] then album_rows[#album_rows + 1] = r end
  end
  table.sort(album_rows, function(a, b) return tie_key(a) < tie_key(b) end)
  -- one row per face (internal name + name text)
  local entries, by_base, by_face, fold_into = {}, {}, {}, {}
  local order_of = {}
  local folded = 0
  for _, r in ipairs(album_rows) do
    local b = u32(r.id)
    if listed[b] then
      local face = tostring(r.name) .. "\0" .. u32(r.name_text)
      local into = by_face[face]
      if into then
        fold_into[b] = into
        folded = folded + 1
      else
        local e = { base = b, param = card[b], name_text = u32(r.name_text), si = series_index(r),
                    teams = { u32(r.team_1), u32(r.team_2), u32(r.team_3) }, bases = { b } }
        entries[#entries + 1] = e
        by_base[b] = e
        order_of[e] = { sort = int(r.sort_order) or 0, serial = int(r.serial_no) or 0, index = #entries }
        by_face[face] = b
      end
    end
  end
  for b, into in pairs(fold_into) do
    local e = by_base[into]
    local hops = 0
    while e == nil and fold_into[into] and hops < 8 do
      into = fold_into[into]
      e = by_base[into]
      hops = hops + 1
    end
    if e then
      e.bases[#e.bases + 1] = b
      by_base[b] = e
    end
  end
  -- a character with only special cards has no row: his cards go to "Specials" under his own face and name
  local has_card = {}
  for _, b in pairs(base_of) do
    has_card[b] = true
  end
  local special_only, special_players = {}, {}
  for _, r in ipairs(rows) do
    local b = u32(r.id)
    local si = series_index(r)
    if has_card[b] and not card[b] and not special_only[b] and si and is_album_player(r) and album_real(b) then
      local e = { base = b, name_text = u32(r.name_text), si = si, voice = u32(r.voice_bank),
                  teams = { u32(r.team_1), u32(r.team_2), u32(r.team_3) } }
      e.team = first_team(e.teams)
      special_only[b] = e
      special_players[#special_players + 1] = e
    end
  end
  -- [card] = the chara_base id the save's unlocks keep for that card's character (lib/album_unlocks): every card of the
  -- game, a card no row shows included (a hidden rarity, a card the card filter hides, one played as the shown
  -- rarity), so a team holding any card of a character can reveal him (VRFW.catalogue.members gives cards)
  local unlock_base = {}
  for p, b in pairs(card_base) do
    local e = by_base[b] or special_only[b]
    if e then unlock_base[p] = e.base end
  end
  local of_param = {}
  for p, b in pairs(base_of) do
    local e = by_base[b]
    if e == nil and special_only[b] then
      local player = by_base[special_only[b].voice]
      if player then
        e = player
      end
    end
    -- a special card ticks its own "Specials" row only
    if e and (not is_special[p] or e.param == p) then
      of_param[p] = e
    end
  end
  -- the order inside a team: staff from the row's card, shirt numbers from the team table (team_key)
  local staff_of = {}
  local function is_staff(e)
    local s = staff_of[e]
    if s == nil then
      s = row_staff(e.param) ~= ""
      staff_of[e] = s
    end
    return s
  end
  local function entry_of(card) return by_base[card_base[u32(card)] or 0] end
  -- [crest] = the team table's teams with that crest, in table order: the teams a belong team's crest stands for
  local teams_of_crest = nil
  local function crest_teams(crest)
    if teams_of_crest == nil then
      teams_of_crest = {}
      for _, t in ipairs(Catalogue.team_ids() or {}) do
        local c = Catalogue.match_team_crest(t)
        if c ~= 0 then
          teams_of_crest[c] = teams_of_crest[c] or {}
          table.insert(teams_of_crest[c], t)
        end
      end
    end
    return teams_of_crest[crest] or {}
  end
  -- "Game": each series' players by the series' team order, inside a team by team_key (shirt number in the team table's
  -- teams of the belong team's crest in the series' era, then no number, then staff), then sort_order (0 last),
  -- serial_no, the tie_break column; its tab on the bar page and at the order its VRFW.Series gives, with its tab icons
  -- a team series' tab: the rows of its teams' cards, team by team in team order (a row once), besides their own
  -- series' tab; its «Equipo» pages are its teams, each with every row of its cards
  local function team_series_tab(si, s, teams)
    local list, seen, groups = {}, {}, {}
    for _, t in ipairs(teams) do
      local g = { team = u32(t.team), ty = s.ty, si = si, list = {}, emblem = u32(t.emblem), own = true }
      local in_team = {}
      for _, c in ipairs(t.cards or {}) do
        local e = entry_of(c)
        if e and not in_team[e] then
          in_team[e] = true
          g.list[#g.list + 1] = e
        end
      end
      if #g.list > 0 then
        g.keys = sort_in_team(g.list, shirt_numbers({ g.team }, g.list, entry_of), is_staff)
        groups[#groups + 1] = g
        for _, e in ipairs(g.list) do
          if not seen[e] then
            seen[e] = true
            list[#list + 1] = e
          end
        end
      end
    end
    return list, groups
  end
  local series = {}
  for si, s in ipairs(cat.series) do
    if team_series[s.id] then
      local list, groups = team_series_tab(si, s, team_series[s.id])
      if #list > 0 then
        local tab = tabs[s.id] or {}
        series[#series + 1] = { si = si, ty = s.ty or 0, name_text = s.name_text, list = list, groups = groups,
                                page = tab.page or GAME_PAGE, order = tab.order or GAME_ORDER,
                                icon = tab.icon, icon_off = tab.icon_off }
      end
    else
      local team_rank = {}
      for i, t in ipairs(s.teams) do
        team_rank[t] = i
      end
      local list, rank = {}, {}
      for _, e in ipairs(entries) do
        if e.si == si then
          local first, numbered = 0, 0
          for _, t in ipairs(e.teams) do
            if t ~= 0 then
              if first == 0 then first = t end
              local row = numbered == 0 and Catalogue.team(t) or nil
              if row and (row.numbers[s.ty] or 0) > 0 then numbered = t end
            end
          end
          e.team = numbered ~= 0 and numbered or (first ~= 0 and first or nil)
          rank[e] = e.team and team_rank[e.team] or NO_RANK
          list[#list + 1] = e
        end
      end
      -- each belong team's rows keyed by team_key, numbers from the team table's teams of its crest in this era
      local of_team, key = {}, {}
      for _, e in ipairs(list) do
        local t = e.team or 0
        of_team[t] = of_team[t] or {}
        table.insert(of_team[t], e)
      end
      local era = Catalogue.era_of_type(s.ty)
      for t, rows_of_team in pairs(of_team) do
        local row = t ~= 0 and Catalogue.team(t) or nil
        local crest = (row and era and u32(row.emblems[era] or 0)) or 0
        local numbers = crest ~= 0 and shirt_numbers(crest_teams(crest), rows_of_team, entry_of) or {}
        for _, e in ipairs(rows_of_team) do key[e] = team_key(e, numbers, is_staff) end
      end
      table.sort(list, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        local ta, tb = a.team or 0, b.team or 0
        if ta ~= tb then return ta < tb end
        if key[a] ~= key[b] then return key[a] < key[b] end
        local oa, ob = order_of[a], order_of[b]
        local sa, sb = oa.sort > 0 and oa.sort or NO_RANK, ob.sort > 0 and ob.sort or NO_RANK
        if sa ~= sb then return sa < sb end
        if oa.serial ~= ob.serial then return oa.serial < ob.serial end
        return oa.index < ob.index
      end)
      if #list > 0 then
        local tab = tabs[s.id] or {}
        local keys = {}
        for i, e in ipairs(list) do keys[i] = key[e] end
        series[#series + 1] = { si = si, ty = s.ty or 0, name_text = s.name_text, list = list, keys = keys,
                                page = tab.page or GAME_PAGE, order = tab.order or GAME_ORDER,
                                icon = tab.icon, icon_off = tab.icon_off }
        if album_teams[s.id] then
          series[#series].groups = album_team_groups(si, s, list, album_teams[s.id], own_team_of[s.id] or 0, entry_of,
                                                     key, is_staff)
        end
      end
    end
  end
  for _, e in ipairs(entries) do
    e.team = e.team or first_team(e.teams)
  end
  -- "Team": one group per team of each series, in the series' team order; `keys` = each row's team_key, by position
  local teams = {}
  for _, s in ipairs(series) do
    if s.groups then
      for _, g in ipairs(s.groups) do teams[#teams + 1] = g end
    else
      local of_team = {}
      for i, e in ipairs(s.list) do
        local t = e.team or 0
        local g = of_team[t]
        if g == nil then
          g = { team = t, ty = s.ty, si = s.si, list = {}, keys = {} }
          of_team[t] = g
          teams[#teams + 1] = g
        end
        g.list[#g.list + 1] = e
        g.keys[#g.keys + 1] = s.keys[i]
      end
    end
  end
  -- the crest that merges a team's pages and the emblem its page shows, kept with the roster
  for _, g in ipairs(teams) do
    if g.own then
      g.crest = 0   -- a team series' team: its own crest, a page of its own
    else
      local era = Catalogue.era_of_type(g.ty)
      local row = g.team ~= 0 and Catalogue.team(g.team) or nil
      g.crest = (row and era and u32(row.emblems[era] or 0)) or 0
      g.emblem = g.team ~= 0 and Cat.team_emblem(cat, g.team, g.ty) or 0
    end
  end
  local specials, special_of_param, base_of_special = {}, {}, {}
  for _, c in ipairs(special_cards) do
    base_of_special[c[1]] = c[2]
    local e = by_base[c[2]] or special_only[c[2]]
    if e then
      local sp = { base = e.base, param = c[1], rarity = c[3], name_text = e.name_text, si = e.si, team = e.team,
                   teams = e.teams, of = e, special = true }
      specials[#specials + 1] = sp
      special_of_param[c[1]] = sp
    end
  end
  -- "Specials" in season order (the card's own character's series), then chara_base name, then card id
  local season_of, chara_id_of = {}, {}
  for _, r in ipairs(rows) do
    local b = u32(r.id)
    if season_of[b] == nil then
      season_of[b] = series_index(r) or NO_RANK
      chara_id_of[b] = tostring(r.name or "")
    end
  end
  table.sort(specials, function(a, b)
    local ba, bb = base_of_special[a.param], base_of_special[b.param]
    local sa, sb = season_of[ba] or NO_RANK, season_of[bb] or NO_RANK
    if sa ~= sb then
      return sa < sb
    end
    local ia, ib = chara_id_of[ba] or "", chara_id_of[bb] or ""
    if ia ~= ib then
      return ia < ib
    end
    return a.param < b.param
  end)
  rows = nil
  set_filter_fields({ entries, specials })
  roster = { entries = entries, by_base = by_base, of_param = of_param, series = series, teams = teams, cat = cat,
             specials = specials, special_of_param = special_of_param, special_players = special_players,
             unlock_base = unlock_base }
  info(string.format("roster: %d players (%d bases folded into them, %d characters left out as no real player), %d games",
    #entries, folded, not_real, #series))
end

-- the rarity values the rarity engine keeps and the rarity the game uses for each, as a text (a part of the roster's
-- derived key)
local function kept_rarities()
  local kept = {}
  for value = 0, LAST_RARITY_VALUE do
    kept[#kept + 1] = (VRFW.character.rarity_kept(value) and "1" or "0") .. ":" .. VRFW.character.rarity_used(value)
  end
  return table.concat(kept, ",")
end

local function ensure_roster()
  if roster == nil then
    local ok, err = pcall(function()
      local key = { album_config().display_rarity, kept_rarities() }
      roster = VRFW.derived("album_roster", key, function()
        build()
        return roster
      end)
    end)
    if not ok then
      roster = nil
      warn("no roster (" .. tostring(err) .. ")")
    end
  end
  return roster
end

-- [entry] = the handle of the club's highest-level copy of each row. No table per copy: the walk over every saved
-- character is most of an opening (club cards 41-51 ms with a table per copy, 2026-12-06).
local function owned()
  local out, best = {}, {}
  local ok, columns = pcall(VRFW.character.saved_columns, { "param", "level", "handle" })
  if not ok or type(columns) ~= "table" then
    warn("saved characters not read (" .. tostring(columns) .. ")")
    return out
  end
  local of_param, special_of_param = roster.of_param, roster.special_of_param
  local levels, handles = columns.level, columns.handle
  for n, param in ipairs(columns.param) do
    local p = u32(param)
    local e, special = of_param[p], special_of_param[p]
    if e ~= nil or special ~= nil then
      local level = levels[n] or 0
      if e ~= nil and (best[e] == nil or level > best[e]) then
        best[e], out[e] = level, int(handles[n]) or 0
      end
      if special ~= nil and (best[special] == nil or level > best[special]) then
        best[special], out[special] = level, int(handles[n]) or 0
      end
    end
  end
  return out
end

-- every row shows the base card at the level cap in force ([VRFW.Level] raised cap, else [album] game_level_cap)
local function shown_card()
  local cfg = album_config()
  local level = int(cfg.game_level_cap) or 1
  local okr, raised = pcall(VRFW.state.get, "level.raised")
  local okm, max = pcall(VRFW.state.get, "level.max")
  if okr and okm and raised == 1 and type(max) == "number" and max > level then
    level = math.floor(max)
  end
  return math.max(1, level), int(cfg.display_rarity) or 0
end

-- only the rows `ids` of a text table (chara_text has ~21k rows)
local function text_rows(lang, tbl, ids)
  local ok, rows = pcall(VRFW.files.text_rows, T.text_key(lang, tbl), ids)
  if ok and type(rows) == "table" then
    return rows
  end
  if lang ~= "en" then
    return text_rows("en", tbl, ids)
  end
  return {}
end

local function roster_text_ids()
  if roster.text_ids then
    return roster.text_ids
  end
  local chara, names_seen, other, other_seen = {}, {}, {}, {}
  local function add(list, seen, id)
    if id and id ~= 0 and not seen[id] then
      seen[id] = true
      list[#list + 1] = id
    end
  end
  for _, e in ipairs(roster.entries) do
    add(chara, names_seen, e.name_text)
  end
  for _, e in ipairs(roster.special_players) do
    add(chara, names_seen, e.name_text)
  end
  for _, text_id in pairs(roster.cat.team_names or {}) do
    add(other, other_seen, u32(text_id))
  end
  for _, s in ipairs(roster.cat.series) do
    add(other, other_seen, s.name_text)
  end
  for _, s in ipairs(roster.series) do
    add(other, other_seen, s.name_text)
  end
  roster.text_ids = { chara = chara, other = other }
  return roster.text_ids
end

local function raw_text_of(rows, id)
  local r = rows and rows[id]
  local s = r and r[0]
  if type(s) == "string" and s ~= "" and s:sub(1, 1) ~= "<" then
    return s
  end
  return nil
end

local function text_of(rows, id)
  local s = raw_text_of(rows, id)
  return s and T.strip_furigana(s)
end

-- the character names the game shows; ids that table lacks (mod names) from the language's own chara table
local function shown_chara_rows(lang, ids)
  local key = T.shown_chara_key(lang)
  local ok, rows = false, nil
  if key ~= T.text_key(lang, T.CHARA) then
    ok, rows = pcall(VRFW.files.text_rows, key, ids)
  end
  if not ok or type(rows) ~= "table" then
    return text_rows(lang, T.CHARA, ids)
  end
  local missing = {}
  for _, id in ipairs(ids) do
    if text_of(rows, id) == nil then missing[#missing + 1] = id end
  end
  if #missing > 0 then
    for id, r in pairs(text_rows(lang, T.CHARA, missing)) do
      rows[id] = r
    end
  end
  return rows
end

-- The roster's texts in one language by roster position (no roster tables inside, so the derived store can keep them).
local function language_texts(lang)
  local ids = roster_text_ids()
  local crows = shown_chara_rows(lang, ids.chara)
  local D = { base = {}, name_text = {}, name = {}, key = {}, reading = {}, reading_order = {}, special_name = {}, sorted = {},
              team_rows = text_rows(lang, T.TEAM, ids.other), series_rows = text_rows(lang, T.SERIES_TEXT, ids.other) }
  local team_text_ids = {}
  for _, text_id in pairs(roster.cat.team_names or {}) do
    if u32(text_id) ~= 0 then team_text_ids[#team_text_ids + 1] = u32(text_id) end
  end
  local okt, shown = pcall(GameText.shown_team_names, team_text_ids, lang)
  D.team_names = okt and type(shown) == "table" and shown or {}
  for i, e in ipairs(roster.entries) do
    D.base[i], D.name_text[i] = e.base, e.name_text
    local n = text_of(crows, e.name_text) or ""
    local key = fold(n)
    D.name[i], D.key[i] = n, key
    local raw = raw_text_of(crows, e.name_text)
    -- A name without furigana is its own reading, so its folded key is reused.
    D.reading[i] = raw and (raw == n and key or fold(T.furigana_reading(raw))) or key
  end
  -- a row whose name text no table of the language holds (a mod character's name text that nothing writes) has no
  -- place in the name pages, the search or the sorted lists: say which ones, so the mod gives them names
  local nameless = {}
  for i, e in ipairs(roster.entries) do
    if D.name[i] == "" then nameless[#nameless + 1] = string.format("0x%08X (name text 0x%08X)", e.base, e.name_text) end
  end
  if #nameless > 0 then
    warn(string.format("%s: %d row(s) without a name text, left out of the name pages and the search: %s", lang,
      #nameless, table.concat(nameless, ", ", 1, math.min(#nameless, 10))))
  end
  for i, e in ipairs(roster.special_players) do
    D.special_name[i] = text_of(crows, e.name_text) or ""
  end
  -- name, season, base as one plain string key: sorts without a Lua comparator
  local sort_keys, of_sort_key = {}, {}
  for i, e in ipairs(roster.entries) do
    if D.name[i] ~= "" then
      local tie_break = string.format("%03d%010d", e.si or 999, e.base)
      local k = D.key[i] .. "\0" .. tie_break
      D.reading_order[i] = D.reading[i] .. "\0" .. tie_break
      sort_keys[#sort_keys + 1] = k
      of_sort_key[k] = i
    end
  end
  table.sort(sort_keys)
  for i, k in ipairs(sort_keys) do
    D.sorted[i] = of_sort_key[k]
  end
  return D
end

-- The roster's texts in one language kept between starts for these shown text tables and this roster.
local function language_texts_kept(lang, tables)
  local ok, D = pcall(VRFW.derived, "album_names_" .. lang, { lang, tables, album_config().display_rarity,
    #roster.entries, #roster.special_players }, function() return language_texts(lang) end)
  if ok and type(D) == "table" then return D end
  warn("names of " .. lang .. " not read from the start cache (" .. tostring(D) .. ")")
  return nil
end

-- True when kept texts `D` were built from this roster, position by position.
local function language_texts_fit(D)
  if type(D) ~= "table" or type(D.base) ~= "table" or #D.base ~= #roster.entries then return false end
  if type(D.special_name) ~= "table" or #D.special_name ~= #roster.special_players then return false end
  for i, e in ipairs(roster.entries) do
    if D.base[i] ~= e.base or D.name_text[i] ~= e.name_text then return false end
  end
  return true
end

-- the roster's names in one language as the game shows them; rebuilt when the shown text tables change
local function language_base(lang)
  local tables = T.shown_chara_key(lang) .. "|" .. (GameText.shown_key(lang, T.TEAM) or "")
  local B = bases[lang]
  if B and B.tables == tables then
    return B
  end
  local D = language_texts_kept(lang, tables)
  if not language_texts_fit(D) then D = language_texts(lang) end
  B = { tables = tables, name = {}, key = {}, reading = {}, reading_order = {}, team_rows = D.team_rows,
        series_rows = D.series_rows, team_names = D.team_names, sorted = {} }
  for i, e in ipairs(roster.entries) do
    B.name[e], B.key[e], B.reading[e] = D.name[i], D.key[i], D.reading[i]
    B.reading_order[e] = D.reading_order[i]
  end
  for i, e in ipairs(roster.special_players) do
    B.name[e] = D.special_name[i]
  end
  for i, n in ipairs(D.sorted) do
    B.sorted[i] = roster.entries[n]
  end
  bases[lang] = B
  return B
end

-- a team's shown name; nil when it has none or only tags
local function team_name(B, team)
  local s = team and team ~= 0 and B.team_names[u32(roster.cat.team_names[team] or 0)]
  if type(s) == "string" and s ~= "" and not s:find("<", 1, true) then
    return s
  end
  return nil
end

local function append(into, list)
  for _, e in ipairs(list) do into[#into + 1] = e end
end

-- Sorts a page that holds several teams' rows (`g.list`, `g.keys` by position) by the rows' team keys, rows of one key
-- in the order they had: one team's order inside the merged page (shirt numbers, no number, staff).
local function sort_merged_page(g)
  local key, place = {}, {}
  for i, e in ipairs(g.list) do
    key[e], place[e] = g.keys[i], i
  end
  table.sort(g.list, function(a, b)
    if key[a] ~= key[b] then return key[a] < key[b] end
    return place[a] < place[b]
  end)
end

local function team_pages(raw, min_players, others_label)
  local merged, by_label, by_crest = {}, {}, {}
  for _, g in ipairs(raw) do
    local into = (g.label and by_label[g.label]) or (g.crest ~= 0 and by_crest[g.crest]) or nil
    if not into then
      into = { label = g.label, list = {}, keys = {}, si = g.si, emblem = g.emblem }
      merged[#merged + 1] = into
      if g.label then by_label[g.label] = into end
    else
      into.parts = true
    end
    append(into.list, g.list)
    append(into.keys, g.keys)
    if g.crest ~= 0 and by_crest[g.crest] == nil then by_crest[g.crest] = into end
  end
  for _, g in ipairs(merged) do
    if g.parts then sort_merged_page(g) end
  end
  local pages, others = {}, nil
  for _, g in ipairs(merged) do
    if g.label == nil or #g.list < min_players then
      others = others or { label = others_label, list = {}, si = g.si, emblem = 0, others = true }
      append(others.list, g.list)
    else
      pages[#pages + 1] = g
    end
  end
  pages[#pages + 1] = others
  return pages
end

local function named(L, list)
  local out = {}
  for _, e in ipairs(list) do
    if L.name[e] ~= "" then
      out[#out + 1] = e
    end
  end
  return out
end

-- named() of a team's rows `list` with their team keys `keys` (by position): the named rows and their keys
local function named_keyed(L, list, keys)
  local out, out_keys = {}, {}
  for i, e in ipairs(list) do
    if L.name[e] ~= "" then
      out[#out + 1] = e
      out_keys[#out_keys + 1] = keys[i]
    end
  end
  return out, out_keys
end

-- Numbers the bar pages of `groups` (sorted by page) 1, 2, ... in order, so that no page is empty; a group without a
-- page keeps none.
local function renumber_pages(groups)
  local renumbered, last = 0, nil
  for _, g in ipairs(groups) do
    if g.page ~= nil then
      if g.page ~= last then renumbered, last = renumbered + 1, g.page end
      g.page = renumbered
    end
  end
  return groups
end

-- the language's state: names and the name / game / team groups (spec: first letters of each name group, comma-split)
-- the groups of language `lang` with the menu's labels (kept per language while the labels stay the same)
local function language_of(lang, spec, other_label, special_label, other_teams_label)
  spec = tostring(spec or "")
  local L = names[lang]
  local B = language_base(lang)
  other_label = tostring(other_label or "#")
  special_label = tostring(special_label or "")
  other_teams_label = tostring(other_teams_label or "")
  if other_teams_label == "" then other_teams_label = other_label end
  if L and L.base == B and L.spec == spec and L.other == other_label and L.special == special_label
      and L.other_teams == other_teams_label then
    return L
  end
  local trows, srows = B.team_rows, B.series_rows
  L = { base = B, lang = lang, spec = spec, other = other_label, special = special_label, other_teams = other_teams_label,
        name = B.name, key = B.key, series_rows = srows,
        team_name = function(t) return team_name(B, t) end }
  local groups, of_char = {}, {}
  for g in spec:gmatch("[^,]+") do
    local cs = chars(g)
    groups[#groups + 1] = { label = (#cs > 1) and (fold(cs[1]) .. "-" .. fold(cs[#cs])) or fold(cs[1] or "?"),
                            list = {} }
    for _, ch in ipairs(cs) do
      of_char[fold(ch)] = of_char[fold(ch)] or #groups
    end
  end
  local other = { label = other_label ~= "" and other_label or "#", list = {} }
  for _, e in ipairs(B.sorted) do
    local first = first_char(B.reading[e])
    local g = first and of_char[first]
    local l = g and groups[g].list or other.list
    l[#l + 1] = e
    if g and not of_char[first_char(L.key[e]) or ""] then
      groups[g].by_reading = true
    end
  end
  for _, g in ipairs(groups) do
    if g.by_reading then
      table.sort(g.list, function(a, b) return B.reading_order[a] < B.reading_order[b] end)
    end
  end
  local name_groups = {}
  for _, g in ipairs(groups) do
    if #g.list > 0 then
      name_groups[#name_groups + 1] = g
    end
  end
  if #other.list > 0 then
    name_groups[#name_groups + 1] = other
  end
  local game_groups = {}
  for _, s in ipairs(roster.series) do
    local label = text_of(srows, s.name_text) or text_of(trows, s.name_text) or string.format("0x%08X", s.name_text)
    local list = named(L, s.list)
    if #list > 0 then
      game_groups[#game_groups + 1] = { label = label, ty = s.ty, si = s.si, list = list, page = s.page,
                                        order = s.order, icon = s.icon, icon_off = s.icon_off }
    end
  end
  for _, sp in ipairs(roster.specials) do
    L.name[sp] = L.name[sp.of] or ""
  end
  local special_list = named(L, roster.specials)
  if #special_list > 0 then
    local icon = album_config().special_icon
    game_groups[#game_groups + 1] = { label = special_label, ty = 0, icon = icon,
                                      list = special_list, page = GAME_PAGE, order = SPECIAL_ORDER }
  end
  -- the bar pages: by page, then order, then the series table's order
  for i, g in ipairs(game_groups) do g.index = i end
  table.sort(game_groups, function(a, b)
    if a.page ~= b.page then return a.page < b.page end
    if a.order ~= b.order then return a.order < b.order end
    return a.index < b.index
  end)
  renumber_pages(game_groups)
  local min_players = int(album_config().team_page_min_players)
  local team_groups, raw, raw_si = {}, {}, nil
  local function flush()
    for _, g in ipairs(team_pages(raw, min_players, other_teams_label)) do
      g.name = g.label
      team_groups[#team_groups + 1] = g
    end
    raw = {}
  end
  for _, t in ipairs(roster.teams) do
    local list, keys = named_keyed(L, t.list, t.keys)
    if #list > 0 then
      if t.si ~= raw_si then
        flush()
        raw_si = t.si
      end
      raw[#raw + 1] = { label = team_name(B, t.team), list = list, keys = keys, si = t.si, crest = t.crest,
                        emblem = t.emblem }
    end
  end
  flush()
  -- a name several groups share: "team · game"
  local uses = {}
  for _, g in ipairs(team_groups) do
    uses[g.label] = (uses[g.label] or 0) + 1
  end
  for _, g in ipairs(team_groups) do
    if uses[g.label] > 1 then
      local game = text_of(srows, roster.cat.series[g.si].name_text)
      if game then g.label = g.label .. " · " .. game end
    end
  end
  L.groups = { name_groups, game_groups, team_groups }
  names[lang] = L
  return L
end

local function language(code, spec, other_label, special_label, other_teams_label)
  return language_of(GameText.language(code), spec, other_label, special_label, other_teams_label)
end

-- a text of the album's (BasicQOL.Album.<name>) or another key in language `lang`; "" when it has none
local function text_in(key, lang)
  local ok, s = pcall(VRFW.text, key, lang)
  return (ok and type(s) == "string") and s or ""
end

-- the labels the album menu hands CMND_BASICQOL_ALBUM_OPEN in language `lang` (its texts BasicQOL.Album.*: the name
-- groups' letters stay empty when empty, the other labels fall back to their key as the menu's own lookup does)
local function menu_labels(lang)
  local function text(name, raw)
    local ok, s = pcall(VRFW.text, "BasicQOL.Album." .. name, lang)
    s = (ok and type(s) == "string") and s or ""
    if s == "" and not raw then return name end
    return s
  end
  return text("NameGroups", true), text("OtherGroup"), text("Specials"), text("OtherTeams")
end

-- The groups as the page reads them: { label, rows, series index (0 = none), series type, emblem, name, tab icon, bar
-- page, unfocused tab icon }. No club count here: a group's count is taken when the page reads it
-- (CMND_BASICQOL_ALBUM_PAGE `owned`), the hundreds of team groups cost most of an opening's counts.
local function groups_out(group_lists)
  local out = {}
  for kind, gl in ipairs(group_lists) do
    local o = {}
    for i, g in ipairs(gl) do
      o[i] = { g.label, #g.list, g.si or 0, g.ty or 0, g.emblem or 0, g.name or g.label, g.icon or "",
               g.page or GAME_PAGE, g.icon_off or "" }
    end
    out[kind] = o
  end
  return out
end

-- the chara_base ids of the rows of the club's cards `have` (a special card's player row)
local function club_bases(have)
  local out = {}
  for e in pairs(have) do out[#out + 1] = (e.of or e).base end
  return out
end

-- the chara_base id of row `e` added to `out` once (`seen`: the ids already there)
local function add_base_once(out, seen, e)
  local base = (e.of or e).base
  if not seen[base] then
    seen[base] = true
    out[#out + 1] = base
  end
end

-- The chara_base ids of the rows of the club's cards, each once, read from the saved param column only (the save's
-- unlocks need no level or handle: the full owned() walk at each save cost 45-71 ms, 2026-11-23).
local function saved_club_bases()
  local out, seen = {}, {}
  local ok, columns = pcall(VRFW.character.saved_columns, { "param" })
  if not ok or type(columns) ~= "table" then
    warn("saved characters not read (" .. tostring(columns) .. ")")
    return out
  end
  for _, param in ipairs(columns.param) do
    local p = u32(param)
    local e, special = roster.of_param[p], roster.special_of_param[p]
    if e then add_base_once(out, seen, e) end
    if special then add_base_once(out, seen, special) end
  end
  return out
end

-- [chara_base id] = true: the album rows some team of the team table holds (a team that can be beaten to reveal him);
-- nil until the team index job has built it
local lockable = nil
-- true when the opening was read before `lockable` existed: CMND_BASICQOL_ALBUM_TEAMS then asks the page to read again
local view_before_index = false

-- True when the save's unlocks `doc` reveal row `e` (a special card follows its player). A beaten team adds the players
-- of its roster, so the players' set is the whole answer: the row's own teams are belong teams (chara_base team_1..3),
-- another id space than the team table's teams a match is played against.
-- A row no team of the team table holds (lockable[base] unset once the team index is built: a community or mod player
-- with no team, a character whose teams a mod removed) has no team to beat, so he is never locked.
local function revealed(doc, e)
  local base = (e.of or e).base
  return Unlocks.player(doc, base) or (lockable ~= nil and not lockable[base])
end

-- The album recruit cheat (option row album_recruit, section Cheats): while it is on, every row of the album shows
-- unlocked, as if the save had revealed them all; the save's unlocks are kept as they are.
local RECRUIT_OPTION = "album_recruit"

local function every_row_revealed()
  return (tonumber(VRFW.option(RECRUIT_OPTION)) or 0) ~= 0
end

local team_bases_cache = {}

-- The chara_base ids of the album rows of team `team`'s roster (VRFW.catalogue.members: the team table's members), each
-- once, read once per team: a member card maps to its character's row whatever its rarity (roster.unlock_base).
local function team_bases(team)
  team = u32(team)
  local out = team_bases_cache[team]
  if out == nil then
    out = {}
    local seen = {}
    for _, m in ipairs(Catalogue.members(team)) do
      local b = roster.unlock_base[u32(m.card)]
      if b and not seen[b] then
        seen[b] = true
        out[#out + 1] = b
      end
    end
    team_bases_cache[team] = out
  end
  return out
end

-- a copy of group `g` with the rows `list` (and another label / emblem when given)
local function group_copy(g, list, label, emblem)
  return { label = label or g.label, ty = g.ty, si = g.si, emblem = emblem or g.emblem, name = label or g.name,
           icon = g.icon, icon_off = g.icon_off, page = g.page, list = list }
end

-- the rows of `list` not in `hidden`
local function revealed_rows(list, hidden)
  local out = {}
  for _, e in ipairs(list) do
    if not hidden[e] then out[#out + 1] = e end
  end
  return out
end

-- The opening's groups with the locked rows hidden: the name groups list only revealed rows (a locked row's place there
-- would tell his name's first letter; an emptied group is gone); a game keeps its locked rows in place; a team none of
-- whose rows is revealed shows as `hidden_label` with no emblem.
local function shown_groups(L, hidden_label, hidden)
  local name_groups, team_groups = {}, {}
  for _, g in ipairs(L.groups[1]) do
    local list = revealed_rows(g.list, hidden)
    if #list > 0 then name_groups[#name_groups + 1] = group_copy(g, list) end
  end
  for _, g in ipairs(L.groups[3]) do
    if g.others or #revealed_rows(g.list, hidden) > 0 then
      team_groups[#team_groups + 1] = g
    else
      team_groups[#team_groups + 1] = group_copy(g, g.list, hidden_label, 0)
    end
  end
  return { name_groups, L.groups[2], team_groups }
end

-- the club's cards `have` and the Chronicle / story wins `won` ("team:chronicle:story,..." 1 / 0) added to the save's
-- unlocks; the unlocks
local function record_unlocks(bases)
  local doc = Unlocks.doc()
  local added = Unlocks.add_players(doc, bases, "club")
  if added > 0 then
    Unlocks.keep(doc)
    info(string.format("%d team(s) / player(s) unlocked", added))
  end
  return doc
end

-- What the save's unlocks reveal of language state `L`, kept while its inputs stay the same: the unlocks doc and its
-- revision, the team index (`lockable`), the recruit cheat and `L` with the locked rows' label. { hidden = [entry] =
-- true, hidden_n, revealed_total (named rows not locked), shown = shown_groups }. Walking every row (~5700) and its
-- groups at each opening allocated a string per row and a list per group on the game thread: the first opening of
-- 2026-11-28 21:37 took 168.8 ms, most of it the collector (script memory 47487 -> 31110 KB). The team index job
-- builds it once after the index (`VRFW.job.step` spreads the walk over frames there); an opening reads it.
local reveal_kept = nil
local REVEAL_STEP_ROWS = 256

local function reveal_state(L, hidden_label)
  local doc = Unlocks.doc()
  local all = every_row_revealed()
  local k = reveal_kept
  if k ~= nil and k.doc == doc and k.revision == Unlocks.revision() and k.lockable == lockable and k.all == all
      and k.L == L and k.label == hidden_label then
    return k
  end
  k = { doc = doc, revision = Unlocks.revision(), lockable = lockable, all = all, L = L, label = hidden_label,
        hidden = {}, hidden_n = 0, revealed_total = 0 }
  local walked = 0
  for _, list in ipairs({ roster.entries, roster.specials }) do
    for _, e in ipairs(list) do
      if not all and not revealed(doc, e) then
        k.hidden[e] = true
        k.hidden_n = k.hidden_n + 1
      end
      walked = walked + 1
      if walked % REVEAL_STEP_ROWS == 0 then VRFW.job.step() end
    end
  end
  for _, e in ipairs(roster.entries) do
    if L.name[e] ~= "" and not k.hidden[e] then k.revealed_total = k.revealed_total + 1 end
  end
  k.shown = shown_groups(L, hidden_label, k.hidden)
  reveal_kept = k
  return k
end

-- the locked rows' label of language `lang` (BasicQOL.Album.HiddenName)
local function hidden_label_of(lang)
  local label = text_in("BasicQOL.Album.HiddenName", lang)
  return label ~= "" and label or "???"
end

-- the album text (BasicQOL.Album.<key>) that tells how a locked row is revealed under the sources in force
local function lock_text()
  local src = Unlocks.sources()
  if src.match then return "LockMatch" end
  if src.chronicle and src.story then return "LockBoth" end
  if src.chronicle then return "LockChronicle" end
  if src.story then return "LockStory" end
  return "LockClub"
end

local TEAM_INDEX_JOB = "album_team_index"
-- The menu feed that tells the page the index is built ([1] = the teams it holds): a page that opened before waits for
-- it instead of asking CMND_BASICQOL_ALBUM_TEAMS every frame (docs/framework/menu-event.md, menu feeds).
local TEAM_INDEX_FEED = "BasicQOL.album_team_index"
local team_index = nil   -- { { team, bases }, ... }: the team table's teams whose roster holds album rows (job-built)
local checked = {}       -- [team] = true: answered by the page since the save load or the last won match
-- the team index position CMND_BASICQOL_ALBUM_TEAMS starts at: every team before it is asked, unlocked or holds no
-- locked row, and stays so until the page asks about every team again (unlocks and asked teams only grow until then)
local teams_from = 1

-- The page asks about every team again after this (a save load, a won match).
local function forget_asked_teams()
  checked = {}
  teams_from = 1
end

-- The team index, walked over several frames (VRFW.job): Catalogue.members of every team of the team table (its ids
-- only: the whole team table's rows held in this VM cost megabytes).
local function build_team_index()
  if ensure_roster() == nil then
    team_index = {}
    VRFW.menu_feed.set(TEAM_INDEX_FEED, { 0 })
    return
  end
  local ids, why = Catalogue.team_ids()
  if ids == nil then
    warn("team table not read (" .. tostring(why) .. "): no Chronicle or story win is asked")
    team_index = {}
    VRFW.menu_feed.set(TEAM_INDEX_FEED, { 0 })
    return
  end
  local list, held, rows = {}, {}, 0
  for _, t in ipairs(ids) do
    local b = team_bases(t)
    if #b > 0 then list[#list + 1] = { team = t, bases = b } end
    for _, base in ipairs(b) do
      if not held[base] then
        held[base] = true
        rows = rows + 1
      end
    end
    VRFW.job.step()
  end
  team_index, lockable = list, held
  VRFW.menu_feed.set(TEAM_INDEX_FEED, { #list })
  info(string.format("team index: %d team(s) hold %d album row(s)", #list, rows))
  -- the first opening then only counts the club's cards (the game language's groups were built at the load)
  local ok_lang, lang = pcall(VRFW.files.game_language)
  local L = ok_lang and names[lang] or nil
  if L ~= nil then
    local ok, e = pcall(reveal_state, L, hidden_label_of(L.lang))
    if not ok then warn("locked rows not read ahead (" .. tostring(e) .. ")") end
  end
end

-- True when one of the chara_base ids `bases` is still locked in `doc`.
local function holds_locked(doc, bases)
  for _, b in ipairs(bases) do
    if not Unlocks.player(doc, b) then return true end
  end
  return false
end

-- CMND_BASICQOL_ALBUM_TEAMS(max) -> { teams, building, reread }: `teams` = at most `max` teams of the team table (0: no
-- limit) the page has not asked about since the save load or the last won match, not unlocked yet, whose roster still
-- holds a locked row. The page asks VRFW.team_beaten about them a few per frame (it reads the save's own Chronicle and
-- story progress) and hands the wins to CMND_BASICQOL_ALBUM_WINS. `building` = true while the team index is still being
-- built (no team yet: the page waits for the menu feed BasicQOL.album_team_index); `reread` = true once when the opening was read before the index
-- (its rows held by no team were shown locked: the page reads the album again).
function BasicQOL.Album.Teams(max)
  if ensure_roster() == nil then
    return false
  end
  if team_index == nil then
    return { teams = {}, building = true }
  end
  local reread = view_before_index and lockable ~= nil
  view_before_index = false
  local limit = math.max(0, math.floor(tonumber(max) or 0))
  local doc, out = Unlocks.doc(), {}
  for i = teams_from, #team_index do
    local x = team_index[i]
    if not checked[x.team] and not Unlocks.team(doc, x.team) and holds_locked(doc, x.bases) then
      out[#out + 1] = x.team
      if limit > 0 and #out >= limit then break end
    elseif #out == 0 then
      teams_from = i + 1
    end
  end
  return { teams = out, reread = reread }
end

-- CMND_BASICQOL_ALBUM_WINS(wins "team:chronicle:story,...", 1 / 0, of teams CMND_BASICQOL_ALBUM_TEAMS gave) -> the
-- teams and players added to the save's unlocks; every team of `wins` counts as asked until the next save load or won
-- match.
function BasicQOL.Album.Wins(wins)
  slot_load_done()
  if ensure_roster() == nil then
    return 0
  end
  for team in tostring(wins or ""):gmatch("(%d+):%d:%d") do
    checked[u32(tonumber(team))] = true
  end
  local doc = Unlocks.doc()
  local added = Unlocks.add_teams(doc, wins, team_bases)
  if added > 0 then
    Unlocks.keep(doc)
    info(string.format("Chronicle / story wins: %d team(s) / player(s) unlocked", added))
  end
  return added
end

function BasicQOL.Album.Open(code, spec, other_label, special_label, other_teams_label)
  slot_load_done()
  if ensure_roster() == nil then
    return false
  end
  local t0 = VRFW.clock_us()
  local L = language(code, spec, other_label, special_label, other_teams_label)
  local t_lang = VRFW.clock_us()
  local have = owned()
  local t_owned = VRFW.clock_us()
  -- the club is in the unlocks since the save load or the last join (record_club): no walk of it here
  if not club_recorded then
    record_unlocks(club_bases(have))
    club_recorded = Unlocks.sources().club == true
  end
  local t_club = VRFW.clock_us()
  view = L
  view_owned = have
  view_level, view_rarity = shown_card()
  view_counts = {}
  view_groups = nil
  view_before_index = lockable == nil
  view_hidden_name = hidden_label_of(L.lang)
  local kept_before = reveal_kept
  local R = reveal_state(L, view_hidden_name)
  local t_reveal = VRFW.clock_us()
  view_hidden, view_shown, view_revealed_total = R.hidden, R.shown, R.revealed_total
  local hidden = R.hidden_n
  local out = { total = 0, owned = 0, groups = groups_out(view_shown), lock_text = lock_text(),
                 teams_per_frame = Unlocks.teams_per_frame() }
  for _, e in ipairs(roster.entries) do
    if L.name[e] ~= "" then
      out.total = out.total + 1
      if have[e] then
        out.owned = out.owned + 1
      end
    end
  end
  local t_end = VRFW.clock_us()
  if t_end - t0 >= 20000 then
    info(string.format("opening steps: language %.1f ms, club cards %.1f ms, unlocks %.1f ms, locked rows %.1f ms (%s), counts %.1f ms",
      (t_lang - t0) / 1000, (t_owned - t_lang) / 1000, (t_club - t_owned) / 1000, (t_reveal - t_club) / 1000,
      R == kept_before and "kept" or "walked", (t_end - t_reveal) / 1000))
  end
  info(string.format("opened (%s): %d players, %d in the club, %d rows locked, %d name groups, %d games", L.lang, out.total,
    out.owned, hidden, #view_shown[1], #view_shown[2]))
  return out
end

-- CMND_BASICQOL_ALBUM_SEARCH(text) -> matches among the name groups (page kind 4); 0 keeps the last results
function BasicQOL.Album.Search(text)
  local L = view
  if L == nil or roster == nil then
    return 0
  end
  local query = fold(tostring(text or "")):gsub("%s+", " "):match("^ ?(.-) ?$")
  if query == "" then
    return 0
  end
  local found = {}
  for _, g in ipairs((view_groups or view_shown)[1]) do
    for _, e in ipairs(g.list) do
      if L.key[e]:find(query, 1, true) ~= nil then
        found[#found + 1] = e
      end
    end
  end
  if #found > 0 then
    search_group = { list = found }
  end
  return #found
end

-- an entry's teams with their shown names: { { team, name }, ... } (the page's team-beaten rule reads them)
local function row_teams(L, e)
  local out = {}
  for _, t in ipairs(e.teams or {}) do
    if t ~= 0 then
      out[#out + 1] = { t, L.team_name(t) or "" }
    end
  end
  return out
end

-- the group a page command reads: kind 1 = name, 2 = game, 3 = team, 4 = the search results; nil when there is none
local function page_group(kind, group)
  if int(kind) == SEARCH_KIND then
    return search_group
  end
  local gl = (view_groups or view_shown)[int(kind) or 0]
  return gl and gl[int(group) or 0]
end

-- [chara_base id] = the team table's teams whose roster holds him: the team index turned round, once per team index
local base_teams, base_teams_index = {}, nil
local function teams_of_base(base)
  if team_index == nil then
    return {}
  end
  if base_teams_index ~= team_index then
    base_teams, base_teams_index = {}, team_index
    for _, t in ipairs(team_index) do
      for _, b in ipairs(t.bases) do
        local list = base_teams[b]
        if list == nil then
          list = {}
          base_teams[b] = list
        end
        list[#list + 1] = t.team
      end
    end
  end
  return base_teams[base] or {}
end

-- The crest a locked row shows in place of his face: his belong team's in his series' era, else the crest of the
-- first team of the team table whose roster holds him (a win against it reveals him); 0 = none (the padlock stays).
local function locked_crest(e)
  local row = e.of or e
  local belong = row.team or 0
  if belong ~= 0 then
    local s = row.si and roster.cat.series[row.si]
    local crest = Cat.team_emblem(roster.cat, belong, s and s.ty or 0)
    if crest ~= 0 then
      return crest
    end
  end
  for _, t in ipairs(teams_of_base(row.base)) do
    local crest = Catalogue.match_team_crest(t)
    if crest ~= 0 then
      return crest
    end
  end
  return 0
end

-- the shown name of team `team` of the team table in language `L` ("" = none)
local function match_team_name(L, team)
  local id = Catalogue.match_team_name_text(team)
  if id == 0 then
    return ""
  end
  local ok, shown = pcall(GameText.shown_team_names, { id }, L.lang)
  return ok and type(shown) == "table" and shown[id] or ""
end

-- the name in language `L` of the series most album rows of team `team` come from ("" = none)
local function team_series_name(L, team)
  local count, best, best_n = {}, nil, 0
  for _, b in ipairs(team_bases(team)) do
    local e = roster.by_base[b]
    local si = e and e.si
    if si ~= nil then
      count[si] = (count[si] or 0) + 1
      if count[si] > best_n then
        best, best_n = si, count[si]
      end
    end
  end
  local s = best and roster.cat.series[best]
  return (s and text_of(L.series_rows, s.name_text)) or ""
end

-- CMND_BASICQOL_ALBUM_SOURCES(kind, group, page, rows a page, row) -> { name, crest, base, teams, lines } of a locked
-- row, else false: his name, the crest of his row, his chara_base id, the team table's teams whose roster holds him as
-- { team, shown name, series name } and how many places the window lists ([config.album] source_lines). The page's «where to get him» window asks each team's matches and the gacha pools.
function BasicQOL.Album.Sources(kind, group, page, per, row)
  local L = view
  if L == nil or roster == nil then
    return false
  end
  local g = page_group(kind, group)
  local e = g and g.list[((int(page) or 1) - 1) * math.max(1, int(per) or 1) + (int(row) or 0)]
  if e == nil or not view_hidden[e] then
    return false
  end
  local base = (e.of or e).base
  local teams = {}
  for _, t in ipairs(teams_of_base(base)) do
    teams[#teams + 1] = { t, match_team_name(L, t), team_series_name(L, t) }
  end
  return { name = L.name[e] or "", crest = locked_crest(e), base = base, teams = teams,
           lines = math.max(1, int(album_config().source_lines) or 1) }
end

-- CMND_BASICQOL_ALBUM_PAGE(kind, group, page, rows a page); kind 1 = name, 2 = game, 3 = team, 4 = search. A row is
-- {base, param, name, team, game, owned, level, rarity, dress team, teams, locked, buyable, owned copy, staff}; buyable =
-- the rarity's `buyable` (a reward-only rarity such as the Momento cards is never signed for a price); owned copy = the
-- handle of the club's highest-level copy of the row (0 = none), whose learned moves the plate shows; staff = the
-- card's staff role ("coach", "manager" or "", row_staff); a locked row adds field 15, its crest (locked_crest).
-- `ahead` = { {base, param, staff}, ... }: the mini-faces of the next page and of the previous one (wrapping: the page
-- after the last is the first), so the page loads them before it is turned to either way; none with one page.
function BasicQOL.Album.Page(kind, group, page, per)
  local L = view
  if L == nil or roster == nil then
    return false
  end
  local g = page_group(kind, group)
  if g == nil then
    return false
  end
  per = math.max(1, int(per) or 20)
  local pages = math.max(1, math.ceil(#g.list / per))
  page = math.max(1, math.min(pages, int(page) or 1))
  local have = view_owned or {}
  -- counted once per opening: a group can hold thousands of players
  view_counts[g] = view_counts[g] or count(g.list, have)
  local out = { page = page, pages = pages, total = #g.list, owned = view_counts[g], rows = {} }
  for k = 1, per do
    local e = g.list[(page - 1) * per + k]
    if e == nil then
      break
    end
    local source_series = e.si and roster.cat.series[e.si]
    local game_name_text = source_series and source_series.name_text
    local game = (game_name_text and text_of(L.series_rows, game_name_text)) or ""
    local rarity = e.special and e.rarity or view_rarity
    if view_hidden[e] then
      -- a locked row: no card, face, name or team (field 11 = locked); field 15 = the crest in place of his face
      out.rows[k] = { 0, 0, view_hidden_name, "", game, have[e] ~= nil, view_level, rarity, NO_DRESS_TEAM, {}, true, false,
                      0, "", locked_crest(e) }
    else
      out.rows[k] = { e.base, e.param, L.name[e], (e.team and L.team_name(e.team)) or "", game, have[e] ~= nil,
                      view_level, rarity, NO_DRESS_TEAM, row_teams(L, e), false, VRFW.character.rarity_buyable(rarity),
                      have[e] or 0, row_staff(e.param) }
    end
  end
  out.ahead = {}
  local near = pages > 1 and { page % pages + 1 } or {}
  if pages > 2 then near[2] = (page - 2) % pages + 1 end
  for _, p in ipairs(near) do
    local first = (p - 1) * per
    for k = 1, per do
      local e = g.list[first + k]
      if e == nil then break end
      if not view_hidden[e] then out.ahead[#out.ahead + 1] = { e.base, e.param, row_staff(e.param) } end
    end
  end
  return out
end

-- the album's filter ----------------------------------------------------------------------------------------------
-- The game's filter window chooses it (VRFW.chara_filter_window, docs/framework/chara-filter-tab.md): its params as
-- "type,value,option" tokens, the declared tab's rows as "fact,<kind>,<row>"; the album tests every row itself.

local ALL_TYPE = 9            -- an «all of a category» param: value = the category's list item type
local TEAM_TYPE = 2           -- a team row: value = team id, option = the series slot
local SERIES_SLOTS = 9        -- the team tab's series slots (option of a team row and of its «all»)
local FACTS_TYPE = 12         -- the declared tab's «all» is (9, 12, 0)
-- the list item types the album tests: the row's value of each
local ROLE_OF_STAFF = { [""] = 1, coach = 2, manager = 3 }
local FIELD_TYPES = { [3] = "position", [4] = "element", [6] = "gender", [7] = "build", [11] = "role" }
local BUILD_KIND = "body_build"   -- the album build rows (type 7) are the body build facts' rows, in order
local CLUB_KIND, CLUB_IN, CLUB_OUT = "club", 1, 2

-- the spec as { fields = { [field] = set }, teams = set | nil, slots = { [slot] = true }, facts = { [kind] = set } |
-- nil }; nil when nothing is left out ("" or every category whole)
local function parse_filter(spec)
  local whole, ticked, teams, slots, facts, facts_whole = {}, {}, {}, {}, {}, false
  for token in tostring(spec or ""):gmatch("%S+") do
    local kind, row = token:match("^fact,([%w_]+),(%d+)$")
    if kind ~= nil then
      facts[kind] = facts[kind] or {}
      facts[kind][tonumber(row)] = true
    else
      local t, v, o = token:match("^(%d+),(%-?%d+),(%-?%d+)$")
      t, v, o = tonumber(t), tonumber(v), tonumber(o)
      if t == ALL_TYPE and v == TEAM_TYPE then
        slots[o] = true
      elseif t == ALL_TYPE and v == FACTS_TYPE then
        facts_whole = true
      elseif t == ALL_TYPE and FIELD_TYPES[v] then
        whole[FIELD_TYPES[v]] = true
      elseif t == TEAM_TYPE then
        teams[u32(v)] = true
      elseif t ~= nil and FIELD_TYPES[t] then
        local field = FIELD_TYPES[t]
        ticked[field] = ticked[field] or {}
        ticked[field][v] = true
      end
    end
  end
  if spec == nil or spec == "" then return nil end
  local filter, any = { fields = {}, slots = slots }, false
  for _, field in pairs(FIELD_TYPES) do
    if not whole[field] then
      filter.fields[field] = ticked[field] or {}
      any = true
    end
  end
  for slot = 1, SERIES_SLOTS do
    if not slots[slot] then
      filter.teams = teams
      any = true
      break
    end
  end
  if not facts_whole and next(facts) ~= nil then
    filter.facts = facts
    any = true
  end
  return any and filter or nil
end

-- a row's value of `field`: a number, or a set of rows (the build facts)
local function field_value(e, field)
  if field == "role" then return ROLE_OF_STAFF[row_staff(e.param)] or 1 end
  if field == "build" then return e.filter.facts[BUILD_KIND] or {} end
  return e.filter[field]
end

-- true when `value` (a number or a set of rows) is among `set`
local function holds(value, set)
  if type(value) ~= "table" then return set[value] == true end
  for v in pairs(value) do
    if set[v] then return true end
  end
  return false
end

-- a row's series slot in the team tab, 0 when its series has none
local function series_slot(e)
  local s = e.si and roster.cat.series[e.si]
  return s and s.ty or 0
end

-- a locked row passes no filter (his position, element or team would tell who he is)
local function passes_filter(e, filter)
  if view_hidden[e] then return false end
  for field, set in pairs(filter.fields) do
    if not holds(field_value(e, field), set) then return false end
  end
  if filter.facts then
    for kind, set in pairs(filter.facts) do
      local value = kind == CLUB_KIND and ((view_owned or {})[e] and CLUB_IN or CLUB_OUT) or e.filter.facts[kind] or {}
      if not holds(value, set) then return false end
    end
  end
  if filter.teams and not filter.slots[series_slot(e)] then
    for _, t in ipairs(e.teams or {}) do
      if filter.teams[t] then return true end
    end
    return false
  end
  return true
end

-- the opening's groups with only the rows that pass; a group left empty is gone, the bar pages renumbered
local function filtered_groups(filter)
  local out = {}
  for kind, gl in ipairs(view_shown) do
    local kept = {}
    for _, g in ipairs(gl) do
      local list = {}
      for _, e in ipairs(g.list) do
        if passes_filter(e, filter) then list[#list + 1] = e end
      end
      if #list > 0 then
        kept[#kept + 1] = group_copy(g, list)
      end
    end
    out[kind] = renumber_pages(kept)
  end
  return out
end

-- CMND_BASICQOL_ALBUM_FILTER_COUNT(spec) -> the album's revealed players that pass ("": every one)
function BasicQOL.Album.FilterCount(spec)
  local L = view
  if L == nil or roster == nil then return 0 end
  local filter = parse_filter(spec)
  if filter == nil then return view_revealed_total end
  local shown = 0
  for _, e in ipairs(roster.entries) do
    if L.name[e] ~= "" and passes_filter(e, filter) then shown = shown + 1 end
  end
  return shown
end

-- CMND_BASICQOL_ALBUM_FILTER_SET(spec) -> { groups } of the album's lists under it ("" lifts the filter)
function BasicQOL.Album.FilterSet(spec)
  local L = view
  if L == nil or roster == nil then return false end
  local filter = parse_filter(spec)
  view_groups = filter and filtered_groups(filter) or nil
  view_counts = {}
  search_group = nil
  return { groups = groups_out(view_groups or view_shown) }
end

ensure_roster()
VRFW.job.start(TEAM_INDEX_JOB, build_team_index)

-- A step timer of one handler call: each mark adds the step's real time and the change of the script's Lua memory.
local function step_timer()
  local t = { parts = {}, at = VRFW.clock_us(), kb = VRFW.memory_kb() }
  t.start_kb = t.kb
  -- Ends step `name`; a negative memory change means the collector freed more than the step allocated.
  function t.mark(name)
    local at, kb = VRFW.clock_us(), VRFW.memory_kb()
    t.parts[#t.parts + 1] = string.format("%s %.1f ms %+.0f KB", name, (at - t.at) / 1000, kb - t.kb)
    t.at, t.kb = at, kb
  end
  -- Starts the next step's clock now: the frames a job waited for its next slice are no step's time.
  function t.resume()
    t.at, t.kb = VRFW.clock_us(), VRFW.memory_kb()
  end
  -- The steps as one log text.
  function t.text()
    return string.format("%s; script memory %.0f -> %.0f KB", table.concat(t.parts, ", "), t.start_kb, t.kb)
  end
  return t
end

-- A timer whose marks do nothing, for the callers that time no steps.
local NO_TIMER = { mark = function() end }

-- builds the names of the game language `lang` once (the start cache keeps them); `when` names the moment in a warning
local function build_language_names(lang, when, timer)
  timer = timer or NO_TIMER
  if type(lang) ~= "string" or lang == "" or roster == nil then return end
  local base_before = bases[lang]
  local ok, e = pcall(language_base, lang)
  timer.mark(bases[lang] ~= base_before and "names rebuilt" or "names kept")
  if not ok then
    warn("names of " .. lang .. " not built at " .. when .. " (" .. tostring(e) .. ")")
    return
  end
  -- the menu's groups too, so the first opening only counts the club's players
  local groups_before = names[lang]
  ok, e = pcall(function() language_of(lang, menu_labels(lang)) end)
  timer.mark(names[lang] ~= groups_before and "groups rebuilt" or "groups kept")
  if not ok then
    warn("groups of " .. lang .. " not built at " .. when .. " (" .. tostring(e) .. ")")
  end
end

-- the script load (off the game thread) builds the names of the language the game already shows
local ok_lang, load_lang = pcall(VRFW.files.game_language)
if ok_lang then build_language_names(load_lang, "the script load") end

-- the club's players added to the save's unlocks (source "club"), so a player who leaves the club stays revealed
-- whether every saved club player is in the unlocks: a player joins the club only through Party.AddChara (recruitment,
-- drops, gacha, rewards, the office: hook `chara:joined`), so the save adds the club only after a join, never by walking
-- every saved player at each save (50-190 ms on a slot of thousands, 2026-11-24 log)
VRFW.on("chara:joined:post", function()
  club_recorded = false
  return nil
end)

local function record_club(when, timer)
  timer = timer or NO_TIMER
  if roster == nil or not Unlocks.sources().club then return end
  local ok, e = pcall(function()
    local club = saved_club_bases()
    timer.mark("club read")
    Unlocks.doc()
    timer.mark("unlocks doc")
    record_unlocks(club)
    timer.mark("unlocks added")
  end)
  if not ok then warn("club not added to the unlocks at " .. when .. " (" .. tostring(e) .. ")") end
  club_recorded = ok
end

-- a save load builds the game language's names when the script load saw another one, so the first opening only groups them,
-- and adds the club to the unlocks: a job of the frames after the load, one step a frame (51-121 ms in the load's own
-- call, owner log 2026-12-07); a reader (the opening, the wins, a won match, the save) runs its rest first.
-- One log line per save load times its steps, the frames between them left out.
VRFW.on("save:slot_load", function()
  forget_asked_teams()
  -- the loaded slot's club is not in its unlocks yet
  club_recorded = false
  VRFW.job.start(SLOT_LOAD_JOB, function()
    local timer = step_timer()
    local ok, lang = pcall(VRFW.files.game_language)
    if ok then build_language_names(lang, "the save load", timer) end
    VRFW.job.step()
    timer.resume()
    if not club_recorded then record_club("the save load", timer) end
    info("save load steps: " .. timer.text())
  end)
end)

-- The save needs only the club in the unlocks (staged, written with it), and only after a join: the names have no part in
-- it, and a save that comes before the save load job's club step leaves that step to the job (the club it reads is the
-- save's own, so the next save writes it). Finishing the job here put the names (243.9 ms) and the groups and club
-- (157.7 ms) into the save's call, over its CPU budget, and the call failed (owner log 2026-12-08 16:47:59).
VRFW.on("save:before", function()
  if not club_recorded and not VRFW.job.running(SLOT_LOAD_JOB) then record_club("the save") end
end)

-- the rival of a won match (VRFW.match.results: home / away by side) and the album rows of his roster's cards added to
-- the save's unlocks (source "match": a Chronicle battle, a story match, a pachanga, wherever it is played)
local function record_match()
  slot_load_done()
  if not Unlocks.sources().match then return end
  local r = VRFW.match.results.last()
  if type(r) ~= "table" or r.won ~= true then return end
  local rival = u32((r.user_side == 1 and r.home_team or r.away_team) or 0)
  if rival == 0 or ensure_roster() == nil then return end
  local doc = Unlocks.doc()
  local added = Unlocks.add_beaten(doc, rival, team_bases(rival))
  if added > 0 then
    Unlocks.keep(doc)
    info(string.format("match won against team 0x%08X: %d team / player(s) unlocked", rival, added))
  end
end

VRFW.on("script:signal:VRFW.match_result", function()
  -- a won match may be a new Chronicle or story win: the page asks about every team again
  forget_asked_teams()
  local ok, e = pcall(record_match)
  if not ok then warn("match result not added to the unlocks (" .. tostring(e) .. ")") end
end)
