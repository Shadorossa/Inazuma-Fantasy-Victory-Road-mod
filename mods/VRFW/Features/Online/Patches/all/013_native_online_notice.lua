-- lua_patch.scope: every (wraps Step at load to show its notice in any menu)

-- Native online notice (VRFW): after the content handshake of a room of the game's own online, one OK window per notice, in order: the mods differ, the other player's mods are unknown, this guest plays with the room host's settings, or restart rows differ from the other player's.
do
  local TEXT_GET = VRFW.commands.TEXT_GET
  local TEXT_PREFIX = "vrfw_native_online_"
  -- The detail line that stands for «the same mods, other content ids».
  local IDS_LINE = "ids"

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW native_online_notice")
    logger(...)
  end

  -- The detail lines with the id table line and the option row labels (`#<text id>`) in the player's language.
  local function detail(lines)
    if type(lines) ~= "string" or lines == "" then
      return ""
    end
    local out = {}
    for line in lines:gmatch("[^\n]+") do
      local text_id = tonumber(line:match("^#(%d+)$"))
      if line == IDS_LINE then
        out[#out + 1] = VRFW.host.text(TEXT_PREFIX .. "ids_differ")
      elseif text_id then
        -- an option row's label, by its text id
        local label = VRFW.host.command(TEXT_GET, text_id)
        out[#out + 1] = type(label) == "string" and label ~= "" and label or line
      else
        out[#out + 1] = line
      end
    end
    return table.concat(out, "\n")
  end

  -- The text row of a notice: `host_settings` with no differing row has its own row.
  local function row_of(kind, count)
    if kind == "host_settings" and count == 0 then
      return TEXT_PREFIX .. "host_settings_same"
    end
    return TEXT_PREFIX .. kind
  end

  -- What shows notice `n` of kind `kind`.
  local function notice_window(n, kind, count, lines)
    count = type(count) == "number" and count or 0
    local text = VRFW.host.text(row_of(kind, count))
    if text == "" then
      log("notice " .. tostring(n) .. ": no text row for " .. tostring(kind))
      return nil
    end
    text = VRFW.text_fold.fill_template(text, count)
    local more = detail(lines)
    if more ~= "" then
      text = text .. "\n" .. more
    end
    log("notice " .. tostring(n) .. " shown: " .. tostring(kind) .. " " .. tostring(count))
    return function() VRFW.question.notice(text) end
  end

  local notices = {
    pending = VRFW.commands.VRFW_NATIVE_ONLINE_NOTICE,     -- -> number (0 = none), kind, count, lines
    take = VRFW.commands.VRFW_NATIVE_ONLINE_NOTICE_TAKE,   -- (number) -> true for the one VM that shows it
    open = notice_window,
    log = log,
  }
  VRFW.pending_notice.on_open("VRFW.native_online_notice", notices)
end
