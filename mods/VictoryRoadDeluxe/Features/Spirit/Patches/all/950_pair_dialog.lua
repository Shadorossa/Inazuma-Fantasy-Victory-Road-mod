-- lua_patch.scope: used
-- VictoryRoadDeluxe › pair dialog: the one owner of the miximax pair question (VRFW.bank_pick's confirmation, the
-- skill board's partner pick) and of the pair notice (the partner lock notice of every bank), both with the pair panel:
-- both cards, the Mix-Max glyph, the Ideal / Normal word, the passed move on the game's move plate (a notice: the team
-- that plays the pair) and the stats the pair adds (CharacterReforged's pair confirmation, ported). Nothing else opens or closes the panel's screen, writes the
-- pair it shows or sends its events; `vrfw catalog` warns when another Lua file names the screen or the dialog's
-- params, and checks the screen's declaration against the contract below (docs/tools/catalog.md «Menu contract»).
--
-- The parts, each in the VM it runs in (this file runs in every VM that uses it or whose script it names):
-- * host (chara_bank_menu, the team dock's bank; chara_bank_menu_for_search, the pick's; the skill board, whose shown
--   player may be the partner of a pair himself): the panel's own display-only screen
--   (Menus/pair_panel.toml, drawn by Menus/victoryroaddeluxe_pair_panel_menu.lua) opens with the bank when the bank can
--   show a pair, and closes with it. Its layers set up there, while the bank loads, never at question time: opened for
--   the question, the skill board's partner pick left three of its four layers «loading» for good (owner log install
--   158, 2026-12-15: quad 38, text 28 and plate 1 never set up, the card layer, whose atlases the window had loaded,
--   did). D.ask / D.notice put the pair in the dialog's params, show the game's card window (type 191) over the base and
--   clear the pair once it closed.
-- * general_window: the card window of a pair hides the game's own card and tells the panel (event PLACE) as its band
--   starts to open, so the panel slides in with it (owner 2026-12-15: it came frames later); where the window stands is
--   measured from that card once it is open, and told again only when it is not the design place; its close tells HIDE. The window never waits for the panel
--   (until 2026-12-14 it did, and a panel that never drew left the question invisible while it took the pad).
-- * the panel's screen draws on PLACE and parks every instance on HIDE.
-- Log «pair_dialog»: one «open» per question, then «drawn», «stuck loading N layer(s)» or «not drawn» (window side).
-- Everything runs on menu callbacks and events; a bank's Step asks the game only while the last bank's panel screen is
-- still closing. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.pair_dialog == nil then
  local crc = VRFW.crc32
  local D = {}
  VictoryRoadDeluxe.pair_dialog = D

  -- The engine values and names the pair panel depends on, written here only (`vrfw catalog` checks the screen's
  -- declaration in Menus/pair_panel.toml against them and the texts and commands for a declaration): one per line.
  -- contract: begin
  D.CONTRACT = {
    screen = "victoryroaddeluxe_pair_panel_menu",   -- the panel's own screen (Menus/pair_panel.toml)
    prefix = "VictoryRoadDeluxe.pair_dialog",       -- the dialog's params and events: no other file names them
    -- The registry row the screen clones. Its c6 is 9, the screens' menu category (the game shows and hides menus by
    -- it), not a draw pass: with the windows' 4 no layer of the screen ever opened (owner logs 2026-12-07..14).
    like = "language_option_menu",
    -- Registry c3, the input priority only: 0, display only, the window and the bank keep the pad.
    input_priority = 0,
    -- CMenuRenderComponent m_drawType of every panel object: 3 draws in the pass over every window (the game's tutorial
    -- boards, loading fade and free cursors), so the panel covers the general window's band whatever its priorities.
    draw_type = 3,
    -- Draw priorities among the panel's own layers only (the pass above orders them over the window): band, gauge
    -- tracks, gauge fills and plate, cards, texts (each over the last).
    prio_band = 881,
    prio_back = 883,
    prio_front = 884,
    prio_card = 885,
    prio_text = 886,
    -- The texts and own commands the panel uses (each must be declared).
    text_ideal = "VictoryRoadDeluxe.MixPairIdeal",
    text_normal = "VictoryRoadDeluxe.MixPairNormal",
    text_pe = "VictoryRoadDeluxe.MixPairPe",
    text_luck = "VictoryRoadDeluxe.TrainingLuck",
    command_preview = "VICTORYROADDELUXE_MIXIMAX_PREVIEW",
    command_uses = "VICTORYROADDELUXE_HISSATSU_USES",
    -- Names of the old ways, never used again (the panel opened per question by the window, the pair handed through
    -- VRFW.bank_pick).
    retired = "show_pair pair_panel_link CONFIRM_PANEL",
  }
  -- contract: end
  local C = D.CONTRACT

  D.SCREEN = crc(C.screen)
  D.ID = crc(C.prefix)                         -- the dialog id a VRFW.bank_pick confirmation names (spec.confirm.dialog)
  -- The pair shown while a pair window is up (VRFW.param, read in every VM): OPEN = 1 while up, then the base, the
  -- partner card, the move (0 = none, no move plate) and the build of the partner's the pair names (0 = what he wears).
  -- OWNER: the crc of the bank that opened the panel's screen (nil while it closes). DRAWN: 1 once the panel drew.
  D.K = {OPEN = crc(C.prefix .. ".open"), BASE = crc(C.prefix .. ".base"), CARD = crc(C.prefix .. ".card"),
    MOVE = crc(C.prefix .. ".move"), SET = crc(C.prefix .. ".set"), OWNER = crc(C.prefix .. ".owner"),
    DRAWN = crc(C.prefix .. ".drawn")}
  -- menu events (VRFW.menu_event)
  D.EVENT = {
    PLACE = C.prefix .. ".place",   -- window -> panel: dx, dy (window centre off the design one): draw the pair
    HIDE = C.prefix .. ".hide",     -- window -> panel: the window closes
    TEAM = C.prefix .. ".team",     -- dialog -> panel: name, crest id, how many more teams: who plays the pair shown next
    READY = C.prefix .. ".ready",   -- panel -> window: it listens (a window that stands sends PLACE again)
  }
  D.WINDOW = VRFW.bank_pick.CONFIRM_WINDOW     -- the game's card window: the question over the base's card
  D.STEMS = {DOCK_BANK = "chara_bank_menu", PICK_BANK = "chara_bank_menu_for_search",
    BOARD = "victoryroaddeluxe_skill_board_menu", WINDOW = "general_window"}

  D.log = VRFW.logger.new("pair_dialog")
  local log = D.log

  local function hex(v)
    return VRFW.ids.hex_text(v or 0)
  end

  local function card_of(v)
    return VRFW.ids.unsigned(tonumber(v) or 0)
  end

  --- The pair a pair window shows now, {base, card, move, set}; nil when none is up. Any VM.
  function D.pair()
    if VRFW.param.get(D.K.OPEN) ~= 1 then
      return nil
    end
    return {base = card_of(VRFW.param.get(D.K.BASE)), card = card_of(VRFW.param.get(D.K.CARD)),
      move = card_of(VRFW.param.get(D.K.MOVE)), set = tonumber(VRFW.param.get(D.K.SET)) or 0}
  end

  local function screen_up()
    return VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, D.SCREEN) == true
  end

  -- `fn` (a window of VRFW.question) with pair `pair` shown over the base's card; answers what `fn` answers.
  local function with_pair(kind, pair, fn)
    VRFW.param.clear(D.K.DRAWN)
    VRFW.param.replace(D.K.BASE, pair.base or 0)
    VRFW.param.replace(D.K.CARD, pair.card or 0)
    VRFW.param.replace(D.K.MOVE, pair.move or 0)
    VRFW.param.replace(D.K.SET, pair.set or 0)
    VRFW.param.replace(D.K.OPEN, 1)
    if pair.team ~= nil then
      VRFW.menu_event.emit(D.EVENT.TEAM, pair.team.name, pair.team.emblem, pair.team.others)
    end
    log("open", kind, hex(pair.base), hex(pair.card), "move", hex(pair.move), "set", pair.set or 0, "panel screen",
      screen_up() and "up" or "MISSING")
    local r = table.pack(fn({window = D.WINDOW, object = pair.base}))
    for _, key in pairs(D.K) do
      if key ~= D.K.OWNER then
        VRFW.param.clear(key)
      end
    end
    return table.unpack(r, 1, r.n)
  end

  --- D.ask(text, pair[, buttons]): the yes / no question `text` with pair {base, card, move, set, team} (inside a
  --- window coroutine; `team` {name, emblem, others}, nil = none, is drawn in the move plate's place): answers VRFW.question.ask's two values (yes, the button chosen). `buttons` relabels them.
  function D.ask(text, pair, buttons)
    return with_pair("question", pair, function(opts)
      opts.buttons = buttons
      return VRFW.question.ask(text, opts)
    end)
  end

  --- D.notice(text, pair): the OK notice `text` with pair {base, card, move = 0, set, team} (inside a window coroutine).
  function D.notice(text, pair)
    return with_pair("notice", pair, function(opts)
      return VRFW.question.notice(text, opts)
    end)
  end

  local script = VRFW.host.script()

  -- The host's part: the panel's screen opens with the bank or the board (when it can show a pair) and closes with it.
  if script == D.STEMS.DOCK_BANK or script == D.STEMS.PICK_BANK or script == D.STEMS.BOARD then
    local STEM = script
    local bank = {opened = false, waiting = false}

    -- True when this bank can show a pair: the pick of a miximax (its confirmation names this dialog; its set grid shows
    -- the lock notice), or the dock's bank and the skill board while a partner lock exists (their lock notice). A lock read that does not
    -- answer yet counts as a lock.
    local function shows_pairs()
      if STEM == D.STEMS.PICK_BANK then
        return VRFW.param.get(VRFW.bank_pick.CONFIRM_DIALOG) == D.ID
      end
      local map, count = VictoryRoadDeluxe.partner_locks.read()
      return map == nil or count > 0
    end

    -- Opens the screen at once, uses an outer bank's live one, or waits for the last bank's to be gone: the game opens
    -- no menu that is still up (owner 2026-12-15, «menu 0x52C6DDAF opened again while it is up»).
    local function open_screen()
      if screen_up() then
        if VRFW.param.get(D.K.OWNER) ~= nil then
          bank.waiting = false
          log("panel screen of an outer bank used", STEM)
          return
        end
        if not bank.waiting then
          log("panel screen of the last bank still closing: opens once it is gone", STEM)
        end
        bank.waiting = true
        return
      end
      bank.waiting, bank.opened = false, true
      VRFW.param.replace(D.K.OWNER, crc(STEM))
      VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, D.SCREEN)
      log("panel screen opening with the bank", STEM)
    end

    --- D.prepare(): a pair was made while this host is up: the panel's screen opens now when it is not up yet, so a
    --- later lock notice finds its layers set up. Only in the VM of a host.
    function D.prepare()
      if not bank.opened and shows_pairs() then
        open_screen()
      end
    end

    VRFW.host.on(STEM, "OnInit", {id = C.prefix .. ".bank_open", phase = "after", fn = function()
      bank.opened, bank.waiting = false, false
      if shows_pairs() then
        open_screen()
      end
    end})
    -- frame-calls: asks the game only while the last bank's panel screen is still closing; idle frames call nothing
    VRFW.host.on(STEM, "Step", {id = C.prefix .. ".bank_wait", phase = "after", fn = function()
      if bank.waiting then
        open_screen()
      end
    end})
    VRFW.host.on(STEM, "FinalizeMenu", {id = C.prefix .. ".bank_close", phase = "before", create = true, fn = function()
      bank.waiting = false
      if not bank.opened then
        return
      end
      bank.opened = false
      VRFW.param.clear(D.K.OWNER)
      if screen_up() then
        VRFW.host.command(VRFW.commands.CLOSE_MENU_OBJECT, D.SCREEN)
      end
      log("panel screen closed with the bank", STEM)
    end})
    if STEM == D.STEMS.PICK_BANK then
      VRFW.bank_pick.dialog(D.ID, function(text, pair)
        return (D.ask(text, pair))
      end)
    end
  end

  -- The general window's part: the card window of a pair.
  if script == D.STEMS.WINDOW then
    local W = {
      OWNER = C.prefix .. "@" .. D.STEMS.WINDOW,
      MENU = crc(D.STEMS.WINDOW),
      LAYER = VRFW.name_ids.general_win,                         -- the window layer of type 191
      CARD = VRFW.name_ids.team00_01_chara_card_for_soccer,      -- the window's own card (the panel replaces it)
      CARD_ABOVE_CENTRE = 101,                                   -- the card's attach lies 101 px over the window centre
      DESIGN_CENTRE = {960, 540},
      ANCHOR_BOX = {400, 200, 1520, 900},                        -- a plausible window centre lies within x / y min..max
    }
    local cmd = VRFW.host.menu_command

    local function reset()
      W.pair, W.window_up, W.sent = false, false, nil
      W.anchor, W.dx, W.dy = nil, 0, 0
    end
    reset()

    -- The window centre, measured once from the game's own card (kept hidden: the panel replaces it).
    local function measure_anchor()
      local open = VRFW.host.layers.open(W.CARD, 0) == true
      if open then
        cmd(VRFW.commands.SET_LAYER_VISIBLE, W.CARD, 0, false)
      end
      if W.anchor ~= nil or not open then
        return
      end
      local x, y = cmd(VRFW.commands.LAYER_GLOBAL_POSITION, W.CARD, 0)
      if type(x) ~= "number" or type(y) ~= "number" then
        return
      end
      y = -y + W.CARD_ABOVE_CENTRE
      local box = W.ANCHOR_BOX
      if x < box[1] or x > box[3] or y < box[2] or y > box[4] then
        log("window centre not plausible", math.floor(x + 0.5), math.floor(y + 0.5))
        return
      end
      W.anchor = {x, y}
      W.dx, W.dy = math.floor(x - W.DESIGN_CENTRE[1] + 0.5), math.floor(y - W.DESIGN_CENTRE[2] + 0.5)
    end

    -- Tells the panel where the window stands, once its band opens and whenever that changes.
    local function send_place()
      if not W.window_up then
        return
      end
      local key = W.dx .. ":" .. W.dy
      if W.sent == key then
        return
      end
      W.sent = key
      VRFW.menu_event.emit(D.EVENT.PLACE, W.dx, W.dy)
    end

    local function closed()
      if not W.pair then
        return
      end
      VRFW.menu_event.emit(D.EVENT.HIDE)
      if VRFW.param.get(D.K.DRAWN) ~= 1 then
        log("not drawn", "panel screen", screen_up() and "up" or "MISSING", "place", W.sent ~= nil and "sent" or "never sent")
      end
      reset()
    end

    -- The type 190 / 191 setup: a pair window hides the game's single card and has the panel drawn over it.
    VRFW.host.wrap_once("setupChangeAvatarRarity", W.OWNER, function(prev, ...)
      reset()
      if D.pair() ~= nil then
        W.pair = true
        VRFW.menu_event.on(D.EVENT.READY, W.MENU, W.OWNER .. ":ready", function()
          if W.pair then
            W.sent = nil                                 -- a panel that listens now hears where the window stands
            send_place()
          end
        end)
      end
      return prev(...)
    end)

    VRFW.host.wrap_once("OnOpenLayer", W.OWNER, function(prev, layer, instance, ...)
      local r = table.pack(prev(layer, instance, ...))
      if W.pair and layer == W.CARD then
        cmd(VRFW.commands.SET_LAYER_VISIBLE, W.CARD, 0, false)
      elseif W.pair and layer == W.LAYER then
        W.window_up = true
        send_place()
      end
      return table.unpack(r, 1, r.n)
    end)

    -- The game's card has its place once its open animation ends, at the latest when the window's does: the window
    -- centre is measured from it.
    VRFW.host.wrap_once("OnOpenEndLayer", W.OWNER, function(prev, layer, ...)
      local r = table.pack(prev(layer, ...))
      if not W.pair then
        return table.unpack(r, 1, r.n)
      end
      if layer == W.CARD or layer == W.LAYER then
        W.window_up = W.window_up or layer == W.LAYER
        pcall(measure_anchor)
        send_place()
      end
      return table.unpack(r, 1, r.n)
    end)

    VRFW.host.wrap_once("CloseBasaraShopLayer", W.OWNER, function(prev, ...)
      closed()
      return prev(...)
    end)

    -- a window torn down without its close (a reset) hides the panel too
    VRFW.host.wrap_once("FinalizeMenu", W.OWNER, function(prev, ...)
      closed()
      return prev(...)
    end, {create = true})
  end
end
