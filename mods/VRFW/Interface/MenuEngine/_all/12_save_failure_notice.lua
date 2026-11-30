-- lua_patch.scope: every (wraps Step at load to show its notice in any menu)

-- Save failure notice (VRFW save engine): an OK window when saved data could not be written.
do
  local TEXT_GET = VRFW.commands.TEXT_GET
  local TEXT_PREFIX = "vrfw_save_failed_"

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW save_failure_notice")
    logger(...)
  end

  local function text_of(id)
    local t = VRFW.host.command(TEXT_GET, VRFW.crc32(id))
    return type(t) == "string" and t or ""
  end

  -- What shows notice `n`: the text of its reason, or the text of any other reason when that row is missing.
  local function failure_window(n, reason, drive)
    local text = text_of(TEXT_PREFIX .. reason)
    if text == "" then
      text = text_of(TEXT_PREFIX .. "other")
    end
    if text == "" then
      log("notice " .. tostring(n) .. ": no text row for " .. reason)
      return nil
    end
    text = text:gsub("{drive}", function() return type(drive) == "string" and drive or "" end)
    log("notice " .. tostring(n) .. " shown: " .. reason .. " " .. tostring(drive))
    return function() VRFW.question.notice(text) end
  end

  local notices = {
    pending = VRFW.commands.VRFW_SAVE_FAILURE,     -- -> number (0 = none), reason, drive
    take = VRFW.commands.VRFW_SAVE_FAILURE_TAKE,   -- (number) -> true for the one VM that shows it
    open = failure_window,
    log = log,
  }
  VRFW.pending_notice.on_open("VRFW.save_failure_notice", notices)
end
