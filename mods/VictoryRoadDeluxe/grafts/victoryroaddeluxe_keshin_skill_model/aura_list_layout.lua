-- ability_list_menu (both scripts: the screen and the skill board's picker): the narrow list of «Habilidades» (owner
-- 2026-12-04 layout «A», 2026-12-05 «estrecha en todas»). On every tab the tab bar, the list and its rows are drawn at
-- [layout] scale around [layout] anchor and [layout] lift px higher (their root joints scaled and moved), so the
-- middle of the screen is free for the aura's 3D model (keshin_skill_model.lua), and the 18 rows of the list's layout
-- (Keshin/Menus/ability_list_rows.toml) reach down to the button guide. The tab strip's plate, filter icon and tab
-- icons are drawn [layout.strip] scale times bigger, the icons' locators closer together (owner 2026-12-06); the
-- header keeps its size.
-- Event-driven: the screen's first focus change or card fill draws it, once per opening (OnInit forgets it). No
-- engine call while the chunk loads.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.aura_list_layout = VictoryRoadDeluxe.aura_list_layout or {}
do
  local A = VictoryRoadDeluxe.aura_list_layout
  local G = @LAYOUT@
  -- The layers of the left block and the root joint of each: a layer placed by the screen (one instance) moves with
  -- the block; a layer whose instances the list or the tab bar places at its locators (rows, tab plates, the cursor,
  -- the empty-list mark) keeps its place and only takes the scale. The move rows take it through
  -- VRFW.move_badges.set_list_row_scale (their root joint; their badge slots' attach carries it), so the badges ride
  -- their rows at the row's size and place.
  local PARTS = {
    { layer = @crc:cmn06_01_list_tab_attach@, node = @crc:cmn06_01_output@, moves = true },
    { layer = @crc:team05_03_ability_list@, node = @crc:team05_03_output@, moves = true },
    { layer = @crc:cmn06_20_list_tab_item@, node = @crc:cmn06_20_output@, strip = true },
    { layer = @crc:team08_02_ability_list_item@, node = @crc:team08_02_output@, rows = true },
    { layer = @crc:cmn05_01_cursor@, node = @crc:cmn05_01_output@ },
    { layer = @crc:cmn01_40_list_base_empty@, node = @crc:cmn01_40_output@ },
  }
  local AXIS = { X = 0, Y = 1 }
  local STRIP = G.strip
  local TAB_BAR = @crc:cmn06_01_list_tab_attach@
  local LOG_LINES = 10
  local logs, logger = 0, nil

  local function log(...)
    if logs >= LOG_LINES then
      return
    end
    logs = logs + 1
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe aura_list_layout")
    logger(...)
  end

  --- True once the narrow layout is drawn on this opening of the screen.
  A.on = false

  --- The right edge (screen px of a 1920 x 1080 menu) of the narrow left block.
  function A.right_edge()
    return G.anchor[1] + G.scale * (G.right - G.anchor[1])
  end

  -- Draws the tab strip of tab bar instance `i` ([layout.strip], px of `_pos_offset01`, y up): the plate and the filter
  -- icon `k` times their size, the plate's right end at the block's right edge and its middle line kept, the filter
  -- icon as far from that end `k` times; each locator `pitch` px from the next, centred on `centre`.
  local function draw_strip(i)
    local size, position = VRFW.commands.NODE_SIZE, VRFW.commands.NODE_POSITION
    local k, right = STRIP.scale, G.right - STRIP.origin
    local function box(part, x)
      local b = part.box
      local node = VRFW.crc32(part.node)
      VRFW.host.menu_command(size, TAB_BAR, i, node, k * b[3], k * b[4])
      VRFW.host.menu_command(position, TAB_BAR, i, node, AXIS.X, x)
      VRFW.host.menu_command(position, TAB_BAR, i, node, AXIS.Y, k * b[2])
    end
    box(STRIP.plate, right - k * STRIP.plate.box[3])
    box(STRIP.sort, right - k * (right - STRIP.sort.box[1]))
    for _, set in ipairs({ { STRIP.odd_root, STRIP.odd }, { STRIP.even_root, STRIP.even } }) do
      VRFW.host.menu_command(position, TAB_BAR, i, VRFW.crc32(set[1]), AXIS.X, STRIP.centre - STRIP.origin)
      for j, name in ipairs(set[2]) do
        VRFW.host.menu_command(position, TAB_BAR, i, VRFW.crc32(name), AXIS.X, (j - (#set[2] + 1) / 2) * STRIP.pitch)
      end
    end
  end

  -- Draws the block at scale `s`: every part's root joint scaled, the screen-placed parts moved so G.anchor stays
  -- G.lift px higher; the tab icons and the strip [layout.strip] scale times bigger. Only the instances past those
  -- drawn on this opening (A.drawn: layer -> count), so an instance a part creates later (a tab's cursor) is drawn too.
  local function draw(s)
    local size, position = VRFW.commands.NODE_SIZE, VRFW.commands.NODE_POSITION
    local count = VRFW.commands.GET_CREATE_LAYER_NUM
    -- layout pixels, y up from the screen's top left: the anchor stays where it is at scale 1, lifted
    local x, y = G.anchor[1] * (1 - s), -G.anchor[2] * (1 - s) + G.lift
    for _, part in ipairs(PARTS) do
      local n = VRFW.host.menu_command(count, part.layer)
      n = type(n) == "number" and n or 0
      local from = A.drawn[part.layer] or 0
      local scale = part.strip and s * STRIP.scale or s
      for i = from, n - 1 do
        if part.rows and VRFW.move_badges ~= nil then
          VRFW.move_badges.set_list_row_scale(part.layer, i, part.node, scale)
        else
          VRFW.host.menu_command(size, part.layer, i, part.node, scale, scale)
        end
        if part.layer == TAB_BAR then
          draw_strip(i)
        end
        if part.moves then
          VRFW.host.menu_command(position, part.layer, i, part.node, AXIS.X, x + A.away)
          VRFW.host.menu_command(position, part.layer, i, part.node, AXIS.Y, y)
        end
      end
      if n > from then
        A.drawn[part.layer] = n
        if A.on then
          -- TEMP (owner's next log, 2026-12-06: the green cursor triangle on the Awakening tab's model)
          log("late instances", string.format("%08X", VRFW.ids.unsigned(part.layer)), from, "->", n)
        end
      end
    end
  end

  --- Layer -> instances drawn narrow on this opening.
  A.drawn = {}

  --- Px the screen-placed parts (tab bar, list; the rows, tabs and cursor at their locators follow) are moved right
  --- of their place: the model viewer (model_viewer.lua) moves them off the screen while it shows.
  A.away = 0

  --- Moves the block `dx` px right of its place (0 = back), every instance drawn so far.
  function A.set_away(dx)
    A.away = dx
    local s = G.scale
    for _, part in ipairs(PARTS) do
      if part.moves then
        for i = 0, (A.drawn[part.layer] or 0) - 1 do
          VRFW.host.menu_command(VRFW.commands.NODE_POSITION, part.layer, i, part.node, AXIS.X, G.anchor[1] * (1 - s) + dx)
        end
      end
    end
  end

  --- Draws the narrow layout once per opening of the screen, then the instances a part creates later.
  function A.sync()
    draw(G.scale)
    if not A.on then
      A.on = true
      log("narrow at", G.scale)
    end
  end

  local function sync(why)
    local ok, err = pcall(A.sync)
    if not ok then
      log(why, "failed:", tostring(err))
    end
  end

  -- a new opening builds its layers again at the retail size
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      A.on, A.drawn, A.away = false, {}, 0
      return game_init(...)
    end
  end)

  VRFW.host.wrap("OnChangeFocus", function(game_focus)
    return function(...)
      local r = table.pack(game_focus(...))
      sync("focus")
      return table.unpack(r, 1, r.n)
    end
  end)

  VRFW.host.wrap("UpdateSkillDetailWindow", function(game_detail)
    return function(...)
      sync("card fill")
      return game_detail(...)
    end
  end)
end
