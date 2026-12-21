-- mods_menu (VRFW): the look of the Mods screen (docs/framework/mods-panel.md): the header's row of mods, the cover with
-- its buttons, the sections at the left, the list at the right with its one drawing of an option row. Screen px
-- (1920x1080, y down).
local Screen = VRFW.mods_screen
if Screen == nil then
  return
end
local C, CE, Crc, Cut, Draw, Fit = Screen.C, Screen.CE, Screen.crc, Screen.cut, Screen.draw, Screen.fit
local Hit, INFO, K, ModById, Quad, RV = Screen.hit, Screen.INFO, Screen.K, Screen.mod_by_id, Screen.quad, Screen.RV
local SE_MOVE, SE_NG, SE_OK, SP, StartCo = Screen.SE_MOVE, Screen.SE_NG, Screen.SE_OK, Screen.SP, Screen.start_co
local T, Txt, Width, Wrap, cnt, mouse, ui = Screen.T, Screen.txt, Screen.width, Screen.wrap, Screen.cnt, Screen.mouse, Screen.ui

local L = {
  -- text scales: labels, small notes, the cover's name
  TEXT = 0.66, VALUE = 0.65, HELP = 0.635, SMALL = 0.6, NOTE = 0.56, NAME = 1.12,
  TABS = {X = 262, Y = 12, H = 44, RIGHT = 1915, PAD = 30, GAP = 5, KEY = 44, SCALE = 0.63},
  COVER = {X = 22, Y = 78, W = 1876, H = 120, ICON_X = 80, ICON = 64, TEXT_X = 140, NAME_Y = 110, LINE_Y = 146, COUNT_Y = 176,
           BTN_RIGHT = 1882, BTN_Y = {92, 150}, BTN_H = 34, BTN_PAD = 36, BTN_GAP = 4},
  SIDE = {X = 22, Y = 208, W = 380, H = 782, ROW_X = 32, ROW_W = 360, ROW_Y = 268, PITCH = 51, ROW_H = 46,
          SEARCH_X = 34, SEARCH_Y = 218, SEARCH_W = 356, SEARCH_H = 42, ICON = 26, NAME_W = 220},
  LIST = {X = 416, Y = 208, W = 1482, H = 782, ROW_X = 430, ROW_W = 1448, TOP = 218, BOTTOM = 980, GAP = 5,
          BAR_X = 1887, BAR_W = 5, NOTE_H = 34, NOTICE_H = 30, HEAD_H = 40},
  -- an option row: its height closed and what the open one adds, the label, the side-by-side values, the box with arrows
  ROW = {H = 44, OPEN = 112, LABEL_X = 30, CHILD = 30, RIGHT = 14, LOCKED = 0.55,
         VALUE_PAD = 34, VALUE_GAP = 4, VALUE_MIN = 104, VALUE_MIN_FEW = 150, FEW = 3, VALUES_MAX = 920,
         BOX_W = 304, TRACK_X = 40, TRACK_W = 224, SWATCH = 20, HELP_W = 1020, HELP_LINES = 4,
         FACT_X = 1100, FACT_STEP = 25},
  -- the widths the value plates are drawn at (crates/vrfw/game/menus/src/mods_menu/atlas.rs size::PLATE_W)
  PLATES = {104, 128, 156, 190, 232, 284, 348, 424, 520},
  WHITE = 0xFFFFFF,
}
--- Internal: the measures of the Mods screen, for its other files.
Screen.L = L

local function Col(role)
  return CE.colour(role)
end

-- A config value of the section icons ([config.mods_screen.sections]).
local function IconName(key)
  return VRFW.host.config_optional(Screen.BASE, "mods_screen.sections." .. key, "string")
end

-- ------------------------------------------------------------------------------------------------- shared pieces

-- The slanted plate of a value or a button, the drawn width nearest to w: in the selected gradient, or in colour rgb.
function CE.plate(layer, x, y, w, h, on, rgb, alpha)
  local best = L.PLATES[1]
  for _, pw in ipairs(L.PLATES) do
    if math.abs(pw - w) < math.abs(best - w) then
      best = pw
    end
  end
  Quad(layer, SP("plate" .. best .. (on and "_on" or "")), x, y, w, h, not on and rgb or nil, alpha)
end

-- One of the game's list tab icons, its middle at (cx, cy).
local function TabIcon(layer, name, cx, cy, h, rgb)
  if type(name) == "string" then
    local w = h * Screen.I.ICON_ASPECT
    Quad(layer, Crc("icon_list_tab_" .. name), cx - w / 2, cy - h / 2, w, h, rgb, 1, CE.texture(VRFW.atlases.LIST_TAB_ICONS))
  end
end

-- True while the pointer is on zone `id`.
function CE.hot(id)
  return mouse.on and mouse.hot == id
end
local Hot = CE.hot

