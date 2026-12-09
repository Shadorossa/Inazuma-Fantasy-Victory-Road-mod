@COMMON@
BasicQOL.career_page.CMD_EX = @crc:CMND_BASICQOL_CAREER_EX@
BasicQOL.career_page.PANEL = @crc:basicqol_cs_panel@
BasicQOL.career_page.CELL = @crc:basicqol_cs_cell@     -- cells of rows 2-5 (16 instances, kept hidden)
BasicQOL.career_page.CELLT = @crc:basicqol_cs_cellt@   -- cells of row 1 (4 instances; the chips 0..2)
BasicQOL.career_page.TEXT = @crc:basicqol_cs_text@     -- free texts, 22 px (label node grey, value node blue)
BasicQOL.career_page.TEXTB = @crc:basicqol_cs_textb@   -- free texts, 26 px (the total row)
BasicQOL.career_page.TEXT_COUNT, BasicQOL.career_page.TEXTB_COUNT = 32, 8
BasicQOL.career_page.N_LABEL = @crc:_text_bonus01@
BasicQOL.career_page.N_VALUE = @crc:_text_exp01@
BasicQOL.career_page.ROW_CELLS = {[0] = 4, 4, 4, 4, 4}
BasicQOL.career_page.ROWS = @crc:soccer11_20_formation_team_passive@
BasicQOL.career_page.L_STATUS = @crc:soccer11_05_formation_status_base@         -- soccer11_05_formation_status_base
BasicQOL.career_page.TX_S1105 = 1156047165
BasicQOL.career_page.TX_TITLE = VRFW.crc32("#/menu/102_team/basicqol_career_title/<LG>/basicqol_career_title.g4tx")
BasicQOL.career_page.SP_SIXTH = @crc:gtxt_sixthsense01@        -- gtxt_sixthsense01 (swap node of the title mesh)
BasicQOL.career_page.SP_TITLE = @crc:basicqol_gtxt_career01@
BasicQOL.career_page.M_SIXTH_TITLE = @crc:_gtxt_sixthsense01@
BasicQOL.career_page.M_T_PARAM1 = @crc:_gtxt_parameters01@
BasicQOL.career_page.M_T_PARAM2 = @crc:_gtxt_parameters02@
BasicQOL.career_page.M_T_TEAMPASS = @crc:_gtxt_teampassives01@
BasicQOL.career_page.M_DOT4_ON = @crc:_page03_on@
-- Sprite quads of the page.
BasicQOL.career_page.BAND = @crc:basicqol_cs_band@
BasicQOL.career_page.ICON = @crc:basicqol_cs_icon@
BasicQOL.career_page.QUAD_TRACE = {
  [@crc:basicqol_cs_band@] = {[0] = @crc:basicqol_cs_band0@, @crc:basicqol_cs_band1@, @crc:basicqol_cs_band2@, @crc:basicqol_cs_band3@,
    @crc:basicqol_cs_band4@, @crc:basicqol_cs_band5@},
  [@crc:basicqol_cs_icon@] = {[0] = @crc:basicqol_cs_icon0@, @crc:basicqol_cs_icon1@, @crc:basicqol_cs_icon2@, @crc:basicqol_cs_icon3@},
}
-- the sprite of each quad instance
BasicQOL.career_page.QUAD_SPRITE = {
  [@crc:basicqol_cs_band@] = {[0] = @crc:basicqol_cs_row_head@, @crc:basicqol_cs_row_total@, @crc:basicqol_cs_line@, @crc:basicqol_cs_chip@,
    @crc:basicqol_cs_chip@, @crc:basicqol_cs_chip@},
  [@crc:basicqol_cs_icon@] = {[0] = @crc:basicqol_cs_icon_signed@, @crc:basicqol_cs_icon_goal@, @crc:basicqol_cs_icon_mvp@,
    @crc:basicqol_cs_dot@},
}
BasicQOL.career_page.Q_HEAD, BasicQOL.career_page.Q_TOTAL, BasicQOL.career_page.Q_LINE, BasicQOL.career_page.Q_CHIP = 0, 1, 2, 3
BasicQOL.career_page.I_SIGNED, BasicQOL.career_page.I_GOAL, BasicQOL.career_page.I_MVP, BasicQOL.career_page.I_TODAY = 0, 1, 2, 3
BasicQOL.career_page.TX_OWN = VRFW.crc32("#/menu/102_team/basicqol_career_page/basicqol_career_page.g4tx")
BasicQOL.career_page.SP_FRAME = @crc:hp_base01@         -- the gauge frame's sprite slot (_hp_base01)
BasicQOL.career_page.BAND_HIDE = {@crc:_gtxt_stamina01@, @crc:_hp_empty01@, @crc:_hp_bar02@}
BasicQOL.career_page.FRAME = {94, 816, 476, 44}   -- the gauge frame _hp_base01 in its layout: x, -y, w, h
-- Default place of the cells and free texts.
BasicQOL.career_page.CELL_X0, BasicQOL.career_page.CELL_DX, BasicQOL.career_page.CELL_DY = -290.5, 195, 84
-- Geometry of the retail plate.
BasicQOL.career_page.GEO_RETAIL = {origin = {1440, 576}, center = 1440, top = 600, height = 330}
-- the page's places (x from the page centre, y from its top, screen px)
BasicQOL.career_page.L = {
  half = 420,                                    -- half width of the content
  line_y = 16,                                   -- timeline: the line (from the first group to today)
  first_x = -380, last_x = 20,                   -- the first group's and today's centres
  icon = 32, icon_pitch = 36, dot = 14, date_y = 46, gap = 14, char_px = 16,
  chip_gap = 6, chip_h = 62,                     -- chips: matches, W-D-L, goals (widths below), right-aligned
  head_top = 68, row_h = 28, total_h = 30, record_h = 28, max_rows = 4,
  name_x = -290, num_x0 = -130,                  -- name column centre; the number columns span num_x0 .. half
}
BasicQOL.career_page.CHIP_W = {96, 136, 96}
BasicQOL.career_page.C = {LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, IS_OPEN_LAYER = @crc:CMND_IS_OPEN_LAYER@,
  LOADING = @crc:CMND_IS_LOADING_LAYER@, POS = @crc:CMND_SET_LAYER_LOCAL_POS@, SCALE = @crc:CMND_SET_LAYER_LOCAL_SCALE@, TRACE = @crc:CMND_SET_LAYER_ATTACH_LOCATOR_TRACE@,
  LOC_VISIBLE = VRFW.commands.NODE_VISIBLE, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, TEXT_VISIBLE = @crc:CMND_SET_MENU_TEXT_VISIBLE@,
  SPRITE = VRFW.commands.SET_SPRITE}
