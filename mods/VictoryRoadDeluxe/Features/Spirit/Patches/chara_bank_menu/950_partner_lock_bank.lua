-- The partner locks in the team dock's player bank (Scripts/partner_lock.lua): the lock is the partner's set the Mix pair was made with (owner 2026-12-02; one player may be the partner of several bases, each with another set, owner 2026-12-15), so on the full bank he is free; on his set grid (VRFW.bank_set_grid) only that set's card is greyed and a press on it plays the refused sound and names his base and pairing system in a notice; «Add to an empty slot» finds no slot for that set. The notice is the shared lock notice (Patches/all/100_partner_locks.lua show_notice: «Train», «Revoke» and the pair panel); a revoke draws the bank again. Definitions only at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_lock_bank == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()   -- this folder's menu: the team dock's player bank
  local ID = "VictoryRoadDeluxe.partner_lock_bank"
  -- The bank's multi-select «quick release» list mode (its local n18): a locked partner may still leave the club there.
  local QUICK_RELEASE_MODE = 5
  -- What SearchEmptyFormationPosition answers when there is no slot.
  local NO_POSITION, NO_FORMATION = -1, 255

  local lock = { map = nil, missed = false }
  VictoryRoadDeluxe.partner_lock_bank = lock

  local log = VRFW.logger.new("VictoryRoadDeluxe partner lock bank")

  -- card -> { [set] = { base, base_set, ... } } (VictoryRoadDeluxe.partner_locks.read); nil while the locks are not
  -- answered yet (asked again from Step)
  local function locks()
    if lock.map ~= nil then
      return lock.map
    end
    local map, count = VictoryRoadDeluxe.partner_locks.read()
    if map == nil then
      lock.missed = true
      return nil
    end
    lock.map = map
    log("locks", count)
    return map
  end

  -- The lock of set grid entry `entry` ({ handle, set } / { handle, base = true }), nil when that set is free.
  local function lock_of(entry)
    if entry == nil or type(entry.handle) ~= "number" or entry.handle == 0 then
      return nil
    end
    return VictoryRoadDeluxe.partner_locks.of(locks(), entry.handle, entry)
  end

  -- True when set grid entry `entry` is a locked set of its player.
  local function locked(entry)
    return lock_of(entry) ~= nil
  end

  -- the bank's list mode, nil while the framework host cannot read it
  local function list_mode()
    return VRFW.host.local_value(STEM, "n18")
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

  -- A press on a locked set card (the grid played the refused sound): the lock notice of that set.
  local function locked_press(entry)
    local card, e = entry.handle, lock_of(entry)
    local set = e ~= nil and e.set or 0
    local n = VictoryRoadDeluxe.partner_locks.notice(card, set)
    log("locked press", VRFW.ids.hex_text(card), "set", set, n ~= nil and "notice" or "no notice text")
    if n ~= nil then
      VRFW.bank_set_grid.window(function()
        VictoryRoadDeluxe.partner_locks.show_notice(STEM, card, set, n, pair_undone)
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
