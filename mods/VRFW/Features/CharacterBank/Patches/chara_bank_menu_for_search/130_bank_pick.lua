-- The bank's side of VRFW.bank_pick (docs/framework/bank-pick.md): while a request is open, the cards it does not allow
-- are greyed, a press on one plays the refused sound and shows its sentence (the card's own, else the request's), and
-- the picked card ends the request. The bank's player page (personal_plate_menu) opens by itself on the first focused
-- card and follows the cursor; a plate a parent menu (the team dock) owned is shown again, never opened a second time,
-- and handed back as the bank found it. Once the card list has opened, the request's cover (the list the pick started
-- from) is closed here and then the plate opens, so the bank is the only menu on screen; the request's number goes to
-- VRFW.bank_pick.SHOWN. A request with a move step (spec.moves)
-- turns the plate to the pressed card's move rows (the plate's side greys the rows it refuses and keeps the cursor on
-- the rows it allows; a press on a refused row shows the request's sentence for its refusal code) and, with a
-- confirmation, asks its question over the base's card before it ends with the card and the move (CharacterReforged's
-- partner bank, ported). With a set step (spec.sets) the set card pressed on the filtered bank grid
-- (VRFW.bank_set_grid) is worn while his move rows show. Definitions only at load.
if VRFW.bank_pick ~= nil and VRFW.bank_pick.bank_side == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "VRFW.bank_pick"
  local LIST = VRFW.crc32("team14_01_chara_bank_list")   -- the bank's card list layer
  local SOUND = VRFW.commands.SND_PLAY_SE                 -- (sound): a system sound
  local SE_REFUSED = VRFW.crc32("sy0003")                 -- the refused sound
  local CARD = VRFW.crc32("team00_01_chara_card_for_list")  -- the list's card layer (its focus moves the plate)
  local PLATE = VRFW.crc32("personal_plate_menu")         -- the player page menu
  local PLATE_LIST_MODE = 1135875531                      -- menu (on): the plate shows the card the bank sends (false = its owner's)
  local SKILL_ROWS = VRFW.crc32("soccer11_09_formation_chara_skill")  -- the plate's move rows
  local SE = {DECIDE = VRFW.crc32("sy0000"), OPEN = VRFW.crc32("sy0005"), BACK = VRFW.crc32("sy0006")}
  local INPUT_DEVICES = {VRFW.name_ids.MENU_CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS}
  local CHARA_FIELD = 1         -- CHARA_STATUS field: the card's character
  local ROW_COUNT = 6           -- the plate's move rows
  local STEP = {
    ENTER_AFTER = 8,            -- frames of the move step before the bank's own decide press counts as a row pick
    LEAVE_AFTER = 3,            -- frames of the move step before the plate leaving its move rows counts as Back
    REPEAT_FRAMES = 2,          -- frames a second report of the same press is ignored
    LEAVE_WAIT = 30,            -- frames the plate may take to leave its move rows
    QUIET_FRAMES = 10,          -- frames the bank's presses stay held back after a window closed
  }
  -- request: the open request; co: the move step or a refusal notice (co_card: the card the move step starts with);
  -- opened: this bank was opened by a request; keep_plate: the plate existed before the bank (a parent owns it);
  -- plate_done: the bank opened the plate once; released: the plate is back; quiet: frames the bank's presses are
  -- still held back after a window; cover: the request's cover menu still on screen (0 = none); listed: the card list
  -- has opened.
  local side = {request = nil, co = nil, co_card = nil, opened = false, keep_plate = false, plate_done = false,
    released = false, quiet = 0, cover = 0, listed = false}
  VRFW.bank_pick.bank_side = side

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.bank_pick bank")
    logger(...)
  end

  -- The footer while the request's question is up: only Accept / Back (owner 2026-12-06: the bank's «Mover» /
  -- «Desactivar IA» stayed under the miximax question); the bank's own guide (retail UpdateButtonGuide) comes back
  -- once it has closed. The footer goes where the bank sets its guide: the menu of the last guide it sent on the
  -- footer layer, read from that send (a hook on the guide command, called only when a guide is set).
  local FOOTER = VRFW.footer_prompts.GUIDE
  local QUESTION_FOOTER = {
    {text = VRFW.menu_keys.TEXT_ACCEPT, icon = VRFW.menu_keys.GLYPH_ENTER, command = VRFW.name_ids.CMD_ENTER, offset = 0},
    {text = VRFW.menu_keys.TEXT_BACK, icon = VRFW.menu_keys.GLYPH_BACK, command = VRFW.name_ids.CMD_CANCEL},
  }
  VRFW.host.hook_command(VRFW.footer_prompts.GUIDE_TEXTS, function(nxt, cmd, menu, layer, ...)
    if layer == FOOTER then
      side.footer_menu = menu
    end
    return nxt(cmd, menu, layer, ...)
  end, ID .. ".footer", {menu = true})

  -- The question's footer on (Accept / Back) or the bank's own guide back.
  local function question_footer(on)
    if side.footer_menu == nil then
      return
    end
    if on then
      VRFW.footer_prompts.set(nil, side.footer_menu, QUESTION_FOOTER, {guide = FOOTER, declared = false})
    elseif type(UpdateButtonGuide) == "function" then
      local ok, err = pcall(UpdateButtonGuide)
      if not ok then
        log("bank guide not redrawn", tostring(err))
      end
    end
  end

  -- The first focused card opens the plate (the game opens it only on its button), so the page beside the list always
  -- shows the focused card; the game's focus change then keeps it on the cursor. The retail open runs whole, a
  -- parent's plate too: its resume alone shows nothing, the open as a menu is what shows the plate's layers again.
  local function open_plate(layer)
    local L = VRFW.host.locals(STEM)  -- flag: the plate is open; flag2: the plate is not the bank's to close
    if not side.opened or not side.listed or side.plate_done or layer ~= CARD or L == nil or L.flag ~= false then
      return
    end
    if GetSelectedCharaStHdl() == 0 or not CanUsePersonalPlate() then
      return
    end
    side.plate_done = true
    OpenPersonalPlate()
    UpdateButtonGuide()
    log("plate opened", VRFW.ids.hex_text(GetSelectedCharaStHdl()))
  end

  -- Hands a parent's plate back as the bank found it: suspended, out of the list mode, showing its owner's member
  -- (the plate's side answers the empty card sent with VRFW.bank_pick.PLATE_RELEASE set).
  local function release_plate(L)
    side.released = true
    VRFW.param.replace(VRFW.bank_pick.PLATE_RELEASE, 1)
    UpdatePersonalPlate(0)
    VRFW.host.menu_command(PLATE_LIST_MODE, false)
    local was_open = L.flag == true
    if was_open then
      VRFW.host.menu_command(VRFW.commands.MENU_HIDE_SUSPEND, PLATE)
      L.flag = false
    end
    log("plate released", was_open and "suspended" or "closed already")
  end

  -- The bank's close (CloseMenu, FinalizeCharaBankForSearch): the game's close deletes the plate unless flag2 is on, so a
  -- parent's plate is released and flag2 held on while the game's close runs.
  local function close_keeping_plate(nxt, ...)
    local L = VRFW.host.locals(STEM)
    if not (side.opened and side.keep_plate) or L == nil or L.flag2 == nil then
      return nxt(...)
    end
    if not side.released then
      release_plate(L)
    end
    local before = L.flag2
    L.flag2 = true
    local r = table.pack(nxt(...))
    L.flag2 = before
    return table.unpack(r, 1, r.n)
  end

  -- One log line with the state of the card list's own layer (the dark panel behind the cards, its scroll bar and the
  -- player count are its art; the cards are layers of their own): the panel was missing in some pickers (owner
  -- 2026-12-14) and no earlier log tells why. `when`: the moment of the pick.
  local PANEL_MESH = VRFW.crc32("_bank_list_base01")
  local OTHER_BANK = VRFW.crc32("chara_bank_menu")
  local function log_panel(when)
    local C = VRFW.commands
    local function ask(id, ...)
      local answer = VRFW.host.menu_command(id, ...)
      return tostring(answer)
    end
    log("list panel", when, "layer visible", ask(C.IS_LAYER_VISIBLE, LIST, 0), "open", ask(C.IS_OPEN_LAYER, LIST, 0),
      "loading", ask(C.IS_LOADING_LAYER, LIST, 0), "draw priority", ask(C.GET_DRAW_PRIORITY, LIST, 0),
      "mesh visible", ask(C.IS_MESH_VISIBLE, LIST, PANEL_MESH, 0), "mesh x", ask(C.GET_MESH_GLOBAL_POSITION, LIST, 0, PANEL_MESH),
      "dock bank up", ask(C.IS_EXIST_MENU_OBJECT, OTHER_BANK))
  end

  -- Closes the request's cover: the bank is the only menu the pick shows.
  local function close_cover(why)
    if side.cover == 0 then
      return
    end
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, side.cover)
    log("cover closed", VRFW.ids.hex_text(side.cover), why)
    side.cover = 0
    VRFW.param.clear(VRFW.bank_pick.COVER)
  end


  local function refused(card)
    return side.request ~= nil and not VRFW.bank_pick.allows(card)
  end

  -- The refusal sentence of greyed card `card` (its own, else the request's).
  local function refusal_of(card)
    local text = VRFW.bank_pick.refusal(card)
    if text == "" and side.request ~= nil then
      text = side.request.refusal
    end
    return text
  end

  -- The set step (spec.sets, docs/plans/bank-sets.md §5): the set card pressed on the filtered bank grid
  -- (VRFW.bank_set_grid), worn while his move rows show. worn: the card wearing a set (nil = none).
  local sets = {worn = nil}

  -- Ends the set the pressed card wears (he wears what he wore before).
  function sets.release()
    if sets.worn ~= nil then
      VRFW.team_loadout.set_wear(sets.worn, nil)
      sets.worn = nil
    end
  end

  -- The set card pressed for card `card`, worn: its build (0 = his own build); nil when it cannot be his set (a miximax
  -- / change build, a set he cannot wear: the refused sound).
  function sets.wear(card)
    local grid = VRFW.bank_set_grid
    local chosen = grid ~= nil and grid.chosen_card() or nil
    if chosen == nil or chosen.handle ~= card or chosen.set == nil then
      return 0
    end
    if chosen.set.locked then
      log("set step", VRFW.ids.hex_text(card), "refused: a locked build")
      VRFW.host.command(SOUND, SE_REFUSED)
      return nil
    end
    local ok, why = VRFW.team_loadout.set_wear(card, chosen.set.slot)
    if not ok then
      log("set step", VRFW.ids.hex_text(card), "refused:", tostring(why))
      VRFW.host.command(SOUND, SE_REFUSED)
      return nil
    end
    sets.worn = card
    log("set step", VRFW.ids.hex_text(card), "wears set", chosen.set.slot)
    return chosen.set.slot
  end

  -- The move step (spec.moves), CharacterReforged's partner bank: the pressed card's page on its move rows.
  local step = {}

  -- Runs window call `fn`; the bank's presses stay held back a few frames after it closed.
  function step.window(fn, ...)
    local r = table.pack(fn(...))
    side.quiet = STEP.QUIET_FRAMES
    return table.unpack(r, 1, r.n)
  end

  function step.pressed(command)
    for _, device in ipairs(INPUT_DEVICES) do
      if VRFW.host.command(VRFW.commands.CHECK_INPUT_CMD, device, command) == true then
        return true
      end
    end
    return false
  end

  function step.in_rows()
    return VRFW.host.menu_command(VRFW.commands.PLATE_IN_SKILL_DETAIL) == true
  end

  -- The plate's cursor on its move rows (skill detail mode) or off them; the bank's L.flag7 routes its input to the plate.
  function step.rows_mode(on)
    if on then
      VRFW.host.menu_command(VRFW.commands.CHANGE_PERSONAL_PLATE_SHOW_SKILL_DETAIL_INFO, true, VRFW.bank_pick.BANK)
    elseif step.in_rows() then
      VRFW.host.menu_command(VRFW.commands.CHANGE_PERSONAL_PLATE_SHOW_SKILL_DETAIL_INFO, false, VRFW.bank_pick.BANK)
    end
    local L = VRFW.host.locals(STEM)
    if L ~= nil then
      L.flag7 = on
    end
  end

  -- The plate's move rows answer as a pick (mask: the rows it may pick) or as the game's move-order drag (nil).
  function step.pick_rows(mask)
    VRFW.param.clear(VRFW.bank_pick.PICKED_ROW)
    if mask ~= nil then
      VRFW.param.replace(VRFW.bank_pick.PICK_MASK, mask)
      VRFW.param.replace(VRFW.bank_pick.PICKING, 1)
    else
      VRFW.param.clear(VRFW.bank_pick.PICK_MASK)
      VRFW.param.clear(VRFW.bank_pick.PICKING)
    end
  end

  -- Card `card` on the plate, on its first page (the one with the move rows).
  function step.show_plate(card)
    local L = VRFW.host.locals(STEM)
    if L ~= nil and L.flag ~= true then
      OpenPersonalPlate()
      side.plate_done = true
    end
    if L ~= nil and type(L.n8) == "number" and L.n8 ~= 0 then
      L.n8 = 0
      local pages = L.t3
      VRFW.host.menu_command(VRFW.commands.SET_PERSONAL_PLATE_PAGE_FROM_CHARA_BANK, 0,
        type(pages) == "table" and pages[1] or 0, false)
    end
    UpdatePersonalPlate(card)
  end

  -- The rows of card `card` the request's moves command answers: {move, allowed, refusal code} per row, and the allowed
  -- rows' mask.
  function step.rows(card)
    local answer = table.pack(VRFW.host.command(VRFW.param.get(VRFW.bank_pick.MOVES), side.request.base, card))
    local rows, mask, bit = {}, 0, 1
    for r = 1, math.min(ROW_COUNT, tonumber(answer[1]) or 0) do
      local move = VRFW.ids.unsigned(tonumber(answer[2 * r]) or 0)
      local refusal = tonumber(answer[2 * r + 1]) or 0
      rows[r] = {move = move, allowed = move ~= 0 and refusal == 0, refusal = refusal}
      if rows[r].allowed then
        mask = mask + bit
      end
      bit = bit * 2
    end
    return rows, mask
  end

  -- The sentence of a move row refused with code `refusal` (the request's spec.moves.reasons), "" when it has none.
  function step.reason_text(refusal)
    local id = refusal ~= 0 and VRFW.param.get(VRFW.bank_pick.reason_key(refusal)) or nil
    local text = type(id) == "number" and VRFW.host.command(VRFW.commands.TEXT_GET, id) or nil
    return type(text) == "string" and text or ""
  end

  -- The row the plate reported (0-based), nil when none.
  function step.take_row()
    local v = VRFW.param.get(VRFW.bank_pick.PICKED_ROW)
    VRFW.param.clear(VRFW.bank_pick.PICKED_ROW)
    if type(v) ~= "number" or v < 1 then
      return nil
    end
    return v - 1
  end

  -- One move of `card` picked on the plate's rows: the move, nil on Back.
  function step.pick_move(card, rows, mask)
    VRFW.host.command(SOUND, SE.OPEN)
    step.pick_rows(mask)
    step.rows_mode(true)
    UpdateButtonGuide()
    local frames, ignore = 0, 0
    while true do
      coroutine.yield()
      frames = frames + 1
      ignore = math.max(0, ignore - 1)
      if frames > STEP.LEAVE_AFTER and not step.in_rows() then
        step.pick_rows(nil)
        local L = VRFW.host.locals(STEM)
        if L ~= nil then
          L.flag7 = false
        end
        UpdateButtonGuide()
        return nil
      end
      -- the plate's report (a click or Accept on a row), else Accept seen by the bank
      local row = step.take_row()
      if row ~= nil and ignore > 0 then
        row = nil
      end
      if row == nil and frames > STEP.ENTER_AFTER and step.pressed(VRFW.name_ids.CMD_ENTER) then
        row = VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, SKILL_ROWS, 0, PLATE)
        if type(row) ~= "number" then
          row = VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, SKILL_ROWS)
        end
        row = type(row) == "number" and row or -1
      end
      if row ~= nil then
        ignore = STEP.REPEAT_FRAMES
        local cell = rows[row + 1]
        log("move row", VRFW.ids.hex_text(card), "row", row, "move", VRFW.ids.hex_text(cell and cell.move or 0),
          "allowed", tostring(cell ~= nil and cell.allowed), "refusal", cell and cell.refusal or 0)
        if cell ~= nil and cell.allowed then
          step.rows_mode(false)
          local wait = 0
          while step.in_rows() and wait < STEP.LEAVE_WAIT do
            coroutine.yield()
            wait = wait + 1
          end
          step.pick_rows(nil)
          return cell.move
        end
        VRFW.host.command(SOUND, SE_REFUSED)
        frames = STEP.LEAVE_AFTER
        local text = cell ~= nil and cell.move ~= 0 and step.reason_text(cell.refusal) or ""
        if text ~= "" then
          step.window(VRFW.question.notice, text)
          -- the press that closed the notice is no row pick, and the plate stays on its rows
          step.pick_rows(mask)
          if not step.in_rows() then
            step.rows_mode(true)
          end
          frames = 0
        end
      end
    end
  end

  -- The request's question over the base's card for `card` (wearing build `set`, 0 = his own) and `move`: true on yes
  -- (true at once without one). The request's dialog (spec.confirm.dialog, a mod's VRFW.bank_pick.dialog) asks it.
  function step.confirm(card, move, set)
    local K = VRFW.bank_pick
    local text_id = VRFW.param.get(K.CONFIRM_TEXT)
    if type(text_id) ~= "number" or text_id == 0 then
      return true
    end
    local base = side.request.base
    local text = VRFW.host.command(VRFW.commands.TEXT_GET, text_id)
    local name = VRFW.host.command(VRFW.commands.CHARA_NAME, VRFW.host.command(VRFW.commands.CHARA_STATUS, card, CHARA_FIELD))
    text = VRFW.text_fold.fill_template(type(text) == "string" and text or "", type(name) == "string" and name or "",
      VRFW.ui_plates.move_plate.name(move))
    UpdatePersonalPlate(base)                        -- the base's card behind the question
    local dialog_id = VRFW.param.get(K.CONFIRM_DIALOG)
    local dialog = dialog_id ~= nil and K.dialogs[dialog_id] or nil
    if dialog_id ~= nil and dialog == nil then
      log("confirm: dialog", VRFW.ids.hex_text(dialog_id), "is registered in no file of this bank: the plain question")
    end
    question_footer(true)
    local yes
    if dialog ~= nil then
      yes = step.window(dialog, text, {base = base, card = card, move = move, set = set or 0}) == true
    else
      yes = step.window(VRFW.question.ask, text, {window = K.CONFIRM_WINDOW, object = base})
    end
    question_footer(false)
    return yes
  end

  -- The move rows of pressed card `card` (he wears build `set` for them, 0 = his own): ends the pick on a confirmed
  -- move and answers true, else false (Back, or no row he may pass on).
  function step.moves_of(card, set)
    local rows, mask = step.rows(card)
    if mask == 0 then
      VRFW.host.command(SOUND, SE_REFUSED)
      local text = refusal_of(card)
      if text ~= "" then
        step.window(VRFW.question.notice, text)
      end
      return false
    end
    log("move step", VRFW.ids.hex_text(card), "rows", mask)
    step.show_plate(card)
    coroutine.yield()
    while true do
      local move = step.pick_move(card, rows, mask)
      if move == nil then
        log("move step: back")
        log_panel("back from the move step")
        return false
      end
      if step.confirm(card, move, set) then
        VRFW.host.command(SOUND, SE.DECIDE)
        VRFW.param.replace(VRFW.bank_pick.MOVE, move)
        VRFW.param.replace(VRFW.bank_pick.SET, set or 0)
        sets.release()
        VRFW.host.command(VRFW.commands.TEMP_VALUE_SET, VRFW.bank_pick.BANK_RESULT, card)
        VRFW.bank_pick.finish(card)
        log("move step: confirmed", VRFW.ids.hex_text(card), VRFW.ids.hex_text(move))
        side.co = nil
        CloseMenu()
        return true
      end
      VRFW.host.command(SOUND, SE.BACK)
      UpdatePersonalPlate(card)
    end
  end

  -- The move step of pressed card `card` (inside side.co): with a set step (spec.sets) the pressed set card worn first;
  -- ends the pick on a confirmed move, else back to the grid.
  function step.run(card)
    if not VRFW.param.has(VRFW.bank_pick.SETS) then
      step.moves_of(card, 0)
      return
    end
    local set = sets.wear(card)
    if set == nil then
      return
    end
    if not step.moves_of(card, set) then
      sets.release()
      UpdatePersonalPlate(card)            -- his page shows his own build again
      log("set step: back to the grid")
    end
  end

  -- Gives the plate's move rows back as the game has them and ends a set wear (the bank closes or the step failed).
  function step.reset()
    sets.release()
    if VRFW.param.has(VRFW.bank_pick.PICKING) then
      step.pick_rows(nil)
    end
    if step.in_rows() then
      step.rows_mode(false)
    end
  end

  -- A press on a greyed card of the list: the refused sound and the card's sentence (answers true when handled). On the
  -- set grid of a player the pick allows, a greyed card is one set of his: the grid answers it (its rules' notice).
  local function refused_press(layer)
    if side.request == nil or layer ~= LIST then
      return false
    end
    local grid = VRFW.bank_set_grid
    local entry = grid ~= nil and grid.focused() or nil
    local card = GetSelectedCharaStHdlInList()
    if entry ~= nil and (entry.example or not refused(card)) then
      return false
    end
    if type(card) ~= "number" or card == 0 or not (refused(card) or IsGrayOutBankChara(card)) then
      return false
    end
    VRFW.host.command(SOUND, SE_REFUSED)
    log("refused press", VRFW.ids.hex_text(card))
    local text = refusal_of(card)
    if text ~= "" and side.co == nil then
      side.co = coroutine.create(function()
        VRFW.question.notice(text)
      end)
    end
    return true
  end

  VRFW.host.on(STEM, "OnInit", {id = ID .. ".init", phase = "before", fn = function()
    side.request, side.co, side.quiet = VRFW.bank_pick.request(), nil, 0
    side.opened, side.plate_done, side.released, side.listed = side.request ~= nil, false, false, false
    side.cover = side.opened and VRFW.ids.unsigned(tonumber(VRFW.param.get(VRFW.bank_pick.COVER)) or 0) or 0
    side.keep_plate = side.opened and VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, PLATE) == true
    if side.request ~= nil then
      log("open", "request", tostring(side.request.number), "base", VRFW.ids.hex_text(side.request.base), "allowed",
        tostring(side.request.count), "parent plate", tostring(side.keep_plate))
    end
  end})

  -- The card list has opened: the cover goes, then the plate opens on the focused card.
  VRFW.host.on(STEM, "OnOpenEndLayer", {id = ID .. ".shown", phase = "after", fn = function(_, layer, instance)
    if side.request ~= nil and layer == CARD and instance == 0 and not side.listed then
      side.listed = true
      log_panel("card list opened")
      close_cover("the card list opened")
      VRFW.param.replace(VRFW.bank_pick.SHOWN, side.request.number)
      open_plate(CARD)
    end
  end})

  VRFW.host.on(STEM, "OnChangeFocus", {id = ID .. ".plate", phase = "after", fn = function(_, layer)
    open_plate(layer)
  end})

  VRFW.host.on(STEM, "CloseMenu", {id = ID .. ".keep_plate", phase = "around", fn = function(nxt, ...)
    if side.request ~= nil then
      log_panel("bank closing")
      step.reset()
    end
    return close_keeping_plate(nxt, ...)
  end})

  VRFW.host.on(STEM, "IsBankCharaEnabled", {id = ID .. ".greyed", phase = "around", fn = function(game_enabled, card, ...)
    if refused(card) then
      return false
    end
    return game_enabled(card, ...)
  end})

  -- The bank's presses wait while the move step or a notice runs, and a few frames after a window closed.
  local function held()
    return side.co ~= nil or side.quiet > 0
  end

  VRFW.host.on(STEM, "OnEnter", {id = ID .. ".enter", phase = "around", fn = function(nxt, layer, ...)
    if held() or refused_press(layer) then
      return 1
    end
    return nxt(layer, ...)
  end})

  VRFW.host.on(STEM, "OnDecideFocus", {id = ID .. ".decide", phase = "around", fn = function(nxt, layer, ...)
    if held() or refused_press(layer) then
      return
    end
    if side.request ~= nil and layer == LIST then
      local card = GetSelectedCharaStHdlInList() or 0
      if card ~= 0 and VRFW.param.has(VRFW.bank_pick.MOVES) then
        side.co, side.co_card = coroutine.create(step.run), card
        return
      end
      VRFW.bank_pick.finish(card)
    end
    return nxt(layer, ...)
  end})

  for _, point in ipairs({"OnBack", "OnFunction"}) do
    VRFW.host.on(STEM, point, {id = ID .. ".quiet", phase = "around", fn = function(nxt, ...)
      if side.request ~= nil and side.quiet > 0 then
        return
      end
      return nxt(...)
    end})
  end

  -- frame-calls: steps the move step only while it runs (side.co); otherwise it counts the quiet frames, no call
  VRFW.host.on(STEM, "Step", {id = ID .. ".step", phase = "after", fn = function()
    if side.quiet > 0 then
      side.quiet = side.quiet - 1
    end
    local co = side.co
    if co == nil then
      return
    end
    local ok, err = coroutine.resume(co, side.co_card)
    side.co_card = nil
    if not ok then
      log("step error", tostring(err))
      side.co = nil
      pcall(step.reset)
      pcall(UpdateButtonGuide)
    elseif coroutine.status(co) == "dead" and side.co == co then
      side.co = nil
    end
  end})

  VRFW.host.on(STEM, "FinalizeCharaBankForSearch", {id = ID .. ".close", phase = "around", fn = function(nxt, ...)
    if side.request ~= nil then
      step.reset()
      VRFW.bank_pick.finish(0)   -- a request still open here ends without a pick (the player backed out)
      side.request = nil
    end
    close_cover("the bank closed before its card list opened")
    local r = table.pack(close_keeping_plate(nxt, ...))
    side.opened, side.keep_plate = false, false
    return table.unpack(r, 1, r.n)
  end})
end
