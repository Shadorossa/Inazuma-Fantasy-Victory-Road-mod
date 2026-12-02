-- The plate's side of VRFW.bank_pick (docs/framework/bank-pick.md): a bank opened by a pick over the team dock shows
-- its focused card on the dock's plate, then hands the plate back by sending the empty card with
-- VRFW.bank_pick.PLATE_RELEASE set. The game's own update of the empty card keeps the bank's last card on the plate's
-- pages, so the plate forgets that card here and shows the dock's focused member again. During a request's move step
-- (VRFW.bank_pick.PICKING set by the bank's side) the plate's move rows answer as a pick: the rows outside
-- VRFW.bank_pick.PICK_MASK are drawn greyed (VRFW.ui_plates.move_plate.dim) while the plate is on its rows, the cursor
-- keeps to the rows of the mask, a pointer on another row is refused, and a press reports its row to the bank
-- (VRFW.bank_pick.PICKED_ROW) instead of starting the game's move-order drag. Definitions only at load.
if VRFW.bank_pick ~= nil and VRFW.bank_pick.plate_side == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()
  --- Internal: true once the plate's side of the bank pick is hooked in this menu's script.
  VRFW.bank_pick.plate_side = true

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.bank_pick plate")
    logger(...)
  end

  local K = VRFW.bank_pick
  local SKILL_ROWS = VRFW.crc32("soccer11_09_formation_chara_skill")  -- the plate's move rows
  local SE_REFUSED = VRFW.crc32("sy0003")                -- the refused sound
  local ROW_COUNT, COLUMNS = 6, 2                        -- the move rows' grid: two columns, in row order
  -- last: the row the cursor stands on; setting: the cursor is being moved here; refused_row: the row a pointer was
  -- last refused on (its sound plays once); dimmed: the rows drawn greyed ([row] = true).
  local pick = {last = nil, setting = false, refused_row = nil, dimmed = {}}

  local function picking()
    return VRFW.param.has(K.PICKING)
  end

  local function selectable(row)
    local mask = VRFW.param.get(K.PICK_MASK)
    if type(mask) ~= "number" or type(row) ~= "number" or row < 0 or row >= ROW_COUNT then
      return false
    end
    return math.floor(mask / 2 ^ row) % 2 == 1
  end

  -- The nearest selectable row from `from` in the direction of the press that went to `to` (nil: none that way).
  local function row_towards(from, to)
    local from_col, from_line = from % COLUMNS, math.floor(from / COLUMNS)
    local to_col, to_line = to % COLUMNS, math.floor(to / COLUMNS)
    local lines = to_line - from_line
    local lengthwise, dir = lines ~= 0, 0
    if lengthwise then
      -- a jump of more than one line is the grid wrapping
      dir = math.abs(lines) > 1 and (lines > 0 and -1 or 1) or lines
    else
      dir = to_col > from_col and 1 or -1
    end
    local best, best_main, best_side = nil, 0, 0
    for row = 0, ROW_COUNT - 1 do
      local col, line = row % COLUMNS, math.floor(row / COLUMNS)
      local main = lengthwise and (line - from_line) * dir or (col - from_col) * dir
      local side = lengthwise and math.abs(col - from_col) or math.abs(line - from_line)
      if main > 0 and selectable(row) and (best == nil or main < best_main or (main == best_main and side < best_side)) then
        best, best_main, best_side = row, main, side
      end
    end
    return best
  end

  local function focus(row)
    pick.setting = true
    VRFW.host.menu_command(VRFW.commands.FOCUS_MOVE, SKILL_ROWS, row)
    pick.setting = false
    pick.last = row
  end

  -- The rows the mask refuses greyed while a pick is on the plate's rows (`on`), every greyed row drawn as the game draws it otherwise.
  local function dim_rows(on)
    for row = 0, ROW_COUNT - 1 do
      local dim = on and not selectable(row)
      if dim or pick.dimmed[row] then
        VRFW.ui_plates.move_plate.dim(SKILL_ROWS, row, dim)
        pick.dimmed[row] = dim or nil
      end
    end
  end

  -- The plate entered or left its move rows: during a pick the refused rows greyed and the cursor on the first row it may pick.
  local function start_cursor()
    local on = picking() and VRFW.host.menu_command(VRFW.commands.PLATE_IN_SKILL_DETAIL) == true
    dim_rows(on)
    if not on then
      return
    end
    pick.refused_row = nil
    for row = 0, ROW_COUNT - 1 do
      if selectable(row) then
        focus(row)
        VRFW.host.menu_command(VRFW.commands.FOCUS_SET, SKILL_ROWS, row, true)
        return
      end
    end
    pick.last = nil
  end

  -- A cursor move during a pick: on to the nearest row it may pick that way, or back where it was.
  local function change_focus(nxt, layer, ...)
    if layer ~= SKILL_ROWS or not picking() then
      return nxt(layer, ...)
    end
    if pick.setting then
      return
    end
    local row = VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, SKILL_ROWS)
    if selectable(row) then
      pick.last, pick.refused_row = row, nil
      return nxt(layer, ...)
    end
    local from = pick.last
    if VRFW.host.menu_command(VRFW.commands.POINTER_MOVED) == true then
      if pick.refused_row ~= row then
        pick.refused_row = row
        VRFW.host.command(VRFW.commands.SND_PLAY_SE, SE_REFUSED)
      end
      if from ~= nil then
        focus(from)
      end
      return
    end
    local target = (from ~= nil and type(row) == "number") and row_towards(from, row) or nil
    if target == nil then
      if from ~= nil then
        focus(from)
      end
      return
    end
    focus(target)
    return nxt(layer, ...)
  end

  -- A press on a move row during a pick reports the row to the bank (the bank's side judges it).
  local function decide(nxt, layer, index, ...)
    if layer ~= SKILL_ROWS or not picking() then
      return nxt(layer, index, ...)
    end
    -- a row the game's drag holds goes back to its place at once (no animation wait)
    TerminateCharaSkillSort(true)
    VRFW.param.clear(K.PICKED_ROW)
    if type(index) == "number" and index >= 0 then
      VRFW.param.set(K.PICKED_ROW, index + 1)
    end
    log("row picked", tostring(index))
    return 1
  end

  VRFW.host.on(STEM, "UpdateShowSkillDetailInfo", {id = "VRFW.bank_pick.rows_cursor", phase = "after", fn = function()
    start_cursor()
  end})

  VRFW.host.on(STEM, "OnChangeFocus", {id = "VRFW.bank_pick.rows_focus", phase = "around", fn = change_focus})

  for _, point in ipairs({"OnEnter", "OnDecideFocus"}) do
    VRFW.host.on(STEM, point, {id = "VRFW.bank_pick.rows_pick", phase = "around", fn = decide})
  end

  VRFW.host.on(STEM, "UpdateCharaStHdlPersonalPlateFromCharaBank", {id = "VRFW.bank_pick.plate_release", phase = "around",
    fn = function(nxt, card, ...)
      if card ~= 0 or not VRFW.param.has(VRFW.bank_pick.PLATE_RELEASE) then
        return nxt(card, ...)
      end
      VRFW.param.clear(VRFW.bank_pick.PLATE_RELEASE)
      dim_rows(false)
      -- a move row the plate's drag still holds goes back to its place at once (LUA_SOCCER_FORMATION_MENU_INC)
      TerminateCharaSkillSort(true)
      SetCharaStHdl(0, true)
      UpdatePersonalPlatePage()
      log("released: the owner's member shown again")
    end})
end
