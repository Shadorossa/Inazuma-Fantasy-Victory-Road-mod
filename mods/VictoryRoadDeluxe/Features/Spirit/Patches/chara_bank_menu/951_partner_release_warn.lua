-- The bank's release questions warn before a Mix partner leaves the club (owner 2026-12-21, rule 12 of
-- docs/plans/bank-sets.md §5b): the retail question of one card (OpenCharaBankRemoveConfirm) and of the quick release
-- list's picked cards (OpenAllRemoveConfirmDialog) gain a line per pair the release undoes, the pair's own lock notice
-- («Axel lends their miximax power to Mark.»). The question is the game's own window (MESSAGE_OPEN); nothing else of it
-- changes. Once the card is gone the pairs are undone by the partner sweep (Scripts/partner_gone.lua). Definitions only
-- at load; the locks are asked only when a release question opens.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.partner_release_warn == nil and VRFW.host.stem() ~= nil then
  local STEM = VRFW.host.stem()   -- this folder's menu: the team dock's player bank
  local ID = "VictoryRoadDeluxe.partner_release_warn"
  local C = {
    MESSAGE_OPEN = VRFW.commands.MESSAGE_OPEN,    -- (text, ...): the game's question window
    PICKED = VRFW.commands.BANK_RELEASE_PICKED,   -- (card) -> true when the quick release list has picked the card
  }
  local HEADER = VRFW.crc32("VictoryRoadDeluxe.PartnerReleaseLoses")

  local warn = { lines = nil }
  VictoryRoadDeluxe.partner_release_warn = warn

  local log = VRFW.logger.new("VictoryRoadDeluxe partner release warn")

  -- The warning of cards `cards` (handles): the header and each pair's lock notice, nil when none is a locked partner.
  local function warning(cards)
    local locks = VictoryRoadDeluxe.partner_locks
    local map = locks.read()
    if map == nil then
      return nil
    end
    local lines = {}
    for _, card in ipairs(cards) do
      for set in pairs(map[card] or {}) do
        local n = locks.notice(card, set)
        if n ~= nil then
          lines[#lines + 1] = n.text
        end
      end
    end
    if #lines == 0 then
      return nil
    end
    log("release undoes", #lines, "pair(s)")
    return VRFW.host.text(HEADER) .. "\n" .. table.concat(lines, "\n")
  end

  VRFW.host.on(STEM, "OnInit", { id = ID .. ".init", phase = "before", fn = function()
    warn.lines = nil
  end })
  -- one card: the card the question names
  VRFW.host.on(STEM, "OpenCharaBankRemoveConfirm", { id = ID .. ".one", phase = "before", fn = function(card)
    warn.lines = type(card) == "number" and card ~= 0 and warning({ card }) or nil
  end })
  -- the quick release list: each locked partner it has picked
  VRFW.host.on(STEM, "OpenAllRemoveConfirmDialog", { id = ID .. ".picked", phase = "before", fn = function()
    warn.lines = nil
    local map = VictoryRoadDeluxe.partner_locks.read()
    local picked = {}
    for card in pairs(map or {}) do
      if VRFW.host.command(C.PICKED, card) == true then
        picked[#picked + 1] = card
      end
    end
    if #picked > 0 then
      warn.lines = warning(picked)
    end
  end })
  -- the question both open next takes the warning under its own text
  VRFW.host.hook_command(C.MESSAGE_OPEN, function(nxt, id, text, ...)
    local lines = warn.lines
    warn.lines = nil
    if lines ~= nil and type(text) == "string" then
      text = text .. "\n" .. lines
    end
    return nxt(id, text, ...)
  end, ID .. ".question")
end
