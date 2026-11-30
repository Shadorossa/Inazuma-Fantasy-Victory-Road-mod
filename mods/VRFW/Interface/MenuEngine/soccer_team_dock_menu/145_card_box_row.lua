-- lua_patch.scope: used
-- The team menu's «Banco oculto» row (docs/framework/card-box.md §4): a full row of the dock list right after «Banco»,
-- with the box's count in a second copy of «Banco»'s count pill, greyed while the box is empty; Accept opens the box
-- screen (VRFW.card_box_menu).
-- It shows only on a slot the box works on, offline, and outside the foreign and team page modes of the team editor.
-- The row's place and the header icons are data: VRFW's options.toml [config.card_box] dock_row_after and
-- [config.card_box.menu] header_icon / dock_header_icon, read when the dock initialises.
if VRFW.team_dock ~= nil and VRFW.team_dock.half_rows ~= nil and VRFW.card_box_menu ~= nil
    and VRFW.host.script() ~= nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.card_box_row"
  local Box = VRFW.card_box_menu
  local TEXT = { ROW = "vrfw_card_box_row", HELP = "vrfw_card_box_row_help" }
  local DOCK = VRFW.crc32(STEM)
  local BASE_GUIDE = VRFW.crc32("mainmenu01_06_base_button_guide")   -- the top menu's button guide layer
  local LIST = VRFW.crc32("team01_02_list_item")                       -- the dock's list rows
  -- «Banco»'s count pill: the layer the retail dock fills with the club's card count (instance 0, on the «Banco» row);
  -- Interface/Menus/card_box_row_count.toml gives it a second instance, which is this row's pill.
  local PILL = VRFW.crc32("team14_05_chara_bank_count")
  local PILL_OWN_INSTANCE = 1
  local PILL_NUMBER_NODE = 4027423568      -- The node of the number primitive the retail dock writes the pill's count into.
  local PROBE_STEP = 100                   -- the local offset that tells how a layer's local position moves its screen position
  local GLOBAL_POSITION_LAG_FRAMES = 2     -- frames between setting a local position and reading the screen position it gives
  local OPAQUE = 1                         -- the model alpha of a pill shown as the retail one
  local declared = false
  local layout = nil

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card box row")
    logger(...)
  end

  -- Calls the dock script's own function `name` (its header, guide and resume helpers); nil when it has none.
  local function retail(name, ...)
    local fn = rawget(_ENV, name)
    if type(fn) == "function" then
      return true, fn(...)
    end
    log("the dock has no", name)
    return false
  end

  -- The foreign team and team page modes of the team editor show another team's rows only.
  local function editor_mode()
    local editor = VRFW.team_editor
    return type(editor) == "table" and type(editor.foreign) == "function" and editor.foreign() ~= nil
  end

  local function shown()
    return Box.active() and not VRFW.online_play() and not editor_mode()
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  local function screen_position(layer, instance)
    local x, y = menu(VRFW.commands.LAYER_GLOBAL_POSITION, layer, instance)
    if type(x) == "number" and type(y) == "number" then
      return x, y
    end
    return nil
  end

  -- The dock list instance (0-based) that shows the row of retail or mod kind `kind`; nil when the list has none.
  local function instance_of_kind(kind)
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local kinds = host ~= nil and host.L ~= nil and host.L.t or nil
    for index, row_kind in ipairs(type(kinds) == "table" and kinds or {}) do
      if row_kind == kind then
        return index - 1
      end
    end
    return nil
  end

  local logged = {}
  local function log_once(key, ...)
    if not logged[key] then
      logged[key] = true
      log(...)
    end
  end

  local function set_pill_local(x, y)
    menu(VRFW.commands.SET_LAYER_LOCAL_POS, PILL, x, y, 0, PILL_OWN_INSTANCE)
  end

  -- How the pill's local position maps to the screen, measured over frames: the engine computes a layer's screen
  -- position when it draws it, so a local position set now shows in LAYER_GLOBAL_POSITION only frames later (the modes
  -- hub reads it two frames apart, docs/framework/modes-hub.md). Measured once per dock opening; no sign or unit assumed.
  local calibration = nil

  local function reset_calibration()
    calibration = { stage = "origin", wait = 0 }
  end
  reset_calibration()

  -- One frame of the measure: true once origin (screen position at local 0, 0) and scale (screen px per local unit)
  -- are known; a failed measure keeps the pill hidden until the dock opens again.
  local function calibrated()
    local c = calibration
    if c.stage == "done" then
      return true
    end
    if c.stage == "failed" then
      return false
    end
    if c.wait > 0 then
      c.wait = c.wait - 1
      return false
    end
    if c.stage == "origin" then
      set_pill_local(0, 0)
      c.stage, c.wait = "read_origin", GLOBAL_POSITION_LAG_FRAMES
    elseif c.stage == "read_origin" then
      c.x0, c.y0 = screen_position(PILL, PILL_OWN_INSTANCE)
      if c.x0 == nil then
        c.stage = "failed"
        log_once("no_origin", "the count pill has no screen position (instance", PILL_OWN_INSTANCE, "): it stays hidden")
        return false
      end
      set_pill_local(PROBE_STEP, PROBE_STEP)
      c.stage, c.wait = "read_step", GLOBAL_POSITION_LAG_FRAMES
    elseif c.stage == "read_step" then
      local x1, y1 = screen_position(PILL, PILL_OWN_INSTANCE)
      if x1 == nil or x1 == c.x0 or y1 == c.y0 then
        c.stage = "failed"
        log_once("no_scale", "the count pill's screen position does not follow its local position (origin", c.x0, c.y0,
          "after a step", x1, y1, "): it stays hidden")
        return false
      end
      c.scale_x, c.scale_y = (x1 - c.x0) / PROBE_STEP, (y1 - c.y0) / PROBE_STEP
      c.stage = "done"
      return true
    end
    return false
  end

  -- Where the pill sits now, as the pill of «Banco» is placed on its row: the row's screen position plus the retail
  -- pill's offset from the «Banco» row.
  local function pill_target(row_instance)
    local bank_instance = instance_of_kind(tonumber(layout.dock_row_after))
    if bank_instance == nil then
      return nil
    end
    local bank_x, bank_y = screen_position(LIST, bank_instance)
    local row_x, row_y = screen_position(LIST, row_instance)
    local pill_x, pill_y = screen_position(PILL, 0)
    if bank_x == nil or row_x == nil or pill_x == nil then
      log_once("no_target", "no place for the count pill: «Banco» row", bank_x, bank_y, "row", row_x, row_y, "retail pill", pill_x, pill_y)
      return nil
    end
    local target_x, target_y = pill_x + row_x - bank_x, pill_y + row_y - bank_y
    log_once("target", "count pill: row", row_instance, "at", row_x, row_y, "«Banco» row", bank_instance, "at", bank_x, bank_y,
      "retail pill at", pill_x, pill_y, "-> target", target_x, target_y)
    return target_x, target_y
  end

  -- The list kind the dock gave the row when it wrote the rows; nil before the first list setup.
  local function declared_kind()
    local group = VRFW.team_dock.half_rows.by_id[ID]
    local cell = group ~= nil and group.cells[1] or nil
    return cell ~= nil and cell.kind or nil
  end

  -- Frames until the placed pill's screen position is read back once for the log.
  local check_in = nil

  -- Logs once where the placed pill is drawn, against its target.
  local function check_placement(target_x, target_y)
    if check_in == nil then
      check_in = GLOBAL_POSITION_LAG_FRAMES
    elseif check_in > 0 then
      check_in = check_in - 1
    elseif not logged.placed then
      local x, y = screen_position(PILL, PILL_OWN_INSTANCE)
      local off = x ~= nil and math.max(math.abs(x - target_x), math.abs(y - target_y)) or nil
      log_once("placed", "count pill placed at", x, y, "target", target_x, target_y, "off by", off, "px (origin",
        calibration.x0, calibration.y0, "scale", calibration.scale_x, calibration.scale_y, ")")
    end
  end

  -- Shows the pill on the row with the box's count, placed like «Banco»'s and moved with the row every frame (the list
  -- slides in when the dock opens); hidden while the row is not shown or the pill cannot be placed.
  local function update_pill()
    local row_instance = shown() and instance_of_kind(declared_kind()) or nil
    local placed, measuring = false, false
    if row_instance ~= nil then
      local number = menu(VRFW.commands.PRIM_INDEX, PILL, PILL_OWN_INSTANCE, PILL_NUMBER_NODE)
      if number ~= nil then
        menu(VRFW.commands.PRIM_VALUE, PILL, PILL_OWN_INSTANCE, number, Box.count())
      end
      measuring = not calibrated() and calibration.stage ~= "failed"
      if not measuring and calibration.stage == "done" then
        local x, y = pill_target(row_instance)
        if x ~= nil then
          local c = calibration
          set_pill_local((x - c.x0) / c.scale_x, (y - c.y0) / c.scale_y)
          check_placement(x, y)
          placed = true
        end
      end
    end
    -- while it is measured the pill is drawn (the engine places drawn layers) but transparent
    menu(VRFW.commands.SET_LAYER_VISIBLE, PILL, PILL_OWN_INSTANCE, placed or measuring)
    menu(VRFW.commands.SET_LAYER_MODEL_ALPHA, PILL, PILL_OWN_INSTANCE, 0, placed and OPAQUE or 0)
  end

  -- The header of the dock's top menu while the box is up: the row's name and the bank's icon, as for «Banco».
  local function header_up()
    retail("SwapHeaderText", VRFW.crc32(TEXT.ROW))
    retail("SwapHeaderMainIcon", VRFW.crc32(layout.header_icon))
  end

  -- The box screen in place of the dock, as the game opens «Banco»: the dock suspended (not drawn, no input), the top
  -- menu's button guide handed to the screen, the header turned into the box's; then the dock back as the game does.
  local function open_in_place()
    local parent = rawget(_ENV, "g_parentMenuId")
    VRFW.host.menu_command(VRFW.commands.MENU_SUSPEND, DOCK, 1)
    local params = nil
    if type(parent) == "number" then
      VRFW.host.menu_command(VRFW.commands.GUIDE_RESET, parent, BASE_GUIDE, 0)
      params = { { VRFW.menu_keys.GUIDE_OWNER, parent } }
    end
    local ok, why = pcall(Box.open, { params = params, up = header_up })
    if not ok then
      log("the box screen failed:", tostring(why))
    end
    if not retail("ResumeTeamDock") then
      VRFW.host.menu_command(VRFW.commands.MENU_RESUME, DOCK, 1)
    end
    coroutine.yield()
    retail("SetupButtonGuideText")
    retail("SwapHeaderTextBack")
    retail("SwapHeaderMainIcon", VRFW.crc32(layout.dock_header_icon))
  end

  local function decide()
    if Box.count() == 0 then
      VRFW.menu_input.while_off(DOCK, Box.open)
      return
    end
    VRFW.menu_input.while_off(DOCK, open_in_place)
  end

  -- The row is declared once its place is read (the first dock initialisation of this VM).
  local function declare()
    if declared then
      return
    end
    layout = Box.layout()
    local after = layout ~= nil and tonumber(layout.dock_row_after) or nil
    if after == nil or type(layout.header_icon) ~= "string" or type(layout.dock_header_icon) ~= "string" then
      log("[config.card_box] dock_row_after or [config.card_box.menu] header_icon / dock_header_icon is missing: no «Banco oculto» row")
      return
    end
    declared = true
    VRFW.team_dock.half_rows.add({
      id = ID,
      place = { after = after },
      cells = { { value = "card_box", name = VRFW.crc32(TEXT.ROW), help = VRFW.crc32(TEXT.HELP) } },
      when = shown,
      greyed = function() return Box.count() == 0 end,
      decide = decide,
    })
  end

  -- frame-calls: loop left: the count pill writes its number, visibility and alpha and measures its row every Step while declared
  VRFW.host.on(STEM, "Step", { id = ID, phase = "after", fn = function()
    if declared then
      local ok, why = pcall(update_pill)
      if not ok then
        log("the count pill failed:", tostring(why))
      end
    end
  end })

  VRFW.host.on(STEM, "OnInit", { id = ID, phase = "before", fn = function()
    -- a new dock opening has new layer instances: the pill is measured again
    reset_calibration()
    check_in = nil
    local ok, why = pcall(declare)
    if not ok then
      log("the row could not be declared:", tostring(why))
    end
  end })
end
