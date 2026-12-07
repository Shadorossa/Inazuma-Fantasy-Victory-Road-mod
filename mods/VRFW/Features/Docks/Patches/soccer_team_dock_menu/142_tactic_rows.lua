-- lua_patch.scope: used
-- Team dock tactic rows past the retail three (docs/framework/limits.md «Team dock tactic rows»): when a mod raises
-- `[limits] dock_tactic_rows` (CMND_VRFW_DOCK_TACTIC_ROWS), the «TÁCTICAS» panel opens those plate instances too. The
-- retail layout already places them (team00_10_tactics_base joint _atc_tactics04 for instance 3). A row the command
-- counts as editable (the fourth tactic slot is on, docs/framework/fourth-tactic.md) is a normal tactic row: its focus
-- instance opens, the focus walks it (the retail focus setup gives the focus layer 3 instances, raised to the editable
-- rows after it), the retail picker writes its slot, the retail plate draw shows its tactic. Its plate and focus place
-- (joint _atc_tactics04) is the rows' own size and column (Features/Docks/Menus/tactic_rows.toml). Any other row is
-- drawn locked: greyed, «Coming soon», no icon, no focus instance, nothing writes it.
if VRFW.host ~= nil and VRFW.host.script() ~= nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.dock_tactic_rows"
  local K = {
    ROWS = VRFW.commands.VRFW_DOCK_TACTIC_ROWS,             -- () -> rows shown, rows that can be edited, retail rows
    OPEN = VRFW.commands.OPEN_LAYER,                        -- (layer, instance)
    FOCUS_COUNT = VRFW.commands.FOCUS_COUNT,                -- (layer, count): the instances the focus walks (pad, pointer)
    MESH_VISIBLE = VRFW.commands.SET_MESH_VISIBLE,          -- (layer, mesh, visible, instance)
    TEXT = VRFW.commands.SET_MENU_TEXT_STRING,              -- (layer, text node, string, instance)
    TEXT_GET = VRFW.commands.TEXT_GET,                      -- (text id) -> string
    PANEL = VRFW.crc32("team01_04_team_name_bar"),          -- its open opens the retail tactic plates
    PLATE = VRFW.crc32("soccer08_12_tactics_cmd"),          -- one tactic plate per instance (retail SetupTacticsLayer)
    FOCUS = VRFW.name_ids.team00_11_p1_tactics_focus,       -- one focus instance per editable tactic row
    GREY = VRFW.crc32("_cmd_base_t_grayout01"),             -- the plate's greyed cover
    ICON = VRFW.crc32("_icon_tactics_dmy01"),               -- the tactic icon
    NAME = VRFW.crc32("_text_cmd01"),                       -- the tactic name
    LOCKED_TEXT = VRFW.crc32("VRFW.DockTacticLocked"),      -- «Coming soon»
  }
  local rows, editable, retail = 0, 0, 0

  local logger = nil
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW dock tactic rows")
    logger(...)
  end

  -- The rows shown, the rows that can be edited and the retail rows, asked again at each open of the panel (the fourth
  -- tactic slot follows an option row).
  local function ask()
    local shown, can_edit, own = VRFW.host.command(K.ROWS)
    if type(shown) ~= "number" or type(can_edit) ~= "number" or type(own) ~= "number" then
      log("CMND_VRFW_DOCK_TACTIC_ROWS gave no answer: the dock keeps its retail tactic rows")
      shown, can_edit, own = 0, 0, 0
    end
    rows, editable, retail = shown, can_edit, own
  end

  local function locked(index)
    return index >= editable and index < rows
  end

  -- A locked plate over what the retail drew for its empty slot.
  local function draw_locked(layer, index)
    VRFW.host.menu_command(K.MESH_VISIBLE, layer, K.GREY, true, index)
    VRFW.host.menu_command(K.MESH_VISIBLE, layer, K.ICON, false, index)
    VRFW.host.menu_command(K.TEXT, layer, K.NAME, VRFW.host.command(K.TEXT_GET, K.LOCKED_TEXT) or "", index)
  end

  -- Opens an instance unless it is open. Not CMND_IS_EXIST_LAYER: that answers whether the layer is in the menu's
  -- layer table, true for every instance the menu setting declares, so the fourth plate was never opened.
  local function open_once(layer, index)
    if not VRFW.host.layers.open(layer, index) then
      VRFW.host.menu_command(K.OPEN, layer, index)
    end
  end

  VRFW.host.on(STEM, "OnOpenLayer", { id = ID, phase = "after", fn = function(_, layer)
    if layer ~= K.PANEL then
      return
    end
    ask()
    for index = retail, rows - 1 do
      open_once(K.PLATE, index)
      if index < editable then
        open_once(K.FOCUS, index)
      end
    end
    if editable > retail then
      VRFW.host.menu_command(K.FOCUS_COUNT, K.FOCUS, editable)
    end
  end })

  -- The retail setup of each focus instance limits the focus to the retail 3 (FOCUS_COUNT 3): the pad, the pointer's
  -- hover and its click never reached the fourth row. The editable rows are walked instead.
  VRFW.host.on(STEM, "OnSetupLayer", { id = ID, phase = "after", fn = function(_, layer)
    if layer == K.FOCUS and editable > retail then
      VRFW.host.menu_command(K.FOCUS_COUNT, layer, editable)
    end
  end })

  VRFW.host.on(STEM, "SetupTacticsLayer", { id = ID, phase = "after", fn = function(_, layer, index)
    if layer == K.PLATE and type(index) == "number" and locked(index) then
      draw_locked(layer, index)
    end
  end })

  -- The retail redraw of a team change draws plates 0..2 only: the rows past them are drawn the same way.
  VRFW.host.on(STEM, "UpdateFormationInfo", { id = ID, phase = "after", fn = function()
    local draw = rawget(_ENV, "SetupTacticsLayer")
    if type(draw) ~= "function" then
      return
    end
    for index = retail, rows - 1 do
      if VRFW.host.layers.open(K.PLATE, index) then
        draw(K.PLATE, index)
      end
    end
  end })
end
