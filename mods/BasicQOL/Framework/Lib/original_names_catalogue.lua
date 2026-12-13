
local M = {}

local Id = VRFW.ids
local Catalogue = VRFW.catalogue
local CHARA_TABLE = Catalogue.CHARA_TABLE
local trim = VRFW.strings.trim

-- Catalogue.crest with no era of its own takes the team's latest era with a crest
local NO_ERA = 0

local u32 = Id.unsigned
local info = VRFW.logger("original_names_catalogue")

M.series_rows = Catalogue.series
M.belong_rows = Catalogue.teams

local function truthy(v)
  return v == true or (type(v) == "number" and v ~= 0)
end

-- the character table's columns M.charas reads besides its `in_<game>` ones
local CHARA_COLUMNS = { "id", "name", "name_text", "short_name_text", "upper_name_text", "series", "team_1", "team_2",
                        "team_3", "serial_no", "flag_31" }

-- the old Lua builder of the catalogue's characters, kept to compare it with VRFW.character.series_catalogue until both match
local function lua_charas(ja_rows, strip)
  local games = {}
  local columns = {}
  for _, n in ipairs(CHARA_COLUMNS) do columns[#columns + 1] = n end
  for _, n in ipairs(VRFW.table.columns(CHARA_TABLE)) do
    if n:match("^in_") then
      games[#games + 1] = n
      columns[#columns + 1] = n
    end
  end
  local out = {}
  -- only the columns read here: the whole table as Lua rows (every cell by name and by position) cost most of a build
  for _, r in ipairs(VRFW.table.rows(CHARA_TABLE, columns)) do
    local name_text = u32(r.name_text)
    local person
    local t = ja_rows and name_text ~= 0 and ja_rows[name_text]
    local s = t and t[0]
    if type(s) == "string" then
      s = trim(strip and strip(s) or s)
      if s ~= "" then
        person = s
      end
    end
    local key = r.name
    local suffixed = type(key) == "string" and key:find("_", 1, true) ~= nil
    local in_games = {}
    for k, n in ipairs(games) do
      if truthy(r[n]) then
        in_games[k] = true
      end
    end
    out[#out + 1] = {
      name_text, u32(r.short_name_text), u32(r.upper_name_text),
      u32(r.series),
      u32(r.team_1), u32(r.team_2), u32(r.team_3),
      u32(r.id),
      person = person or string.format("#%08x", name_text ~= 0 and name_text or u32(r.id)),
      base = not suffixed and not truthy(r.flag_31),
      serial = type(r.serial_no) == "number" and r.serial_no or 0,
      games = in_games,
    }
  end
  return out
end

-- the old Lua builder of the catalogue, kept to compare it with VRFW.character.series_catalogue until both match
local function lua_build(series, belong, charas, decls)
  local team_names, order, emblems, numbers = {}, {}, {}, {}
  for i, b in ipairs(belong) do
    team_names[b.id] = b.name_text
    emblems[b.id] = b.emblems
    numbers[b.id] = b.numbers
    if order[b.id] == nil then
      order[b.id] = i
    end
  end
  local person_of, persons, by_key = {}, {}, {}
  for ci, c in ipairs(charas) do
    local p = by_key[c.person]
    if not p then
      p = #persons + 1
      persons[p] = {}
      by_key[c.person] = p
    end
    local l = persons[p]
    l[#l + 1] = ci
    person_of[ci] = p
  end
  local function is_numbered(t, ty)
    local n = numbers[t]
    return n ~= nil and (n[ty] or 0) > 0
  end
  local out = {}
  for _, s in ipairs(series) do
    local numbered = {}
    if s.ty >= 1 then
      for i, b in ipairs(belong) do
        local n = b.numbers[s.ty]
        if n and n > 0 then
          numbered[#numbered + 1] = { n, i, b.id }
        end
      end
    end
    table.sort(numbered, function(a, b)
      if a[1] ~= b[1] then
        return a[1] < b[1]
      end
      return a[2] < b[2]
    end)
    local teams, in_teams = {}, {}
    for _, x in ipairs(numbered) do
      teams[#teams + 1] = x[3]
      in_teams[x[3]] = true
    end
    local declared, declared_set = {}, {}
    for _, d in ipairs(decls) do
      if d[1] == s.id and not declared_set[d[2]] then
        declared[#declared + 1] = d[2]
        declared_set[d[2]] = true
      end
    end
    local has_decl = #declared > 0
    local extra, in_extra, members, member_teams, has_chara = {}, {}, {}, {}, false
    for ci, c in ipairs(charas) do
      local own = c[4] == s.id
      has_chara = has_chara or own
      local member = own
      if not member and has_decl then
        for k = 5, 7 do
          if c[k] ~= 0 and declared_set[c[k]] then
            member = true
            break
          end
        end
      end
      local guest = not member and s.ty >= 1 and c.games and c.games[s.ty] == true
      if member or guest then
        local mine, all = {}, {}
        for k = 5, 7 do
          local t = c[k]
          if t ~= 0 then
            all[#all + 1] = t
            if s.ty >= 1 and is_numbered(t, s.ty) then
              mine[#mine + 1] = t
            end
          end
        end
        if #mine == 0 and member then
          mine = all
        end
        if #mine > 0 then
          members[#members + 1] = ci
          member_teams[ci] = mine
          for _, t in ipairs(mine) do
            if not in_teams[t] and not in_extra[t] and not declared_set[t] then
              in_extra[t] = #extra + 1
              extra[#extra + 1] = t
            end
          end
        end
      end
    end
    table.sort(extra, function(a, b)
      local oa, ob = order[a] or math.huge, order[b] or math.huge
      if oa ~= ob then
        return oa < ob
      end
      return in_extra[a] < in_extra[b]
    end)
    for _, t in ipairs(extra) do
      teams[#teams + 1] = t
      in_teams[t] = true
    end
    for _, t in ipairs(declared) do
      if not in_teams[t] then
        teams[#teams + 1] = t
        in_teams[t] = true
      end
    end
    if #teams > 0 or has_chara then
      out[#out + 1] = {
        id = s.id, ty = s.ty, name_text = s.name_text,
        teams = teams, declared = declared, declared_set = declared_set, members = members,
        member_teams = member_teams,
      }
    end
  end
  return { series = out, team_names = team_names, charas = charas, emblems = emblems,
           person_of = person_of, persons = persons }
end

-- most differences one compare logs by path
local DIFFERENCES_SHOWN = 20

-- the paths where tables `a` and `b` differ (up to DIFFERENCES_SHOWN of them in `shown`): the count
local function differences(a, b, path, shown)
  if type(a) ~= "table" or type(b) ~= "table" then
    if a == b then return 0 end
    if #shown < DIFFERENCES_SHOWN then
      shown[#shown + 1] = string.format("%s: Lua %s, Rust %s", path, tostring(a), tostring(b))
    end
    return 1
  end
  local n = 0
  for k, v in pairs(a) do
    n = n + differences(v, b[k], path .. "." .. tostring(k), shown)
  end
  for k, v in pairs(b) do
    if a[k] == nil then n = n + differences(nil, v, path .. "." .. tostring(k), shown) end
  end
  return n
end

-- the compare mode of the move to Rust: the old Lua builder over the same inputs against the Rust catalogue `cat`
local function compare(cat, pairs, names_key)
  local ja_rows = names_key and VRFW.files.text_rows(names_key) or nil
  local old = lua_build(M.series_rows(), M.belong_rows(), lua_charas(ja_rows, VRFW.names.without_furigana), pairs)
  local shown = {}
  local n = differences(old, cat, "catalogue", shown)
  info(string.format("compare with VRFW.character.series_catalogue: %d series, %d characters, %d difference(s)%s",
    #cat.series, #cat.charas, n, #shown > 0 and (" (" .. table.concat(shown, "; ") .. ")") or ""))
end

--- The catalogue of every series (VRFW.character.series_catalogue): `pairs` = { { series, team } } the mods declare;
--- `names_key` = the character name text file that tells persons apart (nil: each name text is a person).
function M.catalogue(pairs, names_key)
  local cat = VRFW.character.series_catalogue(pairs, names_key)
  if VRFW.prebuilt_compare("series_catalogue") then compare(cat, pairs, names_key) end
  return cat
end

local function better(cat, s, a, b)
  local ca, cb = cat.charas[a], cat.charas[b]
  if (ca.base == true) ~= (cb.base == true) then
    return ca.base == true
  end
  local oa, ob = ca[4] == s.id, cb[4] == s.id
  if oa ~= ob then
    return oa
  end
  local sa = (ca.serial or 0) > 0 and ca.serial or math.huge
  local sb = (cb.serial or 0) > 0 and cb.serial or math.huge
  if sa ~= sb then
    return sa < sb
  end
  return a < b
end

local function face_of(cat, s, p, cands)
  local best = cands[1]
  for i = 2, #cands do
    if better(cat, s, cands[i], best) then
      best = cands[i]
    end
  end
  if cat.charas[best].base ~= true then
    for _, ci in ipairs(cat.persons[p] or {}) do
      if cat.charas[ci].base == true and better(cat, s, ci, best) then
        best = ci
      end
    end
  end
  return best
end

-- every chara_base key of the person of chara index `ci`
local function person_ids(cat, ci)
  local out = {}
  local p = cat.person_of and cat.person_of[ci]
  for _, x in ipairs(p and cat.persons[p] or { ci }) do
    local id = cat.charas[x][8]
    if id ~= 0 then
      out[#out + 1] = id
    end
  end
  return out
end

local function rows_all(cat, s)
  if s.rows_all then
    return s.rows_all
  end
  local by = {}
  for _, ci in ipairs(s.members) do
    local p = cat.person_of and cat.person_of[ci] or -ci
    for _, t in ipairs(s.member_teams and s.member_teams[ci] or {}) do
      local b = by[t]
      if not b then
        b = { order = {}, cands = {} }
        by[t] = b
      end
      local l = b.cands[p]
      if not l then
        l = {}
        b.cands[p] = l
        b.order[#b.order + 1] = p
      end
      if l[#l] ~= ci then
        l[#l + 1] = ci
      end
    end
  end
  local rows = {}
  for _, t in ipairs(s.teams) do
    local b = by[t]
    if b and #b.order > 0 then
      local players, persons = {}, {}
      for _, p in ipairs(b.order) do
        persons[#persons + 1] = p
        players[#players + 1] = p > 0 and face_of(cat, s, p, b.cands[p]) or b.cands[p][1]
      end
      rows[#rows + 1] = { team = t, players = players, persons = persons, cands = b.cands }
    end
  end
  s.rows_all = rows
  return rows
end

local function claim_order(cat)
  local idx = {}
  for i = 1, #cat.series do
    idx[i] = i
  end
  table.sort(idx, function(a, b)
    local ta, tb = cat.series[a].ty, cat.series[b].ty
    ta = (ta or 0) >= 1 and ta or math.huge
    tb = (tb or 0) >= 1 and tb or math.huge
    if ta ~= tb then
      return ta < tb
    end
    return a < b
  end)
  return idx
end

function M.assign(cat)
  if cat.home then
    return cat.home
  end
  local home = {}
  for _, si in ipairs(claim_order(cat)) do
    local s = cat.series[si]
    local rows = rows_all(cat, s)
    local has = {}
    local cands = {}
    local first = {}
    for _, r in ipairs(rows) do
      for _, p in ipairs(r.persons) do
        if home[p] == nil then
          local h = has[p]
          if not h then
            h = {}
            has[p] = h
            cands[p] = {}
            first[p] = r.team
          end
          h[r.team] = true
          for _, ci in ipairs(r.cands[p] or {}) do
            cands[p][#cands[p] + 1] = ci
          end
        end
      end
    end
    for p, h in pairs(has) do
      local team = first[p]
      if p > 0 then
        local face = face_of(cat, s, p, cands[p])
        for _, t in ipairs(s.member_teams[face] or {}) do
          if h[t] then
            team = t
            break
          end
        end
      end
      home[p] = { si, team }
    end
  end
  for si, s in ipairs(cat.series) do
    local out = {}
    for _, r in ipairs(rows_all(cat, s)) do
      local players, persons = {}, {}
      for j, p in ipairs(r.persons) do
        local h = home[p]
        if h and h[1] == si and h[2] == r.team then
          players[#players + 1] = r.players[j]
          persons[#persons + 1] = p
        end
      end
      if #players > 0 then
        out[#out + 1] = { team = r.team, players = players, persons = persons }
      end
    end
    s.rows = out
  end
  cat.home = home
  return home
end

function M.rows(cat, s)
  if not s.rows then
    M.assign(cat)
  end
  return s.rows
end

function M.team_emblem(_, team, ty)
  return Catalogue.crest(team, Catalogue.era_of_type(ty) or NO_ERA)
end

function M.count(chosen)
  local n = 0
  for _ in pairs(chosen) do
    n = n + 1
  end
  return n
end

local sorted_keys = VRFW.lists.sorted_keys

-- canonical text of a selection (equality)
function M.sel_key(chosen)
  local parts = {}
  for _, id in ipairs(sorted_keys(chosen)) do
    parts[#parts + 1] = string.format("%08x", id)
  end
  return table.concat(parts, ",")
end

function M.normalize(cat, chosen)
  local out = {}
  for ci, c in ipairs(cat.charas) do
    if c[8] ~= 0 and chosen[c[8]] and not out[c[8]] then
      for _, id in ipairs(person_ids(cat, ci)) do
        out[id] = true
      end
    end
  end
  return out
end

-- (on, total) of a list of chara indices
function M.players_on(cat, players, chosen)
  local on = 0
  for _, ci in ipairs(players) do
    if chosen[cat.charas[ci][8]] then
      on = on + 1
    end
  end
  return on, #players
end

-- sorted chara_text ids of every chosen character's names, and the number of characters
function M.chara_name_ids(cat, chosen)
  local ids, n = {}, 0
  for _, c in ipairs(cat.charas) do
    if c[8] ~= 0 and chosen[c[8]] then
      n = n + 1
      for k = 1, 3 do
        if c[k] ~= 0 then
          ids[c[k]] = true
        end
      end
    end
  end
  return sorted_keys(ids), n
end

function M.team_name_ids(cat, chosen, all)
  local full = {}
  for _, s in ipairs(cat.series) do
    for _, r in ipairs(rows_all(cat, s)) do
      local on, n = M.players_on(cat, r.players, chosen)
      if all or (n > 0 and on == n) then
        if full[r.team] == nil then
          full[r.team] = true
        end
      else
        full[r.team] = false
      end
    end
    if all then
      for _, t in ipairs(s.teams) do
        full[t] = true
      end
    end
  end
  local ids = {}
  for t, ok in pairs(full) do
    local nm = cat.team_names[t]
    if ok and nm and nm ~= 0 then
      ids[nm] = true
    end
  end
  return sorted_keys(ids)
end

function M.picker(cat, chosen)
  local c = M.normalize(cat, chosen)
  local page, any = nil, nil
  for i, s in ipairs(cat.series) do
    local rows = M.rows(cat, s)
    if #rows > 0 and any == nil then
      any = i
    end
    for _, r in ipairs(rows) do
      for _, ci in ipairs(r.players) do
        if c[cat.charas[ci][8]] then
          page = i
          break
        end
      end
      if page then
        break
      end
    end
    if page then
      break
    end
  end
  return { chosen = c, start = M.sel_key(c), page = page or any or 1, row = 0 }
end

-- the page `dir` (-1 / 1) away, wrapping, skipping pages without team rows
function M.step_page(cat, p, dir)
  local n = #cat.series
  if n > 0 and dir ~= 0 then
    local page = p.page
    for _ = 1, n do
      page = ((page - 1 + dir) % n) + 1
      if #M.rows(cat, cat.series[page]) > 0 then
        p.page = page
        break
      end
    end
  end
  p.row = 0
end

-- (players on, players) of the current page, each person once
function M.page_counts(cat, p)
  local s = cat.series[p.page]
  if not s then
    return 0, 0
  end
  local on, n, seen = 0, 0, {}
  for _, r in ipairs(M.rows(cat, s)) do
    for j, ci in ipairs(r.players) do
      local who = r.persons and r.persons[j] or -ci
      if not seen[who] then
        seen[who] = true
        n = n + 1
        if p.chosen[cat.charas[ci][8]] then
          on = on + 1
        end
      end
    end
  end
  return on, n
end

function M.toggle(cat, p, j)
  local s = cat.series[p.page]
  local r = s and M.rows(cat, s)[p.row]
  if not r then
    return false, 0, 0
  end
  local function set(ci, on)
    for _, id in ipairs(person_ids(cat, ci)) do
      p.chosen[id] = on or nil
    end
  end
  local state
  if j == 0 then
    local on, n = M.players_on(cat, r.players, p.chosen)
    state = on < n
    for _, ci in ipairs(r.players) do
      set(ci, state)
    end
  else
    local ci = r.players[j]
    local id = ci and cat.charas[ci][8] or 0
    if id == 0 then
      return false, M.players_on(cat, r.players, p.chosen)
    end
    state = not p.chosen[id]
    set(ci, state)
  end
  local on, n = M.players_on(cat, r.players, p.chosen)
  return state, on, n
end

function M.changed(p)
  return M.sel_key(p.chosen) ~= p.start
end

return M
