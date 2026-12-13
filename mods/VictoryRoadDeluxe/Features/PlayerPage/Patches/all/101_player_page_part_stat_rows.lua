-- lua_patch.scope: lazy

-- The player page piece «stat_rows» (plate).
-- A lazy library: the player page block (Graft/victoryroaddeluxe_player_page/player_page.lua) calls the installer
-- where the piece ran before, so a menu loads only the pieces its block installs. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
function VictoryRoadDeluxe.player_page_part_stat_rows(E)
  local C, On, Exists, Opened, Ready, Cmd = E.C, E.On, E.Exists, E.Opened, E.Ready, E.Cmd
  local G = VictoryRoadDeluxe.player_page   -- the page table of the block this piece joins
  G.ROW_X0 = {[0] = 993 - 1435, 1445 - 1435}                       -- column left edges
  G.ROW_Y = {[0] = 746 - 740, 746 - 785, 746 - 830, 746 - 875}     -- row centres
  local ROWS = G.CHART_NUMBERS.rows                                -- player_page_layout.toml [chart_numbers.rows]
  G.GAUGE = {X = ROWS.gauge_x, W = ROWS.gauge_w, H = ROWS.gauge_h}  -- track: x from the column's left, width, height
  -- team13_16 layout.
  G.GG = {NODE = 3407907417 --[[_pos_bar01]], TRACK_X = -64, TRACK_Y = -13, TRACK_W = 176, TRACK_H = 16,
    FILL_X = -59, FILL_W = 166,
    HIDE = {156590433 --[[_num_param_dmy01]], 2421960923 --[[_num_param_dmy02]],
      501779097 --[[_beans_bar01]] --[[_beans_bar01: the masked fill]]},             -- the icon node shows the stat's icon (RowIcon)
    PRIMS = {3484572139, 1455097937, 1533119290},
    TRACK_QUAD = 3904782638 --[[_beans_param_base01]], GAIN_QUAD = 3341153111 --[[_beans_bar_slash01]],
    FILL_QUAD = 720708095 --[[_beans_bar_base01]],
    -- sprite slots of those three meshes and the retail track sprite (team13_16 atlas)
    SLOT_TRACK_QUAD = 1215825632 --[[beans_param_base01]], SLOT_GAIN_QUAD = 192955831 --[[beans_bar_slash01]],
    SLOT_FILL_QUAD = 2201244747 --[[beans_bar_base01]], SP_TRACK = 2201244747 --[[beans_bar_base01]],
    TX_GAUGE = 995892987 --[[#/menu/102_team/team13/team13_16/team13_16.g4tx]],
    MIN_W = 0.5,                                                   -- narrower quads are hidden (gauge units)
    PRIM_VIS = VRFW.commands.PRIM_VISIBLE}

  -- G.barsHidden: every bar instance is hidden since the last hide; a bar drawn or opened clears it. The hide runs
  -- after every chart fill and page change (several a player change), so a hide of hidden bars asks the game nothing.
  local function BarsVisible(on)
    if not Exists(G.BAR) or (not on and G.barsHidden) then
      return
    end
    for k = 0, 15 do
      if Opened(G.BAR, k) then
        Cmd(C.VIS, G.BAR, k, on)
      end
    end
    G.barsHidden = not on
  end
  G.bars_visible = BarsVisible

  G.SP_GAIN = 688076274 --[[victoryroaddeluxe_page_gauge_gain]]
  G.SP_BOOST = 2586443762 --[[victoryroaddeluxe_page_gauge_birthday]]   -- a temporary boost's fill (host page_stat_boost)
  G.TALENT = ROWS.talent                                      -- the carried Talents' part ([chart_numbers.rows] talent)
  G.boostOn = G.boostOn or {}                                 -- bar instance -> the sprite its gain quad shows instead
  function G.row_mark(k)
    local R = type(G.H.item_card) == "table" and G.H.item_card.row_mark or nil
    if R == nil or G.rowFrame == nil then
      return nil, R
    end
    for g = 1, 8 do
      if G.GROUP_ROW[g] == k and G.rowFrame[g] ~= nil then
        return G.rowFrame[g], R
      end
    end
    return nil, R
  end
  -- Returns the gain quad's sprite and its atlas.
  function G.gain_sprite(k)
    local mark, R = G.row_mark(k)
    if mark ~= nil then
      return R.sprite[mark], R.atlas or G.TX_OWN
    end
    if G.boostOn[k] ~= nil then
      return G.boostOn[k], G.TX_OWN
    end
    return G.SP_GAIN, G.TX_OWN
  end

  -- The boost points of row g in the values on show (G.values' own table only), 0 while the row shows a training gain.
  function G.boost(g, gain)
    if gain ~= 0 or G.boosts == nil or G.vals ~= G.boostVals then
      return 0
    end
    return G.boosts[g] or 0
  end

  -- The points the carried Talents add to row g in the values on show (G.values' own table only), 0 while the row
  -- shows a training gain.
  function G.talent(g, gain)
    if gain ~= 0 or G.talents == nil or G.vals ~= G.boostVals then
      return 0
    end
    return G.talents[g] or 0
  end

  -- Gives bar instance k sprite `sprite` (a boost's or the talents' fill) on its gain quad, the gain's again with nil.
  function G.boost_sprite(k, sprite)
    if G.boostOn[k] == sprite then
      return
    end
    G.boostOn[k] = sprite
    local gs, ga = G.gain_sprite(k)
    Cmd(VRFW.commands.SET_SPRITE, G.BAR, ga, gs, G.GG.SLOT_GAIN_QUAD, 0, k)
  end
  function G.gain(g)
    local t = G.gains
    local IC = G.H.item_card
    if type(IC) == "table" and IC.rows ~= false then
      return 0
    end
    return t ~= nil and (tonumber(t[G.STAT[g] + 1]) or 0) or 0
  end

  -- Reads each row's gauge end (G.tops) and its committed trained points (G.trained, the segmented bar's trained part).
  function G.read_tops(hdl)
    G.tops, G.trained = nil, nil
    local page = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe.page or nil
    if type(hdl) ~= "number" or type(page) ~= "table" or type(page.stat_top) ~= "function" then
      return
    end
    local t, d = {}, {}
    for g = 1, 8 do
      local top, trained = page.stat_top(hdl, G.STAT[g])
      if top == nil then
        return
      end
      t[g], d[g] = top, trained or 0
    end
    G.tops, G.trained = t, d
  end

  -- The stat icon of bar instance k (group g) left of the row's name: the item card's icon of the stat
  -- ([chart_numbers.stats]; Luck its own dice, `luck`). Bar units: the origin is the track's top-left.
  local function RowIcon(k, g)
    local S, R = G.CHART_NUMBERS.stats, ROWS
    local word = S.words[G.STAT[g] + 1]
    local n = word ~= nil and S.icons[word] or nil
    local atlas, sprite
    if n ~= nil then
      atlas, sprite = S.icon_atlas, CALC_CRC(string.format(S.icon_sprite, n))
    elseif G.STAT[g] == S.luck.stat then
      atlas, sprite = S.luck.atlas, S.luck.sprite
    end
    Cmd(C.MESH, G.BAR, R.icon_mesh, sprite ~= nil, k)
    if sprite == nil then
      return
    end
    Cmd(VRFW.commands.SET_SPRITE, G.BAR, atlas, sprite, R.icon_slot, 0, k)
    Cmd(C.NODE_POS, G.BAR, k, R.icon_mesh, 0, R.icon_x - G.GAUGE.X)
    Cmd(C.NODE_POS, G.BAR, k, R.icon_mesh, 1, (R.icon_size - G.GAUGE.H) / 2)
    Cmd(C.NODE_SCALE, G.BAR, k, R.icon_mesh, R.icon_size, R.icon_size)
  end

  -- `gain_h`: the gain quad's height (nil: the track's), centred on the track.
  -- What bar_quads last sent per bar instance (dropped when the instance is set up again or draws segmented).
  G.barLook = G.barLook or {}
  function G.bar_quads(k, r, r2, sx, sy, gain_h)
    local GG = G.GG
    -- the same bar again sends nothing: every stats redraw sent each bar's ~20 commands again (owner log 2026-12-09)
    local mark, R = G.row_mark(k)
    local look = string.format("%.4f|%.4f|%.4f|%.4f|%s|%s|%s", r, r2, sx, sy, tostring(gain_h), tostring(mark),
      tostring(mark ~= nil and R.margin or nil))
    if G.barLook[k] == look then
      return
    end
    G.barLook[k] = look
    for _, m in ipairs(GG.HIDE) do
      Cmd(C.MESH, G.BAR, m, false, k)
    end
    Cmd(C.NODE_POS, G.BAR, k, GG.TRACK_QUAD, 0, 0)
    Cmd(C.NODE_POS, G.BAR, k, GG.TRACK_QUAD, 1, 0)
    Cmd(C.NODE_SCALE, G.BAR, k, GG.TRACK_QUAD, GG.TRACK_W * sx, GG.TRACK_H * sy)
    Cmd(C.MESH, G.BAR, GG.TRACK_QUAD, true, k)
    local gain_w = GG.FILL_W * r2 * sx
    Cmd(C.NODE_POS, G.BAR, k, GG.GAIN_QUAD, 0, (GG.FILL_X - GG.TRACK_X) * sx)
    local track_h = GG.TRACK_H * sy
    gain_h = gain_h or track_h
    Cmd(C.NODE_POS, G.BAR, k, GG.GAIN_QUAD, 1, -(track_h - gain_h) / 2)
    Cmd(C.NODE_SCALE, G.BAR, k, GG.GAIN_QUAD, math.max(gain_w, GG.MIN_W), gain_h)
    Cmd(C.MESH, G.BAR, GG.GAIN_QUAD, r2 > r and gain_w >= GG.MIN_W, k)
    if mark ~= nil then
      local m, Q = R.margin or 0, G.GAUGE
      Cmd(C.NODE_POS, G.BAR, k, GG.GAIN_QUAD, 0, -m)
      Cmd(C.NODE_POS, G.BAR, k, GG.GAIN_QUAD, 1, m)
      Cmd(C.NODE_SCALE, G.BAR, k, GG.GAIN_QUAD, Q.W + 2 * m, Q.H + 2 * m)
      Cmd(C.MESH, G.BAR, GG.GAIN_QUAD, true, k)
    end
    local fill_w = GG.FILL_W * r
    Cmd(C.NODE_POS, G.BAR, k, GG.FILL_QUAD, 0, GG.FILL_X)
    Cmd(C.NODE_POS, G.BAR, k, GG.FILL_QUAD, 1, GG.TRACK_Y)
    Cmd(C.NODE_SCALE, G.BAR, k, GG.FILL_QUAD, math.max(fill_w, GG.MIN_W), GG.TRACK_H)
    Cmd(C.MESH, G.BAR, GG.FILL_QUAD, fill_w * sx >= GG.MIN_W, k)
  end

  -- Bar instance i at scale 1 with its bar node scaled to the row's track size, the track's top-left on the origin.
  local function BarNode(i, sx, sy)
    local GG = G.GG
    Cmd(C.SCALE, G.BAR, 1, 1, 1, i)
    Cmd(C.NODE_POS, G.BAR, i, GG.NODE, 0, -GG.TRACK_X * sx)
    Cmd(C.NODE_POS, G.BAR, i, GG.NODE, 1, -GG.TRACK_Y * sy)
    Cmd(C.NODE_SCALE, G.BAR, i, GG.NODE, sx, sy)
  end

  -- The segmented bar of this host ([<host>.segments]: base / trained / talent / form gain), nil on a host without.
  G.SEGMENTS = G.H.segments

  -- True when row instance k draws the segmented bar: the host has segments and its overlay instance is open.
  local function Segmented(k)
    local S = G.SEGMENTS
    return S ~= nil and not G.hostShut and Opened(G.BAR, k + S.overlay) == true
  end

  -- The fill quad of bar instance i over the track fraction [a, b] (bar node units).
  local function FillSpan(i, a, b, sx)
    local GG = G.GG
    local w = GG.FILL_W * (b - a)
    Cmd(C.NODE_POS, G.BAR, i, GG.FILL_QUAD, 0, GG.FILL_X + GG.FILL_W * a)
    Cmd(C.NODE_POS, G.BAR, i, GG.FILL_QUAD, 1, GG.TRACK_Y)
    Cmd(C.NODE_SCALE, G.BAR, i, GG.FILL_QUAD, math.max(w, GG.MIN_W), GG.TRACK_H)
    Cmd(C.MESH, G.BAR, GG.FILL_QUAD, w * sx >= GG.MIN_W, i)
  end

  -- The gain quad of bar instance i over the track fraction [a, b] (layer units, the track's top-left on the origin).
  local function GainSpan(i, a, b, sx, sy)
    local GG = G.GG
    local w = GG.FILL_W * (b - a) * sx
    Cmd(C.NODE_POS, G.BAR, i, GG.GAIN_QUAD, 0, (GG.FILL_X - GG.TRACK_X + GG.FILL_W * a) * sx)
    Cmd(C.NODE_POS, G.BAR, i, GG.GAIN_QUAD, 1, 0)
    Cmd(C.NODE_SCALE, G.BAR, i, GG.GAIN_QUAD, math.max(w, GG.MIN_W), GG.TRACK_H * sy)
    Cmd(C.MESH, G.BAR, GG.GAIN_QUAD, w >= GG.MIN_W, i)
  end

  -- Gives slot `slot` of bar instance i sprite `sprite` of the page atlas, once per change.
  local function SegmentSprite(i, slot, sprite)
    local key = i * 2 + (slot == G.GG.SLOT_FILL_QUAD and 0 or 1)
    if G.segmentSprite[key] ~= sprite then
      G.segmentSprite[key] = sprite
      Cmd(VRFW.commands.SET_SPRITE, G.BAR, G.TX_OWN, sprite, slot, 0, i)
    end
  end
  G.segmentSprite = G.segmentSprite or {}

  -- Sets up overlay instance o of row instance k once: on the same locator, no track, icon, numbers or masked fill.
  local function OverlaySetup(k, o, sx, sy)
    if G.ready[G.BAR * 16 + o] then
      return
    end
    G.ready[G.BAR * 16 + o] = true
    G.segmentSprite[o * 2], G.segmentSprite[o * 2 + 1] = nil, nil
    local GG = G.GG
    Cmd(C.TRACE, G.GRAPH, 0, G.TRACE[k], true)
    for _, m in ipairs(GG.HIDE) do
      Cmd(C.MESH, G.BAR, m, false, o)
    end
    for _, p in ipairs(GG.PRIMS) do
      Cmd(GG.PRIM_VIS, G.BAR, o, p, false)
    end
    Cmd(C.MESH, G.BAR, GG.TRACK_QUAD, false, o)
    Cmd(C.MESH, G.BAR, ROWS.icon_mesh, false, o)
    BarNode(o, sx, sy)
  end

  -- Draws row g on instance k as segments of the gauge end `top` (owner 2026-11-30, design A, like the training card):
  -- base, trained (the committed trained points), talent (or a temporary boost) and the form gain `gain` (the running
  -- miximax's, Miximax.Gains), each in its own colour ([<host>.segments]). Instance k holds base + trained, its overlay
  -- instance talent + gain, so the talent stays shown in the Mix form.
  function G.segment_bar(k, g, v, gain, top, sx, sy)
    local S, o = G.SEGMENTS, k + G.SEGMENTS.overlay
    OverlaySetup(k, o, sx, sy)
    local own = G.vals == G.boostVals
    local talent = own and G.talents ~= nil and (G.talents[g] or 0) or 0
    local boost = own and G.boosts ~= nil and (G.boosts[g] or 0) or 0
    local part = talent > 0 and talent or boost
    local trained = math.max(G.trained ~= nil and G.trained[g] or 0, 0)
    local base = math.max(v - part - trained, 0)
    local function at(points)
      return math.max(0, math.min(1, points / top))
    end
    local e1, e2, e3 = at(base), at(base + trained), at(base + trained + part)
    local e4 = at(base + trained + part + math.max(gain, 0))
    SegmentSprite(k, G.GG.SLOT_FILL_QUAD, S.base)
    SegmentSprite(k, G.GG.SLOT_GAIN_QUAD, S.trained)
    G.boostOn[k] = 0                         -- the plain bar's gain sprite is set again if it draws this row
    SegmentSprite(o, G.GG.SLOT_FILL_QUAD, talent > 0 and G.TALENT.sprite or G.SP_BOOST)
    SegmentSprite(o, G.GG.SLOT_GAIN_QUAD, S.gain)
    FillSpan(k, 0, e1, sx)
    GainSpan(k, e1, e2, sx, sy)
    FillSpan(o, e2, e3, sx)
    GainSpan(o, e3, e4, sx, sy)
    Cmd(C.POS, G.BAR, G.ROW_X0[math.floor(k / 4)] + G.GAUGE.X, G.ROW_Y[k % 4] + G.GAUGE.H / 2, 0, o)
    Cmd(C.VIS, G.BAR, k, true)
    Cmd(C.VIS, G.BAR, o, true)
    G.barsHidden = false
  end

  -- The equipment item preview hooks that a host sets on the page table (nil: no preview). row_state(g, value) answers
  -- the old value, the new value and the change of row g; the others draw the change segments, labels, boxes and marks.
  G.row_state, G.delta_segment, G.item_card_delta_labels = G.row_state, G.delta_segment, G.item_card_delta_labels
  G.item_card_stat_boxes, G.item_card_row_marks = G.item_card_stat_boxes, G.item_card_row_marks

  function G.bars()
    if not On() or not Exists(G.BAR) or not Exists(G.GRAPH) then
      return
    end
    local up = G.vals ~= nil and G.ptype == VictoryRoadDeluxe.PLAYER_PAGE_STATS_TYPE and VRFW.host.layers.shown(G.GRAPH, 0)
    if not up then
      BarsVisible(false)
      if G.delta_segment ~= nil then
        pcall(G.delta_segment, nil)
      end
      if G.item_card_delta_labels ~= nil then
        pcall(G.item_card_delta_labels, nil)
      end
      if G.item_card_stat_boxes ~= nil then
        pcall(G.item_card_stat_boxes, nil)
      end
      G.rowMarkKey = {}
      return
    end
    local all = true
    for k = 0, 7 do
      -- an instance set up and still open draws whatever else this menu loads (a window over it)
      if not (G.ready[G.BAR * 16 + k] and not G.hostShut and Opened(G.BAR, k) == true) and not Ready(G.BAR, k) then
        all = false
      end
    end
    if not all then
      G.rowMarkKey = {}
      return
    end
    -- Reads each row's state under the focused equipment item (G.row_state).
    local other, change, shown = {}, nil, nil
    if G.row_state ~= nil then
      local frame = nil
      for g = 1, 8 do
        local old, new, c = G.row_state(g, G.vals[g] or 0)
        if c ~= nil then
          other[g] = G.rowOwn and old or new
          change, shown, frame = change or {}, shown or {}, frame or {}
          change[g], shown[g], frame[g] = c, new, c > 0 and "raise" or "lower"
        end
      end
      G.rowFrame, G.rowShown = frame, shown
    end
    -- Handles the case with no training data.
    local scale = 0
    for g = 1, 8 do
      scale = math.max(scale, (G.vals[g] or 0) + G.gain(g), other[g] or 0)
    end
    scale = math.max(100, math.ceil(scale * 1.15 / 50) * 50)
    local GG, Q = G.GG, G.GAUGE
    local sx, sy = Q.W / GG.TRACK_W, Q.H / GG.TRACK_H
    local segs = nil
    for g = 1, 8 do
      local k = G.GROUP_ROW[g]
      if not G.ready[G.BAR * 16 + k] then
        G.ready[G.BAR * 16 + k] = true
        Cmd(C.TRACE, G.GRAPH, 0, G.TRACE[k], true)
        for _, m in ipairs(GG.HIDE) do
          Cmd(C.MESH, G.BAR, m, false, k)
        end
        for _, p in ipairs(GG.PRIMS) do
          Cmd(GG.PRIM_VIS, G.BAR, k, p, false)
        end
        Cmd(VRFW.commands.SET_SPRITE, G.BAR, GG.TX_GAUGE, GG.SP_TRACK, GG.SLOT_TRACK_QUAD, 0, k)
        Cmd(VRFW.commands.SET_SPRITE, G.BAR, G.TX_OWN, CALC_CRC("victoryroaddeluxe_page_gauge_" .. G.STAT_FILL[g]), GG.SLOT_FILL_QUAD, 0, k)
        local gs, ga = G.gain_sprite(k)
        Cmd(VRFW.commands.SET_SPRITE, G.BAR, ga, gs, GG.SLOT_GAIN_QUAD, 0, k)
        BarNode(k, sx, sy)
        RowIcon(k, g)
        G.segmentSprite[k * 2], G.segmentSprite[k * 2 + 1] = nil, nil   -- the game's sprites again
        G.barLook[k] = nil                                               -- set up again: its quads sent again
      end
      local col, row = math.floor(k / 4), k % 4
      Cmd(C.POS, G.BAR, G.ROW_X0[col] + Q.X, G.ROW_Y[row] + Q.H / 2, 0, k)
      local gain = G.gain(g)
      local top = math.max((G.tops ~= nil and G.tops[g] or scale) + gain, 1)
      local v = G.vals[g] or 0
      if Segmented(k) then
        G.barLook[k] = nil                                               -- segment_bar moves the same quads
        G.segment_bar(k, g, v, gain, top, sx, sy)
      else
        local r = math.max(0, math.min(1, v / top))
        local r2 = math.max(0, math.min(1, (v + gain) / top))
        -- a row with Talent points: the fill ends at the value without them, the gain quad shows them up to the value in
        -- the talents' colour and height (owner 2026-11-28); else a boosted row: the same with the boost's points
        local talent, boost = G.talent(g, gain), G.boost(g, gain)
        local part, sprite, gain_h = talent > 0 and talent or boost, nil, nil
        if talent > 0 then
          sprite, gain_h = G.TALENT.sprite, G.TALENT.height
        elseif boost > 0 then
          sprite = G.SP_BOOST
        end
        if part > 0 then
          r = math.max(0, math.min(1, (v - part) / top))
          r2 = math.max(0, math.min(1, v / top))
        end
        G.boost_sprite(k, sprite)
        -- Handles a row with a change.
        local lo, hi = nil, nil
        if other[g] ~= nil and change ~= nil and change[g] ~= nil and G.delta_segment ~= nil then
          local D = G.H.item_card.row_mark.delta
          local ro = math.max(0, math.min(1, other[g] / top))
          local width = D.min_width / (GG.FILL_W * sx)
          lo, hi = math.min(r, ro), math.max(r, ro)
          if hi - lo < width then
            if change[g] > 0 then
              hi = math.min(1, lo + width)
              lo = math.max(0, hi - width)
            else
              lo = math.max(0, hi - width)
              hi = math.min(1, lo + width)
            end
          end
          r = math.max(0, lo - D.gap / (GG.FILL_W * sx))
          r2 = r
        end
        G.bar_quads(k, r, r2, sx, sy, lo == nil and gain_h or nil)
        Cmd(C.VIS, G.BAR, k, true)
        G.barsHidden = false
        -- Draws a host's delta segment (the focused equipment item's change, G.row_state) as a screen rect over the bar.
        if lo ~= nil then
          -- The bars hang on the chart's base, placed at G.CHART_AT.
          local fx = G.CHART_AT[1] + G.ROW_X0[col] + Q.X + (GG.FILL_X - GG.TRACK_X) * sx
          local ty = G.CHART_AT[2] - (G.ROW_Y[row] + Q.H / 2)
          segs = segs or {}
          segs[#segs + 1] = {fx + GG.FILL_W * sx * lo, ty, GG.FILL_W * sx * (hi - lo), Q.H, change[g] > 0}
        end
      end
    end
    if G.delta_segment ~= nil then
      pcall(G.delta_segment, segs)
    end
    if G.item_card_delta_labels ~= nil then
      pcall(G.item_card_delta_labels, change)
    end
    if G.item_card_stat_boxes ~= nil then
      pcall(G.item_card_stat_boxes, G.rowTotal)
    end
    if G.item_card_row_marks ~= nil then
      pcall(G.item_card_row_marks, change, shown)
    end
  end

  G.TRACE = {}
  for k = 0, 7 do
    G.TRACE[k] = nil
  end
  G.TRACE[0], G.TRACE[1], G.TRACE[2], G.TRACE[3] = 2553785024 --[[victoryroaddeluxe_page_stat_bar0]], 4012939862 --[[victoryroaddeluxe_page_stat_bar1]],
    1983499244 --[[victoryroaddeluxe_page_stat_bar2]], 20904826 --[[victoryroaddeluxe_page_stat_bar3]]
  G.TRACE[4], G.TRACE[5], G.TRACE[6], G.TRACE[7] = 2673503961 --[[victoryroaddeluxe_page_stat_bar4]], 3898433103 --[[victoryroaddeluxe_page_stat_bar5]],
    1901334517 --[[victoryroaddeluxe_page_stat_bar6]], 106119011 --[[victoryroaddeluxe_page_stat_bar7]]

  -- The eight gauge values of status handle `hdl` in group order: a provider's stat, else the game's, plus the boost
  -- host's points (G.boosts, by group); Luck from the page's Luck reading of the unboosted stats.
  local function GameValues(hdl, l5)
    local page = VictoryRoadDeluxe.page
    local byStat, boostByStat = {}, {}
    for si = 0, 6 do
      local val = page.stat(hdl, si)
      if val == nil then
        local x = VRFW.host.command(VRFW.commands.CHARA_STATUS, hdl, 14 + si, true, l5)
        val = type(x) == "number" and x or 0
      end
      byStat[si + 1] = val
      boostByStat[si + 1] = page.stat_boost ~= nil and page.stat_boost(hdl, si, val) or 0
    end
    local luck = page.stat(hdl, 8)
    byStat[9] = luck ~= nil and luck or page.luck(hdl, byStat)
    local v, boosts = {}, {}
    for g = 1, 8 do
      local si = G.STAT[g] + 1
      boosts[g] = boostByStat[si] or 0
      v[g] = (byStat[si] or 0) + boosts[g]
    end
    G.boosts, G.boostVals = boosts, v
    return v
  end

  -- The rows' values; a host whose item card marks its rows (the equipment screen's stats panel) shows the stats the match
  -- uses: the page_stat_bonus points (the equipment's affinity and sets) added.
  function G.values(hdl, l5)
    local v = GameValues(hdl, l5)
    local IC = type(G.H.item_card) == "table" and G.H.item_card or nil
    local page = VictoryRoadDeluxe.page
    if IC ~= nil and IC.row_mark ~= nil and G.signed_stat ~= nil and type(page) == "table" and page.stat_bonus ~= nil then
      local bonus = page.stat_bonus(hdl)
      for g = 1, 8 do
        v[g] = (v[g] or 0) + G.signed_stat(bonus[G.STAT[g] + 1])
      end
    end
    -- the unconditional Talents of the moves he carries go into the final value (owner 2026-11-28; never into the
    -- item label «+own / +bonus»): the same rules the match applies, through the static stats service
    -- (the points they add per row: G.talents, the bars' talent part)
    G.talents = {}
    if type(page) == "table" and page.static_stat ~= nil and type(hdl) == "number" then
      local moves = page.carried_moves(hdl)
      for g = 1, #G.STAT do
        local before = v[g]
        v[g] = page.static_stat(G.STAT[g], v[g], moves)
        G.talents[g] = v[g] - (before or 0)
      end
    end
    return v
  end
  -- read by the block after the pieces (its layout and page changes)
  E.BarsVisible = BarsVisible
end
