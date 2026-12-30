-- lua_patch.scope: lazy
-- menu_engine: the TEAM EMBLEM GRID (VRFW UI piece `VRFW.emblem_grid`).
if VRFW.emblem_grid == nil then
  local EG = {
    C = {
      CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE, OPEN_LAYER = VRFW.commands.OPEN_LAYER, LOCAL_POS = VRFW.commands.SET_LAYER_LOCAL_POS,
      LOCAL_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, NODE_VISIBLE = 2158717427, TEXT_VISIBLE = 2735666188,
      SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING, COLOR = 801406373, EMBLEM = 3190452549, SET_PRIO = VRFW.commands.SET_DRAW_PRIORITY,
      POINTER_MOVED = 3272825600, SND = VRFW.commands.SND_PLAY,
      SPRITE = 558735651,
    },
    CTRLS = {VRFW.name_ids.MENU_CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS},
    KEYS = VRFW.grid.KEYS,
    FOCUS_SCALE = 1.1,
    ICON_PAINT = "VRFW.emblem_grid.icon",   -- the paint id of a tile's emblem or picture
    DRESS_PAINT = "VRFW.emblem_grid.dress", -- the paint id of a tile's dress (EG.dress_tile), added before its icon paint
    SY_MOVE = VRFW.name_ids.sy0005,
    -- the tile (vs01_43): plate quads, the emblem quad / texture slot, the outline (cursor), the check mark (full)
    ICON_MESH = 1926542734,        -- _enjoy_list_icon_dmy01
    ICON_TEX = VRFW.name_ids.enjoy_list_icon_dmy01,
    PLATE = "_enjoy_list_p1_base01",
    OUTLINE = "_enjoy_list_base01_ol",
    CHECK = "_icon_story_check01",
    GRAY = 643056375,              -- gray_out
    TILE_HIDE = {"_enjoy_list_base01_add", "_enjoy_list_p1_base01_ok", "_enjoy_list_p2_base02", "_enjoy_list_base02_add",
                 "_enjoy_list_p2_base01", "_enjoy_list_p2_base01_ok", "_enjoy_list_p1_base02", "_enjoy_list_base_lock01"},
    TILE_HIDE_NODES = {"_pos_1p01", "_pos_1p02", "_pos_enjoy_list01_p2"},
    TILE_HALF = 68,
    -- the label (team00_01 card): only its name text _text_chr01 (190 x 34, centre (0, -39) from the card's origin)
    LABEL_TEXT = VRFW.name_ids._text_chr01,
    LABEL_DY = 39,
    LABEL_W = 190, LABEL_GAP = 12, LABEL_MIN_SCALE = 0.66, GLYPH_W = 13.5, CUT_MARK = "...",
    -- label instances a tile uses: its name's two lines, then its count (or its side text)
    LABELS = 3, NAME_LINES = 2,
    -- a label line's pitch at scale 1 (the old name -> count step) and the first name line's top under the tile (its
    -- centre 22 px under the tile, as the single name before 2026-12-06)
    LINE_H = 30, NAME_TOP = 7,
    GENERIC_EMBLEM = {texture = "#/menu/220_img/vrfw_slot/vrfw_slot_base.g4tx", sprite = "vrfw_slot_emblem_generic"},
    LABEL_HIDE = {"_icon_chr_base_l01", "_icon_chr_dmy_l01", "_icon_chr_gradation_l01", "_seasonal_frame_l01",
      "_avatar_frame_l01", "_icon_chr_focus_l01", "_icon_chr_position_dmy_l01", "_icon_base_l01", "_icon_chr_type_dmy_l01",
      "_icon_lock01", "_icon_captain01", "_icon_ai_role_dmy01", "_gtxt_lv_l01", "_icon_card01", "_icon_chr_def01_l",
      "_icon_chr_grayout01", "_basara_avatar_l01", "_num_chr_dmy_l01", "_num_chr_dmy_l02", "_gauge_exp_base_l01",
      "_gauge_exp_l01", "_icon_synergy_l01", "_icon_synergy_l02", "_leader_base01", "_gtxt_leader01"},
    LABEL_HIDE_NODES = {"_pos_base02", "_pos_leader01", "_pos_ai_role01", "_num_chr_l01", "_num_chr_l02",
      "_pos_gauge_exp_l01"},
  }
  --- Advanced: Namespace of the emblem grid: the selectable grid of emblem tiles and its input handling.
  VRFW.emblem_grid = EG

  local function crc(s)
    if type(CRC32) == "function" then
      return CRC32(s)
    end
    return 0
  end

  local function In(input)
    for _, c in ipairs(EG.CTRLS) do
      local r = VRFW.host.command(EG.C.CHECK_INPUT, c, input)
      if r == true then
        return true
      end
    end
    return false
  end

  --- Advanced: True while key `name` of EG.KEYS (up, down, left, right, enter, back, click, ...) is down on the menu controller.
  function EG.key_down(name)
    return EG.KEYS[name] ~= nil and In(EG.KEYS[name])
  end

  --- Internal: Shows only the plate of tile (layer, k): the other plates, the badges and the lock are hidden. Showing
  --- `_pos_enjoy_list01` shows its whole subtree, the emblem quad too: run it once per setup, before the icon paint.
  function EG.dress_tile(layer, k)
    VRFW.host.menu_command(EG.C.NODE_VISIBLE, layer, crc("_pos_enjoy_list01"), true, k)
    for _, m in ipairs(EG.TILE_HIDE_NODES) do
      VRFW.host.menu_command(EG.C.NODE_VISIBLE, layer, crc(m), false, k)
    end
    for _, m in ipairs(EG.TILE_HIDE) do
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, layer, crc(m), false, k)
    end
    VRFW.host.menu_command(EG.C.MESH_VISIBLE, layer, crc(EG.PLATE), true, k)
  end

  --- Internal: As EG.dress_tile with no plate either: the emblem stands alone (a grid made with `bare`).
  function EG.dress_bare_tile(layer, k)
    EG.dress_tile(layer, k)
    VRFW.host.menu_command(EG.C.MESH_VISIBLE, layer, crc(EG.PLATE), false, k)
  end

  --- Internal: Shows or hides the cursor outline of tile (layer, k).
  function EG.highlight_tile(layer, k, on)
    VRFW.host.menu_command(EG.C.MESH_VISIBLE, layer, crc(EG.OUTLINE), on, k)
  end

  --- Internal: Shows or hides the check mark of tile (layer, k).
  function EG.mark_tile(layer, k, on)
    VRFW.host.menu_command(EG.C.MESH_VISIBLE, layer, crc(EG.CHECK), on, k)
  end

  local G = {}
  G.__index = G

  --- The input `name` is held this frame (the menu controls, or the pad / keyboard with `input = "pad"`).
  function G:down(name)
    return self.keys:down(name)
  end

  --- Advanced: A new emblem grid for options o.
  function EG.new(o)
    local g = setmetatable({}, G)
    g.tile, g.label = o.tile, o.label
    g.cols, g.rows = o.cols or 8, o.rows or 3
    g.px, g.py, g.cx, g.cy = o.px or 210, o.py or 236, o.cx or 960, o.cy or 540
    g.scale, g.prio, g.log = o.scale or 1, o.prio, o.log or function() end
    g.fixed = o.fixed == true
    -- o.bare (optional): no hexagon plate behind the emblems
    g.dress = o.bare == true and EG.dress_bare_tile or EG.dress_tile
    -- o.side = {gap, dy, scale} (optional): an item's `side` text (its slot number) drawn on the tile's last label in
    -- place of `count`, left of the tile: its right edge `gap` px left of the focused tile's edge, its middle dy px above
    -- the tile's centre, at `scale` times the label size (smaller when it would not fit the cell beside the tile)
    g.side = type(o.side) == "table" and o.side or nil
    -- o.name_h (optional): the px under the tile the name's lines may take (default two lines at full size); a name
    -- wrapped on two lines shrinks until both fit in it
    g.name_h = o.name_h or EG.NAME_LINES * EG.LINE_H
    g.keys = VRFW.grid.keys({ pad = o.input == "pad" })
    g.nav = VRFW.grid.new({ cols = g.cols, rows = g.rows, first = { g.cx, g.cy }, pitch = { g.px, g.py } })
    local have = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, g.tile)
    g.per = math.max(1, math.min(g.cols * g.rows, type(have) == "number" and have or 0))
    g.ok = type(have) == "number" and have > 0
    if g.label ~= nil then
      local hl = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, g.label)
      g.label_ok = type(hl) == "number" and hl >= EG.LABELS * g.per
    end
    g.items, g.sel = {}, 0
    -- o.screen_opens: the screen's layer group opens and closes the tile and label layers, declared with
    -- VRFW.paint.hidden; the grid only shows and hides their instances (docs/framework/paint.md §5)
    g.opened = o.screen_opens == true or {}
    g.lopened = o.screen_opens == true or {}
    g.drawn = {}
    g.dressed = {}
    return g
  end

  --- The selected item's position, 1-based.
  function G:selected_index()
    return self.sel + 1
  end

  --- The current page and the page count, 0-based page first.
  function G:page()
    return math.floor(self.sel / self.per), math.max(1, math.ceil(#self.items / self.per))
  end

  --- Treats the keys held now as already pressed.
  function G:keys_reset()
    self.keys:reset()
    self.ptr_x, self.ptr_y = VRFW.screen_space.pointer()
    self.ptr_now_x, self.ptr_now_y = self.ptr_x, self.ptr_y
    self.pointer_news = VRFW.input_news.version()
  end

  --- True on a press of `name`; `repeats` adds the auto-repeat while held.
  function G:pressed(name, repeats)
    local pressed = self.keys:pressed(name, repeats)
    if pressed and not self.keys_seen then
      self.keys_seen = true
      self.log("emblem grid: input seen (" .. name .. ")")
    end
    return pressed
  end

  --- Centre of cell k of the page (layer space, y up); a `fixed` grid keeps every row's place on a short page.
  function G:cell(k)
    local c, r = k % self.cols, math.floor(k / self.cols)
    local used = self.rows
    if not self.fixed then
      local page = math.floor(self.sel / self.per)
      used = math.max(1, math.min(self.rows, math.ceil(math.min(self.per, #self.items - page * self.per) / self.cols)))
    end
    return self.cx + (c - (self.cols - 1) / 2) * self.px, -(self.cy + (r - (used - 1) / 2) * self.py)
  end

  -- display width of s in average glyphs (a CJK / full-width glyph = 2)
  local function GlyphUnits(s)
    local n = 0
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do
      n = n + (ch:byte(1) >= 0xE3 and 2 or 1)
    end
    return n
  end

  --- Advanced: Display width of text s in average glyphs (a CJK / full-width glyph = 2).
  EG.glyph_units = GlyphUnits

  -- the longest head of s (whole characters, trailing spaces dropped) that fits `room` px with CUT_MARK after it, as
  -- `width_of` measures it; CUT_MARK alone when no character fits
  local function CutToWidth(s, room, width_of)
    local chars = {}
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do
      chars[#chars + 1] = ch
    end
    local lo, hi = 0, #chars           -- binary search: the measure is one engine command
    while lo < hi do
      local mid = math.floor((lo + hi + 1) / 2)
      local head = (table.concat(chars, "", 1, mid):gsub("%s+$", ""))
      if width_of(head .. EG.CUT_MARK) <= room then
        lo = mid
      else
        hi = mid - 1
      end
    end
    return (table.concat(chars, "", 1, lo):gsub("%s+$", "")) .. EG.CUT_MARK
  end

  -- the drawn width of each character on a label at scale 1, measured once (one font on every label)
  local char_widths = {}

  --- Internal: The drawn width of text s on label instance j of layer L at scale 1, summed from its characters' measured
  --- widths: the game answers a text wider than the node's box with the width of the lines it breaks it into, so the
  --- whole text is never measured at once. A character is measured between two «x» (its spacing kept), less «xx».
  --- nil when the label cannot measure yet (not set up).
  function EG.label_width(L, j, s)
    local fresh = false
    local function measure(text)
      if not fresh then             -- the label's scale of its last draw would scale the answer
        VRFW.host.menu_command(EG.C.LOCAL_SCALE, L, 1, 1, 1, j)
        fresh = true
      end
      return VRFW.text_fold.measure(L, j, EG.LABEL_TEXT, text)
    end
    local pair = char_widths[""]
    if pair == nil then
      pair = measure("xx")
      if pair == nil then
        return nil
      end
      char_widths[""] = pair
    end
    local width = 0
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do
      local w = char_widths[ch]
      if w == nil then
        local framed = measure("x" .. ch .. "x")
        if framed == nil then
          return nil
        end
        w = math.max(0, framed - pair)
        char_widths[ch] = w
      end
      width = width + w
    end
    return width
  end

  -- fits worked out from measured widths: "<room>\n<text>" -> { text, x scale, y scale } (one font on every label)
  local fitted = {}

  --- Internal: Fits name s into `room` px as `measure(text)` gives its drawn width at scale 1 (nil, or no `measure`:
  --- the glyph estimate): shrunk down to LABEL_MIN_SCALE, then cut with CUT_MARK; answers text, x scale, y scale.
  --- The x scale undoes the text box's own squeeze of a text wider than LABEL_W, so the text keeps its proportions.
  function EG.fit_label(s, room, measure)
    local key = tostring(room) .. "\n" .. s
    local f = fitted[key]
    if f ~= nil then
      return f[1], f[2], f[3]
    end
    local exact = true
    local function width_of(t)
      local w = measure and measure(t)
      if w == nil then
        exact = false
        w = GlyphUnits(t) * EG.GLYPH_W
      end
      return w
    end
    local width = width_of(s)
    local sy = 1
    if width > room then
      sy = room / width
      if sy < EG.LABEL_MIN_SCALE then
        s = CutToWidth(s, room / EG.LABEL_MIN_SCALE, width_of)
        width = width_of(s)
        sy = math.min(1, room / width)
      end
    end
    local squeeze = width > 0 and math.min(1, EG.LABEL_W / width) or 1
    f = { s, sy / squeeze, sy }
    if exact then
      fitted[key] = f
    end
    return f[1], f[2], f[3]
  end

  -- the words of s (its runs of non-space characters)
  local function Words(s)
    local words = {}
    for word in s:gmatch("%S+") do
      words[#words + 1] = word
    end
    return words
  end

  -- the two-line break of `words` whose wider line is the narrowest: line 1, line 2 and that wider line's width
  local function BestBreak(words, width_of)
    local first, second, widest
    for i = 1, #words - 1 do
      local a, b = table.concat(words, " ", 1, i), table.concat(words, " ", i + 1)
      local w = math.max(width_of(a), width_of(b))
      if widest == nil or w < widest then
        first, second, widest = a, b, w
      end
    end
    return first, second, widest
  end

  -- wraps worked out from measured widths: "<room>\n<height>\n<text>" -> { lines, x scales, y scale } (one font)
  local wrapped = {}

  --- Internal: Lays name s out in `room` px across and `height` px down as `measure(text)` gives a text's drawn width at
  --- scale 1 (nil, or no `measure`: the glyph estimate): one line when it fits, else two at the word break that keeps
  --- the wider line narrowest, shrunk until they fit both ways (LINE_H a line); below LABEL_MIN_SCALE (or the height's
  --- own limit, when lower) a line still too wide is cut with CUT_MARK. Answers the lines, their x scales (the text
  --- box's own squeeze of a line wider than LABEL_W undone, so a line keeps its proportions) and the y scale.
  function EG.wrap_label(s, room, height, measure)
    local key = tostring(room) .. "\n" .. tostring(height) .. "\n" .. s
    local f = wrapped[key]
    if f ~= nil then
      return f[1], f[2], f[3]
    end
    local exact = true
    local function width_of(t)
      local w = measure and measure(t)
      if w == nil then
        exact = false
        w = GlyphUnits(t) * EG.GLYPH_W
      end
      return w
    end
    local lines, widest = {s}, width_of(s)
    local words = Words(s)
    if widest > room and #words > 1 then
      local first, second, w = BestBreak(words, width_of)
      lines, widest = {first, second}, w
    end
    local cap = math.min(1, height / (#lines * EG.LINE_H))
    local sy = math.min(cap, room / math.max(widest, 1))
    local floor = math.min(EG.LABEL_MIN_SCALE, cap)
    if sy < floor then
      sy = floor
      for i, line in ipairs(lines) do
        if width_of(line) * sy > room then
          lines[i] = CutToWidth(line, room / sy, width_of)
        end
      end
    end
    local sx = {}
    for i, line in ipairs(lines) do
      local w = width_of(line)
      sx[i] = sy / (w > 0 and math.min(1, EG.LABEL_W / w) or 1)
    end
    f = { lines, sx, sy }
    if exact then
      wrapped[key] = f
    end
    return f[1], f[2], f[3]
  end

  --- Advanced: The room in px a label of this grid has: its cell's width less the gap between labels.
  function G:label_room()
    return self.px - EG.LABEL_GAP
  end

  --- Internal: opens instance i of layer L by hand once, unless the screen opens L (`opened` true); else `opened` is
  --- the caller's table of the instances opened by hand so far.
  function EG.open_once(L, i, opened)
    if opened ~= true and not opened[i] then
      VRFW.host.menu_command(EG.C.OPEN_LAYER, L, i)
      opened[i] = true
    end
  end

  --- Internal: shows (on) or hides instance i of layer L: through VRFW.paint.show when the screen opens L (`opened`
  --- true), else its visibility (a hide only once it was opened).
  function EG.set_shown(L, i, on, opened)
    if opened == true then
      VRFW.paint.show(L, i, on)
    elseif on or opened[i] then
      VRFW.host.menu_command(EG.C.LAYER_VISIBLE, L, i, on)
    end
  end

  --- Advanced: Label instance j of layer L (a vrfw_tile_label layer) shows text s centred at (x, y) (layer space, y up), its
  --- text `scale` times the label size, fitted into `room` px when given; s nil hides it. `opened`: true when the screen
  --- opens L (VRFW.paint.hidden), else the caller's table of the instances already opened; `prio` = its draw priority
  --- (nil = the object's).
  function EG.show_label(L, j, x, y, s, opened, room, prio, scale)
    if s == nil then
      EG.place_label(L, j, x, y, nil, 1, 1, opened)
      return
    end
    EG.open_once(L, j, opened)
    local sx, sy = 1, 1
    if room ~= nil then
      s, sx, sy = EG.fit_label(s, room, function(t) return EG.label_width(L, j, t) end)
    end
    scale = scale or 1
    EG.place_label(L, j, x, y, s, sx * scale, sy * scale, opened, prio)
  end

  --- Internal: Label instance j of layer L shows text s centred at (x, y) (layer space, y up) at scales sx x sy, as it is
  --- (the label's text style is centred, Menus/emblem_grid.toml); s nil hides it. `opened` / `prio` as EG.show_label.
  function EG.place_label(L, j, x, y, s, sx, sy, opened, prio)
    if s == nil then
      EG.set_shown(L, j, false, opened)
      return
    end
    EG.open_once(L, j, opened)
    VRFW.host.menu_command(EG.C.LOCAL_SCALE, L, sx, sy, 1, j)
    VRFW.host.menu_command(EG.C.LOCAL_POS, L, x, y + EG.LABEL_DY * sy, 0, j)
    -- children too: the name text is a child node, it kept the object's priority under the screen's plates
    if prio then
      VRFW.host.menu_command(EG.C.SET_PRIO, L, j, prio, true)
    end
    EG.set_shown(L, j, true, opened)
    for _, m in ipairs(EG.LABEL_HIDE) do
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, crc(m), false, j)
    end
    for _, m in ipairs(EG.LABEL_HIDE_NODES) do
      VRFW.host.menu_command(EG.C.NODE_VISIBLE, L, crc(m), false, j)
    end
    VRFW.host.menu_command(EG.C.TEXT_VISIBLE, L, EG.LABEL_TEXT, true, j)
    VRFW.host.menu_command(EG.C.SET_TEXT, L, EG.LABEL_TEXT, s, j)
  end

  --- The first and the last label instance of tile k (its name's lines, then its count or side text).
  function G:labels(k)
    return EG.LABELS * k, EG.LABELS * (k + 1) - 1
  end

  -- the draw priority of the labels: over the tiles
  function G:label_prio()
    return self.prio and (self.prio + 2) or nil
  end

  --- Draws label j at (x, y) with text s as it is (nil hides it).
  function G:draw_label(j, x, y, s)
    if self.label == nil or not self.label_ok then
      return
    end
    EG.show_label(self.label, j, x, y, s, self.lopened, nil, self:label_prio())
  end

  --- Draws name s of tile k on its name labels, centred on x, its lines stacked down from `top` (layer space, y up),
  --- laid out in the cell's width and the grid's name_h (EG.wrap_label, worked out once per name); s nil hides them.
  --- Answers the y under its last line.
  function G:draw_name(k, x, top, s)
    if self.label == nil or not self.label_ok then
      return top - EG.LINE_H
    end
    local L, first = self.label, EG.LABELS * k
    if s == nil then
      for i = 0, EG.NAME_LINES - 1 do
        EG.place_label(L, first + i, x, top, nil, 1, 1, self.lopened)
      end
      return top
    end
    EG.open_once(L, first, self.lopened)
    local lines, sx, sy = EG.wrap_label(s, self:label_room(), self.name_h,
      function(t) return EG.label_width(L, first, t) end)
    for i = 1, EG.NAME_LINES do
      EG.place_label(L, first + i - 1, x, top - (i - 0.5) * EG.LINE_H * sy, lines[i], sx[i] or 1, sy, self.lopened,
        self:label_prio())
    end
    return top - #lines * EG.LINE_H * sy
  end

  --- Draws side text s (o.side) on tile k's last label, left of the tile whose centre is (x, y) (layer space, y up): its
  --- right edge side.gap px left of the FOCUSED tile's edge (so it never moves with the focus), its middle side.dy above
  --- the centre, at side.scale, smaller when it would not fit between the tile and the cell's edge (side.gap from each).
  function G:draw_side(k, x, y, s)
    if self.label == nil or not self.label_ok then
      return
    end
    local L, j = self.label, EG.LABELS * k + EG.NAME_LINES
    EG.open_once(L, j, self.lopened)
    local gap = self.side.gap or 0
    local edge = EG.TILE_HALF * self.scale * EG.FOCUS_SCALE
    local room = math.max(0, self:label_room() / 2 - edge - 2 * gap)
    local w = EG.label_width(L, j, s) or GlyphUnits(s) * EG.GLYPH_W
    local scale = math.min(self.side.scale or 1, room / math.max(w, 1))
    EG.place_label(L, j, x - edge - gap - w * scale / 2, y + (self.side.dy or 0), s, scale, scale, self.lopened,
      self:label_prio())
  end

  --- Tile k shows item d (1-based; nil = hidden).
  function G:draw_tile(k, d)
    local L = self.tile
    local it = d and self.items[d] or nil
    if it == nil then
      EG.set_shown(L, k, false, self.opened)
      self:draw_name(k, 0, 0, nil)
      self:draw_label(EG.LABELS * k + EG.NAME_LINES, 0, 0, nil)
      self.drawn[k] = nil
      VRFW.paint.off(L, k, EG.ICON_PAINT)
      return
    end
    EG.open_once(L, k, self.opened)
    local focus = (d - 1) == self.sel
    local s = self.scale * (focus and EG.FOCUS_SCALE or 1)
    local x, y = self:cell(k)
    VRFW.host.menu_command(EG.C.LOCAL_SCALE, L, s, s, 1, k)
    VRFW.host.menu_command(EG.C.LOCAL_POS, L, x, y, 0, k)
    if self.prio then
      VRFW.host.menu_command(EG.C.SET_PRIO, L, k, self.prio + (focus and 1 or 0), true)
    end
    EG.set_shown(L, k, true, self.opened)
    -- dressed once per setup: dressing again on every focus move showed the hidden emblem quad of an empty tile (a
    -- white square that stayed after the cursor passed, owner 2026-12-06, BasicQOL template bank)
    if not self.dressed[k] then
      self.dressed[k] = true
      VRFW.paint.on(L, k, EG.DRESS_PAINT, self.dress)
    end
    EG.highlight_tile(L, k, focus)
    EG.mark_tile(L, k, it.full == true)
    local v = it.dim and 0.3 or 1
    VRFW.host.menu_command(EG.C.COLOR, L, k, EG.GRAY, v, v, v)
    local emblem = type(it.emblem) == "number" and it.emblem or 0
    local img = type(it.image) == "table" and type(it.image.texture) == "string" and type(it.image.sprite) == "string"
      and it.image or nil
    if img == nil and emblem == 0 and it.generic ~= false then
      img = EG.GENERIC_EMBLEM
    end
    local want = img and ("img:" .. img.texture .. ":" .. img.sprite) or emblem
    if self.drawn[k] ~= want then
      self.drawn[k] = want
      self:paint_icon(k, want, img)
    end
    -- the name under the tile (one or two lines), then the count under the name, or the side text left of the tile
    local below = self:draw_name(k, x, y - EG.TILE_HALF * s - EG.NAME_TOP, it.name or "")
    if self.side ~= nil and it.side ~= nil then
      self:draw_side(k, x, y, it.side)
    else
      self:draw_label(EG.LABELS * k + EG.NAME_LINES, x, below - EG.LINE_H / 2, it.count or "")
    end
  end

  -- Shows a caller's picture on tile k once its texture is in, while the tile still wants it.
  function G:show_picture(k, want, img)
    local L = self.tile
    VRFW.paint.texture(img.texture, EG.ICON_PAINT .. " " .. k, function()
      if self.drawn[k] ~= want or not VRFW.paint.ready(L, k) then
        return
      end
      VRFW.host.menu_command(EG.C.SPRITE, L, crc(img.texture), crc(img.sprite), EG.ICON_TEX, 0, k)
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, EG.ICON_MESH, true, k)
    end)
  end

  --- Paints the picture `want` of tile k on its instance once it is set up, and again at every later setup: an emblem
  --- is asked for once (the engine applies it when its texture is in); a caller's picture shows once its texture is in;
  --- no picture (0) hides the icon quad.
  function G:paint_icon(k, want, img)
    local L = self.tile
    -- no picture is a paint too: the icon quad shows untextured (a white square) after any later setup of the instance,
    -- or when the tile is drawn before its first setup, unless that setup hides it again (owner 2026-12-05: two empty
    -- templates of the BasicQOL template bank drew white squares)
    if want == 0 then
      VRFW.paint.on(L, k, EG.ICON_PAINT, function()
        VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, EG.ICON_MESH, false, k)
      end)
      return
    end
    VRFW.paint.on(L, k, EG.ICON_PAINT, function()
      if img ~= nil then
        VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, EG.ICON_MESH, false, k)
        self:show_picture(k, want, img)
        return
      end
      VRFW.host.menu_command(EG.C.EMBLEM, L, k, EG.ICON_MESH, EG.ICON_TEX, want, 0)
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, EG.ICON_MESH, true, k)
    end)
  end

  --- Draws the visible page.
  function G:draw()
    local page = math.floor(self.sel / self.per)
    for k = 0, self.per - 1 do
      local d = page * self.per + k + 1
      self:draw_tile(k, d <= #self.items and d or nil)
    end
  end

  --- Opens the grid on `items` with item `sel` selected.
  function G:open(items, sel)
    self.items = items or {}
    self.sel = math.max(0, math.min((sel or 1) - 1, #self.items - 1))
    self:keys_reset()
    self:draw()
    self.log(string.format("emblem grid opened: %d team(s), %d a page%s", #self.items, self.per,
      self.label_ok == false and " (no label layer)" or ""))
  end

  --- Replaces item i and redraws its tile when it is on the page shown (the other tiles do not change).
  function G:set(i, item)
    self.items[i] = item
    local page = math.floor(self.sel / self.per)
    local k = i - 1 - page * self.per
    if k >= 0 and k < self.per then
      self:draw_tile(k, i <= #self.items and i or nil)
    end
  end

  --- Hides every tile.
  function G:hide()
    for k = 0, self.per - 1 do
      self:draw_tile(k, nil)
    end
  end

  --- Hides the grid and drops its items.
  function G:close()
    self:hide()
    self.items = {}
  end

  --- Moves the selection to `to`; answers true when it moved.
  function G:move(to)
    if to < 0 or to >= #self.items or to == self.sel then
      return false
    end
    local from = self.sel
    self.sel = to
    VRFW.host.command(EG.C.SND, EG.SY_MOVE)
    local page = math.floor(to / self.per)
    if math.floor(from / self.per) ~= page then
      self:draw()
      return true
    end
    -- the same page: only the tile left and the tile reached change (their focus); a page redraw on every pointer step
    -- sent ~25 tiles of commands (owner log 2026-12-05: 100,000 label mesh hides in the template bank)
    self:draw_tile(from - page * self.per, from + 1)
    self:draw_tile(to - page * self.per, to + 1)
    return true
  end

  --- The item under (x, y); nil when there is none.
  function G:hit(x, y)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    local page = math.floor(self.sel / self.per)
    for k = 0, self.per - 1 do
      local d = page * self.per + k
      if d < #self.items then
        local cx, cy = self:cell(k)
        if math.abs(x - cx) <= self.px / 2 and math.abs(y + cy) <= self.py / 2 then
          return d
        end
      end
    end
    return nil
  end

  --- One frame of the grid; answers an action table or nil.
  function G:step()
    self.keys:tick()
    local P = {}
    for _, k in ipairs({"back", "rclick", "click", "enter", "all", "l1", "r1", "l2", "r2", "wup", "wdown"}) do
      P[k] = self:pressed(k)
    end
    for _, k in ipairs({"left", "right", "up", "down"}) do
      P[k] = self:pressed(k, true)
    end
    if P.back or P.rclick then
      return {act = "back"}
    end
    if P.l1 or P.r1 then
      return {act = "series", dir = P.l1 and -1 or 1}
    end
    -- the pointer is asked only in a frame with input news (a quiet frame keeps the last answer)
    local news = VRFW.input_news.version()
    if news ~= self.pointer_news then
      self.pointer_news = news
      self.ptr_now_x, self.ptr_now_y = VRFW.screen_space.pointer()
      self.ptr_moved = VRFW.host.menu_command(EG.C.POINTER_MOVED) == true
    else
      self.ptr_moved = false
    end
    local x, y = self.ptr_now_x, self.ptr_now_y
    if type(x) == "number" and (self.ptr_moved or x ~= self.ptr_x or y ~= self.ptr_y) then
      self.ptr_x, self.ptr_y = x, y
      local d = self:hit(x, y)
      if d ~= nil then
        self:move(d)
      end
    end
    if P.click then
      local d = self:hit(x, y)
      if d ~= nil then
        self.sel = d
        return {act = "decide", index = d + 1}
      end
      return nil
    end
    local n = #self.items
    if n == 0 then
      return nil
    end
    local direction = (P.left and "left") or (P.right and "right") or (P.up and "up") or (P.down and "down") or nil
    if direction ~= nil then
      self:move(self.nav:move(self.sel, direction, n))
    elseif P.l2 or P.wup then
      self:move(math.max(self.sel - self.per, 0))
    elseif P.r2 or P.wdown then
      self:move(math.min(self.sel + self.per, n - 1))
    elseif P.enter then
      return {act = "decide", index = self.sel + 1}
    elseif P.all then
      return {act = "all", index = self.sel + 1}
    end
    return nil
  end
end
