-- lua_patch.scope: lazy

-- Menu engine bank picks: VRFW.bank_pick (docs/framework/bank-pick.md).
-- A menu coroutine picks one card in the game's own character bank (its selection mode, with the filters and the name
-- search): the request (the cards it allows) lives in the loader, the bank greys the others and refuses them.
if VRFW.bank_pick == nil then
  local K = {
    BANK = VRFW.crc32("chara_bank_menu_for_search"),
    BEGIN = VRFW.commands.VRFW_BANK_PICK_BEGIN,       -- (base, refusal text) -> the request's number
    ALLOW = VRFW.commands.VRFW_BANK_PICK_ALLOW,       -- (card, ...) -> the number of allowed cards
    REQUEST = VRFW.commands.VRFW_BANK_PICK_REQUEST,   -- () -> open, base, refusal text, number, allowed count
    ALLOWS = VRFW.commands.VRFW_BANK_PICK_ALLOWS,     -- (card) -> true when no request is open or it allows the card
    REFUSE = VRFW.commands.VRFW_BANK_PICK_REFUSE,     -- (text, card, ...) -> the number of cards with a sentence of their own
    REFUSAL = VRFW.commands.VRFW_BANK_PICK_REFUSAL,   -- (card) -> the sentence a press on that refused card shows
    END = VRFW.commands.VRFW_BANK_PICK_END,           -- (card) -> true when a request was open
    RESULT = VRFW.commands.VRFW_BANK_PICK_RESULT,     -- () -> the card the last request ended with (0 = none)
    -- The game's temporary values (key, value): the bank's selection mode writes its pick under BANK_RESULT.
    TEMP_SET = VRFW.commands.TEMP_VALUE_SET,
    TEMP_GET = VRFW.commands.TEMP_VALUE_GET,
    BANK_RESULT = 2524660062,
    ALLOW_CHUNK = 200,           -- cards per CMND_VRFW_BANK_PICK_ALLOW call
    OPEN_WAIT = 90,              -- frames the bank may take to open
    -- The parameters shared with the bank's side and the plate's side (VRFW.param keys).
    SHOWN = VRFW.crc32("VRFW.bank_pick_shown"),                  -- the request's number, once the bank's card list has opened
    COVER = VRFW.crc32("VRFW.bank_pick_cover"),                  -- the request's cover menu, closed by the bank's side
    PLATE_RELEASE = VRFW.crc32("VRFW.bank_pick_plate_release"),  -- set while the bank hands a parent's plate back
    -- The move step (spec.moves): the request's moves command, the move it ended with, and the plate's row pick (the
    -- rows it may pick as a bit mask, the row picked + 1 while the plate's rows answer as a pick).
    MOVES = VRFW.crc32("VRFW.bank_pick_moves"),
    MOVE = VRFW.crc32("VRFW.bank_pick_move"),
    PICKING = VRFW.crc32("VRFW.bank_pick_rows"),
    PICK_MASK = VRFW.crc32("VRFW.bank_pick_row_mask"),
    PICKED_ROW = VRFW.crc32("VRFW.bank_pick_row"),
    -- The confirmation (spec.confirm): its question's text id and the panel id a window hook draws for it; while the
    -- question is up, CONFIRM_SHOWN holds the panel id and CONFIRM_BASE / _CARD / _MOVE / _SET the pair it asks about
    -- (_SET: the build of the card's the pair names, 0 = what he wears now).
    CONFIRM_TEXT = VRFW.crc32("VRFW.bank_pick_confirm_text"),
    CONFIRM_PANEL = VRFW.crc32("VRFW.bank_pick_confirm_panel"),
    CONFIRM_SHOWN = VRFW.crc32("VRFW.bank_pick_confirm_shown"),
    CONFIRM_BASE = VRFW.crc32("VRFW.bank_pick_confirm_base"),
    CONFIRM_CARD = VRFW.crc32("VRFW.bank_pick_confirm_card"),
    CONFIRM_MOVE = VRFW.crc32("VRFW.bank_pick_confirm_move"),
    CONFIRM_SET = VRFW.crc32("VRFW.bank_pick_confirm_set"),
    CONFIRM_WINDOW = 191,        -- the game's card window: the question over the base's card
    -- The set step (spec.sets): on (1) or off, and the build the picked card wore for the move step (0 = his current
    -- build).
    SETS = VRFW.crc32("VRFW.bank_pick_sets"),
    SET = VRFW.crc32("VRFW.bank_pick_set"),
    -- The move step's refusal sentences (spec.moves.reasons): the text id of each refusal code the moves command answers.
    REASON_CODES = 8,            -- refusal codes 1..8 may carry a sentence
  }
  --- Advanced: The parameter key of the sentence (a text id) of move refusal code `code` (spec.moves.reasons).
  function K.reason_key(code)
    return "VRFW.bank_pick_move_reason_" .. tostring(code)
  end
  --- Advanced: State and keys of the bank pick.
  VRFW.bank_pick = K

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW.bank_pick")
    logger(...)
  end

  -- Whether `menu` is up: asked of the game again only after a menu opened or closed somewhere (VRFW.menu.presence),
  -- so the waits below cost no game call on the frames in between.
  local function menu_up(menu)
    return VRFW.menu.presence.ask(VRFW.commands.IS_EXIST_MENU, menu)
  end

  local function bank_up()
    return menu_up(K.BANK)
  end

  local function card_of(v)
    return VRFW.ids.unsigned(tonumber(v) or 0)
  end

  -- Opens the request and hands the loader its allowed cards; answers the request's number.
  local function begin(spec)
    local number = VRFW.host.command(K.BEGIN, spec.base or 0, spec.refusal or "")
    local cards = spec.cards or {}
    for first = 1, #cards, K.ALLOW_CHUNK do
      VRFW.host.command(K.ALLOW, table.unpack(cards, first, math.min(#cards, first + K.ALLOW_CHUNK - 1)))
    end
    for _, refusal in ipairs(spec.refusals or {}) do
      local refused = refusal.cards or {}
      for first = 1, #refused, K.ALLOW_CHUNK do
        VRFW.host.command(K.REFUSE, refusal.text or "", table.unpack(refused, first, math.min(#refused, first + K.ALLOW_CHUNK - 1)))
      end
    end
    return number
  end

  local function screen_hidden(screen, hidden)
    if screen == nil then
      return
    end
    if hidden then
      VRFW.host.menu_command(VRFW.commands.MENU_HIDE, 1, screen)
      VRFW.host.menu_command(VRFW.commands.MENU_SUSPEND, screen)
    else
      VRFW.host.menu_command(VRFW.commands.MENU_SHOW, screen)
      VRFW.host.menu_command(VRFW.commands.MENU_RESUME, screen)
    end
  end

  -- Writes parameter `key` (nil or 0 clears it).
  local function put_param(key, value)
    if value ~= nil and value ~= 0 then
      VRFW.param.replace(key, value)
    else
      VRFW.param.clear(key)
    end
  end

  -- The move step's and the confirmation's parameters of a request (cleared with nil).
  local function step_params(spec)
    local moves, confirm = spec ~= nil and spec.moves or nil, spec ~= nil and spec.confirm or nil
    put_param(K.MOVES, moves and moves.command)
    put_param(K.CONFIRM_TEXT, confirm and confirm.text)
    put_param(K.CONFIRM_PANEL, confirm and confirm.panel)
    put_param(K.SETS, moves and spec.sets == true and 1 or nil)
    local reasons = moves and type(moves.reasons) == "table" and moves.reasons or {}
    for code = 1, K.REASON_CODES do
      put_param(K.reason_key(code), reasons[code])
    end
    VRFW.param.clear(K.MOVE)
    VRFW.param.clear(K.SET)
  end

  -- The calling screen's 3D model and its shadow under the bank: the model draws in a model menu of its own, which the
  -- screen's hide does not reach. Each model of spec.models (its layers) is hidden by its handle and each layer of
  -- spec.layers made invisible when it was visible; nothing is closed, so the screen's layers and what they hold stay
  -- as they were. Answers what was hidden, for screen_models_back.
  local function screen_models_hidden(spec)
    local hidden = {models = {}, layers = {}}
    for _, layer in ipairs(spec.models or {}) do
      local handle = VRFW.host.menu_command(VRFW.commands.MODEL_HANDLE, layer, 0, 0)
      if type(handle) == "number" and handle ~= 0 then
        VRFW.host.command(VRFW.commands.MODEL_VISIBLE, handle, false)
        hidden.models[#hidden.models + 1] = handle
      end
    end
    for _, layer in ipairs(spec.layers or {}) do
      if VRFW.host.menu_command(VRFW.commands.IS_LAYER_VISIBLE, layer, 0) == true then
        VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, false)
        hidden.layers[#hidden.layers + 1] = layer
      end
    end
    return hidden
  end

  -- Gives back exactly what screen_models_hidden hid.
  local function screen_models_back(hidden)
    for _, handle in ipairs(hidden.models) do
      VRFW.host.command(VRFW.commands.MODEL_VISIBLE, handle, true)
    end
    for _, layer in ipairs(hidden.layers) do
      VRFW.host.menu_command(VRFW.commands.SET_LAYER_VISIBLE, layer, 0, true)
    end
  end

  -- Opens the request, hides the calling screen and opens the bank: answers the request's number and what was hidden.
  local function open(spec)
    local number = begin(spec)
    step_params(spec)
    VRFW.host.command(K.TEMP_SET, K.BANK_RESULT, 0)
    VRFW.param.clear(K.SHOWN)
    put_param(K.COVER, spec.cover)
    local hidden = screen_models_hidden(spec)
    screen_hidden(spec.screen, true)
    VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, K.BANK)
    return number, hidden
  end

  -- Waits until the bank is up: whether it came up, and the frames waited.
  local function wait_up()
    local frames = 0
    while not bank_up() and frames < K.OPEN_WAIT do
      frames = frames + 1
      coroutine.yield()
    end
    return bank_up(), frames
  end

  -- A cover the bank never took (the bank did not come up) is closed here; once the bank is up its side closes the cover
  -- when its card list has opened (130_bank_pick.lua), so no frame of the calling screen shows in between and no
  -- other menu shows over the bank. The calling screen stays hidden: one MENU_SHOW in wait_closed undoes the hide.
  local function cover_not_taken(spec, opened)
    if spec.cover == nil or opened then
      return
    end
    VRFW.param.clear(K.COVER)
    VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, spec.cover)
    log("cover closed: the bank never came up")
  end

  -- Waits until the bank has closed, ends the request and gives the calling screen back exactly what open hid
  -- (`hidden`): the picked card (0 = none) and, with spec.moves, the picked move (0 = none) and the build the card wore
  -- for it (spec.sets; 0 = his current build). Every way out of the bank
  -- (a pick, Back, the bank closed by the game) ends here.
  local function wait_closed(spec, hidden)
    while bank_up() do
      coroutine.yield()
    end
    VRFW.host.command(K.END, 0)
    VRFW.param.clear(K.SHOWN)
    local picked = card_of(VRFW.host.command(K.RESULT))
    if picked == 0 then
      picked = card_of(VRFW.host.command(K.TEMP_GET, K.BANK_RESULT))
    end
    local move = card_of(VRFW.param.get(K.MOVE))
    local set = tonumber(VRFW.param.get(K.SET)) or 0
    step_params(nil)
    VRFW.host.command(K.TEMP_SET, K.BANK_RESULT, 0)
    VRFW.param.clear(K.COVER)
    screen_hidden(spec.screen, false)
    screen_models_back(hidden)
    coroutine.yield()
    return picked, move, set
  end

  --- VRFW.bank_pick.run(spec): opens the game's character bank to pick one card, inside a coroutine. spec.base: the
  --- card the pick is for (never pickable); spec.cards: the cards it may pick (any other is greyed); spec.refusal: the
  --- sentence a press on a greyed card shows; spec.refusals: optional {text, cards} lists, the sentence those greyed
  --- cards show instead; spec.screen: the calling menu (crc), hidden and suspended under the bank; spec.models:
  --- optional, the screen's layers that hold its 3D model (each model hidden by its handle under the bank and shown
  --- again after); spec.layers: optional, layers of the screen made invisible under the bank (its model's shadow) and
  --- visible again after when they were visible; nothing of the screen is closed; spec.cover:
  --- optional, a menu (crc) still open over the screen (the list the pick started from), kept on screen until the bank's
  --- card list has opened and closed then by the bank. The bank's own player page (the plate) shows the focused card.
  --- spec.moves: optional {command = crc of a (base, card) -> n, n x (move, refusal) command, one pair per move row of
  --- the player page in row order (refusal 0 = the row may be picked, else a code of the caller's, 1..8);
  --- reasons = optional {[code] = text id}, the sentence a press on a row refused with that code shows}: a press on an
  --- allowed card turns his page to his move rows, the refused rows drawn greyed; the cursor keeps to the rows the
  --- command allows and a press there picks that move, a press on a refused row shows its sentence (Back: the card
  --- list again).
  --- spec.confirm: optional, with spec.moves {text = text id ({1} the picked card's name, {2} the move's),
  --- panel = an id a window hook draws for the question (VRFW.bank_pick.confirmation)}: the yes / no question over the
  --- base's card ends the pick on yes; no goes back to the move rows.
  --- spec.sets: optional, with spec.moves, true: the set card pressed on the bank grid filtered on the player
  --- (VRFW.bank_set_grid; his own card when he has no set) is worn (VRFW.team_loadout.set_wear) while his move rows
  --- show; a miximax / change build is refused (docs/plans/bank-sets.md §5). Back from the move rows returns to his
  --- set cards, Back there the full card list.
  --- Answers the picked card (0 when the player backed out, nil when the bank never came up) and, with spec.moves, the
  --- picked move and, with spec.sets, the build he wore for it (0 = his current build). The wear ends with the bank:
  --- the caller wears the build again for what reads it after the pick.
  function K.run(spec)
    if not VRFW.host.in_coroutine() then
      log("run: not in a coroutine")
      return nil
    end
    local number, hidden = open(spec)
    local opened, frames = wait_up()
    cover_not_taken(spec, opened)
    local picked, move, set = wait_closed(spec, hidden)
    log("run", tostring(number), opened and "shown" or "never shown", "after", frames, "frames, pick", VRFW.ids.hex_text(picked),
      "move", VRFW.ids.hex_text(move), "set", set)
    if not opened then
      return nil
    end
    if spec.moves ~= nil then
      return picked, move, set
    end
    return picked
  end

  --- VRFW.bank_pick.confirmation(panel): the pair the open confirmation of panel id `panel` asks about, as {base, card,
  --- move, set}; nil when no such question is up (a window hook's read: the general window draws the panel from it).
  function K.confirmation(panel)
    if panel == nil or VRFW.param.get(K.CONFIRM_SHOWN) ~= panel then
      return nil
    end
    return {base = card_of(VRFW.param.get(K.CONFIRM_BASE)), card = card_of(VRFW.param.get(K.CONFIRM_CARD)),
      move = card_of(VRFW.param.get(K.CONFIRM_MOVE)), set = card_of(VRFW.param.get(K.CONFIRM_SET))}
  end

  --- VRFW.bank_pick.show_pair(panel, base, card[, move[, set]]): the pair the next card window asks about or names (`set`:
  --- the build of the card's the pair names, 0 = what he wears now), for the
  --- window hook of panel id `panel` (VRFW.bank_pick.confirmation); show_pair(nil) once that window has closed. The
  --- confirmation of a request uses it, and any bank window that shows a pair (VRD's partner lock notice).
  function K.show_pair(panel, base, card, move, set)
    if panel == nil then
      for _, key in ipairs({K.CONFIRM_SHOWN, K.CONFIRM_BASE, K.CONFIRM_CARD, K.CONFIRM_MOVE, K.CONFIRM_SET}) do
        VRFW.param.clear(key)
      end
      return
    end
    VRFW.param.replace(K.CONFIRM_BASE, base or 0)
    VRFW.param.replace(K.CONFIRM_CARD, card or 0)
    VRFW.param.replace(K.CONFIRM_MOVE, move or 0)
    VRFW.param.replace(K.CONFIRM_SET, set or 0)
    VRFW.param.replace(K.CONFIRM_SHOWN, panel)
  end

  --- VRFW.bank_pick.request(): the open request as {base, refusal, number, count}, nil when none is open (the bank's side).
  function K.request()
    local open, base, refusal, number, count = VRFW.host.command(K.REQUEST)
    if open ~= true then
      return nil
    end
    return {base = card_of(base), refusal = type(refusal) == "string" and refusal or "", number = number, count = count}
  end

  --- VRFW.bank_pick.allows(card): true when no request is open or the open one allows that card.
  function K.allows(card)
    return VRFW.host.command(K.ALLOWS, card or 0) ~= false
  end

  --- VRFW.bank_pick.refusal(card): the sentence a press on that greyed card shows ("" = the refused sound only).
  function K.refusal(card)
    local text = VRFW.host.command(K.REFUSAL, card or 0)
    return type(text) == "string" and text or ""
  end

  --- VRFW.bank_pick.finish(card): ends the open request with that card (0 = none picked); true when one was open.
  function K.finish(card)
    return VRFW.host.command(K.END, card or 0) == true
  end
end
