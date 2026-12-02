-- lua_patch.scope: every (wraps Step at load: each menu asks once, when it opens, for its notice)

-- Hidden card box notice (docs/framework/card-box.md): an OK window when cards that may come back from the box wait
-- there because the bank is full.
do
  local TEXT_GET = VRFW.commands.TEXT_GET
  local TEXT_BANK_FULL = "vrfw_card_box_bank_full"   -- {n} = cards waiting

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW card_box_notice")
    logger(...)
  end

  -- What shows notice `n`: the bank-full window for `cards` cards; nil when its text row is missing.
  local function bank_full_window(n, word, slot, cards)
    local text = VRFW.host.command(TEXT_GET, VRFW.crc32(TEXT_BANK_FULL))
    if type(text) ~= "string" or word ~= "bank_full" then
      log("notice " .. tostring(n) .. ": no text row for " .. tostring(word))
      return nil
    end
    text = text:gsub("{n}", function() return tostring(cards) end)
    log("notice " .. tostring(n) .. " shown: slot " .. tostring(slot) .. ", " .. tostring(cards) .. " cards wait")
    return function() VRFW.question.notice(text) end
  end

  local notices = {
    pending = VRFW.commands.VRFW_CARD_BOX_NOTICE,     -- -> number (0 = none), "bank_full", slot, cards
    take = VRFW.commands.VRFW_CARD_BOX_NOTICE_TAKE,   -- (number) -> true for the one VM that shows it
    open = bank_full_window,
    log = log,
  }
  -- the notice waits from the slot's read: each menu asks once when it opens, no poll
  VRFW.pending_notice.on_open("VRFW.card_box_notice", notices)
end
