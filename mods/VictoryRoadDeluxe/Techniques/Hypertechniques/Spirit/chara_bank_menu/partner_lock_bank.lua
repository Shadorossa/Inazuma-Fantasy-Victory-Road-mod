-- The partner locks in the team dock's player bank (Scripts/partner_lock.lua): the partner of a Mix pair is greyed and disabled, «Add to an empty slot» finds no slot for him, and a press on him plays the refused sound and names his base and pairing system in a notice. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_lock_bank == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()   -- this folder's menu: the team dock's player bank
  local ID = "VictoryRoadDeluxe.partner_lock_bank"
  local LOCKS = VRFW.crc32("CMND_VICTORYROADDELUXE_PARTNER_LOCKS")   -- () -> { { card, base, sprite, textId, text }, ... }
  local NOTICE = VRFW.crc32("CMND_VICTORYROADDELUXE_PARTNER_LOCK_NOTICE")   -- (card) -> base (0 = free), notice text id
  local LIST = VRFW.crc32("team14_01_chara_bank_list")   -- the bank's card list layer
  local SE_REFUSED = VRFW.crc32("sy0003")                -- the refused sound
  -- The bank's multi-select «quick release» list mode (its local n18): a locked partner may still leave the club there.
  local QUICK_RELEASE_MODE = 5
  -- What SearchEmptyFormationPosition answers when there is no slot.
  local NO_POSITION, NO_FORMATION = -1, 255

  local lock = { map = nil, missed = false, co = nil }
  VictoryRoadDeluxe.partner_lock_bank = lock

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VictoryRoadDeluxe partner lock bank")
    logger(...)
  end

  -- card -> its base; nil while the locks are not answered yet (asked again from Step)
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
        map[e[1]] = e[2] or 0
        count = count + 1
      end
    end
    lock.map = map
    log("locks", count)
    return map
  end

  local function locked(card)
    local map = type(card) == "number" and card ~= 0 and locks() or nil
    return map ~= nil and map[card] ~= nil
  end

  -- the bank's list mode, nil while the framework host cannot read it
  local function list_mode()
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[STEM] or nil
    local ok, mode = pcall(function() return host.L.n18 end)
    return ok and mode or nil
  end

  -- The lock notice of `card` with the partner's and the base's names, or "" when the card is free or the text is missing.
  local function notice_text(card)
    local base, text_id = VRFW.host.command(NOTICE, card)
    if type(base) ~= "number" or base == 0 or type(text_id) ~= "number" or text_id == 0 then
      return ""
    end
    local text = VRFW.host.command(VRFW.commands.TEXT_GET, text_id)
    if type(text) ~= "string" then
      return ""
    end
    for tag, holder in pairs({ NAME = card, BASE = base }) do
      local name = VRFW.host.command(VRFW.commands.GET_CHARA_NAME_TEXT, holder)
      local value = type(name) == "string" and name or ""
      text = text:gsub("<" .. tag .. ">", function() return value end)
    end
    return text
  end

  -- A press on a locked partner of the list: the refused sound and the lock notice (answers true when handled).
  local function locked_press(layer)
    if layer ~= LIST or list_mode() == QUICK_RELEASE_MODE then
      return false
    end
    local card = GetSelectedCharaStHdlInList()
    if not locked(card) then
      return false
    end
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, SE_REFUSED)
    local text = notice_text(card)
    log("locked press", VRFW.ids.hex_text(card), text ~= "" and "notice" or "no notice text")
    if text ~= "" and lock.co == nil then
      lock.co = coroutine.create(function()
        VRFW.question.notice(text)
      end)
    end
    return true
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    lock.map, lock.missed, lock.co = nil, false, nil
  end })
  VRFW.host.on(STEM, "OnEnter", { id = ID .. ".enter", phase = "around", fn = function(game_enter, layer, ...)
    if lock.co ~= nil or locked_press(layer) then
      return 1
    end
    return game_enter(layer, ...)
  end })
  VRFW.host.on(STEM, "OnDecideFocus", { id = ID .. ".decide", phase = "around", fn = function(game_decide, layer, ...)
    if lock.co ~= nil or locked_press(layer) then
      return
    end
    return game_decide(layer, ...)
  end })
  -- The lock notice runs from Step until its window closes.
  VRFW.host.on(STEM, "Step", { id = ID .. ".notice", phase = "after", fn = function()
    local co = lock.co
    if co == nil then
      return
    end
    local ok, err = coroutine.resume(co)
    if not ok then
      log("notice error", tostring(err))
      lock.co = nil
    elseif coroutine.status(co) == "dead" then
      lock.co = nil
    end
  end })
  -- a list drawn before the locks were answered is drawn again once they hold a locked card
  -- frame-calls: asks the locks only while a list was drawn before they answered; idle frames call nothing
  VRFW.host.on(STEM, "Step", { id = ID .. ".retry", phase = "after", fn = function()
    if lock.map == nil and lock.missed then
      local map = locks()
      if map ~= nil then
        lock.missed = false
        if next(map) ~= nil and type(UpdateList) == "function" then
          pcall(UpdateList)
        end
      end
    end
  end })
  -- the partner is disabled (the bank greys him through this)
  VRFW.host.on(STEM, "IsBankCharaEnabled", { id = ID .. ".disabled", phase = "around", fn = function(game_enabled, card, ...)
    if list_mode() ~= QUICK_RELEASE_MODE and locked(card) then
      return false
    end
    return game_enabled(card, ...)
  end })
  VRFW.host.on(STEM, "SearchEmptyFormationPosition", { id = ID .. ".no_slot", phase = "around", fn = function(game_search, card, ...)
    if locked(card) then
      return NO_POSITION, NO_FORMATION
    end
    return game_search(card, ...)
  end })
end
