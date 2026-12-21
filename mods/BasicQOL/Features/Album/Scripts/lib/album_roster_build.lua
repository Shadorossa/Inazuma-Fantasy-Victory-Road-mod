-- Album library: the build of the album's roster (derived table `album_roster`, module form since 2026-12-11). It runs
-- in a VM of its own (VRFW.derived): what it reads is recorded, so the kept roster outlives an install that changes no
-- input (until then a closure build: rebuilt after any mod file change, 1077 ms). Parts: { display_rarity, kept
-- rarities } (album.lua ensure_roster).

local Cat = require "lib/original_names_catalogue"
local Catalogue = VRFW.catalogue
local RealPlayers = VRFW.real_players
local T = require "lib/original_names_tables"
local GameText = VRFW.names
local Fold = VRFW.text_fold
local Unlocks = require "lib/album_unlocks"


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


local CONFIG_KEYS = { display_rarity = "number", game_level_cap = "number", special_icon = "string",
                      team_page_min_players = "number", tie_break = "string",
                      source_lines = "number", player_kinds = "table" }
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


-- the chara_base kinds the album lists ([config.album] player_kinds), as a set
local player_kinds = nil
local function album_kinds()
  if player_kinds == nil then
    player_kinds = {}
    for _, k in ipairs(album_config().player_kinds) do player_kinds[int(k)] = true end
  end
  return player_kinds
end

-- a chara_base row the album may list: a player kind with a serial number (0 = the avatars) and a name
local function is_album_player(r)
  return album_kinds()[int(r.kind)] == true and (int(r.serial_no) or 0) > 0 and u32(r.name_text) ~= 0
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

-- { [series id] = { page, order, icon, icon_off, shown } } of the series the mods declare (VRFW.Series,
-- docs/framework/series.md): the bar page and the order of each one's tab, its bank tab icons ("" = none), and whether
-- the album shows it (`[tabs] album`)
local function declared_tabs(declared_series)
  local out = {}
  for _, d in ipairs(declared_series) do
    out[u32(d.series)] = { page = int(d.page) or GAME_PAGE, order = int(d.order) or GAME_ORDER,
                           icon = d.icon ~= "" and d.icon or nil, icon_off = d.icon_off ~= "" and d.icon_off or nil, shown = d.tabs.album }
  end
  return out
end

-- [series type] = { icon, icon_off }: the tab icons of the game's own series (VRFW.character.game_series, the
-- framework's [defaults.game_series]); a mod's series has its own on its declaration
local function game_tabs()
  local out = {}
  local ok, list = pcall(VRFW.character.game_series)
  for _, s in ipairs(ok and type(list) == "table" and list or {}) do
    out[int(s.type) or 0] = { icon = s.icon ~= "" and s.icon or nil, icon_off = s.icon_off ~= "" and s.icon_off or nil }
  end
  return out
end

-- [series id] = { { team, belong, name_text, emblem }, ... }: the «Equipo» teams of the series whose declaration has
-- an `[album]` (VRFW.character.declared_series `album`, docs/mods/basicqol.md, album team pages): `team` a new team
-- (VRFW.teams.records), `belong` the belong team whose series members join its page (0 = none). An album without
-- `teams` takes the new teams of its series, every mod's, in build order (VRFW.teams.records `series:<key>`), with no
-- belong team. A team the build did not make is left out with a warning.
local function series_album_teams(declared_series)
  local out = {}
  for _, d in ipairs(declared_series) do
    if type(d.album) == "table" then
      local teams, listed = {}, d.album.teams
      if type(listed) ~= "table" or #listed == 0 then
        local okr, records = pcall(VRFW.teams.records, "series:" .. tostring(d.key))
        listed = {}
        for _, rec in ipairs(okr and type(records) == "table" and records or {}) do listed[#listed + 1] = { team = rec.key } end
      end
      for _, t in ipairs(listed) do
        local ref = type(t) == "table" and t.team or nil
        local okr, records = pcall(VRFW.teams.records, tostring(ref))
        local rec = okr and type(records) == "table" and records[1] or nil
        if rec and u32(rec.id or 0) ~= 0 then
          local tid = u32(rec.id)
          local belong = (t.belong or "") ~= "" and Catalogue.id_value(t.belong) or 0
          teams[#teams + 1] = { team = tid, belong = belong, name_text = u32(rec.name_text or 0),
                                emblem = Catalogue.match_team_crest(tid) }
        else
          warn(string.format("series %s: album team %s was not built: left out", tostring(d.key), tostring(ref)))
        end
      end
      out[u32(d.series)] = teams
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
        -- VictoryRoadDeluxe removes the rarities (its no-rarities rule): no «Especiales» page with it, and its
        -- cards stay out of the list (owner 2026-12-19)
        if type(VictoryRoadDeluxe) ~= "table" then
          special_cards[#special_cards + 1] = { p, b, rar }
        end
        is_special[p] = true
      end
    end
  end
  local card = card_of_base(params, shown_rarity)
  VRFW.time.mark_step("roster: cards")
  -- a declared series with a belong team keeps its series and its team in the catalogue, players or not
  local declared_series = VRFW.character.declared_series()
  -- a team series (VRFW.Series `teams`) keeps its series and its new teams in the catalogue too
  local tabs, declared, team_series = declared_tabs(declared_series), {}, {}
  local game_tab = game_tabs()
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
  local cat = Cat.catalogue(declared)
  VRFW.time.mark_step("roster: catalogue")
  for _, teams in pairs(team_series) do
    for _, t in ipairs(teams) do
      cat.team_names[u32(t.team)] = cat.team_names[u32(t.team)] or u32(t.name_text)
    end
  end
  -- a series' «Equipo» teams (its series.toml [album]): their names join the catalogue's team names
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
  VRFW.time.mark_step("roster: album teams")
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
  VRFW.time.mark_step("roster: chara_base rows")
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
  VRFW.time.mark_step("roster: real players")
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
  VRFW.time.mark_step("roster: rows by face")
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
  VRFW.time.mark_step("roster: special players")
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
    if tabs[s.id] and not tabs[s.id].shown then
      -- a declared series the album shows no tab of
    elseif team_series[s.id] then
      local list, groups = team_series_tab(si, s, team_series[s.id])
      if #list > 0 then
        local tab = tabs[s.id] or game_tab[s.ty or 0] or {}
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
        local tab = tabs[s.id] or game_tab[s.ty or 0] or {}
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
  VRFW.time.mark_step("roster: series tabs")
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
  VRFW.time.mark_step("roster: team groups")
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
  VRFW.time.mark_step("roster: specials")
  set_filter_fields({ entries, specials })
  VRFW.time.mark_step("roster: filter fields")
  local roster = { entries = entries, by_base = by_base, of_param = of_param, series = series, teams = teams, cat = cat,
             specials = specials, special_of_param = special_of_param, special_players = special_players,
             unlock_base = unlock_base }
  info(string.format("roster: %d players (%d bases folded into them, %d characters left out as no real player), %d games",
    #entries, folded, not_real, #series))
  return roster
end

return function()
  return build()
end