BasicQOL.career_page.shown = false
BasicQOL.career_page.visible = true
BasicQOL.career_page.quadReady = BasicQOL.career_page.quadReady or {}
BasicQOL.career_page.plan = nil
BasicQOL.career_page.MODES = {[0] = "mode_story", "mode_chronicle", "mode_free", "mode_vroad", "mode_kizuna", "mode_battle_bay"}
-- menu_text rows (Framework/Texts/career.toml)
BasicQOL.career_page.TX = {
  date = "BasicQOL.cs_date",
  date_short = "BasicQOL.cs_date_short",
  no_data = "BasicQOL.cs_no_data",
  none = "BasicQOL.cs_none",
  l_record = "BasicQOL.cs_l_record",
  l_mvp = "BasicQOL.cs_l_mvp",
  v_record = "BasicQOL.cs_v_record",
  before = "BasicQOL.cs_before",
  header = "BasicQOL.cs_header",
  pos1 = "BasicQOL.cs_pos1",
  pos2 = "BasicQOL.cs_pos2",
  pos3 = "BasicQOL.cs_pos3",
  pos4 = "BasicQOL.cs_pos4",
  col_matches = "BasicQOL.cs_col_matches",
  col_goals = "BasicQOL.cs_col_goals",
  col_assists = "BasicQOL.cs_col_assists",
  col_saves = "BasicQOL.cs_col_saves",
  total = "BasicQOL.cs_total",
  mode_story = "BasicQOL.cs_mode_story",
  mode_chronicle = "BasicQOL.cs_mode_chronicle",
  mode_free = "BasicQOL.cs_mode_free",
  mode_vroad = "BasicQOL.cs_mode_vroad",
  mode_kizuna = "BasicQOL.cs_mode_kizuna",
  mode_battle_bay = "BasicQOL.cs_mode_battle_bay",
  mode_other = "BasicQOL.cs_mode_other",
  best_goals = "BasicQOL.cs_best_goals",
  best_goal_one = "BasicQOL.cs_best_goal_one",
  best_saves = "BasicQOL.cs_best_saves",
}

function BasicQOL.career_page.log(...)
  BasicQOL.career_page.logger = BasicQOL.career_page.logger or VRFW.logger.new("basicqol_career_page")
  BasicQOL.career_page.logger(...)
end

function BasicQOL.career_page.text(key)
  local e = BasicQOL.career_page.TX[key]
  if e == nil then
    return ""
  end
  return VRFW.host.text(e)
end

-- text `key` with its {1}, {2}... filled
function BasicQOL.career_page.fmt(key, ...)
  return VRFW.text_fold.fill_template(BasicQOL.career_page.text(key), ...)
end

-- year, month, day of a yyyymmdd number
function BasicQOL.career_page.ymd(v)
  return math.floor(v / 10000), math.floor(v / 100) % 100, v % 100
end

function BasicQOL.career_page.date(v, key)
  return BasicQOL.page.date(v, BasicQOL.career_page.text(key or "date"))
end

function BasicQOL.career_page.exists(layer)
  return VRFW.host.layer_exists(layer)
end

-- The page's layers are this menu's own: the plate opens and closes them with its layer group (menus.toml: no `flags`
-- on their group rows), and every setup hides them (VRFW.paint.hidden below, a page never calls VRFW.paint.show):
-- the page shows the instances it uses. Until 2026-12-04 the page opened them by hand outside the plate's open, so they
-- were outside its close too and held the closing plate in State 4. Their open state comes from the menu's kept layer
-- answers (VRFW.host.layers).
function BasicQOL.career_page.is_open(layer, k)
  return VRFW.host.layers.open(layer, k)
end

