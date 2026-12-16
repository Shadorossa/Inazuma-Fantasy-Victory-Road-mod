-- mods_menu (VRFW): the pages that take the list's place (docs/framework/mods-panel.md «Pages»): the load order, what a
-- mod says of itself, its news, problems and conflicts, who touches an id, about and credits. Each one is a function
-- that answers rows for the one list of 130_layout.lua; they are kept in RV.cache until a mod, a filter or a search changes.
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local C, CE, Call, Crc, Cut, Draw = Screen.C, Screen.CE, Screen.call, Screen.crc, Screen.cut, Screen.draw
local Fit, Hit, INFO, Int, Literal, M = Screen.fit, Screen.hit, Screen.INFO, Screen.int, Screen.literal, Screen.M
local ModById, Quad, RV, SE_MOVE, SE_OK, SP = Screen.mod_by_id, Screen.quad, Screen.RV, Screen.SE_MOVE, Screen.SE_OK, Screen.SP
local StartCo, Str, T, Text, Txt, Width = Screen.start_co, Screen.str, Screen.T, Screen.text, Screen.txt, Screen.width
local L, Wrap, cnt, ui = Screen.L, Screen.wrap, Screen.cnt, Screen.ui

local X, W = L.LIST.ROW_X, L.LIST.ROW_W
local V = {LINE_H = 25, HEAD_H = 40, ITEM_H = 58, TAG_W = 160, LOGO_GAP = 18, PAD = 26, MAX_LINES = 400}

local function Col(role)
  return CE.colour(role)
end

-- ----------------------------------------------------------------------------------------------- the rows of a page

-- adds the text s in lines as wide as the list, on the panel, in the ink of `role`
local function AddText(rows, s, role, indent)
  indent = indent or 0
  for _, line in ipairs(Wrap(s, Screen.room(W - 40 - indent, L.HELP, true), V.MAX_LINES)) do
    rows[#rows + 1] = {h = V.LINE_H, plate = false, draw = function(y)
      Txt("TL", line, X + 16 + indent, y + V.LINE_H / 2, L.HELP, Col(role or "panel_ink").hex)
    end}
  end
end

-- adds a title over the rows that follow, a note after it
local function AddHead(rows, title, note)
  rows[#rows + 1] = {h = V.HEAD_H, plate = false, draw = function(y)
    local s = Cut(title, Fit(W - 300, L.TEXT * 1.1))
    Txt("TL", s, X + 16, y + V.HEAD_H / 2 + 4, L.TEXT * 1.1, Col("panel_head").hex)
    if note ~= nil and note ~= "" then
      Txt("TL", note, X + 34 + Width(s, L.TEXT * 1.1), y + V.HEAD_H / 2 + 5, L.SMALL, Col("panel_note").hex)
    end
  end}
end

