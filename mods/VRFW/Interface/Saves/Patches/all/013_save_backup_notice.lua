-- lua_patch.scope: every (wraps Step at load to show its notice in any menu)

-- Save backup notice (VRFW save backups): an OK window when a slot was restored, could not be restored, is damaged,
-- came back older or was not stored; after a restore the player can take it back.
do
  local UNDO = VRFW.commands.VRFW_BACKUP_UNDO               -- (slot) -> true when the undo is made at the next start
  local TEXT_GET = VRFW.commands.TEXT_GET
  local TEXT_PREFIX = "vrfw_backup_"
  local UNDO_ASK, UNDO_QUEUED = "undo_ask", "undo_queued"

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW save_backup_notice")
    logger(...)
  end

  -- text row `word` with {slot} and {date} filled; "" when the row is missing
  local function text_of(word, slot, date)
    local t = VRFW.host.command(TEXT_GET, VRFW.crc32(TEXT_PREFIX .. word))
    if type(t) ~= "string" then
      return ""
    end
    t = t:gsub("{slot}", function() return tostring(slot) end)
    return (t:gsub("{date}", function() return type(date) == "string" and date or "" end))
  end

  -- the notice, then the undo question of a restore
  local function show(text, slot, can_undo)
    VRFW.question.notice(text)
    local ask = can_undo and text_of(UNDO_ASK, slot) or ""
    if ask == "" or not VRFW.question.ask(ask) then
      return
    end
    local queued = VRFW.host.command(UNDO, slot) == true
    log("undo of slot " .. tostring(slot) .. ": " .. tostring(queued))
    if queued then
      VRFW.question.notice(text_of(UNDO_QUEUED, slot))
    end
  end

  -- What shows notice `n`: the text row of its word for the slot, with the undo question when the restore can be undone.
  local function backup_window(n, word, slot, date, can_undo)
    slot = type(slot) == "number" and math.floor(slot) or 0
    local text = text_of(word, slot, date)
    if text == "" then
      log("notice " .. tostring(n) .. ": no text row for " .. word)
      return nil
    end
    log("notice " .. tostring(n) .. " shown: " .. word .. " slot " .. tostring(slot))
    return function() show(text, slot, can_undo == true) end
  end

  local notices = {
    pending = VRFW.commands.VRFW_BACKUP_NOTICE,     -- -> number (0 = none), word, slot, date, can be undone
    take = VRFW.commands.VRFW_BACKUP_NOTICE_TAKE,   -- (number) -> true for the one VM that shows it
    open = backup_window,
    log = log,
  }
  VRFW.pending_notice.on_open("VRFW.save_backup_notice", notices)
end
