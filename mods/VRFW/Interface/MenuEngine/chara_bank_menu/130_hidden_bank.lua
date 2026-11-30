-- The hidden bank (docs/framework/card-box.md §4b): while the game's bank shows the box's cards (CMND_VRFW_CARD_BOX_BANK_ACTIVE),
-- Accept on a card tells how it comes back instead of opening the command popup, and every action that would change a
-- team or the bank (formation, member change and move modes, multi release, release) is refused. Everything else is the
-- retail bank. Defines handlers only: no engine call at load time.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.hidden_bank == nil then
  local STEM = VRFW.host.script()
  local ID = "VRFW.hidden_bank"
  local Cmd = VRFW.commands
  local H = {
    TEXT = { HIDDEN_NOTE = "vrfw_card_box_hidden_note" },
    SOUND_ACCEPT = VRFW.crc32("sy0000"),
    SOUND_REFUSE = VRFW.crc32("sy0003"),
    -- The retail select modes (chara_bank_menu n18) that change a team or the bank: 1 member exchange, 2 member change,
    -- 3 move to the club room, 5 multiple release. Mode 0 is the list and 4 the list's rebuild.
    TEAM_MODES = { [1] = true, [2] = true, [3] = true, [5] = true },
    -- Outermost on the popup opener: before the mods' own popups.
    PRIORITY = VRFW.host.OUTER,
    pending = false,
    logger = nil,
  }
  VRFW.hidden_bank = H

  local function log(...)
    H.logger = H.logger or VRFW.logger.new("VRFW hidden bank")
    H.logger(...)
  end

  local function active()
    return VRFW.host.command(Cmd.VRFW_CARD_BOX_BANK_ACTIVE) == true
  end

  local function sound(id)
    funcLuaCommand(Cmd.SND_PLAY_SE, id)
  end

  local function text(key)
    local s = VRFW.host.command(Cmd.TEXT_GET, VRFW.crc32(key))
    return type(s) == "string" and s or key
  end

  -- Accept on the focused card: every boxed card is one an option hides, and it comes back by itself.
  local function note()
    local handle = GetSelectedCharaStHdlInList()
    if type(VRFW.host.command(Cmd.VRFW_CARD_BOX_BANK_CARD, handle)) ~= "string" then
      sound(H.SOUND_REFUSE)
      return
    end
    sound(H.SOUND_ACCEPT)
    SetCharaBankInputEnabled(false)
    local ok, why = pcall(VRFW.question.notice, text(H.TEXT.HIDDEN_NOTE))
    SetCharaBankInputEnabled(true)
    if not ok then
      log("the note failed:", tostring(why))
    end
  end

  -- Accept on a card opens the command popup: in the hidden bank it tells how the card comes back.
  VRFW.host.on(STEM, "OpenCharaBankSubWindow", { id = ID .. ".note", phase = "around", priority = H.PRIORITY, fn = function(nxt, ...)
    if not active() then
      return nxt(...)
    end
    if coroutine.running() == nil then
      H.pending = true
      return
    end
    note()
  end })

  -- A note asked outside a coroutine runs at the next step.
  -- frame-calls: shows the note only when one was asked (H.pending); idle frames call nothing
  VRFW.host.on(STEM, "Step", { id = ID .. ".step", phase = "before", fn = function()
    if H.pending and coroutine.running() ~= nil then
      H.pending = false
      if active() then
        note()
      end
    end
  end })

  -- The actions that would change a team or the bank are refused while the bank shows the box's cards.
  local function refused(nxt, ...)
    if active() then
      sound(H.SOUND_REFUSE)
      return
    end
    return nxt(...)
  end
  for _, point in ipairs({ "OpenTeamDockSubWindow", "SwitchToFormationUIFromList", "RemoveCharaFromCharaBank", "OpenCharaBankRemoveConfirm" }) do
    VRFW.host.on(STEM, point, { id = ID .. "." .. point, phase = "around", priority = H.PRIORITY, fn = refused })
  end
  VRFW.host.on(STEM, "ChangeSelectMode", { id = ID .. ".modes", phase = "around", priority = H.PRIORITY, fn = function(nxt, mode, ...)
    if H.TEAM_MODES[mode] and active() then
      sound(H.SOUND_REFUSE)
      return
    end
    return nxt(mode, ...)
  end })
end