-- adds a plate with a name and a line under it; `icon` = the sprite of a state mark, `act` = what A does on it
local function AddItem(rows, name, sub, icon, act)
  local x = X + (icon ~= nil and 70 or 30)
  local lines = sub ~= "" and Wrap(sub, Screen.room(W - 110, L.SMALL, true), 3) or {}
  local h = math.max(L.ROW.H, 34 + #lines * 24)
  rows[#rows + 1] = {h = h, pick = act ~= nil, act = act, draw = function(y)
    if icon ~= nil then
      Quad("Q1", SP(icon), X + 26, y + h / 2 - 15, 30, 30)
    end
    Txt("TL", Cut(name, Screen.room(W - 110, L.TEXT, true)), x, #lines > 0 and y + 20 or y + h / 2, L.TEXT, Col("ink").hex)
    for i, line in ipairs(lines) do
      Txt("TL", line, x, y + 20 + i * 24, L.SMALL, Col("muted").hex)
    end
  end}
end

-- ------------------------------------------------------------------------------------------------------- the pages

-- Opens the mod `id`: its options, or for a module what it says of itself.
local function OpenMod(id)
  local m = ModById(id)
  funcLuaCommand(C.SE, SE_OK)
  if m ~= nil and m.family ~= nil then
    CE.open_view("info", id)
  else
    CE.open_mod(id)
  end
end

local VIEWS = {}

function VIEWS.noloader()
  local rows = {}
  AddText(rows, T("noloader"))
  return rows
end

-- One mod of a list of mods: its icon, name, marks and the switch at the right; `numbered`: its place in the load order.
local function DrawModRow(m, y, k, numbered)
  local h = L.ROW.H
  local cy, alpha = y + h / 2, m.enabled and 1 or L.ROW.LOCKED
  if numbered and m.enabled and m.pos > 0 then
    Txt("TC", tostring(m.pos), X + 46, cy, L.TEXT, Col("section").hex)
  end
  CE.draw_icon("Q1", m, X + 104, cy, 28, Col("section").rgb, alpha)
  local tx = X + W - L.ROW.RIGHT - V.TAG_W
  local x = X + 140
  local name = Cut(INFO.name(m), Fit(620, L.TEXT))
  Txt("TL", name, x, cy, L.TEXT, Col("ink").hex, alpha)
  x = x + Width(name, L.TEXT) + 20
  if m.pending then
    Quad("Q1", SP("pend"), x, cy - 12, 24, 24)
    x = x + 32
  end
  if m.level >= 2 or (m.enabled and m.state == 1) then
    Quad("Q1", SP("warn_r"), x, cy - 12, 24, 24)
  elseif m.level == 1 or m.nwarn > 0 then
    Quad("Q1", SP("warn_a"), x, cy - 12, 24, 24)
  end
  Txt("TR", Cut(RV.meta(m), Fit(560, L.SMALL)), tx - 20, cy, L.SMALL, Col("muted").hex, alpha)
  local id = "switch" .. k
  CE.plate("Q1", tx, y + 4, V.TAG_W, h - 8, false, Col(CE.hot(id) and "hover" or (m.enabled and "state_on" or "state_off")).rgb)
  Txt("TC", T(m.enabled and "card_on" or "card_off"), tx + V.TAG_W / 2, cy, L.VALUE, L.WHITE)
  Hit(tx, y, V.TAG_W, h, id, function()
    CE.focus_row(k)
    StartCo(function() Screen.toggle(m) end)
  end)
end

function VIEWS.order()
  local rows, shown = {}, Screen.shown()
  for _, m in ipairs(shown) do
    rows[#rows + 1] = {h = L.ROW.H, pick = true, mod = m, keys_only = true,
                       act = function() StartCo(function() Screen.toggle(m) end) end,
                       draw = function(y, _, k) DrawModRow(m, y, k, true) end}
  end
  if #rows == 0 then
    AddHead(rows, T(cnt.mods == 0 and "empty_title" or "no_match_title"))
    AddText(rows, T(cnt.mods == 0 and "empty_desc" or "no_match_desc"), "panel_note")
  end
  local note = {T("order_sub"), T("filter", T("filter_" .. Screen.FILTERS[ui.filter])), T("sort", T("sort_" .. Screen.SORTS[ui.sort]))}
  if ui.order_query ~= "" then
    note[#note + 1] = "«" .. ui.order_query .. "»"
  end
  return rows, table.concat(note, "  ·  ")
end

-- The addons, one row each: A opens its options or what it says of itself, its switch at the right.
function VIEWS.addons()
  local rows = {}
  for _, m in ipairs(RV.addons()) do
    rows[#rows + 1] = {h = L.ROW.H, pick = true, mod = m, act = function() OpenMod(m.id) end,
                       draw = function(y, _, k) DrawModRow(m, y, k, false) end}
  end
  return rows
end

-- adds the mods that mod m needs, one row each: A opens it
local function AddNeeds(rows, m)
  AddHead(rows, T("f_needs"))
  local needs = INFO.needs(m)
  if #needs == 0 then
    AddText(rows, T("needs_none"), "panel_note")
  end
  for _, d in ipairs(needs) do
    AddItem(rows, d.label, d.reason, d.ok and "ok" or "no", d.mod ~= nil and function() OpenMod(d.mod.id) end or nil)
  end
end

-- adds a title and a list of names in one line, or the text that says there is none
local function AddNames(rows, title, names, none)
  AddHead(rows, title)
  AddText(rows, #names > 0 and table.concat(names, "  ·  ") or none, #names > 0 and "panel_ink" or "panel_note")
end

function VIEWS.info(view)
  local rows, m = {}, ModById(view.id)
  if m == nil then
    return rows
  end
  AddHead(rows, m.family ~= nil and INFO.module_name(m) or T("what_it_does"), INFO.state(m))
  local _, all = INFO.description(m)
  AddText(rows, all ~= "" and all or T("no_desc"))
  for _, w in ipairs(INFO.warnings(m)) do
    AddItem(rows, w[2], "", w[1] and "warn_r" or "warn_a")
  end
  AddNeeds(rows, m)
  AddNames(rows, T("f_needed_by"), INFO.needed_by(m), T("needed_by_none"))
  AddNames(rows, T("offers"), RV.offers(m), T("offers_none"))
  local tags = CE.mod_tags(m)
  if #tags > 0 then
    AddNames(rows, T("f_tags"), tags, "")
  end
  AddHead(rows, T("details_tech"))
  AddText(rows, RV.meta(m), "panel_note")
  for _, f in ipairs({{"f_folder", RV.folder(m)}, {"f_requires", INFO.requires(m)}, {"f_conflicts", (string.gsub(Text(m, 3), "\n", ", "))},
                      {"f_provides", INFO.provides(m)}, {"f_permissions", INFO.perms(m)}}) do
    if f[2] ~= "" then
      AddText(rows, T(f[1]) .. ": " .. Literal(f[2]), "panel_note")
    end
  end
  local note = nil
  if view.home then
    note = T(m.enabled and not m.pending and "set_none" or "set_inactive")
  end
  return rows, note
end

function VIEWS.news(view)
  local rows, m = {}, ModById(view.id)
  local r = m ~= nil and RV.notes(m) or {title = "", notes = {}}
  AddHead(rows, r.title ~= "" and r.title or T("btn_news"))
  for _, line in ipairs(r.notes) do
    AddText(rows, "›  " .. line)
  end
  if #r.notes == 0 then
    AddText(rows, T("news_none"), "panel_note")
  end
  return rows
end

-- The mark of a report entry by its severity.
local function Mark(sev)
  return (sev == "error" and "warn_r") or (sev == "info" and "info") or "warn_a"
end

-- The problems of one mod, by kind.
local function ModProblems(view)
  local rows, r = {}, RV.of(view.id)
  for _, e in ipairs(r.problems) do
    if e.hdr then
      AddHead(rows, Literal(e.text))
    else
      AddItem(rows, Literal(e.loc), "[" .. Literal(e.ty) .. "] " .. Literal(e.msg), Mark(e.sev))
    end
  end
  if #rows == 0 then
    AddText(rows, T("report_no_problems"))
  elseif r.np >= RV.MAX then
    AddText(rows, T("report_more"), "panel_note")
  end
  local reload = RV.reload(view.id)
  if reload ~= "" then
    AddText(rows, reload, "panel_note")
  end
  return rows
end

-- The problems of every mod, by mod; A opens that mod's.
local function AllProblems(view)
  local rows, d = {}, CE.problems(view.filter or 1)
  for _, g in ipairs(d.groups) do
    AddHead(rows, Literal(g.name), g.version ~= "" and ("v" .. Literal(g.version)) or "")
    for _, e in ipairs(g.items) do
      local where = e.where ~= "" and (Literal(e.where) .. "  ·  ") or ""
      AddItem(rows, Literal(e.title), where .. Literal(e.msg), Mark(e.sev), function()
        if g.mod == nil then
          funcLuaCommand(C.SE, Screen.SE_NG)
          return
        end
        CE.open_mod(g.mod.family ~= nil and g.mod.family.id or g.mod.id)
        CE.open_view("problems", g.mod.id)
      end)
    end
  end
  if #rows == 0 then
    AddHead(rows, T(d.total == 0 and "pr_empty_title" or "pr_empty_filter"))
    if d.total == 0 then
      AddText(rows, T("pr_empty_desc", cnt.mods + 1), "panel_note")
    end
  elseif d.cut then
    AddText(rows, T("pr_more", d.n), "panel_note")
  end
  return rows, d.text
end

function VIEWS.problems(view)
  if view.id == nil then
    return AllProblems(view)
  end
  return ModProblems(view)
end

-- Who overrode what in a conflict: "wins X · also: Y, Z".
local function Winner(e)
  local out = {}
  if e.win ~= "" then
    out[1] = T("rp_winner", Screen.name_of(e.win))
  end
  if e.others ~= "" then
    out[#out + 1] = T("rp_others", e.others)
  end
  return table.concat(out, "  ·  ")
end

function VIEWS.conflicts(view)
  local rows = {}
  for _, e in ipairs(RV.of(view.id).conflicts) do
    local id, who = RV.who_id(e), Winner(e)
    AddItem(rows, Literal(e.loc), Literal(e.msg) .. (who ~= "" and ("  (" .. Literal(who) .. ")") or ""), Mark(e.sev),
            id ~= "" and function() CE.open_view("who", id) end or nil)
  end
  if #rows == 0 then
    AddText(rows, T("report_no_conflicts"))
  end
  return rows, T("who_hint")
end

-- Every mod that touches id `view.id`, in load order, the winner named; R3 writes another id.
function VIEWS.who(view)
  local rows = {}
  if view.id == "" then
    AddText(rows, T("who_help"))
    return rows, T("who_empty")
  end
  local n, win = Call(M.REPORT_WHO, view.id)
  win = Str(win)
  local last, places = nil, 0
  for i = 0, Int(n) - 1 do
    local mid, order, ty, place, text, kind = Call(M.REPORT_WHO_ROW, i)
    mid, kind = Str(mid), Str(kind)
    local group = kind == "report" and "report" or mid
    if group ~= last then
      last = group
      if kind == "report" then
        AddHead(rows, T("who_report"))
      else
        local name = Literal(Screen.name_of(mid))
        AddHead(rows, name, (Int(order) > 0 and T("who_order", Int(order)) or T("who_not_loaded")) ..
                (mid == win and ("  ·  " .. T("rp_winner", name)) or ""))
      end
    end
    places = places + (kind == "report" and 0 or 1)
    AddItem(rows, "[" .. Literal(Str(ty)) .. "] " .. Literal(Str(text)), Literal(Str(place)) .. "  ·  " .. T("who_kind_" .. kind))
  end
  if #rows == 0 then
    AddText(rows, T("who_help"))
  end
  local id = Literal(view.id)
  if win ~= "" then
    return rows, id .. "  ·  " .. T("who_winner", Literal(Screen.name_of(win)))
  end
  return rows, places > 0 and (id .. "  ·  " .. T("who_no_winner")) or T("who_nobody", id)
end

-- adds NVIDIA's attribution, when this build carries DLSS: a white plate with only the logo and the licence's lines
-- (NVIDIA RTX SDKs licence §7.1(b), §7.3(b); docs/framework/upscaler.md «Attribution»)
local function AddAttribution(rows)
  local a = CE.attribution()
  if a == nil then
    return
  end
  local lines = {}
  for _, s in ipairs({a.uses, a.marks}) do
    for _, line in ipairs(Wrap(Literal(s), Screen.room(W - 2 * V.PAD, L.TEXT, true), 3)) do
      lines[#lines + 1] = line
    end
  end
  local logo = (a.path ~= "" and a.h > 0) and a.h + V.LOGO_GAP or 0
  local h = 2 * V.PAD + logo + #lines * 38
  rows[#rows + 1] = {h = h, plate = false, draw = function(y)
    Quad("Q2", SP("flat"), X, y, W, h)
    if logo > 0 then
      Quad("Q1", Crc(a.sprite), X + (W - a.w) / 2, y + V.PAD, a.w, a.h, nil, 1, CE.texture(a.path))
    end
    for i, line in ipairs(lines) do
      Txt("TC", line, X + W / 2, y + V.PAD + logo + (i - 0.5) * 38, L.TEXT, 0x202020)
    end
  end}
end

function VIEWS.about()
  local rows, base = {}, Screen.base_mod()
  AddHead(rows, base ~= nil and Literal(INFO.name(base)) or Screen.BASE, base ~= nil and base.version ~= "" and ("v" .. Literal(base.version)) or "")
  AddText(rows, T("about_desc"))
  AddAttribution(rows)
  return rows
end

-- adds mod m to the credits: its name, version and who made it
local function AddCredit(rows, m)
  local parts = {}
  if m.version ~= "" then
    parts[1] = "v" .. Literal(m.version)
  end
  if m.author ~= "" then
    parts[#parts + 1] = T("credits_by", Literal(m.author))
  end
  AddItem(rows, Literal(INFO.name(m)), table.concat(parts, " · "))
end

function VIEWS.credits()
  local rows, own, base = {}, {}, Screen.base_mod()
  if base ~= nil then
    AddHead(rows, T("credits_framework"))
    AddCredit(rows, base)
  end
  for _, m in ipairs(Screen.mods()) do
    if m.family == nil then
      own[#own + 1] = m
    end
  end
  AddHead(rows, T("credits_mods"), tostring(#own))
  for _, m in ipairs(own) do
    AddCredit(rows, m)
  end
  local notices = CE.notices()
  if #notices > 0 then
    AddHead(rows, T("credits_notices"))
    for _, n in ipairs(notices) do
      AddItem(rows, Literal(n.name), Literal(n.owner) .. " · " .. n.licence)
    end
  end
  AddAttribution(rows)
  return rows
end

-- --------------------------------------------------------------------------------------------- what the screen asks

-- The rows of page `view` and the line over them.
function CE.view_rows(view)
  local kept = RV.cache[view]
  if kept == nil then
    local rows, note = VIEWS[view.kind](view)
    kept = {rows = rows, note = note}
    RV.cache[view] = kept
  end
  return kept.rows, kept.note
end

-- Opens page `kind` about `id` (a mod, or the id of the «who» page; nil = every mod) over the one on screen.
function CE.open_view(kind, id)
  local under = ui.view
  if under ~= nil and (under.home or kind ~= "who" and kind ~= "info") then
    under = nil
  end
  ui.view = {kind = kind, id = id, sel = 1, top = 0, back = under}
  ui.zone = "list"
  if kind == "order" and id ~= nil then
    CE.focus_mod(id)
  end
  Draw()
end

-- Back to the page under the one on screen, else to the options.
function CE.close_view()
  ui.view = ui.view.back
end

-- The addon with the keys in the addons' list, nil elsewhere.
function CE.focused_addon()
  if ui.view == nil or ui.view.kind ~= "addons" or ui.zone ~= "list" then
    return nil
  end
  local r = CE.view_rows(ui.view)[ui.view.sel]
  return r and r.mod or nil
end

-- The keys on mod `id` of the load order page or of the addons' list.
function CE.focus_mod(id)
  if ui.view == nil or (ui.view.kind ~= "order" and ui.view.kind ~= "addons") then
    return
  end
  for k, r in ipairs((CE.view_rows(ui.view))) do
    if r.mod ~= nil and r.mod.id == id then
      CE.focus_row(k)
    end
  end
end

-- True when page `view` has a filter (L3).
function CE.view_filters(view)
  return view.kind == "order" or (view.kind == "problems" and view.id == nil)
end

-- The next filter of page `view`; false when it has none.
function CE.view_filter(view)
  if not CE.view_filters(view) then
    return false
  end
  if view.kind == "order" then
    ui.filter = ui.filter % #Screen.FILTERS + 1
  else
    view.filter = (view.filter or 1) % CE.PROBLEM_FILTERS + 1
  end
  view.sel, view.top, view.free = 1, 0, nil
  RV.cache[view] = nil
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
  return true
end

-- The search of page `view` (R3): {query, set(text)}; nil when it has none (the options' search opens then).
function CE.view_search(view)
  local function set(put)
    return function(q)
      put(q)
      view.sel, view.top, view.free = 1, 0, nil
      RV.cache[view] = nil
    end
  end
  if view.kind == "order" then
    return {query = ui.order_query, set = set(function(q) ui.order_query = q end)}
  elseif view.kind == "who" then
    return {query = view.id, set = set(function(q) view.id = q end)}
  end
  return nil
end
