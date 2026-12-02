local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local C, Call, Cut, Fit, G, Hit, Int = Screen.C, Screen.call, Screen.cut, Screen.fit, Screen.G, Screen.hit, Screen.int
local K, M, Quad, RV, SE_OK, SP = Screen.K, Screen.M, Screen.quad, Screen.RV, Screen.SE_OK, Screen.SP
local StartCo, Str, T, Txt, Width, Wrap, mouse = Screen.start_co, Screen.str, Screen.T, Screen.txt, Screen.width, Screen.wrap, Screen.mouse
local ui = Screen.ui
local Literal = Screen.literal

function RV.news_lines(m)
  local out = {}
  for _, n in ipairs(RV.notes(m).notes) do
    for i, l in ipairs(Wrap(n, Fit(G.WIN_W - 120, 0.74), 8)) do
      out[#out + 1] = {first = i == 1, text = l}
    end
  end
  return out
end

function RV.draw_news(m)
  local p = ui.popup
  local r = RV.notes(m)
  local x, w = G.WIN_X + 40, G.WIN_W - 80
  local y = RV.body_y() + 34
  Txt("PL", "[CN]" .. Cut(r.title ~= "" and r.title or T("btn_news"), Fit(w - 200, 0.86)) .. "[C]", x, y, 0.86)
  local lines = RV.news_lines(m)
  if #lines == 0 then
    Txt("PL", "[CWG]" .. T("news_none") .. "[C]", x, y + 50, 0.78)
    return
  end
  p.top = math.max(0, math.min(p.top or 0, #lines - RV.NEWS_ROWS))
  for i = 1, math.min(RV.NEWS_ROWS, #lines - p.top) do
    local l = lines[p.top + i]
    local ly = y + 46 + (i - 1) * 32
    if l.first then
      Txt("PL", "[CN]›[C]", x, ly, 0.74)
    end
    Txt("PL", "[CB]" .. l.text .. "[C]", x + 26, ly, 0.74)
  end
  if #lines > RV.NEWS_ROWS then
    Txt("PR", "[CWG]" .. T("report_rows", {n = p.top + 1, c = math.min(p.top + RV.NEWS_ROWS, #lines), t = #lines}) .. "[C]",
        G.WIN_X + G.WIN_W - 40, y, 0.62)
  end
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

-- the schema line(s) an entry's message asks for (the core writes "must start with `schema = ...`"), else nil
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
    return T("rc_note", {kind = e.ty})
  end
  local k = "rc_" .. e.code
  local s = T(k)
  if s ~= k then
    local w = wanted or 'schema = "VRFW.<type>/<version>"'
    return (string.gsub(s, "{s}", function() return w end))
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

-- the distinct schema lines the entries of one group (category + code) ask for, joined with " / "; nil when none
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

function RV.reload(id)
  local ck = "reload:" .. id
  if RV.cache[ck] == nil then
    local parts = {}
    for ty, mode in string.gmatch(Str(Call(M.REPORT_RELOAD, id)), "([%w_]+)=([%w_]+)") do
      parts[#parts + 1] = ty .. " " .. T("rl_" .. mode)
    end
    RV.cache[ck] = #parts > 0 and T("rp_reload", {r = table.concat(parts, " · ")}) or ""
  end
  return RV.cache[ck]
end

-- view v's tab label in `room` (Fit): its name cut to what its count leaves
function RV.label(m, v, sel, room)
  local name, n, red = "", nil, false
  if v == "info" then
    name = T("page_info")
  elseif v == "modules" then
    name, n = T("tab_modules"), RV.modules_on(m) .. "/" .. #RV.module_rows(m)
  elseif v == "problems" then
    name, n = T("tab_problems"), RV.of(m.id).np
    red = n > 0
  elseif v == "conflicts" then
    name, n = T("tab_conflicts"), #RV.of(m.id).conflicts
  elseif v == "settings" then
    name, n = T("tab_settings"), #RV.set_rows(m)
  else
    name = T("btn_news")
  end
  local base = sel and "" or "[CWG]"
  local count = n ~= nil and (" " .. (red and "[CR]" or base) .. tostring(n) .. ((red or not sel) and "[C]" or "")) or ""
  local name_room = Fit(room.px - Width(count, room.sc), room.sc)
  return base .. Cut(name, name_room) .. (sel and "" or "[C]") .. count
end

-- the row of view tabs under the header band (L2 / R2 like the screen's tabs, or a click)
function RV.tabs(m)
  local views = RV.views(m)
  local nv = #views
  local y, h = G.WIN_Y + G.BAND_H, G.VTABS_H
  Quad("P0", SP("tabbar"), G.WIN_X, y, G.WIN_W, h)
  local gx = 60
  local step = math.floor((G.WIN_W - 2 * gx) / nv)
  local w = math.min(260, step - 8)
  local cur = RV.view()
  for k, v in ipairs(views) do
    local x = G.WIN_X + gx + (k - 1) * step + (step - w) / 2
    local sel = v == cur
    local hot = mouse.on and mouse.hot == "view" .. k and not sel
    if sel or hot then
      Quad("P1", SP(sel and "tab_sel" or "tab_hot"), x, y + 6, w, h - 12)
    end
    Txt("PC", RV.label(m, v, sel, Fit(w - 16, 0.7)), x + w / 2, y + h / 2, 0.7)
    Hit(x, y, w, h, "view" .. k, function()
      if RV.view() ~= v then
        RV.go(v)
      end
    end)
  end
  Txt("PL", K.L2, G.WIN_X + 14, y + h / 2, 0.9)
  Txt("PR", K.R2, G.WIN_X + G.WIN_W - 14, y + h / 2, 0.9)
end

function RV.draw(m, which)
  local r = RV.of(m.id)
  local list = which == 2 and r.problems or r.conflicts
  local px, py = G.WIN_X + 36, RV.body_y() + 34
  local foot = py + RV.ROWS * 36
  local rl = which == 2 and RV.reload(m.id) or ""
  if #list == 0 then
    Txt("PL", "[CN]" .. T(which == 2 and "report_no_problems" or "report_no_conflicts") .. "[C]", px, py, 0.8)
    if which == 3 then
      Txt("PL", "[CWG]" .. K.R3 .. " " .. Cut(T("who_hint"), Fit(G.WIN_W - 120, 0.62)) .. "[C]", px, foot, 0.62)
    end
    if rl ~= "" then
      Txt("PL", "[CWG]" .. Cut(rl, Fit(G.WIN_W - 80, 0.62)) .. "[C]", px, foot, 0.62)
    end
    return
  end
  local top = math.max(0, math.min(ui.popup.top or 0, #list - RV.ROWS))
  ui.popup.top = top
  local last = ""
  for i = 1, math.min(RV.ROWS, #list - top) do
    local e = list[top + i]
    local y = py + (i - 1) * 36
    if e.hdr then
      -- the kind of problem, in the player's language
      last = ""
      Txt("PL", (e.sev == "error" and "[CR]" or "[CY]") .. Cut(Literal(e.text), Fit(G.WIN_W - 80, 0.66)) .. "[C]", px, y, 0.66)
    else
      local file = string.match(e.loc, "^(.-):%d+$") or e.loc
      local where = file == last and ("   " .. string.sub(e.loc, #file + 1)) or e.loc
      last = file
      local msg = e.msg
      if which == 3 then
        -- who overrode what: the winner and the other mods' claims
        local who = e.win ~= "" and T("rp_winner", {w = e.win}) or ""
        if e.others ~= "" then
          who = who .. (who ~= "" and " · " or "") .. T("rp_others", {o = e.others})
        end
        if who ~= "" then
          msg = msg .. "  (" .. who .. ")"
        end
      end
      if which == 3 and RV.who_id(e) ~= "" then
        Hit(px, y - 18, G.WIN_W - 72, 36, "who" .. (top + i), function() RV.open_who(RV.who_id(e)) end)
        if mouse.on and mouse.hot == "who" .. (top + i) then
          Quad("P1", SP("row_sel"), px - 8, y - 18, G.WIN_W - 72, 36, 0.35)
        end
      end
      Quad("P1", SP(e.sev == "error" and "warn_r" or "warn_a"), px, y - 16, 32, 32)
      Txt("PL", "[CN]" .. Cut(Literal(where), Fit(520, 0.66)) .. "[C]", px + 44, y, 0.66)
      Txt("PL", (e.sev == "error" and "[CR]" or "[CB]") .. Cut("[" .. Literal(e.ty) .. "] " .. Literal(msg), Fit(G.WIN_W - 680, 0.66)) .. "[C]", px + 580, y, 0.66)
    end
  end
  if #list > RV.ROWS then
    Txt("PR", "[CWG]" .. T("report_rows", {n = top + 1, c = math.min(top + RV.ROWS, #list), t = #list}) .. "[C]", G.WIN_X + G.WIN_W - 40, foot, 0.62)
  end
  if #list >= RV.MAX then
    Txt("PL", "[CWG]" .. T("report_more") .. "[C]", px, foot, 0.62)
  elseif which == 3 then
    Txt("PL", "[CWG]" .. K.R3 .. " " .. Cut(T("who_hint"), Fit(G.WIN_W - 480, 0.62)) .. "[C]", px, foot, 0.62)
  elseif rl ~= "" then
    Txt("PL", "[CWG]" .. Cut(rl, Fit(G.WIN_W - 400, 0.62)) .. "[C]", px, foot, 0.62)
  end
end

-- the id a conflict entry is about ("" = none)
function RV.who_id(e)
  if e.id ~= nil and e.id ~= "" then
    return e.id
  end
  return e.key or ""
end

function RV.open_who(id)
  funcLuaCommand(C.SE, SE_OK)
  StartCo(function() RV.who_flow(id) end)
end
