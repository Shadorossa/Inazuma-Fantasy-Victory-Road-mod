-- mods_menu (VRFW): the problems of every mod in the report of this start, by mod, and the credits' data. Nothing here draws.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local CE, Call, Crc, Int, M, ModById = Screen.CE, Screen.call, Screen.crc, Screen.int, Screen.M, Screen.mod_by_id
local BASE, Literal, RV, Str, T = Screen.BASE, Screen.literal, Screen.RV, Screen.str, Screen.T

local PR = {
  VERSION = Crc("CMND_VRFW_REPORT_VERSION"),
  MAX = 600,
  GAME = "@game",                           -- the group of the game's own scripts and of the game version
  RANK = {error = 1, warn = 2, info = 3},
  SEVERITIES = {"error", "warn", "info"},   -- the order the rows are read in
  FILTERS = {{key = "pr_problems", sev = {error = true, warn = true}}, {key = "pr_errors", sev = {error = true}},
             {key = "pr_warnings", sev = {warn = true}}, {key = "pr_info", sev = {info = true}}},
  data = nil, ver = nil, ids = nil,         -- what Read answered, the report version and the language it was read in
  count = nil, count_ver = nil,             -- the count of the cover's button and the report version it was counted at
}

-- the place of a group: the game first, the framework second, then the mods in load order, unknown ids last
local function GroupRank(id)
  if id == PR.GAME then
    return -2
  end
  local m = ModById(id)
  if m == nil then
    return 100000
  end
  if m == Screen.base_mod() then
    return -1
  end
  return m.pos > 0 and m.pos or (50000 + (m.idx or 0))
end

-- The name and version a group of problems shows.
local function GroupName(id)
  if id == PR.GAME then
    return T("pr_group_game"), ""
  end
  local m = ModById(id)
  if m == nil then
    return id, ""
  end
  return m.name ~= "" and m.name or m.id, m.version
end

-- The report of every mod: {groups = {id, name, version, items, n}, total, n = per severity, cut = per severity}.
local function Read()
  local ver, ids = Int(Call(PR.VERSION)), Screen.text_ids()
  if PR.data ~= nil and PR.ver == ver and PR.ids == ids then
    return PR.data
  end
  local groups, list = {}, {}
  -- cut[sev]: the report has more rows of that severity than PR.MAX left room to read
  local d = {groups = list, total = 0, n = {error = 0, warn = 0, info = 0}, cut = {}}
  local left = PR.MAX
  for _, want in ipairs(PR.SEVERITIES) do
    local n = Int(Call(M.REPORT_COUNT, "", "", want))
    d.n[want] = n
    d.total = d.total + n
    d.cut[want] = n > left
    for i = 0, math.min(n, left) - 1 do
      local sev, ty, code, loc, msg, mod, _, _, win, _, cat, hint = Call(M.REPORT_ROW, i, "", "", want)
      local e = {sev = Str(sev), ty = Str(ty), code = Str(code), loc = Str(loc), msg = Str(msg), win = Str(win),
                 cat = Str(cat), hint = Str(hint)}
      if PR.RANK[e.sev] ~= nil then
        local gid = (e.ty == "game_script" or e.ty == "game") and PR.GAME or Str(mod)
        local g = groups[gid]
        if g == nil then
          g = {id = gid, items = {}, n = {error = 0, warn = 0, info = 0}}
          groups[gid] = g
          list[#list + 1] = g
        end
        -- the place inside the mod's folder (the core writes mods/<id>/<file>:<line>; "-" = none)
        e.where = e.loc == "-" and "" or (string.gsub(e.loc, "^mods/[^/]+/", ""))
        e.title = RV.head(e, RV.wanted(e))
        if e.win ~= "" then
          e.msg = e.msg .. "  (" .. T("rp_winner", e.win) .. ")"
        end
        g.items[#g.items + 1] = e
        g.n[e.sev] = g.n[e.sev] + 1
      end
    end
    left = left - math.min(n, left)
  end
  for _, g in ipairs(list) do
    g.rank = GroupRank(g.id)
    g.name, g.version = GroupName(g.id)
    table.sort(g.items, function(a, b)
      if a.sev ~= b.sev then
        return PR.RANK[a.sev] < PR.RANK[b.sev]
      end
      if a.code ~= b.code then
        return a.code < b.code
      end
      if a.ty ~= b.ty then
        return a.ty < b.ty
      end
      return a.where < b.where
    end)
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then
      return a.rank < b.rank
    end
    return a.id < b.id
  end)
  PR.data, PR.ver, PR.ids = d, ver, ids
  return d
end

-- The problems filter k (of CE.PROBLEM_FILTERS) lists: {groups = {name, version, mod, items}, text = the filter in words,
-- cut = the report has more than it read, total = every entry}.
CE.PROBLEM_FILTERS = #PR.FILTERS
function CE.problems(k)
  local d, filter = Read(), PR.FILTERS[k]
  local out = {groups = {}, total = d.total, cut = false, n = 0}
  for sev in pairs(filter.sev) do
    out.n = out.n + d.n[sev]
    out.cut = out.cut or d.cut[sev] == true
  end
  out.text = T(filter.key, out.n)
  for _, g in ipairs(d.groups) do
    local items = {}
    for _, e in ipairs(g.items) do
      if filter.sev[e.sev] then
        items[#items + 1] = e
      end
    end
    if #items > 0 then
      out.groups[#out.groups + 1] = {name = g.name, version = g.version, mod = ModById(g.id), items = items}
    end
  end
  return out
end

-- How many errors and warnings the report has (the cover's button): the report's own counts, no row read.
function CE.problem_count()
  local ver = Int(Call(PR.VERSION))
  if PR.count == nil or PR.count_ver ~= ver then
    PR.count = Int(Call(M.REPORT_COUNT, "", "", "error")) + Int(Call(M.REPORT_COUNT, "", "", "warn"))
    PR.count_ver = ver
  end
  return PR.count
end

local AB = {
  ATTRIBUTION = Crc("CMND_VRFW_MM_ATTRIBUTION"),
  attribution = nil, attribution_lang = nil,   -- {uses, marks, path, sprite, w, h}, false without DLSS; read once per language
}

-- NVIDIA's attribution in the screen's language, or nil when the build has no DLSS.
function CE.attribution()
  local lang = Screen.lang()
  if AB.attribution == nil or AB.attribution_lang ~= lang then
    local built, uses, marks, path, sprite, w, h = Call(AB.ATTRIBUTION, lang)
    AB.attribution = built == true and {uses = Str(uses), marks = Str(marks), path = Str(path), sprite = Str(sprite), w = Int(w), h = Int(h)} or false
    AB.attribution_lang = lang
  end
  return AB.attribution or nil
end

-- The third-party notices of [config.mods_screen.credits]: {name, owner, licence text}, in the declared order.
function CE.notices()
  local function list(key)
    return { VRFW.host.config_optional(BASE, "mods_screen.credits." .. key, "string") }
  end
  local names, owners, licences = list("notice_names"), list("notice_owners"), list("notice_licences")
  local out = {}
  for i = 1, #names do
    out[#out + 1] = {name = Str(names[i]), owner = Str(owners[i]), licence = T(Str(licences[i]))}
  end
  return out
end
