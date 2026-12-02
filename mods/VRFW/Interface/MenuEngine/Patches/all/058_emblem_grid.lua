-- lua_patch.scope: lazy
-- menu_engine: the TEAM EMBLEM GRID (VRFW UI piece `VRFW.emblem_grid`).
if VRFW.emblem_grid == nil then
  local EG = {
    C = {
      CHECK_INPUT = VRFW.commands.CHECK_INPUT_CMD, LAYER_VISIBLE = VRFW.commands.SET_LAYER_VISIBLE, OPEN_LAYER = VRFW.commands.OPEN_LAYER, LOCAL_POS = VRFW.commands.SET_LAYER_LOCAL_POS,
      LOCAL_SCALE = VRFW.commands.SET_LAYER_LOCAL_SCALE, MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE, NODE_VISIBLE = 2158717427, TEXT_VISIBLE = 2735666188,
      SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING, COLOR = 801406373, EMBLEM = 3190452549, SET_PRIO = VRFW.commands.SET_DRAW_PRIORITY,
      POINTER = 558229292, POINTER_MOVED = 3272825600, SND = VRFW.commands.SND_PLAY,
      SPRITE = 558735651,
    },
    CTRLS = {1332654303 --[[MENU_CTRL]], 2748927068 --[[MENU_CTRL_WITH_ANALOG_MOVE_FOCUS]]},
    KEYS = VRFW.grid.KEYS,
    FOCUS_SCALE = 1.1,
    ICON_PAINT = "VRFW.emblem_grid.icon",   -- the paint id of a tile's emblem or picture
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

  --- Internal: Shows only the plate of tile (layer, k): the other plates, the badges and the lock are hidden.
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
    g.keys = VRFW.grid.keys({ pad = o.input == "pad" })
    g.nav = VRFW.grid.new({ cols = g.cols, rows = g.rows, first = { g.cx, g.cy }, pitch = { g.px, g.py } })
    local have = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, g.tile)
    g.per = math.max(1, math.min(g.cols * g.rows, type(have) == "number" and have or 0))
    g.ok = type(have) == "number" and have > 0
    if g.label ~= nil then
      local hl = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, g.label)
      g.label_ok = type(hl) == "number" and hl >= 2 * g.per
    end
    g.items, g.sel = {}, 0
    g.opened, g.lopened, g.drawn = {}, {}, {}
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
    self.ptr_x, self.ptr_y = VRFW.host.menu_command(EG.C.POINTER)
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

  -- s cut to at most `units` glyph units, CUT_MARK included
  local function CutToUnits(s, units)
    local out, n = {}, GlyphUnits(EG.CUT_MARK)
    for ch in s:gmatch("[\1-\127\194-\244][\128-\191]*") do
      local w = ch:byte(1) >= 0xE3 and 2 or 1
      if n + w > units then
        break
      end
      out[#out + 1] = ch
      n = n + w
    end
    return (table.concat(out):gsub("%s+$", "")) .. EG.CUT_MARK
  end

  --- Internal: Fits name s into `room` px: answers text, x scale, y scale.
  function EG.fit_label(s, room)
    room = math.max(EG.LABEL_W, room)
    local width = GlyphUnits(s) * EG.GLYPH_W
    if width <= 0 or width <= EG.LABEL_W then
      return s, 1, 1
    end
    local sy = math.min(1, room / width)
    if sy < EG.LABEL_MIN_SCALE then
      s = CutToUnits(s, math.floor(room / (EG.LABEL_MIN_SCALE * EG.GLYPH_W)))
      width = GlyphUnits(s) * EG.GLYPH_W
      sy = math.min(1, room / width)
    end
    local squeeze = math.min(1, EG.LABEL_W / width)
    return s, sy / squeeze, sy
  end

  --- Fits a label to its tile: answers text, x scale, y scale.
  function G:fit_name(s)
    return EG.fit_label(s, self.px - EG.LABEL_GAP)
  end

  --- Advanced: Label instance j of layer L (a vrfw_tile_label layer) shows text s centred at (x, y) (layer space, y up), its
  --- text `scale` times the label size, fitted into `room` px when given; s nil hides it. `opened` (the caller's table)
  --- remembers the instances already opened; `prio` = its draw priority (nil = the object's).
  function EG.show_label(L, j, x, y, s, opened, room, prio, scale)
    if s == nil then
      if opened[j] then
        VRFW.host.menu_command(EG.C.LAYER_VISIBLE, L, j, false)
      end
      return
    end
    if not opened[j] then
      VRFW.host.menu_command(EG.C.OPEN_LAYER, L, j)
      opened[j] = true
    end
    local sx, sy = 1, 1
    if room ~= nil then
      s, sx, sy = EG.fit_label(s, room)
    end
    scale = scale or 1
    sx, sy = sx * scale, sy * scale
    VRFW.host.menu_command(EG.C.LOCAL_SCALE, L, sx, sy, 1, j)
    VRFW.host.menu_command(EG.C.LOCAL_POS, L, x, y + EG.LABEL_DY * sy, 0, j)
    if prio then
      VRFW.host.menu_command(EG.C.SET_PRIO, L, j, prio)
    end
    VRFW.host.menu_command(EG.C.LAYER_VISIBLE, L, j, true)
    for _, m in ipairs(EG.LABEL_HIDE) do
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, crc(m), false, j)
    end
    for _, m in ipairs(EG.LABEL_HIDE_NODES) do
      VRFW.host.menu_command(EG.C.NODE_VISIBLE, L, crc(m), false, j)
    end
    VRFW.host.menu_command(EG.C.TEXT_VISIBLE, L, EG.LABEL_TEXT, true, j)
    VRFW.host.menu_command(EG.C.SET_TEXT, L, EG.LABEL_TEXT, s, j)
  end

  --- Draws label j at (x, y) with text s and fit `fit`.
  function G:draw_label(j, x, y, s, fit)
    if self.label == nil or not self.label_ok then
      return
    end
    EG.show_label(self.label, j, x, y, s, self.lopened, fit and (self.px - EG.LABEL_GAP) or nil,
      self.prio and (self.prio + 2) or nil)
  end

  --- Tile k shows item d (1-based; nil = hidden).
  function G:draw_tile(k, d)
    local L = self.tile
    local it = d and self.items[d] or nil
    if it == nil then
      if self.opened[k] then
        VRFW.host.menu_command(EG.C.LAYER_VISIBLE, L, k, false)
      end
      self:draw_label(2 * k, 0, 0, nil)
      self:draw_label(2 * k + 1, 0, 0, nil)
      self.drawn[k] = nil
      VRFW.paint.off(L, k, EG.ICON_PAINT)
      return
    end
    if not self.opened[k] then
      VRFW.host.menu_command(EG.C.OPEN_LAYER, L, k)
      self.opened[k] = true
    end
    local focus = (d - 1) == self.sel
    local s = self.scale * (focus and EG.FOCUS_SCALE or 1)
    local x, y = self:cell(k)
    VRFW.host.menu_command(EG.C.LOCAL_SCALE, L, s, s, 1, k)
    VRFW.host.menu_command(EG.C.LOCAL_POS, L, x, y, 0, k)
    if self.prio then
      VRFW.host.menu_command(EG.C.SET_PRIO, L, k, self.prio + (focus and 1 or 0))
    end
    VRFW.host.menu_command(EG.C.LAYER_VISIBLE, L, k, true)
    EG.dress_tile(L, k)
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
    local ly = y - EG.TILE_HALF * s
    self:draw_label(2 * k, x, ly - 22, it.name or "", true)
    self:draw_label(2 * k + 1, x, ly - 52, it.count or "")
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
  --- is asked for once (the engine applies it when its texture is in); a caller's picture shows once its texture is in.
  function G:paint_icon(k, want, img)
    local L = self.tile
    if want == 0 then
      VRFW.paint.off(L, k, EG.ICON_PAINT)
      VRFW.host.menu_command(EG.C.MESH_VISIBLE, L, EG.ICON_MESH, false, k)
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

  --- Replaces item i and redraws.
  function G:set(i, item)
    self.items[i] = item
    self:draw()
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
    self.sel = to
    VRFW.host.command(EG.C.SND, EG.SY_MOVE)
    self:draw()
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
    local x, y = VRFW.host.menu_command(EG.C.POINTER)
    local moved = VRFW.host.menu_command(EG.C.POINTER_MOVED) == true
    if type(x) == "number" and (moved or x ~= self.ptr_x or y ~= self.ptr_y) then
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
