-- lua_patch.scope: menus (wraps Step at load to show its notice in any menu)

-- Native online notice (VRFW): after the content handshake of a room of the game's own online, one OK window per notice, in order: the mods differ, the same mods numbered their content differently, the room is refused, the other player's mods are unknown, this guest plays with the room host's settings, or restart rows or hand-edited [config] settings differ from the other player's.
do
  local TEXT_GET = VRFW.commands.TEXT_GET
  local TEXT_PREFIX = "vrfw_native_online_"

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("VRFW native_online_notice")
    logger(...)
  end

  -- The detail lines with every `#<text id>` (an option row's label, its values) in the player's language.
  local function detail(lines)
    if type(lines) ~= "string" or lines == "" then
      return ""
    end
    return (lines:gsub("#(%d+)", function(id)
      local text = VRFW.host.command(TEXT_GET, tonumber(id))
      return type(text) == "string" and text ~= "" and text or nil
    end))
  end

  -- The text row of a notice: `host_settings` with no differing row has its own row.
  local function row_of(kind, count)
    if kind == "host_settings" and count == 0 then
      return TEXT_PREFIX .. "host_settings_same"
    end
    return TEXT_PREFIX .. kind
  end

  --- VRFW.native_online.notice_text(kind, count, lines): the text of a notice of kind `kind` with its detail lines, "" without a text row. Call: in a handler.
  function VRFW.native_online.notice_text(kind, count, lines)
    local text = VRFW.host.text(row_of(kind, count))
    if text == "" then
      return ""
    end
    text = VRFW.text_fold.fill_template(text, count)
    local more = detail(lines)
    return more ~= "" and text .. "\n" .. more or text
  end

  -- What shows notice `n` of kind `kind`.
  local function notice_window(n, kind, count, lines)
    count = type(count) == "number" and count or 0
    local text = VRFW.native_online.notice_text(kind, count, lines)
    if text == "" then
      log("notice " .. tostring(n) .. ": no text row for " .. tostring(kind))
      return nil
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