local function Panel(p)
  Quad("Q0", SP("flat"), p.X, p.Y, p.W, p.H, Col("panel").rgb, 0.93)
end

-- The mod on screen (nil = every mod, or every addon, together).
function CE.mod()
  return (ui.mod ~= nil and ui.mod ~= RV.ADDONS) and ModById(ui.mod) or nil
end

-- --------------------------------------------------------------------------------------------------- the row of mods

-- The row, {id (as in ui.mod), name, off = drawn dimmed} each: every mod together, the framework, the mods in load
-- order, the switched-off ones, and one place for all the addons.
local function Tabs()
  if RV.cache.tabs == nil then
    local out = {{name = T("all_short")}}
    local function add(m)
      if not RV.is_addon(m) then
        out[#out + 1] = {id = m.id, name = INFO.name(m), off = not m.enabled}
      end
    end
    for _, m in ipairs(RV.active_mods()) do
      add(m)
    end
    for _, m in ipairs(Screen.mods()) do
      if not m.enabled and m.family == nil then
        add(m)
      end
    end
    if #RV.addons() > 0 then
      out[#out + 1] = {id = RV.ADDONS, name = T("addons")}
    end
    RV.cache.tabs = out
  end
  return RV.cache.tabs
end

-- The place in the row of what is on screen (an addon's: the addons').
local function TabIndex(tabs)
  local m = CE.mod()
  local id = (m ~= nil and RV.is_addon(m)) and RV.ADDONS or ui.mod
  for k, tab in ipairs(tabs) do
    if tab.id == id then
      return k
    end
  end
  return 1
end

-- The list of the addons, in the place of the options.
local function AddonsPage()
  return {kind = "addons", sel = 1, top = 0, home = true}
end

-- Opens mod `id` (nil = every mod, RV.ADDONS = the list of the addons); the open section stays when that mod has it.
function CE.open_mod(id)
  ui.mod, ui.view, ui.zone, ui.crow, ui.cbtn = id, id == RV.ADDONS and AddonsPage() or nil, "list", 1, 1
  ui.list = {sel = 1, top = 0}
  Draw()
end

-- From an addon, or from the addons' options, back to the list of the addons; false anywhere else.
function CE.back_to_addons()
  local m = CE.mod()
  if m ~= nil and RV.is_addon(m) then
    CE.open_mod(RV.ADDONS)
    CE.focus_mod(m.id)
    Draw()
  elseif ui.mod == RV.ADDONS and ui.view == nil then
    CE.open_mod(RV.ADDONS)
  else
    return false
  end
  return true
end

-- L2 / R2: the mod before / after in the row.
function CE.step_mod(d)
  local tabs = Tabs()
  local tab = tabs[(TabIndex(tabs) - 1 + d) % #tabs + 1]
  funcLuaCommand(C.SE, SE_MOVE)
  CE.open_mod(tab.id)
end

-- The first mod of the row to draw so the open one (sel) is on screen: the row moves only as far as it must.
local function FirstTab(widths, sel, room)
  local function last_from(first)
    local x, k = 0, first
    while widths[k] ~= nil and x + widths[k] <= room do
      x = x + widths[k] + L.TABS.GAP
      k = k + 1
    end
    return math.max(first, k - 1)
  end
  local first = math.max(1, math.min(ui.first_tab, sel))
  while first < sel and last_from(first) < sel do
    first = first + 1
  end
  while first > 1 and last_from(first - 1) == #widths do
    first = first - 1
  end
  ui.first_tab = first
  return first, last_from(first)
end

-- The row of mods over the game's header: as many as fit, the open one always among them.
local function DrawTabs()
  local t = L.TABS
  local tabs, widths = Tabs(), {}
  local sel = TabIndex(tabs)
  for k, tab in ipairs(tabs) do
    widths[k] = math.floor(Width(tab.name, t.SCALE)) + t.PAD
  end
  local first, last = FirstTab(widths, sel, t.RIGHT - t.X - 2 * t.KEY)
  local cy, x = t.Y + t.H / 2, t.X + t.KEY
  Txt("TL", K.L2, t.X, cy, L.TEXT)
  for k = first, last do
    local tab, w = tabs[k], widths[k]
    local on, zone = k == sel, "tab" .. k
    if on or Hot(zone) then
      CE.plate("Q2", x - 4, t.Y, w + 8, t.H, false, Col(on and "tab" or "hover").rgb, on and 1 or 0.6)
    end
    local ink = on and L.WHITE or Col(tab.off and "tab_off" or "tab_ink").hex
    Txt("TC", tab.name, x + w / 2, cy, t.SCALE, ink)
    Hit(x, t.Y, w, t.H, zone, function()
      funcLuaCommand(C.SE, SE_MOVE)
      CE.open_mod(tab.id)
    end)
    x = x + w + t.GAP
  end
  Txt("TL", K.R2, x + 6, cy, L.TEXT)
end

-- ---------------------------------------------------------------------------------------- the cover and its buttons

-- The buttons of the cover, its upper and its lower row: {text, act | view = the page it opens, tone = its colour}.
function CE.buttons()
  local m = CE.mod()
  if ui.mod == RV.ADDONS then
    return {{{text = T("f_load_order"), view = "order"}}}
  elseif m == nil then
    local up = {{text = T("f_load_order"), view = "order"},
                {text = T("profile", Screen.profile_name()), act = function() StartCo(Screen.profile_flow) end}}
    local profile = RV.profile_text()
    if profile ~= nil then
      up[3] = {text = T("set_profile_is", profile), act = function()
        funcLuaCommand(C.SE, SE_OK)
        StartCo(RV.profile_flow)
      end}
    end
    local down = {{text = T("tab_problems") .. " " .. CE.problem_count(), view = "problems"},
                  {text = T("tab_about"), view = "about"}, {text = T("tab_credits"), view = "credits"}}
    local news = Screen.extras()[1]          -- the sheet with every mod's news (Features/Changelog)
    if news ~= nil then
      table.insert(down, 1, {text = T("btn_news"), act = function() Screen.run_extra(news) end})
    end
    return {up, down}
  end
  local report = RV.of(m.id)
  local up, down = {{text = T("page_info"), view = "info"}}, {}
  if m ~= Screen.base_mod() then
    up[2] = {text = T(m.enabled and "card_on" or "card_off"), tone = m.enabled and "on" or "off",
             act = function() StartCo(function() Screen.toggle(m) end) end}
  end
  if RV.is_addon(m) then
    down[1] = {text = T("addons"), act = function()
      funcLuaCommand(C.SE, SE_OK)
      CE.back_to_addons()
    end}
  end
  if #RV.notes(m).notes > 0 then
    down[#down + 1] = {text = T("btn_news"), view = "news"}
  end
  down[#down + 1] = {text = T("tab_problems") .. " " .. report.np, view = "problems"}
  down[#down + 1] = {text = T("tab_conflicts") .. " " .. #report.conflicts, view = "conflicts"}
  if m.enabled and m.pos > 0 then
    down[#down + 1] = {text = T("f_load_order") .. " " .. m.pos, view = "order"}
  end
  return {up, down}
end

-- The button of the cover with the keys, its place kept inside the rows.
function CE.cover_button(rows)
  ui.crow = math.max(1, math.min(ui.crow, #rows))
  ui.cbtn = math.max(1, math.min(ui.cbtn, #rows[ui.crow]))
  return rows[ui.crow][ui.cbtn]
end

-- A on button b of the cover; a page's button closes it again.
function CE.press(b)
  if b.act ~= nil then
    b.act()
    return
  end
  funcLuaCommand(C.SE, SE_OK)
  if ui.view ~= nil and ui.view.kind == b.view and not ui.view.home then
    CE.close_view()
    Draw()
  else
    CE.open_view(b.view, ui.mod)
  end
end

local function DrawButtons()
  local c, scale = L.COVER, L.TABS.SCALE
  local rows = CE.buttons()
  local focus = ui.zone == "cover" and CE.cover_button(rows) or nil
  for k, row in ipairs(rows) do
    local x, y = c.BTN_RIGHT, c.BTN_Y[k]
    for i = #row, 1, -1 do
      local b, id = row[i], "cover" .. k .. "_" .. i
      local w = math.floor(Width(b.text, scale)) + c.BTN_PAD
      x = x - w
      local on = b == focus or (b.view ~= nil and ui.view ~= nil and ui.view.kind == b.view and not ui.view.home)
      local role = Hot(id) and "hover" or (b.tone ~= nil and "state_" .. b.tone or "button")
      CE.plate("Q2", x, y, w, c.BTN_H, on, Col(role).rgb, on and 1 or 0.95)
      if b == focus then
        Quad("Q3", SP("cursor"), x - 10, y + 9, 12, 16, Col("cursor").rgb)
      end
      Txt("TC", b.text, x + w / 2, y + c.BTN_H / 2, scale, L.WHITE)
      Hit(x, y, w, c.BTN_H, id, function() CE.press(b) end)
      x = x - c.BTN_GAP
    end
    if k == 1 then
      Txt("TR", K.START, x - 12, y + c.BTN_H / 2, L.TEXT)
    end
  end
end

-- "v0.4.7 · author · what it is" of mod m
local function AboutLine(m)
  local parts = {}
  if m.version ~= "" then
    parts[1] = "v" .. Screen.literal(m.version)
  end
  if m.author ~= "" then
    parts[#parts + 1] = Screen.literal(m.author)
  end
  local about = string.gsub(INFO.description(m), "\n", " ")
  if about ~= "" then
    parts[#parts + 1] = about
  end
  return table.concat(parts, "  ·  ")
end

local function DrawCover()
  local c, m = L.COVER, CE.mod()
  local art = CE.cover(m)
  if art ~= nil then
    Quad("Q0", art[2], c.X, c.Y, c.W, c.H, nil, 1, art[1])
  else
    Quad("Q0", SP("flat"), c.X, c.Y, c.W, c.H, Col("cover").rgb)
  end
  local name, line = T("all_mods"), T("all_line", cnt.mods + 1, cnt.active + 1)
  if ui.mod == RV.ADDONS then
    local on = 0
    for _, a in ipairs(RV.addons()) do
      on = on + (a.enabled and 1 or 0)
    end
    name, line = T("addons"), T("addons_line", #RV.addons(), on)
    TabIcon("Q3", IconName("addons_icon"), c.ICON_X, c.Y + c.H / 2, c.ICON)
  elseif m == nil then
    TabIcon("Q3", IconName("all_icon"), c.ICON_X, c.Y + c.H / 2, c.ICON)
  else
    CE.draw_icon("Q3", m, c.ICON_X, c.Y + c.H / 2, c.ICON)
    name, line = INFO.name(m), AboutLine(m)
  end
  Txt("TL", Cut(name, Screen.room(900, L.NAME, true)), c.TEXT_X, c.NAME_Y, L.NAME, L.WHITE)
  Txt("TL", Cut(line, Screen.room(1060, L.TABS.SCALE, true)), c.TEXT_X + 1, c.LINE_Y, L.TABS.SCALE, Col("cover_ink").hex)
  local x, ink = c.TEXT_X + 1, Col("cover_count").hex
  if m ~= nil and (m.pending or (m.enabled and m.state == 1)) then
    -- a switch that waits for the restart, or a mod that could not load
    local s = INFO.state(m)
    Quad("Q3", SP(m.pending and "pend" or "warn_r"), x, c.COUNT_Y - 11, 22, 22)
    Txt("TL", s, x + 30, c.COUNT_Y, L.TEXT, ink)
    x = x + Width(s, L.TEXT) + 54
  end
  local n, changed = RV.counts(ui.mod)
  local s = n == 1 and T("options_one") or T("options_count", n)
  Txt("TL", s, x, c.COUNT_Y, L.TEXT, ink)
  if changed > 0 then
    x = x + Width(s, L.TEXT) + 24
    Txt("TL", changed == 1 and T("changed_one") or T("changed_count", changed), x, c.COUNT_Y, L.TEXT, ink)
  end
  DrawButtons()
end

-- ----------------------------------------------------------------------------------------------------- the sections

-- The open section, its place and all of them: the one asked for while this mod has it, else its first with options.
function CE.section()
  local all = RV.sections(ui.mod)
  for k, s in ipairs(all) do
    if s.id == ui.sec then
      return s, k, all
    end
  end
  local k = all[2] ~= nil and 2 or 1
  return all[k], k, all
end

-- Opens section s (it leaves the search and any page).
function CE.open_section(s)
  ui.sec, ui.query, ui.zone, ui.view = s.id, "", "list", nil
  ui.list = {sel = 1, top = 0}
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
end

local function DrawSearch()
  local d, on = L.SIDE, ui.query ~= ""
  local cy = d.SEARCH_Y + d.SEARCH_H / 2
  Quad("Q2", SP("flat"), d.SEARCH_X, d.SEARCH_Y, d.SEARCH_W, d.SEARCH_H, Col(Hot("search") and "hover" or "search").rgb)
  if on then
    Quad("Q1", SP("search"), d.SEARCH_X - 1, d.SEARCH_Y - 1, d.SEARCH_W + 2, d.SEARCH_H + 2, Col("accent").rgb)
  end
  Quad("Q3", SP("glass"), d.SEARCH_X + 10, cy - 12, 24, 24, Col(on and "accent" or "search_hint").rgb)
  Txt("TL", Cut(on and ui.query or T("search_options"), Fit(246, L.TEXT)), d.SEARCH_X + 46, cy, L.TEXT,
      Col(on and "ink" or "search_hint").hex)
  Txt("TR", K.R3, d.SEARCH_X + d.SEARCH_W - 8, cy, L.TEXT)
  Hit(d.SEARCH_X, d.SEARCH_Y, d.SEARCH_W, d.SEARCH_H, "search", function() CE.search_key() end)
end

local function DrawSections()
  local d = L.SIDE
  Panel(d)
  DrawSearch()
  local cur, _, all = CE.section()
  if ui.query ~= "" or ui.view ~= nil then
    cur = nil
  end
  for k, s in ipairs(all) do
    local y = d.ROW_Y + (k - 1) * d.PITCH
    if y + d.ROW_H > d.Y + d.H then
      break
    end
    local cy, on, id = y + d.ROW_H / 2, s == cur, "sec" .. k
    Quad("Q2", SP(on and "column_on" or "column"), d.ROW_X, y, d.ROW_W, d.ROW_H,
         not on and Col(Hot(id) and "hover" or "row").rgb or nil)
    TabIcon("Q1", s.icon, d.ROW_X + 34, cy, d.ICON, not on and Col("section").rgb or nil)
    Txt("TL", Cut(s.label, Fit(d.NAME_W, L.VALUE)), d.ROW_X + 62, cy, L.VALUE, on and L.WHITE or Col("ink").hex)
    Txt("TR", tostring(#s.rows), d.ROW_X + 340, cy, L.TEXT, on and L.WHITE or Col("muted").hex)
    Hit(d.ROW_X, y, d.ROW_W, d.ROW_H, id, function() CE.open_section(s) end)
  end
end

-- ----------------------------------------------------------------------------------------------------- an option row

-- The values of row r side by side: {values, text, w, total}, nil when they do not fit (the box with arrows then).
local function Segments(r)
  local values = RV.choices(r)
  if values == nil then
    return nil
  end
  local w = L.ROW
  local s = {values = values, text = {}, w = {}, total = (#values - 1) * w.VALUE_GAP}
  for i, n in ipairs(values) do
    s.text[i] = (RV.fmt(r, n))
    s.w[i] = math.max(#values <= w.FEW and w.VALUE_MIN_FEW or w.VALUE_MIN, math.floor(Width(s.text[i], L.VALUE)) + w.VALUE_PAD)
    s.total = s.total + s.w[i]
  end
  return s.total <= w.VALUES_MAX and s or nil
end

-- A square of colour 0xRRGGBB, its left edge at x, its middle at cy.
function CE.swatch(layer, colour, x, cy, side)
  Quad(layer, SP("flat"), x, cy - side / 2, side, side,
       {math.floor(colour / 65536) % 256 / 255, math.floor(colour / 256) % 256 / 255, colour % 256 / 255})
end

-- The bar of a box with arrows: how far along its values the row is, and a mark under the default one.
local function DrawTrack(r, at, count, x, y, alpha)
  local w = L.ROW.TRACK_W
  local fill = math.floor(w * at / (count - 1))
  if fill > 0 then
    Quad("Q3", SP("flat"), x, y, fill, 3, Col("accent").rgb, alpha)
  end
  if fill < w then
    Quad("Q3", SP("flat"), x + fill, y, w - fill, 3, Col("muted").rgb, 0.6 * alpha)
  end
  local home = r.default ~= nil and select(2, RV.fmt(r, r.default)) or nil
  if home ~= nil then
    Quad("Q3", SP("default"), x + w * home / (count - 1) - 6, y + 3, 12, 6, Col("ink").rgb, alpha)
  end
end

-- The box with arrows of row r (the k-th of the list), many values or a colour: its value v, its left edge at x.
local function DrawBox(r, k, v, live, x, y, focused, alpha)
  local w = L.ROW
  local cy, ink = y + w.H / 2, Col("ink").hex
  CE.plate("Q1", x, y + 4, w.BOX_W, w.H - 8, false, Col((Hot("prev" .. k) or Hot("next" .. k)) and "hover" or "box").rgb, alpha)
  local arrow = Col(focused and "accent" or "muted").rgb
  Quad("Q3", SP("arrow_l"), x + 13, cy - 9, 11, 18, arrow, alpha)
  Quad("Q3", SP("arrow_r"), x + w.BOX_W - 24, cy - 9, 11, 18, arrow, alpha)
  local text, at, count = RV.fmt(r, v)
  text = Cut(text, Fit(w.BOX_W - 70, L.TEXT))
  if r.kind == "colour" then
    local left = x + (w.BOX_W - Width(text, L.TEXT) - w.SWATCH - 10) / 2
    CE.swatch("Q3", math.floor(v), left, cy, w.SWATCH)
    Txt("TL", text, left + w.SWATCH + 10, cy, L.TEXT, ink, alpha)
  elseif at ~= nil and count > 1 then
    Txt("TC", text, x + w.BOX_W / 2, cy - 4, L.TEXT, ink, alpha)
    DrawTrack(r, at, count, x + w.TRACK_X, y + w.H - 11, alpha)
  else
    Txt("TC", text, x + w.BOX_W / 2, cy, L.TEXT, ink, alpha)
  end
  for i, id in ipairs({"prev", "next"}) do
    Hit(x + (i - 1) * w.BOX_W / 2, y, w.BOX_W / 2, w.H, id .. k, function()
      CE.focus_row(k)
      if r.kind == "colour" and live then
        CE.act_on(r)
      else
        RV.change(r, i == 1 and -1 or 1)
      end
    end)
  end
end

-- The values of row r (the k-th of the list), their right edge at `right`; answers their left edge.
local function DrawValues(r, k, right, y, focused, alpha)
  local w = L.ROW
  local cy = y + w.H / 2
  local v, live = RV.value(r)
  if v == nil then
    local s = T((r.kind == "lua" or r.storage == "lua") and "set_lua" or "set_unknown")
    Txt("TR", s, right - 8, cy, L.SMALL, Col("muted").hex, alpha)
    return right - 8 - Width(s, L.SMALL)
  end
  local s = Segments(r)
  if s == nil then
    DrawBox(r, k, v, live, right - w.BOX_W, y, focused, alpha)
    return right - w.BOX_W
  end
  local x = right - s.total
  for i, n in ipairs(s.values) do
    local on, id = n == v, "val" .. k .. "_" .. i
    CE.plate("Q1", x, y + 4, s.w[i], w.H - 8, on, Col(Hot(id) and "hover" or "value").rgb, alpha)
    Txt("TC", s.text[i], x + s.w[i] / 2, cy, L.VALUE, on and L.WHITE or Col("muted").hex, alpha)
    if n == r.default then
      Quad("Q3", SP("default"), x + s.w[i] / 2 - 6, y + w.H - 10, 12, 6, not on and Col("accent").rgb or nil, alpha)
    end
    Hit(x, y, s.w[i], w.H, id, function()
      CE.focus_row(k)
      RV.pick(r, n)
    end)
    x = x + s.w[i] + w.VALUE_GAP
  end
  return right - s.total
end

-- What the focused row opens with: its explanation at the left, its values and when a change applies at the right.
local function DrawOpen(r, y)
  local w, p = L.ROW, L.LIST
  local lines = Wrap(RV.help(r), Screen.room(w.HELP_W, L.HELP, true), w.HELP_LINES)
  local step = #lines > 3 and 25 or 28
  for i, s in ipairs(lines) do
    Txt("TL", s, p.ROW_X + w.LABEL_X, y + 18 + (i - 1) * step, L.HELP, Col("ink").hex)
  end
  for i, f in ipairs(RV.facts(r)) do
    local fy = y + 12 + (i - 1) * w.FACT_STEP
    Txt("TL", f[1], p.ROW_X + w.FACT_X, fy, L.SMALL, Col("muted").hex)
    Txt("TR", Cut(f[2], Fit(210, L.SMALL)), p.ROW_X + p.ROW_W - 22, fy, L.SMALL, Col(f[3] and "accent" or "ink").hex)
  end
end

-- The one drawing of an option (or a module), the k-th row of the list: its label, its
-- values; the focused one open. `apart` = listed away from its section ("search", "changed"): the section's name
-- follows the label.
local function DrawOption(r, k, y, focused, apart)
  local w, p = L.ROW, L.LIST
  local cy = y + w.H / 2
  local v, live = RV.value(r)
  local alpha = (live or v == nil) and 1 or w.LOCKED
  local vx = DrawValues(r, k, p.ROW_X + p.ROW_W - w.RIGHT, y, focused, alpha)
  local _, pending = RV.row_state(r)
  local x, sc = p.ROW_X + w.LABEL_X, focused and L.TEXT * 1.04 or L.TEXT
  if r.nested and apart == nil then
    Quad("Q1", SP("tree"), x + 2, cy - 11, 14, 16, Col("muted").rgb, alpha)
    x = x + w.CHILD
  end
  local side = apart ~= nil and RV.section_name(r) or ""
  local marks = pending and 30 or 0
  local room = math.max(160, vx - x - 24 - marks - (side ~= "" and Width(side, L.NOTE) + 14 or 0))
  local label = Cut(RV.label(r), Screen.room(room, sc, true))
  Txt("TL", label, x, cy, sc, Col("ink").hex, alpha)
  x = x + Width(label, sc)
  if pending then
    Quad("Q3", SP("pend"), x + 10, cy - 10, 20, 20)
    x = x + 30
  end
  if side ~= "" then
    Txt("TL", Cut(side, Fit(math.max(60, vx - x - 24), L.NOTE)), x + 14, cy, L.NOTE, Col("section").hex)
  end
  if focused then
    DrawOpen(r, y + w.H)
  end
end

-- ---------------------------------------------------------------------------------------------------- the list itself

-- A list at the right, the same for the options and every page: rows = {h, open = what the focused one adds, pick = the
-- keys stop on it, plate (false: none), draw(y, focused, k), act = A (and a click on the focused one, unless keys_only)};
-- st = {sel = the focused row, top = rows scrolled past, free = scrolled away from the focused row}. Only the rows on
-- screen are drawn.
local function RowH(rows, st, k)
  return rows[k].h + (k == st.sel and rows[k].open or 0)
end

-- the last row that fits in `room` px with `top` rows scrolled past
local function LastShown(rows, st, top, room)
  local y, k = 0, top
  while rows[k + 1] ~= nil do
    y = y + RowH(rows, st, k + 1)
    if y > room then
      break
    end
    y = y + L.LIST.GAP
    k = k + 1
  end
  return math.max(k, math.min(top + 1, #rows))
end

-- the focused row on a row the keys stop on: the nearest one before it, else the first
local function Settle(rows, st)
  if rows[st.sel] ~= nil and rows[st.sel].pick then
    return
  end
  local was = st.sel
  st.sel = 0
  for k, r in ipairs(rows) do
    if r.pick and (st.sel == 0 or k <= was) then
      st.sel = k
    end
  end
end

-- the rows scrolled past and the last one shown: the focused row in view with the titles over it, no gap at the end
local function Scroll(rows, st, room)
  Settle(rows, st)
  local top = math.max(0, math.min(st.top, #rows - 1))
  if st.sel > 0 and not st.free then
    local head = st.sel - 1
    while head > 0 and not rows[head].pick do
      head = head - 1
    end
    if LastShown(rows, st, head, room) < st.sel then
      head = st.sel - 1
    end
    top = math.min(top, head)
    while LastShown(rows, st, top, room) < st.sel do
      top = top + 1
    end
  end
  while top > 0 and LastShown(rows, st, top - 1, room) >= #rows do
    top = top - 1
  end
  st.top, st.last = top, LastShown(rows, st, top, room)
  return top, st.last
end

-- the scrollbar's thumb held at pointer height y
function CE.drag_to(y)
  local d = mouse.drag
  if d == nil or type(y) ~= "number" then
    return
  end
  local f = math.max(0, math.min(1, (y - d.y - d.thumb / 2) / math.max(1, d.h - d.thumb)))
  d.st.free, d.st.top = true, math.floor(f * d.most + 0.5)
  Draw()
end

local function DrawBar(st, n, y, h)
  local p, shown = L.LIST, st.last - st.top
  if shown >= n then
    return
  end
  local thumb, most = math.max(30, math.floor(h * shown / n)), n - shown
  Quad("Q2", SP("flat"), p.BAR_X, y, p.BAR_W, h, Col("muted").rgb, 0.35)
  Quad("Q1", SP("flat"), p.BAR_X, y + math.floor((h - thumb) * math.min(1, st.top / most)), p.BAR_W, thumb, Col("accent").rgb)
  Hit(p.BAR_X - 8, y, p.BAR_W + 16, h, "bar", function()
    mouse.drag = {st = st, y = y, h = h, thumb = thumb, most = most}
    CE.drag_to(mouse.y)
  end)
end

local function DrawRow(rows, st, k, y, keys)
  local p, r = L.LIST, rows[k]
  local h, focused, id = RowH(rows, st, k), k == st.sel, "row" .. k
  if r.plate ~= false then
    Quad("Q2", SP("row"), p.ROW_X, y, p.ROW_W, h, Col((r.pick and not focused and Hot(id)) and "hover" or "row").rgb)
  end
  if focused and keys then
    Quad("Q1", SP(r.open and "ring_open" or "ring"), p.ROW_X, y, p.ROW_W, h, Col("accent").rgb)
    Quad("Q3", SP("cursor"), p.ROW_X - 13, y + r.h / 2 - 11, 17, 22, Col("cursor").rgb)
  end
  if r.pick then
    Hit(p.ROW_X, y, p.ROW_W, h, id, function()
      if focused and keys and r.act ~= nil and not r.keys_only then
        r.act()
        return
      end
      CE.focus_row(k)
      funcLuaCommand(C.SE, SE_MOVE)
      Draw()
    end)
  end
  r.draw(y, focused, k)
  return h
end

--- Internal: adds to `rows` of the list a title over the rows that follow, `note` after it (a row the keys skip).
function CE.add_head(rows, title, note)
  local p = L.LIST
  rows[#rows + 1] = {h = p.HEAD_H, plate = false, draw = function(y)
    local s = Cut(title, Fit(p.ROW_W - 300, L.TEXT * 1.1))
    Txt("TL", s, p.ROW_X + 16, y + p.HEAD_H / 2 + 4, L.TEXT * 1.1, Col("panel_head").hex)
    if note ~= nil and note ~= "" then
      Txt("TL", note, p.ROW_X + 34 + Width(s, L.TEXT * 1.1), y + p.HEAD_H / 2 + 5, L.SMALL, Col("panel_note").hex)
    end
  end}
end

-- The options on screen as rows of the list, and the line over them: a search's, else the open section's, with the
-- title of each group of its rows (a row's `section`) over the group.
local function OptionList()
  local section, searching = CE.section(), ui.query ~= ""
  local apart = searching and "search" or (section.id == RV.CHANGED and "changed") or nil
  local found = searching and RV.search(ui.mod, ui.query) or section.rows
  local rows, title = {}, 0
  for _, r in ipairs(found) do
    if apart == nil and (r.section or 0) ~= title then
      title = r.section or 0
      if title ~= 0 then
        CE.add_head(rows, VRFW.option_rows.text_of(title, ""))
      end
    end
    rows[#rows + 1] = {h = L.ROW.H, open = L.ROW.OPEN, pick = true, option = r, keys_only = true,
                       act = function() CE.act_on(r) end,
                       draw = function(y, focused, k) DrawOption(r, k, y, focused, apart) end}
  end
  if searching then
    return rows, T("search_result", #found, (RV.counts(ui.mod)))
  end
  return rows, #found == 0 and T("changed_none") or nil
end

-- The list on screen: its rows, its state, the line over them.
function CE.current()
  if ui.view ~= nil then
    local rows, note = CE.view_rows(ui.view)
    return rows, ui.view, note
  end
  local rows, note = OptionList()
  return rows, ui.list, note
end

-- The keys on row k of the list on screen.
function CE.focus_row(k)
  local st = ui.view or ui.list
  st.sel, st.free, ui.zone = k, nil, "list"
end

-- The option with the keys (nil on a page, or with none).
function CE.focused_option()
  if ui.view ~= nil then
    return nil
  end
  local rows = OptionList()
  Settle(rows, ui.list)
  local r = rows[ui.list.sel]
  return r and r.option or nil
end

-- One press of up / down: the next row the keys stop on when it is in view or near, else the list scrolls.
function CE.move_row(d)
  local rows, st = CE.current()
  local last = st.last or #rows
  local k = st.sel + d
  if st.free then                   -- the wheel or the bar left the focused row behind
    k = math.max(st.top + 1, math.min(last, k))
  end
  while rows[k] ~= nil and not rows[k].pick do
    k = k + d
  end
  if rows[k] ~= nil and k >= st.top - 1 and k <= last + 2 then
    CE.focus_row(k)
  elseif (d > 0 and last < #rows) or (d < 0 and st.top > 0) then
    st.top, st.free = st.top + d, true
  elseif rows[k] ~= nil then
    CE.focus_row(k)
  else
    funcLuaCommand(C.SE, SE_NG)
    return
  end
  funcLuaCommand(C.SE, SE_MOVE)
  Draw()
end

-- The notice at the foot of the list: what just happened, else that a restart is pending; answers the height it takes.
local function DrawNotice()
  local s = ui.toast
  if s == nil and cnt.changes > 0 then
    s = cnt.changes == 1 and T("band1") or T("band", cnt.changes)
  end
  if s == nil then
    return 0
  end
  local p = L.LIST
  local y = p.BOTTOM - p.NOTICE_H
  Quad("Q2", SP("flat"), p.ROW_X, y, p.ROW_W, p.NOTICE_H, Col(ui.toast ~= nil and "notice" or "notice_wait").rgb)
  Txt("TC", Cut(s, Screen.room(p.ROW_W - 40, L.TEXT, true)), p.ROW_X + p.ROW_W / 2, y + p.NOTICE_H / 2, L.TEXT, L.WHITE)
  return p.NOTICE_H + p.GAP
end

-- The list's own part of the screen (the rest stays with every page).
function CE.draw_body()
  local p = L.LIST
  local rows, st, note = CE.current()
  local y, bottom = p.TOP, p.BOTTOM - DrawNotice()
  if note ~= nil then
    Txt("TL", Cut(note, Screen.room(p.ROW_W - 30, L.VALUE, true)), p.ROW_X + 16, y + 14, L.VALUE, Col("panel_note").hex)
    y = y + p.NOTE_H
  end
  local top, last = Scroll(rows, st, bottom - y)
  local ry = y
  for k = top + 1, last do
    ry = ry + DrawRow(rows, st, k, ry, ui.zone == "list") + p.GAP
  end
  DrawBar(st, #rows, y, bottom - y)
end

-- The parts that stay with every page: the mods, the cover, the sections and the list's panel.
function CE.draw_frame()
  if not Screen.have() then
    ui.view = ui.view or {kind = "noloader", sel = 0, top = 0, home = true}
  elseif ui.view == nil and ui.mod ~= nil and (RV.counts(ui.mod)) + #RV.module_rows(ui.mod) == 0 then
    -- no options: the list of the addons, or what the mod says of itself
    ui.view = ui.mod == RV.ADDONS and AddonsPage() or {kind = "info", id = ui.mod, sel = 0, top = 0, home = true}
  end
  DrawTabs()
  DrawCover()
  DrawSections()
  Panel(L.LIST)
end

-- Where the parts stand (VRFW.mods_menu.place, the guide's stops).
function CE.places()
  local t, c, d, p = L.TABS, L.COVER, L.SIDE, L.LIST
  return {mods = {t.X, t.Y, t.RIGHT - t.X, t.H}, cover = {c.X, c.Y, c.W, c.H}, sections = {d.X, d.Y, d.W, d.H},
          options = {p.X, p.Y, p.W, p.H}}
end
