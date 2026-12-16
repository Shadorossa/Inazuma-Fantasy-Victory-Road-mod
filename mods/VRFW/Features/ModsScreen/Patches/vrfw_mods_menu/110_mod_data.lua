-- mods_menu (VRFW): what the installed mods say about themselves: state, requirements, description, release notes, tags,
-- modules and the report of this start. Nothing here draws.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local BASE, C, CE, Call, INFO, Int = Screen.BASE, Screen.C, Screen.CE, Screen.call, Screen.INFO, Screen.int
local KeyOf, M, ModById, NameOf, RV, Size = Screen.key_of, Screen.M, Screen.mod_by_id, Screen.name_of, Screen.RV, Screen.size
local Str, T, Text, TextIdKey, Warnings, cnt = Screen.str, Screen.T, Screen.text, Screen.text_id_key, Screen.warnings, Screen.cnt

-- The name of mod m as the player reads it.
function INFO.name(m)
  return m.name ~= "" and m.name or m.id
end

-- The state of mod m in words.
function INFO.state(m)
  if m.pending then
    return T(m.enabled and "st_pend_on" or "st_pend_off")
  end
  if m.enabled and m.state == 1 then
    return T("st_skip")
  end
  return T(m.enabled and "st_on" or "st_off")
end

function INFO.provides(m)
  if m.provides_text == nil then
    m.provides_text = Str(Call(M.PROVIDES, m.id))
  end
  return m.provides_text
end

