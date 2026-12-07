-- The partner locks in the team dock's player bank (Scripts/partner_lock.lua): the lock is the partner's set the Mix pair was made with (owner 2026-12-02), so on the full bank he is free; on his set grid (VRFW.bank_set_grid) only that set's card is greyed and a press on it plays the refused sound and names his base and pairing system in a notice; «Add to an empty slot» finds no slot for that set. A system that declares `revoke` (miximax) gives the notice a second button right of «Yes» that undoes the pair (the partner is free at once, the bank drawn again), and with `notice_pair_panel` the notice is the game's card window with the pair panel over its text (general_window/950_pair_panel.lua: the base's card, the Mix-Max glyph, the partner's card and the pair's stats; CharacterReforged's look, owner 2026-12-02). Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_lock_bank == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()   -- this folder's menu: the team dock's player bank
  local ID = "VictoryRoadDeluxe.partner_lock_bank"
  local LOCKS = VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCKS   -- () -> { { card, base, sprite, textId, text, set }, ... }
  -- (card) -> base (0 = free), notice text id, revoke button text id, revoke command (base) -> ok (0, 0 = none), panel
  local NOTICE = VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCK_NOTICE
  -- the pair panel the general window draws over the notice (general_window/950_pair_panel.lua M.PANEL)
  local PAIR_PANEL = VRFW.crc32("VictoryRoadDeluxe.miximax_pair_panel")
  local TRAIN_BUTTON, REVOKE_BUTTON = 0, 1              -- VRFW.question.ask's first and second buttons
  -- The training window (Features/Training) opened on the locked set (owner 2026-12-05: the locked set is opened only to
  -- be trained, never placed): its «Train» text, its commands and the parameter that turns off its dock walk.
  local TRAINING = {
    MENU = "victoryroaddeluxe_training_menu",
    BUTTON_TEXT = VRFW.crc32("VictoryRoadDeluxe.SkillBoardTrainingButton"),
    INFO = VRFW.commands.VICTORYROADDELUXE_TRAINING_INFO,   -- (handle, fresh) -> true, ... | false, why
    DOCK_OK = VRFW.crc32("VictoryRoadDeluxe.training_dock_ok"),
    NO_DOCK = 0,
  }
  -- The bank's multi-select «quick release» list mode (its local n18): a locked partner may still leave the club there.
  local QUICK_RELEASE_MODE = 5
  -- What SearchEmptyFormationPosition answers when there is no slot.
  local NO_POSITION, NO_FORMATION = -1, 255

  local lock = { map = nil, missed = false }
  VictoryRoadDeluxe.partner_lock_bank = lock

  local log = VRFW.logger.new("VictoryRoadDeluxe partner lock bank")

  -- card -> { base, set } (set: the build slot of his card the pair locks, 0 = his own card); nil while the locks are not
  -- answered yet (asked again from Step)
  local function locks()
    if lock.map ~= nil then
      return lock.map
    end
    local list = VRFW.host.command(LOCKS)
    if type(list) ~= "table" then
      lock.missed = true
      return nil
    end
    local map, count = {}, 0
    for _, e in pairs(list) do
      if type(e) == "table" and type(e[1]) == "number" and e[1] ~= 0 then
        map[e[1]] = { base = e[2] or 0, set = type(e[6]) == "number" and e[6] or 0 }
        count = count + 1
      end
    end
    lock.map = map
    log("locks", count)
    return map
  end

  -- True when set grid entry `entry` ({ handle, set } / { handle, base = true }) is the locked set of its player.
  local function locked(entry)
    local map = entry ~= nil and type(entry.handle) == "number" and entry.handle ~= 0 and locks() or nil
    local e = map ~= nil and map[entry.handle] or nil
    if e == nil then
      return false
    end
    if e.set == 0 then
      return entry.base == true
    end
    return entry.set ~= nil and entry.set.slot == e.set
  end

  -- the bank's list mode, nil while the framework host cannot read it
  local function list_mode()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local ok, mode = pcall(function() return host.L.n18 end)
    return ok and mode or nil
  end

  -- The lock notice of `card`: { text (the partner's and the base's names filled in), base, revoke_text, revoke, panel },
  -- or nil when the card is free or the text is missing.
  local function notice_of(card)
    local base, text_id, revoke_text, revoke, panel = VRFW.host.command(NOTICE, card)
    if type(base) ~= "number" or base == 0 or type(text_id) ~= "number" or text_id == 0 then
      return nil
    end
    local function name_of(holder)
      local name = VRFW.host.command(VRFW.commands.GET_CHARA_NAME_TEXT, holder)
      return type(name) == "string" and name or ""
    end
    local text = VRFW.text_fold.fill_template(VRFW.host.text(text_id), name_of(card), name_of(base))
    if text == "" then
      return nil
    end
    return { text = text, base = base, revoke_text = tonumber(revoke_text) or 0, revoke = tonumber(revoke) or 0,
      panel = panel == true }
  end

  -- The pair is undone: every lock and badge of this bank is asked again and the cards drawn again.
  local function pair_undone()
    lock.map, lock.missed = nil, false
    local badge = VictoryRoadDeluxe.partner_badge ~= nil and VictoryRoadDeluxe.partner_badge[STEM] or nil
    if badge ~= nil and type(badge.forget) == "function" then
      badge.forget()
    end
    local grid = VRFW.bank_set_grid
    if grid.on ~= nil then
      grid.refresh()
    elseif type(UpdateList) == "function" then
      UpdateList()
    end
  end

  -- True when the training window can train player `card` (the training is on and reads him).
  local function trainable(card)
    return TRAINING.INFO ~= nil and VRFW.host.command(TRAINING.INFO, card, 1) == true
  end

  -- The training window over the bank for player `card` wearing his locked set `set` (0 = his own card): what is trained
  -- there goes into that set when the wear ends (VRFW.team_loadout.set_wear), so the pair's stats follow it.
  local function train_locked_set(card, set)
    local TL = VRFW.team_loadout
    if set ~= 0 then
      local worn, why = TL.set_wear(card, set)
      if worn ~= true then
        log("train", VRFW.ids.hex_text(card), "set", set, "not worn:", tostring(why))
        VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32("sy0003"))
        return
      end
    end
    local opened = VRFW.menu_over.run({ menu = TRAINING.MENU, screen = VRFW.crc32(STEM),
      params = { { VictoryRoadDeluxe.training_keys.CHARA, card }, { TRAINING.DOCK_OK, TRAINING.NO_DOCK } } })
    if set ~= 0 then
      TL.set_wear(card, nil)
    end
    log("train", VRFW.ids.hex_text(card), "set", set, opened and "done" or "window never came up")
  end

  -- The notice window of `card` (inside the notice coroutine): the first button trains the locked set (Back closes),
  -- the revoke button undoes the pair; without either it is an OK notice.
  local function show_notice(card, n)
    local K = VRFW.bank_pick
    local held = locks()
    local set = held ~= nil and held[card] ~= nil and held[card].set or 0
    local opts = nil
    if n.panel then
      K.show_pair(PAIR_PANEL, n.base, card, 0, set)
      opts = { window = K.CONFIRM_WINDOW, object = n.base }
    end
    local train = trainable(card)
    if n.revoke == 0 and not train then
      VRFW.question.notice(n.text, opts)
      if n.panel then K.show_pair(nil) end
      return
    end
    opts = opts or {}
    opts.buttons = {train and TRAINING.BUTTON_TEXT or nil, n.revoke ~= 0 and n.revoke_text or nil}
    local _, chosen = VRFW.question.ask(n.text, opts)
    if n.panel then K.show_pair(nil) end
    if train and chosen == TRAIN_BUTTON then
      train_locked_set(card, set)
      return
    end
    if n.revoke == 0 or chosen ~= REVOKE_BUTTON then
      return
    end
    local done = VRFW.host.command(n.revoke, n.base) == true
    log("revoke", VRFW.ids.hex_text(n.base), VRFW.ids.hex_text(card), done and "done" or "REFUSED")
    if done then
      pair_undone()
    else
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32("sy0003"))
    end
  end

  -- A press on the locked set card (the grid played the refused sound): the lock notice.
  local function locked_press(entry)
    local card = entry.handle
    local n = notice_of(card)
    log("locked press", VRFW.ids.hex_text(card), n ~= nil and "notice" or "no notice text")
    if n ~= nil then
      VRFW.bank_set_grid.window(function()
        show_notice(card, n)
      end)
    end
  end

  -- The grid's rule: the locked set card is greyed and refused (not in the quick release mode: he may leave the club).
  local rule = {
    refused = function(entry)
      return list_mode() ~= QUICK_RELEASE_MODE and locked(entry)
    end,
    pressed = locked_press,
  }

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    lock.map, lock.missed = nil, false
    VRFW.bank_set_grid.refuse(ID, rule)
  end })
  -- a list drawn before the locks were answered is drawn again once they hold a locked card
  -- frame-calls: asks the locks only while a list was drawn before they answered; idle frames call nothing
  VRFW.host.on(STEM, "Step", { id = ID .. ".retry", phase = "after", fn = function()
    if lock.map == nil and lock.missed then
      local map = locks()
      if map ~= nil then
        lock.missed = false
        local grid = VRFW.bank_set_grid
        if next(map) ~= nil and grid.on ~= nil then
          grid.refresh()
        end
      end
    end
  end })
  -- «Add to an empty slot» with the locked set (the set card picked on the grid; none = his own card) finds no slot.
  VRFW.host.on(STEM, "SearchEmptyFormationPosition", { id = ID .. ".no_slot", phase = "around", fn = function(game_search, card, ...)
    local chosen = VRFW.bank_set_grid.chosen_card()
    if chosen == nil or chosen.handle ~= card then
      chosen = { handle = card, base = true }
    end
    if locked(chosen) then
      return NO_POSITION, NO_FORMATION
    end
    return game_search(card, ...)
  end })
end