function BasicQOL.career_page.ex(chara, group)
  if chara == nil or chara == 0 then
    return nil
  end
  local r = {VRFW.host.command(BasicQOL.career_page.CMD_EX, chara, group)}
  if r[1] ~= true or r[2] ~= true then
    return nil
  end
  local v = {}
  for i = 3, #r do
    v[#v + 1] = type(r[i]) == "number" and r[i] or 0
  end
  return v
end


function BasicQOL.career_page.day_number(v)
  local y, m, d = BasicQOL.career_page.ymd(v)
  if m <= 2 then
    y = y - 1
  end
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local mp = (m + 9) % 12
  local doy = math.floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  return era * 146097 + doe
end

-- rough drawn width of a 22 px text (the timeline only keeps its dates apart with it)
function BasicQOL.career_page.width(s)
  local n = #(string.gsub(s, "[\128-\191]", ""))
  return n * BasicQOL.career_page.L.char_px
end

function BasicQOL.career_page.known(day)
  return type(day) == "number" and day > 0
end

-- Builds the timeline groups.
function BasicQOL.career_page.milestones(signed, before, first_goal, first_mvp, today)
  local items = {}
  local short = function(v)
    return BasicQOL.career_page.date(v, "date_short")
  end
  if BasicQOL.career_page.known(signed) then
    items[#items + 1] = {signed, BasicQOL.career_page.I_SIGNED, short(signed)}
  elseif BasicQOL.career_page.known(before) then
    items[#items + 1] = {before, BasicQOL.career_page.I_SIGNED, BasicQOL.career_page.fmt("before", short(before))}
  end
  if BasicQOL.career_page.known(first_goal) then
    items[#items + 1] = {first_goal, BasicQOL.career_page.I_GOAL, short(first_goal)}
  end
  if BasicQOL.career_page.known(first_mvp) then
    items[#items + 1] = {first_mvp, BasicQOL.career_page.I_MVP, short(first_mvp)}
  end
  table.sort(items, function(a, b)
    if a[1] ~= b[1] then
      return a[1] < b[1]
    end
    return a[2] < b[2]
  end)
  local groups = {}
  for _, it in ipairs(items) do
    local g = groups[#groups]
    if g ~= nil and g.day == it[1] then
      g.icons[#g.icons + 1] = it[2]
    else
      groups[#groups + 1] = {day = it[1], icons = {it[2]}, date = it[3]}
    end
  end
  if BasicQOL.career_page.known(today) and (#groups == 0 or groups[#groups].day < today) then
    groups[#groups + 1] = {day = today, icons = {BasicQOL.career_page.I_TODAY}, date = BasicQOL.career_page.date(today, "date_short"), today = true}
  end
  return groups
end

-- Returns the x centre of each group.
function BasicQOL.career_page.timeline_x(groups)
  local L = BasicQOL.career_page.L
  local n = #groups
  local xs, half = {}, {}
  if n == 0 then
    return xs
  end
  local d0 = BasicQOL.career_page.day_number(groups[1].day)
  local span = BasicQOL.career_page.day_number(groups[n].day) - d0
  for i, g in ipairs(groups) do
    local w = g.today and L.dot or (#g.icons * L.icon_pitch - (L.icon_pitch - L.icon))
    half[i] = math.max(w, BasicQOL.career_page.width(g.date or "")) / 2
    if span > 0 then
      xs[i] = L.first_x + (BasicQOL.career_page.day_number(g.day) - d0) / span * (L.last_x - L.first_x)
    else
      xs[i] = L.first_x
    end
  end
  xs[1] = math.max(xs[1], half[1] - L.half)       -- a wide first date stays inside the page
  for i = 2, n do
    xs[i] = math.max(xs[i], xs[i - 1] + half[i - 1] + half[i] + L.gap)
  end
  if n > 1 and xs[n] > L.last_x then
    xs[n] = L.last_x
    for i = n - 1, 1, -1 do
      xs[i] = math.min(xs[i], xs[i + 1] - half[i] - half[i + 1] - L.gap)
    end
  end
  return xs
end

-- Returns the table's rows.
function BasicQOL.career_page.mode_rows(chara, max)
  local rows = {}
  for m = 0, #BasicQOL.career_page.MODES do
    local v = BasicQOL.career_page.ex(chara, 10 + m)
    if v ~= nil and v[1] > 0 then
      rows[#rows + 1] = {BasicQOL.career_page.text(BasicQOL.career_page.MODES[m]), v[1], v[5], v[6], v[7] or 0, v[8] or 0, order = m}
    end
  end
  table.sort(rows, function(a, b)
    if a[2] ~= b[2] then
      return a[2] > b[2]
    end
    return a.order < b.order
  end)
  if #rows > max then
    local other = {BasicQOL.career_page.text("mode_other"), 0, 0, 0, 0, 0}
    for i = max, #rows do
      for c = 2, 6 do
        other[c] = other[c] + rows[i][c]
      end
    end
    for i = #rows, max, -1 do
      rows[i] = nil
    end
    rows[max] = other
  end
  return rows
end

-- Returns the centres of the number columns.
function BasicQOL.career_page.columns(keeper)
  local L = BasicQOL.career_page.L
  local n = keeper and 5 or 4
  local w = (L.half - L.num_x0) / n
  local xs = {}
  for i = 1, n do
    xs[i] = L.num_x0 + w * (i - 0.5)
  end
  return xs
end

-- how many mode rows fit a page of `height` px (at least 1, at most L.max_rows)
function BasicQOL.career_page.rows_fit(height)
  local L = BasicQOL.career_page.L
  local fixed = L.head_top + L.row_h + L.total_h + L.record_h
  return math.max(1, math.min(L.max_rows, math.floor((height - fixed) / L.row_h)))
end

function BasicQOL.career_page.build_plan(chara, height)
  local T, L = BasicQOL.career_page.text, BasicQOL.career_page.L
  local plan = {texts = {}, chips = {}, quads = {}, chara = chara, height = height}
  local nt, nb = 0, 0
  local function text(x, y, grey, blue)
    plan.texts[#plan.texts + 1] = {BasicQOL.career_page.TEXT, nt, x, y, grey or "", blue or ""}
    nt = nt + 1
  end
  local function big(x, y, blue)
    plan.texts[#plan.texts + 1] = {BasicQOL.career_page.TEXTB, nb, x, y, "", blue}
    nb = nb + 1
  end
  local function quad(L_, i, x0, y0, x1, y1)
    plan.quads[#plan.quads + 1] = {L_, i, x0, y0, x1, y1}
  end
  local v = BasicQOL.career_page.ex(chara, 0)
  if v == nil then
    text(0, L.head_top, T("no_data"), "")
    return plan
  end
  local x = BasicQOL.career_page.ex(chara, 2) or {0, 0, 1, 0, 0, 1, 0, 0}
  local signed, before, role = v[1], v[2], v[4]
  local m, w, d, l, g, a, mvp, saves, first_goal = v[5], v[6], v[7], v[8], v[9], v[10], v[11], v[14], v[20]
  local first_mvp, best_goals, best_goals_exact, best_goals_day = x[1], x[2], x[3], x[4]
  local best_saves, best_saves_exact, best_saves_day, today = x[5], x[6], x[7], x[8]
  local keeper = role == 1

  -- timeline
  local groups = BasicQOL.career_page.milestones(signed, before, first_goal, first_mvp, today)
  local xs = BasicQOL.career_page.timeline_x(groups)
  if #groups > 0 then
    local t = L.line_y
    if #xs > 1 then
      quad(BasicQOL.career_page.BAND, BasicQOL.career_page.Q_LINE, xs[1], t - 2, xs[#xs], t + 2)
    end
    for i, grp in ipairs(groups) do
      local n = #grp.icons
      for j, icon in ipairs(grp.icons) do
        local cx = xs[i] + (j - (n + 1) / 2) * L.icon_pitch
        local s = grp.today and L.dot or L.icon
        quad(BasicQOL.career_page.ICON, icon, cx - s / 2, t - s / 2, cx + s / 2, t + s / 2)
      end
      text(xs[i], L.date_y, grp.date or "", "")
    end
  end

  -- Builds the chips.
  local chips = {{T("col_matches"), tostring(m)}, {T("l_record"), BasicQOL.career_page.fmt("v_record", w, d, l)},
    {T("col_goals"), tostring(g)}}
  local right = L.half
  for i = #chips, 1, -1 do
    local cw = BasicQOL.career_page.CHIP_W[i]
    local cx = right - cw / 2
    plan.chips[#plan.chips + 1] = {i - 1, cx, L.chip_h / 2, chips[i][1], chips[i][2]}
    quad(BasicQOL.career_page.BAND, BasicQOL.career_page.Q_CHIP + i - 1, cx - cw / 2, 0, cx + cw / 2, L.chip_h)
    right = right - cw - L.chip_gap
  end

  -- Draws the card back.
  local cols = BasicQOL.career_page.columns(keeper)
  local y = L.head_top
  quad(BasicQOL.career_page.BAND, BasicQOL.career_page.Q_HEAD, -L.half, y, L.half, y + L.row_h)
  local pos = type(role) == "number" and role >= 1 and role <= 4 and T("pos" .. role) or nil
  local since = BasicQOL.career_page.date(signed) or BasicQOL.career_page.date(before)
  local head = pos or ""
  if pos and since then
    head = BasicQOL.career_page.fmt("header", pos, since)
  elseif since then
    head = since
  end
  text(L.name_x, y + L.row_h / 2, "", head)
  local titles = {T("col_matches"), T("col_goals"), T("col_assists"), T("l_mvp"), T("col_saves")}
  for i, cx in ipairs(cols) do
    text(cx, y + L.row_h / 2, titles[i], "")
  end
  y = y + L.row_h
  for _, r in ipairs(BasicQOL.career_page.mode_rows(chara, BasicQOL.career_page.rows_fit(height))) do
    local cy = y + L.row_h / 2
    text(L.name_x, cy, r[1], "")
    local nums = {r[2], r[3], r[4], r[5], r[6]}
    for i, cx in ipairs(cols) do
      text(cx, cy, "", tostring(nums[i]))
    end
    y = y + L.row_h
  end
  quad(BasicQOL.career_page.BAND, BasicQOL.career_page.Q_TOTAL, -L.half, y, L.half, y + L.total_h)
  local cy = y + L.total_h / 2
  big(L.name_x, cy, T("total"))
  local totals = {m, g, a, mvp, saves}
  for i, cx in ipairs(cols) do
    big(cx, cy, tostring(totals[i]))
  end
  y = y + L.total_h
  local record = nil
  if keeper and best_saves_exact == 1 and best_saves > 0 then
    record = BasicQOL.career_page.fmt("best_saves", best_saves, BasicQOL.career_page.date(best_saves_day) or T("none"))
  elseif best_goals_exact == 1 and best_goals > 0 then
    record = BasicQOL.career_page.fmt(best_goals == 1 and "best_goal_one" or "best_goals", best_goals,
      BasicQOL.career_page.date(best_goals_day) or T("none"))
  end
  if record then
    text(0, y + L.record_h / 2, record, "")
  end
  return plan
end

function BasicQOL.career_page.count(L)
  if L == BasicQOL.career_page.TEXT then
    return BasicQOL.career_page.TEXT_COUNT
  elseif L == BasicQOL.career_page.TEXTB then
    return BasicQOL.career_page.TEXTB_COUNT
  elseif L == BasicQOL.career_page.CELLT then
    return BasicQOL.career_page.ROW_CELLS[0]
  elseif L == BasicQOL.career_page.PANEL then
    return 1
  elseif BasicQOL.career_page.QUAD_TRACE[L] ~= nil then
    return #BasicQOL.career_page.QUAD_TRACE[L] + 1
  end
  local n = 0
  for r = 1, 4 do
    n = n + BasicQOL.career_page.ROW_CELLS[r]
  end
  return n
end

-- every layer of the page (the panel first)
function BasicQOL.career_page.layers()
  return {BasicQOL.career_page.PANEL, BasicQOL.career_page.CELL, BasicQOL.career_page.CELLT, BasicQOL.career_page.TEXT, BasicQOL.career_page.TEXTB, BasicQOL.career_page.BAND, BasicQOL.career_page.ICON}
end

-- The instances of the page's layers the page showed: [layer][instance] = true. A setup hides an instance (the layers
-- are VRFW.paint.hidden) and drops it here; nothing else shows them.
BasicQOL.career_page.lit = BasicQOL.career_page.lit or {}

-- Shows or hides instance k of layer L and keeps the shown ones in BasicQOL.career_page.lit.
function BasicQOL.career_page.set_visible(L, k, on)
  funcLuaMenuCommand(BasicQOL.career_page.C.LAYER_VISIBLE, L, k, on)
  local lit = BasicQOL.career_page.lit
  if on then
    lit[L] = lit[L] or {}
    lit[L][k] = true
  elseif lit[L] ~= nil then
    lit[L][k] = nil
  end
end

-- Hides every shown instance of the page's layers but `except` ([layer][instance] = true). Only the instances the
-- page showed are asked and hidden: until 2026-12-09 every instance of every layer was asked whether it is open and
-- hidden again, about 320 commands for each new plan (owner log 2026-12-09, `960_h1_basicqol_car:468`).
function BasicQOL.career_page.hide_all(except)
  local cp = BasicQOL.career_page
  for L, set in pairs(cp.lit) do
    for k in pairs(set) do
      if not (except and except[L] and except[L][k]) then
        if cp.is_open(L, k) then
          cp.set_visible(L, k, false)
        else
          set[k] = nil
        end
      end
    end
  end
end

function BasicQOL.career_page.set_text(L, k, grey, blue)
  local C = BasicQOL.career_page.C
  funcLuaMenuCommand(C.TEXT, L, BasicQOL.career_page.N_LABEL, grey or "", k)
  funcLuaMenuCommand(C.TEXT, L, BasicQOL.career_page.N_VALUE, blue or "", k)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L, BasicQOL.career_page.N_LABEL, true, k)
  funcLuaMenuCommand(C.TEXT_VISIBLE, L, BasicQOL.career_page.N_VALUE, true, k)
end

-- the plan's texts set, everything hidden until Apply places it
function BasicQOL.career_page.prepare(plan)
  if not BasicQOL.career_page.exists(BasicQOL.career_page.PANEL) or not BasicQOL.career_page.exists(BasicQOL.career_page.TEXT) or not BasicQOL.career_page.exists(BasicQOL.career_page.TEXTB)
      or not BasicQOL.career_page.exists(BasicQOL.career_page.CELLT) then
    return false
  end
  local used = {}
  local function mark(L, k)
    used[L] = used[L] or {}
    used[L][k] = true
  end
  for _, t in ipairs(plan.texts) do
    BasicQOL.career_page.set_text(t[1], t[2], t[5], t[6])
    mark(t[1], t[2])
  end
  for _, c in ipairs(plan.chips) do
    BasicQOL.career_page.set_text(BasicQOL.career_page.CELLT, c[1], c[4], c[5])
    mark(BasicQOL.career_page.CELLT, c[1])
  end
  for _, q in ipairs(plan.quads) do
    mark(q[1], q[2])
  end
  mark(BasicQOL.career_page.PANEL, 0)
  plan.used = used
  BasicQOL.career_page.hide_all(nil)
  return true
end

function BasicQOL.career_page.quad(L, i, x0, y0, x1, y1, origin)
  local C = BasicQOL.career_page.C
  if not BasicQOL.career_page.exists(L) then
    return false
  end
  local key = L * 16 + i
  if not BasicQOL.career_page.is_open(L, i) then
    return false                                -- placed at its setup (apply_due)
  end
  if funcLuaMenuCommand(C.LOADING, L) == true then
    return false
  end
  local ready = BasicQOL.career_page.quadReady[key]
  if ready == nil then
    VRFW.host.menu_command(C.TRACE, BasicQOL.career_page.L_STATUS, 0, BasicQOL.career_page.QUAD_TRACE[L][i], true)
    for _, m in ipairs(BasicQOL.career_page.BAND_HIDE) do
      funcLuaMenuCommand(C.MESH_VISIBLE, L, m, false, i)
    end
    funcLuaMenuCommand(C.SPRITE, L, BasicQOL.career_page.TX_OWN, BasicQOL.career_page.QUAD_SPRITE[L][i], BasicQOL.career_page.SP_FRAME, 0, i)
    ready = {}
    BasicQOL.career_page.quadReady[key] = ready
  end
  local f, o = BasicQOL.career_page.FRAME, origin
  local place = x0 .. "," .. y0 .. "," .. x1 .. "," .. y1 .. "," .. o[1] .. "," .. o[2]
  if ready.place ~= place then
    ready.place = place
    local sx, sy = (x1 - x0) / f[3], (y1 - y0) / f[4]
    funcLuaMenuCommand(C.SCALE, L, sx, sy, 1, i)
    funcLuaMenuCommand(C.POS, L, x0 - o[1] - f[1] * sx, o[2] - y0 + f[2] * sy, 0, i)
  end
  BasicQOL.career_page.set_visible(L, i, true)
  return true
end

-- Applies the plan placed on the screen with geo.
function BasicQOL.career_page.apply(geo)
  local plan = BasicQOL.career_page.plan
  if plan == nil or plan.used == nil then
    return
  end
  local C, o = BasicQOL.career_page.C, geo.origin
  local x0 = o[1] + BasicQOL.career_page.CELL_X0               -- default place of the free texts (the locator of cell (0, 0))
  BasicQOL.career_page.visible = true
  BasicQOL.career_page.strips(false)
  if BasicQOL.career_page.is_open(BasicQOL.career_page.PANEL, 0) then
    BasicQOL.career_page.set_visible(BasicQOL.career_page.PANEL, 0, true)
  end
  for _, t in ipairs(plan.texts) do
    if BasicQOL.career_page.is_open(t[1], t[2]) then
      funcLuaMenuCommand(C.POS, t[1], geo.center + t[3] - x0, o[2] - (geo.top + t[4]), 0, t[2])
      BasicQOL.career_page.set_visible(t[1], t[2], true)
    end
  end
  for _, c in ipairs(plan.chips) do
    local k = c[1]
    if BasicQOL.career_page.is_open(BasicQOL.career_page.CELLT, k) then
      local dx = geo.center + c[2] - (x0 + BasicQOL.career_page.CELL_DX * k)
      funcLuaMenuCommand(C.POS, BasicQOL.career_page.CELLT, dx, o[2] - (geo.top + c[3]), 0, k)
      BasicQOL.career_page.set_visible(BasicQOL.career_page.CELLT, k, true)
    end
  end
  for _, q in ipairs(plan.quads) do
    BasicQOL.career_page.quad(q[1], q[2], geo.center + q[3], geo.top + q[4], geo.center + q[5], geo.top + q[6], o)
  end
end

function BasicQOL.career_page.strips(on)
  if not BasicQOL.career_page.exists(BasicQOL.career_page.ROWS) then
    return
  end
  for k = 0, 4 do
    if BasicQOL.career_page.is_open(BasicQOL.career_page.ROWS, k) then
      funcLuaMenuCommand(BasicQOL.career_page.C.LAYER_VISIBLE, BasicQOL.career_page.ROWS, k, on)
    end
  end
end

function BasicQOL.career_page.show(chara)
  local geo = BasicQOL.career_page.hostGeo or BasicQOL.career_page.GEO_RETAIL
  local plan = BasicQOL.career_page.build_plan(chara, geo.height)
  if not BasicQOL.career_page.prepare(plan) then
    BasicQOL.career_page.log("layers missing (basicqol_cs_panel / basicqol_cs_text / basicqol_cs_textb / basicqol_cs_cellt)")
    return
  end
  BasicQOL.career_page.plan = plan
  BasicQOL.career_page.shown = true
  BasicQOL.career_page.apply_due = true
  BasicQOL.career_page.strips(false)
  if BasicQOL.career_page.hostGeo == nil then
    BasicQOL.career_page.apply(BasicQOL.career_page.GEO_RETAIL)
  end
  BasicQOL.career_page.log("show", chara or 0, #plan.texts, #plan.quads)
end

-- Show under pcall, an error logged
function BasicQOL.career_page.show_logged(ch)
  local ok, err = pcall(BasicQOL.career_page.show, ch)
  if not ok then
    BasicQOL.career_page.log("show error", tostring(err))
  end
end

-- Hides the page's layers only when it placed them since the last hide (`visible`): every other page change of the
-- plate swept every instance of the seven layers (owner census 2026-11-30, 960_h1:186 under the page change). An
-- instance set up again starts hidden (VRFW.paint.hidden); one the plate opens again with no setup is hidden by the guard,
-- which its layer callbacks mark due.
function BasicQOL.career_page.hide()
  BasicQOL.career_page.shown = false
  BasicQOL.career_page.plan = nil
  if BasicQOL.career_page.visible then
    BasicQOL.career_page.visible = false
    BasicQOL.career_page.hide_all(nil)
  end
end

function BasicQOL.career_page.mine(ptype)
  return ptype == BasicQOL.career_page.TYPE
end

-- Whether a mod's plate owns the page titles (VRFW.player_pages.set_plate_decor).
function BasicQOL.career_page.plate_owned()
  return VRFW.player_pages ~= nil and type(VRFW.player_pages.plate_decor) == "function"
end

function BasicQOL.career_page.current()
  return GetNowPageIdx ~= nil and GetNowPageIdx() == BasicQOL.career_page.PAGE
end

-- A layer callback of one of the page's own layers marks that instance for the guard. Every player change opens the
-- plate's layers: until 2026-12-03 any callback swept every instance of the seven layers (IS_OPEN and a hide each,
-- owner log: about 500 commands a player change while paging the Player Bank).
BasicQOL.career_page.due = BasicQOL.career_page.due or {}
function BasicQOL.career_page.note_layer(layer, inst)
  local cp = BasicQOL.career_page
  if cp.own == nil then
    cp.own = {}
    for _, L in ipairs(cp.layers()) do
      cp.own[L] = true
    end
  end
  if not cp.own[layer] then
    return
  end
  cp.guard_due, cp.note_due = true, true
  local set = cp.due[layer]
  if set == nil then
    set = {}
    cp.due[layer] = set
  end
  set[type(inst) == "number" and inst or 0] = true
end

-- Hides the instances the layer callbacks marked (open ones only).
function BasicQOL.career_page.hide_due()
  local cp = BasicQOL.career_page
  local due = cp.due
  cp.due = {}
  for L, set in pairs(due) do
    for k in pairs(set) do
      if cp.is_open(L, k) then
        cp.set_visible(L, k, false)
      end
    end
  end
end

-- Keeps every layer of the page hidden unless the mod's page is the current page.
-- Off the page, its layers are hidden once: after the page showed them, or after a layer callback (the plate opens every
-- layer of the menu, so a burst of callbacks marks the guard due and the next PostStep runs it once). The guard runs only
-- when guard_due is set (a layer callback of the page, a page change, a page info update): an idle frame asks nothing,
-- not even the plate's page.
function BasicQOL.career_page.guard()
  if not BasicQOL.career_page.guard_due then
    return
  end
  local due = BasicQOL.career_page.note_due
  BasicQOL.career_page.guard_due, BasicQOL.career_page.note_due = false, false
  if GetNowPageIdx == nil or BasicQOL.career_page.current() then
    return
  end
  BasicQOL.career_page.shown = false
  BasicQOL.career_page.apply_due = true
  if BasicQOL.career_page.visible then
    BasicQOL.career_page.visible = false
    BasicQOL.career_page.due = {}
    BasicQOL.career_page.hide_all(nil)
  elseif due then
    BasicQOL.career_page.hide_due()
  end
end

-- The page's layers are placed and shown when that can have changed, not every frame: a new plan (show), a layer
-- set-up / open of the plate, the page coming back on, or another geometry (BasicQOL.career_page.apply_due).
BasicQOL.career_page.apply_due = true
function BasicQOL.career_page.apply_when_due(geo)
  local cp = BasicQOL.career_page
  if not cp.apply_due and cp.applied_geo == geo then
    return
  end
  cp.apply_due, cp.applied_geo = false, geo
  cp.apply(geo)
end

-- The mod's page of the retail plate; a paged plate places the page through plate_step instead. Only when a placement
-- is due is the plate asked whether the page is current.
function BasicQOL.career_page.frame()
  local cp = BasicQOL.career_page
  if not cp.shown or cp.hostGeo ~= nil or (not cp.apply_due and cp.applied_geo == cp.GEO_RETAIL) then
    return
  end
  if not cp.current() then
    return
  end
  cp.apply_when_due(cp.GEO_RETAIL)
end

-- A paged plate's frame step (the declaration's plate_step): from its first call the page takes the plate's geometry.
function BasicQOL.career_page.own_layout(on, geo)
  if type(geo) ~= "table" then
    return
  end
  BasicQOL.career_page.hostGeo = geo
  if not on or not BasicQOL.career_page.shown then
    BasicQOL.career_page.apply_due = true        -- placed again when the page is back
    return
  end
  local plan = BasicQOL.career_page.plan
  if plan ~= nil and plan.height ~= geo.height then
    BasicQOL.career_page.show(plan.chara)
  end
  BasicQOL.career_page.apply_when_due(geo)
end

function BasicQOL.career_page.decor(ptype)
  if not BasicQOL.career_page.exists(BasicQOL.career_page.L_STATUS) then
    return
  end
  local L, C = BasicQOL.career_page.L_STATUS, BasicQOL.career_page.C
  local mine = BasicQOL.career_page.mine(ptype)
  local plate_owned = BasicQOL.career_page.plate_owned()
  funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_T_PARAM1, ptype == 1, 0)
  funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_T_PARAM2, ptype == 0, 0)
  funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_T_TEAMPASS, ptype == 2, 0)
  funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_DOT4_ON, ptype == 2, 0)
  if mine then
    funcLuaMenuCommand(C.SPRITE, L, BasicQOL.career_page.TX_TITLE, BasicQOL.career_page.SP_TITLE, BasicQOL.career_page.SP_SIXTH, 0, 0)
    funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_SIXTH_TITLE, true, 0)
  elseif not plate_owned then
    funcLuaMenuCommand(C.SPRITE, L, BasicQOL.career_page.TX_S1105, BasicQOL.career_page.SP_SIXTH, BasicQOL.career_page.SP_SIXTH, 0, 0)
    funcLuaMenuCommand(C.MESH_VISIBLE, L, BasicQOL.career_page.M_SIXTH_TITLE, ptype == 3, 0)
  end
end

function BasicQOL.career_page.selected_chara(fallback)
  local ch = 0
  if GetPersonalPlateSelectCharaStHdlAuto ~= nil then
    local ok, v = pcall(GetPersonalPlateSelectCharaStHdlAuto)
    if ok and type(v) == "number" then
      ch = v
    end
  end
  if ch == 0 and type(fallback) == "number" then
    ch = fallback
  end
  return ch
end

function BasicQOL.career_page.decor_all(ptype)
  if BasicQOL.career_page.plate_owned() then
    VRFW.player_pages.decor(ptype)
  else
    pcall(BasicQOL.career_page.decor, ptype)
  end
end

function BasicQOL.career_page.page_change(fname, orig, a1, a2, ...)
  if BasicQOL.career_page.mine(a2) then
    local r = orig(a1, 2, ...)
    BasicQOL.career_page.decor_all(a2)
    if fname == "ChangePersonalPlatePageByCharaParamId" then
      pcall(BasicQOL.career_page.show, 0)
      return r
    end
    local ch = BasicQOL.career_page.selected_chara(a1)
    if ch == 0 then
      pcall(BasicQOL.career_page.hide)                -- no player focused (empty slot): nothing of the page
      return r
    end
    BasicQOL.career_page.show_logged(ch)
    return r
  end
  local r = orig(a1, a2, ...)
  pcall(BasicQOL.career_page.hide)
  if not BasicQOL.career_page.plate_owned() then
    pcall(BasicQOL.career_page.decor, a2)
  end
  return r
end

VRFW.paint.hidden(BasicQOL.career_page.layers())

-- A setup puts a quad's layout defaults back (its meshes, sprite, scale and place): the quad is drawn again in full.
for _, fname in ipairs({"OnSetupLayer", "OnOpenLayer", "OnOpenEndLayer"}) do
  VRFW.host.wrap_once(fname, "BasicQOL.career_page", function(orig, layer, inst, ...)
    local r = orig(layer, inst, ...)
    if fname == "OnSetupLayer" and BasicQOL.career_page.QUAD_TRACE[layer] ~= nil and type(inst) == "number" then
      BasicQOL.career_page.quadReady[layer * 16 + inst] = nil
    end
    if fname == "OnSetupLayer" then
      local set = BasicQOL.career_page.lit[layer]
      if set ~= nil then
        set[type(inst) == "number" and inst or 0] = nil   -- a setup hides the instance (VRFW.paint.hidden)
      end
    end
    BasicQOL.career_page.note_layer(layer, inst)
    BasicQOL.career_page.apply_due = true
    return r
  end)
end

-- frame-calls: the guard and the page placement run only when guard_due / apply_due are set by the layer callbacks
-- and page changes; idle frames return before asking the plate its page (GetNowPageIdx) or the game anything.
VRFW.host.wrap_once("PostStep", "BasicQOL.career_page", function(orig, ...)
  local r = orig(...)
  local cp = BasicQOL.career_page
  if cp.guard_due then
    local ok, err = pcall(cp.guard)
    if not ok then
      cp.log("guard error", tostring(err))
    end
  end
  if cp.shown and cp.apply_due then
    local ok, err = pcall(cp.frame)
    if not ok then
      cp.log("page placement error", tostring(err))
    end
  end
  return r
end)

-- The page changes the page itself only while no plate owns the chain of declared pages.
-- The owner is read at each page change because the BasicQOL patch files run before the plate that sets it.
for _, fname in ipairs({"ChangePersonalPlatePageByCharaHdl", "ChangePersonalPlatePageByCharaParamId"}) do
  VRFW.host.wrap_once(fname, "BasicQOL.career_page", function(orig, a1, a2, ...)
    -- another page may be current now: the guard hides the page's layers if it showed them
    BasicQOL.career_page.guard_due = true
    if VRFW.player_pages ~= nil and VRFW.player_pages.page_change_owner ~= nil then
      return orig(a1, a2, ...)
    end
    return BasicQOL.career_page.page_change(fname, orig, a1, a2, ...)
  end)
end

-- A page index set directly (a mod's plate opening on its own page) is a page change too. Not every plate script has
-- the function: wrap_once then answers false and nothing is wrapped.
VRFW.host.wrap_once("SetNowPageIdx", "BasicQOL.career_page", function(orig, ...)
  BasicQOL.career_page.guard_due = true
  return orig(...)
end)

VRFW.host.wrap_once("UpdatePageInfo", "BasicQOL.career_page", function(orig, ...)
  local r = orig(...)
  BasicQOL.career_page.guard_due = true
  if BasicQOL.career_page.current() then
    -- Handles an empty slot.
    local ch = BasicQOL.career_page.selected_chara(nil)
    if ch == 0 then
      pcall(BasicQOL.career_page.hide)
      return r
    end
    BasicQOL.career_page.show_logged(ch)
  end
  return r
end)

-- Handles the next and previous page.
