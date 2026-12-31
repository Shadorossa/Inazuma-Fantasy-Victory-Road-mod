-- lua_patch.scope: used
-- The locked Mix partners (Features/Spirit/Scripts: CMND_VICTORYROADDELUXE_PARTNER_LOCKS) by card, read the same way by
-- the bank badge (bank_badge/950_partner_badge.lua) and the bank's lock (chara_bank_menu/950_partner_lock_bank.lua).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_locks == nil then
  local P = {}
  VictoryRoadDeluxe.partner_locks = P

  --- card -> { [set] = { base, base_set, sprite, text_id, text, set, status, status_team } } of every locked partner set
  --- (`status`, `status_team`: the status badge of the pair's system and its in-team form, 0 = none; `set`: the build
  --- slot of his card the pair locks, 0 = his own card, only for a pair that names no set: the change mode; `base_set`
  --- the base's set that holds the pair); nil while the command does not answer yet. Answers the count of locks too.
  function P.read()
    local list = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCKS)
    if type(list) ~= "table" then
      return nil, 0
    end
    local map, count = {}, 0
    for _, e in pairs(list) do
      if type(e) == "table" and type(e[1]) == "number" and e[1] ~= 0 then
        local set = type(e[6]) == "number" and e[6] or 0
        local sets = map[e[1]] or {}
        sets[set] = { base = e[2] or 0, sprite = e[3] or 0, text_id = e[4] or 0, text = e[5], set = set,
          base_set = type(e[7]) == "number" and e[7] or 0, status = e[8] or 0, status_team = e[9] or 0 }
        map[e[1]] = sets
        count = count + 1
      end
    end
    return map, count
  end

  local UNNAMED_TEAM = VRFW.crc32("VictoryRoadDeluxe.CardBuildDockUnnamed")   -- {1} = the team's number

  -- The team that plays set `set` of card `holder` now, so the player knows where the pair is: { name, emblem (0 = no
  -- crest), others (how many more teams play it) }; nil when none does or the pair names no set.
  local function team_of(holder, set)
    if set == 0 then
      return nil
    end
    for _, build in ipairs(VRFW.team_loadout.sets(holder)) do
      if build.slot == set then
        local number = build.teams[1]
        if number == nil then
          return nil
        end
        return { name = VRFW.team_loadout.dock_name(number)
            or VRFW.text_fold.fill_template(VRFW.host.text(UNNAMED_TEAM), tostring(number)),
          emblem = VRFW.team_loadout.dock_emblem(number) or 0, others = #build.teams - 1 }
      end
    end
    return nil
  end

  --- The lock notice of set `set` of card `card` (CMND_VICTORYROADDELUXE_PARTNER_LOCK_NOTICE): { text (the partner's
  --- and the base's names filled in), base, base_set, team (who plays the pair's set: team_of), revoke_text, revoke (the
  --- command (base, base set) -> ok that undoes the pair; 0 = none), panel }, or nil when that set is free or the text is missing.
  function P.notice(card, set)
    local base, text_id, revoke_text, revoke, panel, base_set =
      VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_PARTNER_LOCK_NOTICE, card, set)
    if type(base) ~= "number" or base == 0 or type(text_id) ~= "number" or text_id == 0 then
      return nil
    end
    local function name_of(holder)
      local name = VRFW.host.command(VRFW.commands.GET_CHARA_NAME_TEXT, holder)
      return type(name) == "string" and name or ""
    end
    base_set = tonumber(base_set) or 0
    local text = VRFW.text_fold.fill_template(VRFW.host.text(text_id), name_of(card), name_of(base))
    if text == "" then
      return nil
    end
    return { text = text, base = base, base_set = base_set, team = team_of(base, base_set),
      revoke_text = tonumber(revoke_text) or 0, revoke = tonumber(revoke) or 0, panel = panel == true }
  end

  local TRAIN_BUTTON, REVOKE_BUTTON = 0, 1              -- VRFW.question.ask's first and second buttons
  -- The skill board's training mode (Features/SkillBoard, parts/training_mode.lua) opened on the locked set (owner
  -- 2026-12-05: the locked set is opened only to be trained, never placed): its «Train» text and its commands.
  local TRAINING = {
    MENU = "victoryroaddeluxe_skill_board_menu",
    BUTTON_TEXT = VRFW.crc32("VictoryRoadDeluxe.SkillBoardTrainingButton"),
    INFO = VRFW.commands.VICTORYROADDELUXE_TRAINING_INFO,   -- (handle, fresh) -> true, ... | false, why
  }
  local log = VRFW.logger.new("VictoryRoadDeluxe partner locks")

  -- True when the training mode can train player `card` here: it reads him, and the skill board is not already open
  -- under this bank (the partner pick of a miximax made on it: the board cannot open over itself).
  local function trainable(card)
    if TRAINING.INFO == nil or VRFW.host.command(TRAINING.INFO, card, 1) ~= true then
      return false
    end
    return VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, VRFW.crc32(TRAINING.MENU)) ~= true
  end

  -- The skill board's training mode over bank `stem` for player `card` alone (no dock walk) wearing his locked set `set`
  -- (0 = his own card): what is trained there goes into that set when the wear ends (VRFW.team_loadout.set_wear), so
  -- the pair's stats follow it.
  local function train_locked_set(stem, card, set)
    local TL = VRFW.team_loadout
    if set ~= 0 then
      local worn, why = TL.set_wear(card, set)
      if worn ~= true then
        log("train", VRFW.ids.hex_text(card), "set", set, "not worn:", tostring(why))
        VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32("sy0003"))
        return
      end
    end
    local K = VictoryRoadDeluxe.training_keys
    local opened = VRFW.menu_over.run({ menu = TRAINING.MENU, screen = VRFW.crc32(stem),
      params = { { K.PLAYER, card }, { K.MEMBER_LIST, false }, { K.TRAINING, true } } })
    if set ~= 0 then
      TL.set_wear(card, nil)
    end
    log("train", VRFW.ids.hex_text(card), "set", set, opened and "done" or "skill board never came up")
  end

  --- The lock notice `n` (P.notice) of set `set` of `card` in bank `stem` (inside a window coroutine), the one dialog of
  --- every bank and of the skill board (owner 2026-12-15: the team dock's bank and the partner pick alike; 2026-12-16: the
  --- board, for a player who is a partner himself): the pair panel
  --- over the text when its system shows one (VictoryRoadDeluxe.pair_dialog), «Train» (the locked set in the training
  --- mode) and «Revoke» (undoes the pair; `on_undone()` then draws the bank again); without either it is an OK notice.
  function P.show_notice(stem, card, set, n, on_undone)
    local dialog = VictoryRoadDeluxe.pair_dialog
    local pair = n.panel and { base = n.base, card = card, move = 0, set = set, team = n.team } or nil
    local train = trainable(card)
    if n.revoke == 0 and not train then
      if pair ~= nil then
        dialog.notice(n.text, pair)
      else
        VRFW.question.notice(n.text)
      end
      return
    end
    local buttons = {train and TRAINING.BUTTON_TEXT or nil, n.revoke ~= 0 and n.revoke_text or nil}
    local _, chosen
    if pair ~= nil then
      _, chosen = dialog.ask(n.text, pair, buttons)
    else
      _, chosen = VRFW.question.ask(n.text, { buttons = buttons })
    end
    if train and chosen == TRAIN_BUTTON then
      train_locked_set(stem, card, set)
      return
    end
    if n.revoke == 0 or chosen ~= REVOKE_BUTTON then
      return
    end
    local done, own_build = VRFW.host.command(n.revoke, n.base, n.base_set)
    done = done == true
    if done and VictoryRoadDeluxe.card_builds ~= nil then VictoryRoadDeluxe.card_builds.keep_extra(n.base, own_build) end
    log("revoke", VRFW.ids.hex_text(n.base), "set", n.base_set, VRFW.ids.hex_text(card), "set", set, done and "done" or "REFUSED")
    if done then
      if on_undone ~= nil then on_undone() end
    else
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32("sy0003"))
    end
  end

  --- The lock of grid entry `entry` (a set card { handle, set } / his own card { handle, base = true } of
  --- VRFW.bank_set_grid; nil = card `card` on the full bank) in `map` (P.read): the lock of that set, his own card's on
  --- the full bank or on his own grid card. nil = free.
  function P.of(map, card, entry)
    local sets = map ~= nil and type(card) == "number" and card ~= 0 and map[card] or nil
    if sets == nil then
      return nil
    end
    if entry == nil or entry.base == true then
      return sets[0]
    end
    return entry.set ~= nil and sets[entry.set.slot] or nil
  end
end
