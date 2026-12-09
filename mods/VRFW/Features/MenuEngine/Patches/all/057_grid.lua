-- lua_patch.scope: lazy
-- VRFW grid (docs/framework/grid.md): a page of cells in columns and rows over a list of items (the cell of an item, the
-- cursor moves, the item under the pointer), a row of chips laid out left to right, and a key reader with auto-repeat
-- that reads the menu controls or the raw pad and keyboard. Layout and input only: the screen draws the cells.
-- Defines functions only: no engine call at load time.
if VRFW.grid == nil then
  local Grid = {}
  --- Internal: metatable index of the grid.
  Grid.__index = Grid
  local Keys = {}
  --- Internal: metatable index of the key reader.
  Keys.__index = Keys

  --- Advanced: Namespace of the grid: new(spec), flow(widths, left, gap), keys(o) (repeats: VRFW.key_repeat).
  VRFW.grid = {}

  --- Advanced: A grid for `spec`: { cols, rows, first = { x, y } (the first cell's centre, screen px, y down),
  --- pitch = { x, y } (the distance between two cells) }.
  function VRFW.grid.new(spec)
    local g = setmetatable({}, Grid)
    g.cols, g.rows = math.max(1, spec.cols), math.max(1, spec.rows)
    g.first, g.pitch = spec.first, spec.pitch
    return g
  end

  --- Advanced: The cells of one page.
  function Grid:per_page()
    return self.cols * self.rows
  end

  --- Advanced: The page (0-based) that holds item `index` (0-based).
  function Grid:page_of(index)
    return math.floor(math.max(0, index) / self:per_page())
  end

  --- Advanced: The pages `count` items take (at least one).
  function Grid:pages(count)
    return math.max(1, math.ceil(count / self:per_page()))
  end

  --- Advanced: The first item of page `page`.
  function Grid:first_of_page(page)
    return page * self:per_page()
  end

  --- Advanced: The centre of cell `slot` of a page (0-based, row by row), screen px, y down.
  function Grid:centre(slot)
    local col, row = slot % self.cols, math.floor(slot / self.cols)
    return self.first[1] + col * self.pitch[1], self.first[2] + row * self.pitch[2]
  end

  --- Advanced: The item the cursor reaches from `index` with `direction` (left, right, up, down, page_up, page_down)
  --- among `count` items; left / right wrap inside the row, up / down stop at the ends.
  function Grid:move(index, direction, count)
    if count <= 0 then
      return index
    end
    local cols, col = self.cols, index % self.cols
    local to = index
    if direction == "left" then
      to = col > 0 and index - 1 or math.min(index + cols - 1, count - 1)
    elseif direction == "right" then
      to = (col < cols - 1 and index + 1 < count) and index + 1 or index - col
    elseif direction == "up" then
      to = index - cols >= 0 and index - cols or index
    elseif direction == "down" then
      to = math.min(index + cols, count - 1)
    elseif direction == "page_up" then
      to = math.max(index - self:per_page(), 0)
    elseif direction == "page_down" then
      to = math.min(index + self:per_page(), count - 1)
    end
    return math.max(0, math.min(to, count - 1))
  end

  --- Advanced: The item of page `page` whose cell holds screen point (x, y) (`half` = { x, y }, half a cell's answering
  --- size; default half the pitch), or nil.
  function Grid:hit(x, y, page, count, half)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    local hx = half and half[1] or self.pitch[1] / 2
    local hy = half and half[2] or self.pitch[2] / 2
    local first = self:first_of_page(page)
    for slot = 0, self:per_page() - 1 do
      local index = first + slot
      if index >= count then
        return nil
      end
      local cx, cy = self:centre(slot)
      if math.abs(x - cx) <= hx and math.abs(y - cy) <= hy then
        return index
      end
    end
    return nil
  end

  --- Advanced: The centres of chips `widths` laid left to right from x `left` with `gap` px between them.
  function VRFW.grid.flow(widths, left, gap)
    local out, x = {}, left
    for i, w in ipairs(widths) do
      out[i] = x + w / 2
      x = x + w + gap
    end
    return out
  end

  --- Internal: pad button masks per key name (VRFW_INPUT_PAD).
  local PAD = { up = { 0x10 }, down = { 0x40 }, left = { 0x80 }, right = { 0x20 }, enter = { 0x4000 },
    back = { 0x2000, 0x1 }, all = { 0x1000 }, l1 = { 0x400 }, r1 = { 0x800 }, l2 = { 0x100 }, r2 = { 0x200 } }
  --- Internal: keyboard virtual-key codes per key name, matching the pad keys.
  local VK = { up = { 0x26 }, down = { 0x28 }, left = { 0x25 }, right = { 0x27 }, enter = { 0x0D }, back = { 0x1B, 0x08 },
    l1 = { 0x21 }, r1 = { 0x22 }, l2 = { 0x51 }, r2 = { 0x45 } }
  --- Internal: the menu control inputs per key name (CMD_* hashes).
  local MENU = { up = 1197218715, down = 3259546669, left = 2765147006, right = 2075023265, enter = 1981080283,
    back = 3011112225, all = 3421673595, l1 = 3966226594, r1 = 942075773, l2 = 1970176280, r2 = 2704260807,
    rclick = 3473063670, click = 749879980, wup = 2649361876, wdown = 1098743808 }
  --- Advanced: The key names a reader knows, with their menu control input (CMD_* hash).
  VRFW.grid.KEYS = MENU
  --- Internal: the pointer keys, read on the menu controls in either mode.
  local POINTER_KEYS = { click = true, rclick = true, wup = true, wdown = true }
  --- Internal: the menu controls a menu input is read on: the menu control and its analog-move twin (the stick).
  local CTRLS = { 1332654303 --[[MENU_CTRL]], 2748927068 --[[MENU_CTRL_WITH_ANALOG_MOVE_FOCUS]] }

  -- True while menu input `input` (a CMD_* hash) is down on either menu control, as a level (VRFW.key_repeat.held: a
  -- key the game repeats by itself through its held twin): asked only in a frame with input news, a quiet frame answers
  -- the last read. Until 2026-12-05 every key of every open grid asked both controls every frame (owner log
  -- 2026-12-05: ~150,000 CHECK_INPUT_CMD from the emblem grid alone).
  local function In(input)
    return VRFW.key_repeat.held(input, CTRLS)
  end

  --- Advanced: A key reader: `o.pad` = true reads the raw pad and keyboard (the menu's own input may be off),
  --- else the menu controls. Call reader:tick() once a frame before reading.
  function VRFW.grid.keys(o)
    o = o or {}
    return setmetatable({ pad = o.pad == true, frame = 0, beats = {}, pad_frame = -1, pad_held = 0 }, Keys)
  end

  --- Advanced: Starts a new frame of the reader.
  function Keys:tick()
    self.frame = self.frame + 1
  end

  --- Advanced: True while key `name` (VRFW.grid.KEYS) is down.
  function Keys:down(name)
    if not self.pad or POINTER_KEYS[name] then
      local input = MENU[name]
      return input ~= nil and In(input) == true
    end
    if self.pad_frame ~= self.frame then
      self.pad_frame = self.frame
      local held = VRFW.host.command(VRFW.commands.VRFW_INPUT_PAD)
      self.pad_held = (type(held) == "number" and held > 0) and held or 0
    end
    for _, mask in ipairs(PAD[name] or {}) do
      if math.floor(self.pad_held / mask) % 2 == 1 then
        return true
      end
    end
    for _, vk in ipairs(VK[name] or {}) do
      if VRFW.host.command(VRFW.commands.VRFW_INPUT_KEY, vk) == true then
        return true
      end
    end
    return false
  end

  --- Internal: The beat of key `name` (VRFW.key_repeat), made on its first read.
  function Keys:beat(name)
    local beat = self.beats[name]
    if beat == nil then
      beat = VRFW.key_repeat.new()
      self.beats[name] = beat
    end
    return beat
  end

  --- Advanced: True on a press of `name`; `repeats` adds the auto-repeat while it is held (VRFW.key_repeat timing).
  function Keys:pressed(name, repeats)
    return self:beat(name):beat(self:down(name) or nil, repeats == true) ~= nil
  end

  --- Advanced: Treats every key held now as already pressed (no press until it is let go).
  function Keys:reset()
    for name in pairs(MENU) do
      self:beat(name):hold(self:down(name) or nil)
    end
  end
end