function INFO.requires(m)
  local raw = Text(m, 2)
  if raw == "" then
    return ""
  end
  local base, parts = ModById(BASE), {}
  if base ~= nil then
    for item in string.gmatch(INFO.provides(base), "[^,%s]+") do
      local n = string.match(item, "^([%w_]+)")
      if n ~= nil then
        parts[n] = true
      end
    end
  end
  local function need(op, ver)
    if ver == "" then
      return ""
    end
    if op == "" or op == ">=" then
      return " (" .. ver .. "+)"
    end
    return " (" .. op .. " " .. ver .. ")"
  end
  local fw, fwv, out, seen = false, "", {}, {}
  for req in string.gmatch(raw, "[^,\n]+") do
    local name, op, ver = string.match(req, "^%s*([%w_%.%-]+)%s*([<>=!~]*)%s*([^%s]*)%s*$")
    if name ~= nil then
      local key = KeyOf(name)
      if key == BASE or parts[name] then
        fw = true
        if key == BASE and ver ~= "" then
          fwv = need(op, ver)
        end
      elseif not seen[key] then
        seen[key] = true
        out[#out + 1] = NameOf(name) .. need(op, ver)
      end
    end
  end
  if fw then
    table.insert(out, 1, ((base ~= nil and base.name ~= "") and base.name or "VRFW") .. fwv)
  end
  return table.concat(out, ", ")
end

INFO.PERMS = {}
function INFO.perms(m)
  local p = INFO.PERMS[m.id]
  if p == nil then
    p = Str(Call(M.PERMS, m.id))
    INFO.PERMS[m.id] = p
  end
  return p
end

-- The description of mod m in the game's language: its first paragraph, then the whole text.
function INFO.description(m)
  local id = TextIdKey(m.id .. ".mod_description")
  local s = id ~= nil and Str(Call(C.TEXT_GET, id)) or ""
  if s == "" then
    s = Text(m, 0)
  end
  s = string.gsub(s, "\r", "")
  local first, rest = string.match(s, "^(.-)\n%s*\n(.*)$")
  if first ~= nil and string.find(rest, "%S") ~= nil then
    return first, s
  end
  return s, s
end

-- the framework's parts (the names its mod.toml `provides`): a requirement on one is a requirement on the framework
function INFO.base_parts()
  local parts = {}
  local base_mod = Screen.base_mod()
  if base_mod ~= nil then
    for item in string.gmatch(INFO.provides(base_mod), "[^,%s]+") do
      local n = string.match(item, "^([%w_%.%-]+)")
      if n ~= nil then
        parts[n] = true
      end
    end
  end
  return parts
end

-- the installed mod that answers requirement `name`: the mod of that id, else one whose `provides` names it
function INFO.provider(name)
  local d = ModById(name)
  if d ~= nil then
    return d
  end
  for _, o in ipairs(Screen.mods()) do
    for item in string.gmatch(INFO.provides(o), "[^,%s]+") do
      local n = string.match(item, "^([%w_%.%-]+)")
      if n ~= nil and string.lower(n) == string.lower(name) then
        return o
      end
    end
  end
  return nil
end

-- What mod m needs, the framework first: {label (with the version asked), key, mod (nil = not installed), name, ok,
-- reason (why it is not met)}.
function INFO.needs(m)
  if m.needs ~= nil then
    return m.needs
  end
  local old = {}
  for line in string.gmatch(Text(m, 7), "[^\n]+") do
    local kind, other = string.match(line, "^(%a+)|([^|]*)|")
    if kind == "version" and other ~= nil then
      old[other] = true
    end
  end
  local out, seen, parts = {}, {}, INFO.base_parts()
  for req in string.gmatch(Text(m, 2), "[^,\n]+") do
    local name, op, ver = string.match(req, "^%s*([%w_%.%-]+)%s*([<>=!~]*)%s*([^%s]*)%s*$")
    if name ~= nil then
      local own = KeyOf(name)
      local key = (own == BASE or parts[name]) and BASE or own
      if not seen[key] then
        seen[key] = true
        local d = key == BASE and Screen.base_mod() or INFO.provider(name)
        local short = (d ~= nil and d.name ~= "") and d.name or (key == BASE and "VRFW" or name)
        local label = short
        if key == own and ver ~= "" then
          label = label .. ((op == "" or op == ">=") and (" (" .. ver .. "+)") or (" (" .. op .. " " .. ver .. ")"))
        end
        local row = {label = label}
        local too_old = old[name] or old[key] or old[own] or (d ~= nil and old[d.id])
        row.key, row.mod, row.name = key, d, short
        row.ok = d ~= nil and d.enabled and not too_old
        row.reason = (d == nil and T("dep_missing")) or (too_old and T("dep_old")) or ((not d.enabled) and T("st_off")) or ""
        if key == BASE then
          table.insert(out, 1, row)
        else
          out[#out + 1] = row
        end
      end
    end
  end
  m.needs = out
  return out
end

-- "Required by": the names of the installed mods whose `requires` names this mod (its id or a name it provides)
function INFO.needed_by(m)
  if m.needed_by ~= nil then
    return m.needed_by
  end
  local mine = {[m.id] = true}
  for item in string.gmatch(INFO.provides(m), "[^,%s]+") do
    local n = string.match(item, "^([%w_%.%-]+)")
    if n ~= nil then
      mine[n] = true
    end
  end
  local out = {}
  for _, o in ipairs(Screen.mods()) do
    if o ~= m then
      for req in string.gmatch(Text(o, 2), "[^,\n]+") do
        local name = string.match(req, "^%s*([%w_%.%-]+)")
        if name ~= nil and (mine[name] or mine[KeyOf(name)]) then
          out[#out + 1] = o.name ~= "" and o.name or o.id
          break
        end
      end
    end
  end
  m.needed_by = out
  return out
end

-- the lines of a "\n"-joined answer
function CE.lines(s)
  local out = {}
  for l in string.gmatch(s or "", "[^\n]+") do
    out[#out + 1] = l
  end
  return out
end

-- {defs in order}, {id -> def}; def = {id, text}
function CE.read_tag_defs()
  local text_ids = Screen.text_ids()
  if CE.tag_src ~= text_ids then
    CE.tag_src, CE.tag_defs, CE.tag_by = text_ids, {}, {}
    for i = 0, Int(Call(M.TAG_DEFS)) - 1 do
      local id, text = Call(M.TAG_DEF, i)
      if Str(id) ~= "" then
        local t = {id = Str(id), text = Str(text)}
        CE.tag_defs[#CE.tag_defs + 1] = t
        CE.tag_by[t.id] = t
      end
    end
  end
  return CE.tag_defs, CE.tag_by
end

-- a text key of a mod's text rows in the game's language (menu_text), "" when the game has none
function CE.key_text(key)
  local id = (key or "") ~= "" and TextIdKey(key) or nil
  return id ~= nil and Str(Call(C.TEXT_GET, id)) or ""
end

-- a tag's label in the game's language (its text key in menu_text), else its id
function CE.tag_label(t)
  if t.label == nil then
    local s = CE.key_text(t.text)
    t.label = s ~= "" and s or t.id
  end
  return t.label
end

-- "Tags" of a mod: the tags of its mod.toml (`tags`) and its mod tags (CMND_VRFW_MM_MOD_TAGS), in words
function CE.mod_tags(m)
  if m.tag_list == nil then
    local out = CE.lines(Text(m, 8))
    local _, by = CE.read_tag_defs()
    for _, id in ipairs(CE.lines(Str(Call(M.MOD_TAGS, m.id)))) do
      if by[id] ~= nil then
        out[#out + 1] = CE.tag_label(by[id])
      end
    end
    m.tag_list = out
  end
  return m.tag_list
end

-- "author · updated · size · place in the load order" (a module: "Module of <parent>" first)
function RV.meta(m)
  local out = {}
  if m.family ~= nil then
    out[#out + 1] = T("module_of", m.family.name)
  end
  out[#out + 1] = m.author ~= "" and m.author or T("no_author_short")
  local d, sz = Text(m, 9), Size(m.size)
  if d ~= "" then
    out[#out + 1] = d
  end
  if sz ~= "" then
    out[#out + 1] = sz
  end
  if m.enabled and m.pos > 0 and m.family == nil then
    out[#out + 1] = T("meta_position", m.pos, cnt.active)
  end
  return table.concat(out, "  ·  ")
end

-- the changelog summary of mod `m` in the game's language: {title, notes} (read once per visit)
function RV.notes(m)
  local ck = "notes:" .. m.id
  local r = RV.cache[ck]
  if r == nil then
    if Screen.lang() == nil then
      Screen.set_lang(Call(C.LANG) or 1)
    end
    local title, notes = Call(M.NOTES, m.id, Screen.lang())
    r = {title = Str(title), notes = CE.lines(Str(notes))}
    RV.cache[ck] = r
  end
  return r
end

-- "keeper_scenes" -> "Keeper scenes": the words of an id
function RV.words(id)
  local s = string.gsub(id, "[_%.%-]+", " ")
  return (string.gsub(s, "^%l", string.upper))
end

-- What mod m offers to other mods (its `provides`), in words.
function RV.offers(m)
  local out = {}
  for item in string.gmatch(INFO.provides(m), "[^,]+") do
    local name = string.match(item, "^%s*([%w_%.%-]+)")
    if name ~= nil and KeyOf(name) ~= m.id then
      local s = CE.key_text(m.id .. ".provides_" .. name)
      if s == "" then
        local o = ModById(name)
        s = (o ~= nil and o.name ~= "") and o.name or RV.words(name)
      end
      out[#out + 1] = s
    end
  end
  return out
end

function RV.folder(m)
  local f = Str(Call(M.FOLDER, m.id))
  return "mods/" .. (f ~= "" and f or m.id)
end

-- True for a mod of the group folder mods/Addon (docs/framework/mod-layout-v2.md «The mods folder and Addon»).
function RV.is_addon(m)
  if m.addon == nil then
    m.addon = string.find(string.lower(RV.folder(m)), "^mods/addon/") ~= nil
  end
  return m.addon
end

-- Everything the player must know about mod m before playing: {red, text}: why it is not loaded, its warnings, what the
-- audio said of it at this start.
function INFO.warnings(m)
  local out = {}
  if m.enabled and m.state == 1 then
    out[#out + 1] = {true, T("state_skip", Text(m, 1))}
  end
  for _, w in ipairs(Warnings(m)) do
    out[#out + 1] = w
  end
  for l in string.gmatch(Str(Call(M.AU_NOTES, m.id)), "[^\n]+") do
    local red, text = string.match(l, "^(%d)|(.*)$")
    if text ~= nil then
      out[#out + 1] = {red == "1", T("au_note", text)}
    end
  end
  return out
end

-- The name of a mod on its parent's page: the title of its release notes, else its module name.
function INFO.module_name(m)
  local title = RV.notes(m).title
  return title ~= "" and title or (m.mname or INFO.name(m))
end

-- The first thing module mod mm needs and has not (its parent aside), nil when it has all.
function RV.module_need(mm)
  for _, d in ipairs(INFO.needs(mm)) do
    if not d.ok and (mm.family == nil or d.key ~= mm.family.id) then
      return d.name
    end
  end
  return nil
end

-- the group of an entry: the core's category (6th extra return of REPORT_ROW), else from the severity (an older core)
function RV.cat(e)
  if e.cat ~= "" then
    return e.cat
  end
  if e.code == "conflict" then
    return "conflict"
  end
  return e.sev == "error" and "error" or (e.sev == "warn" and "warning" or "info")
end

-- the first line(s) an entry's message asks for (the core writes "must start with `type = ...`"), else nil
function RV.wanted(e)
  local w = string.match(e.msg, "must start with `(.+)`")
  if w == nil then
    return nil
  end
  return (string.gsub(w, "` or `", " / "))
end

-- the header of a code's group: its row in the player's language, else the core's English hint, else the code.
function RV.head(e, wanted)
  if e.code == "note" then
    -- a plain note: named by its type
    return T("rc_note", e.ty)
  end
  local k = "rc_" .. e.code
  local s = T(k)
  if s ~= k then
    local w = wanted or 'type = "VRFW.<type>"'
    return VRFW.text_fold.fill_template(s, w)
  end
  return e.hint ~= "" and (e.code .. ": " .. e.hint) or e.code
end

-- the group of an entry: its category and code; a plain note also by its type
function RV.group(e)
  if e.code == "note" then
    return e.cat .. "/note/" .. e.ty
  end
  return e.cat .. "/" .. e.code
end

-- the distinct first lines the entries of one group (category + code) ask for, joined with " / "; nil when none
function RV.group_wanted(items, cat, code)
  local seen, list = {}, {}
  for _, x in ipairs(items) do
    if x.cat == cat and x.code == code then
      local w = RV.wanted(x)
      if w ~= nil and not seen[w] then
        seen[w] = true
        list[#list + 1] = w
      end
    end
  end
  return #list > 0 and table.concat(list, " / ") or nil
end

-- The report of this start for mod `id`: {problems (a `hdr` row before each kind), conflicts, np = how many problems}.
function RV.of(id)
  local r = RV.cache[id]
  if r ~= nil then
    return r
  end
  r = {problems = {}, conflicts = {}, np = 0}
  local items = {}
  local n = math.min(Int(Call(M.REPORT_COUNT, id)), RV.MAX)
  for i = 0, n - 1 do
    local sev, ty, code, loc, msg, _, key, eid, win, others, cat, hint = Call(M.REPORT_ROW, i, id)
    local e = {sev = Str(sev), ty = Str(ty), code = Str(code), loc = Str(loc), msg = Str(msg), key = Str(key), id = Str(eid),
               win = Str(win), others = Str(others), cat = Str(cat), hint = Str(hint)}
    e.cat = RV.cat(e)
    if e.cat == "conflict" then
      r.conflicts[#r.conflicts + 1] = e
    elseif RV.ORDER[e.cat] ~= nil then
      items[#items + 1] = e
    end
  end
  table.sort(items, function(a, b)
    if a.cat ~= b.cat then
      return RV.ORDER[a.cat] < RV.ORDER[b.cat]
    end
    if a.code ~= b.code then
      return a.code < b.code
    end
    if a.ty ~= b.ty then
      return a.ty < b.ty
    end
    if a.loc ~= b.loc then
      return a.loc < b.loc
    end
    return a.msg < b.msg
  end)
  local last = nil
  for _, e in ipairs(items) do
    if RV.group(e) ~= last then
      last = RV.group(e)
      r.problems[#r.problems + 1] = {hdr = true, cat = e.cat, sev = e.sev, text = RV.head(e, RV.group_wanted(items, e.cat, e.code))}
    end
    r.problems[#r.problems + 1] = e
  end
  r.np = #items
  table.sort(r.conflicts, function(a, b)
    if a.id ~= b.id then
      return a.id < b.id
    end
    return a.loc < b.loc
  end)
  RV.cache[id] = r
  return r
end

-- How this mod's changes reach a running game, by type of content ("" when the report says nothing).
function RV.reload(id)
  local ck = "reload:" .. id
  if RV.cache[ck] == nil then
    local parts = {}
    for ty, mode in string.gmatch(Str(Call(M.REPORT_RELOAD, id)), "([%w_]+)=([%w_]+)") do
      parts[#parts + 1] = ty .. " " .. T("rl_" .. mode)
    end
    RV.cache[ck] = #parts > 0 and T("rp_reload", table.concat(parts, " · ")) or ""
  end
  return RV.cache[ck]
end

-- the id a conflict entry is about ("" = none)
function RV.who_id(e)
  if e.id ~= nil and e.id ~= "" then
    return e.id
  end
  return e.key or ""
end
