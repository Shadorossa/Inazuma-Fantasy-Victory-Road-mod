-- lua_patch.scope: lazy
-- VRFW.honeycomb (docs/framework/honeycomb.md): the hexagon cells of a list screen (VRFW.list_screen) that offers things to
-- pick: the odd columns half a step lower, rows that scroll with the focus, the look of each cell (in use, not owned, a
-- free place), the frame and the game's cursor on the focused one, the pointer's boxes and a scroll bar. The screen draws
-- what a cell holds. It draws only inside a drawing of its screen, never per frame.
if VRFW.honeycomb == nil then
  local ATLAS = "#/menu/220_img/vrfw_honeycomb/vrfw_honeycomb.g4tx"
  -- The game's own marks: its cursor, and the tick of its kit and crest grids.
  local CURSOR_ATLAS, CURSOR = "#/menu/20_cmn/cmn05/cmn05_01/cmn05_01.g4tx", "cur01"
  local TICK_ATLAS, TICK = "#/menu/107_vs/vs01/vs01_43/vs01_43.g4tx", "icon_story_check01"
  local CELL = {own = "cell", worn = "cell_worn", missing = "cell_missing"}

  -- The UI palette roles of the scroll bar.
  local TRACK, THUMB = "mods_button", "mods_cover_count"
  -- What a honeycomb reads of its screen's layout. `cells` = the first cell's centre and the steps to the next column and
  -- row; `cell`, `focus` = the size of a cell and of the focused one's frame; `tick`, `cursor` = a step from the cell's
  -- centre and a size.
  local NUMBERS = {"columns", "rows", "priority_cell", "priority_icon", "priority_mark", "priority_cursor"}
  local BOXES = {"cells", "cell", "focus", "tick", "cursor"}

  local function Joined(own, more)
    local out = {}
    for _, names in ipairs({own, more}) do
      for _, name in ipairs(names) do
        out[#out + 1] = name
      end
    end
    return out
  end

  --- Advanced: Namespace of the honeycomb: names(own), new(base, layout).
  VRFW.honeycomb = {}

  --- Advanced: The names of a screen's own layout `own` ({numbers, boxes, sounds}) with the ones a honeycomb reads, for
  --- VRFW.list_screen.layout. A screen names the optional boxes itself: `lock` (a step and a size) puts a padlock on the
  --- cells not owned, `scroll` (a left top corner and a size) is the scroll bar.
  function VRFW.honeycomb.names(own)
    return {numbers = Joined(own.numbers, NUMBERS), boxes = Joined(own.boxes, BOXES), sounds = own.sounds}
  end

  --- Advanced: A honeycomb on list screen base `base` with the screen's `layout`, read with VRFW.honeycomb.names.
  function VRFW.honeycomb.new(base, layout)
    local L = layout
    local grid = VRFW.grid.new({cols = L.columns, rows = L.rows, first = {L.cells.x, L.cells.y}, pitch = {L.cells.w, L.cells.h}})
    local top = 0          -- the first row shown
    local H = {}

    --- The cells on screen.
    function H.per_page()
      return grid:per_page()
    end

    --- The item reached from item `focus` (0-based) of `count` with `direction` (left, right, up, down).
    function H.move(focus, direction, count)
      return grid:move(focus, direction, count)
    end

    --- Draws sprite `name` of the honeycomb's pictures (`none`, `lock`, ...) centred on (x, y), w x h.
    function H.sprite(name, x, y, w, h, priority)
      base.sprite(ATLAS, "vrfw_honeycomb_" .. name, x, y, w, h, priority)
    end

    -- The scroll bar, when there are more rows than the ones shown.
    local function Bar(rows)
      local bar = L.scroll
      if bar == nil or rows <= L.rows then
        return
      end
      base.box(TRACK, bar.x, bar.y, bar.w, bar.h, L.priority_cell)
      base.box(THUMB, bar.x, bar.y + bar.h * top / rows, bar.w, bar.h * L.rows / rows, L.priority_icon)
    end

    -- Cell `slot` (0-based, row by row) with item `i`.
    local function Cell(slot, i, o)
      local x, y = grid:centre(slot)
      y = y + (slot % L.columns % 2) * L.cells.h / 2
      if i >= o.count then
        if o.empty then
          H.sprite("cell_empty", x, y, L.cell.x, L.cell.y, L.priority_cell)
        end
        o.picture(slot, nil, x, y)
        return
      end
      local state = o.state(i)
      H.sprite(CELL[state], x, y, L.cell.x, L.cell.y, L.priority_cell)
      o.picture(slot, i, x, y)
      if state == "worn" then
        base.sprite(TICK_ATLAS, TICK, x + L.tick.x, y + L.tick.y, L.tick.w, L.tick.h, L.priority_mark)
      elseif state == "missing" and L.lock ~= nil then
        H.sprite("lock", x + L.lock.x, y + L.lock.y, L.lock.w, L.lock.h, L.priority_mark)
      end
      if i == o.focus then
        H.sprite("focus", x, y, L.focus.x, L.focus.y, L.priority_mark)
        base.sprite(CURSOR_ATLAS, CURSOR, x + L.cursor.x, y + L.cursor.y, L.cursor.w, L.cursor.h, L.priority_cursor)
      end
      -- the box between the slanted sides, so two neighbours never answer the same point
      base.zone("honeycomb" .. i, x - L.cells.w / 2, y - L.cell.y / 2, L.cells.w, L.cell.y, function() o.hover(i) end,
        function() o.click(i) end)
    end

    --- Draws the rows round item `focus` (0-based) of the `count` items: {count, focus, state(i) = "own" / "worn" /
    --- "missing", picture(slot, i, x, y) draws what cell `slot` holds (i = nil: nothing), hover(i), click(i), empty = true
    --- draws the free places too}.
    function H.draw(o)
      local row, rows = math.floor(o.focus / L.columns), math.ceil(o.count / L.columns)
      top = math.max(0, row - L.rows + 1, math.min(top, row, rows - L.rows))
      for slot = 0, grid:per_page() - 1 do
        Cell(slot, top * L.columns + slot, o)
      end
      Bar(rows)
    end

    return H
  end
end
