-- lua_patch.scope: lazy

if VRFW.question == nil then
  local Q = {
    OPEN = VRFW.commands.MESSAGE_OPEN,      -- (text, …) the general window
    KIND = VRFW.commands.MESSAGE_BUTTONS,      -- (kind, 0): 1 = one button, 2 = yes / no
    RESULT = 1523741473,
    -- Set by the general window when Back closed it (general_window/125_window_buttons.lua): a closed window, never a button.
    CANCELLED = VRFW.crc32("vrfw_window_cancelled"),
    GONE = VRFW.commands.GENERAL_WINDOW_GONE,   -- () -> true when no general window is open
    BUSY = 898725220,       -- () -> true while a general window opens or closes
    TEXT = VRFW.commands.TEXT_GET,
    JOIN = 3451366411,
    LAST = 2936921468,
    MORE = 1854178976,      -- VRFW.Text.ListMore: the last line of a cut list ("… and %s more")
    LINE_UNITS = 64,        -- The widest line (text_fold units) the general window draws at full size; retail system_text keeps 99 % of its lines under 80 and the window squeezes the whole text when one line is wider.
    FREE_WAIT = 300,
    UP_WAIT = 90,           -- frames for this window to come up
    MAX_WAIT = 108000,      -- frames an open window is waited for (30 minutes)
    SCREEN_BLACK = 2259183189, -- (true) -> true while the screen fade holds black
    SCREEN_FADE = 3085729424,
    BRIGHT_FADE = VRFW.commands.FADE,   -- (0 = back in, seconds) the bright fade
    IS_FADE = VRFW.commands.BRIGHT_IS_FADE,
    FADE_TIME = 0.3,        -- Seconds of the fade back in.
    FADE_WAIT = 60,         -- Frames that fade is waited for.
    ITEM_GET_TEXT = VRFW.name_ids.sysmes_item_get,
    ITEM_GET_WINDOW = 11,
    -- The game's text keyboard (keyboard_input_menu) as the save slot screen's rename opens it: tries to open it, frames
    -- each try waits for it, the characters a name keeps by default.
    KEYBOARD_TRIES = 2,
    KEYBOARD_WAIT = 10,
    NAME_MAX = 20,
  }
  --- Game dialog windows: ask, notice, item_get, list, name (the text keyboard). Call only from OnInit, Step or another callback.
  VRFW.question = Q
  local log = VRFW.logger.new("VRFW question")
  local NO_OPTIONS = {}

  local call = VRFW.host.command

  local function free()
    for _ = 1, Q.FREE_WAIT do
      if call(Q.GONE) == true and call(Q.BUSY) ~= true then
        return true
      end
      coroutine.yield()
    end
    log("an earlier window is still open: opening anyway")
    return false
  end

  --- Internal: Fades the screen back in when it is held black; answers true when it did.
  function Q.uncover()
    if call(Q.SCREEN_BLACK, true) ~= true then
      return false
    end
    call(Q.SCREEN_FADE, 0, Q.FADE_TIME)
    call(Q.BRIGHT_FADE, 0, Q.FADE_TIME)
    log("screen black before a window: faded back in")
    for _ = 1, Q.FADE_WAIT do
      coroutine.yield()
      if call(Q.IS_FADE) ~= true and call(Q.SCREEN_BLACK, true) ~= true then
        break
      end
    end
    return true
  end

  local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"
  local MARKUP = "^%[C%u*%]"
  local TAG = "^<[%u%d_]+>"

  -- The pieces of one line that a break may separate: words with their following spaces, and each wide character on its own.
  local function pieces(line)
    local out, at, word = {}, 1, ""
    while at <= #line do
      local mark = line:match(MARKUP, at) or line:match(TAG, at)
      local ch = mark or line:match(UTF8_CHAR, at) or line:sub(at, at)
      at = at + #ch
      if mark == nil and (string.byte(ch, 1) or 0) >= 0xE3 then
        if word ~= "" then out[#out + 1] = word end
        out[#out + 1], word = ch, ""
      else
        word = word .. ch
        if ch == " " and line:sub(at, at) ~= " " then
          out[#out + 1], word = word, ""
        end
      end
    end
    if word ~= "" then out[#out + 1] = word end
    return out
  end

  -- Line `line` broken into lines of at most `units` (one longer word stays whole on its own line).
  local function wrap_line(line, units, out)
    local units_of = VRFW.text_fold.units
    if units_of(line) <= units then
      out[#out + 1] = line
      return
    end
    local current = ""
    for _, piece in ipairs(pieces(line)) do
      if current ~= "" and units_of(current .. piece:gsub(" +$", "")) > units then
        out[#out + 1] = (current:gsub(" +$", ""))
        current = ""
      end
      current = current .. piece
    end
    if current ~= "" then out[#out + 1] = (current:gsub(" +$", "")) end
  end

  --- Internal: Text `text` with every line wider than the general window broken at its spaces (or between wide characters).
  function Q.wrap(text, units)
    if type(text) ~= "string" then return text end
    units = units or Q.LINE_UNITS
    local lines = {}
    for line in (text:gsub("\\n", "\n") .. "\n"):gmatch("(.-)\n") do
      wrap_line(line, units, lines)
    end
    return table.concat(lines, "\n")
  end

  -- one window of `kind` (nil: the window type sets its buttons); opts: window, object, button, on_open()
  -- -> the chosen button (>= 0), -1 closed without one (Back included, whatever button the game answers), nil never came up
  local function show(text, kind, opts)
    opts = opts or NO_OPTIONS
    text = Q.wrap(text)
    free()
    Q.uncover()
    VRFW.param.clear(Q.CANCELLED)
    call(Q.OPEN, text, opts.window or 0, 0, opts.object or 0, 0, 0, false)
    if kind ~= nil then
      call(Q.KIND, kind, opts.button or 0)
    end
    if opts.on_open ~= nil then
      opts.on_open()
    end
    local up = false
    for f = 1, Q.MAX_WAIT do
      coroutine.yield()
      local chosen, cancelled = call(Q.RESULT)
      local gone = call(Q.GONE) == true
      local busy = call(Q.BUSY) == true
      if not up and (not gone or busy) then
        up = true
        log("opened", kind == 2 and "question" or "notice", "after", f, "frames:", text)
      end
      if up and type(chosen) == "number" and chosen >= 0 then
        for _ = 1, Q.FREE_WAIT do
          if call(Q.GONE) == true then break end
          coroutine.yield()
        end
        if cancelled == true or VRFW.param.has(Q.CANCELLED) then
          VRFW.param.clear(Q.CANCELLED)
          return -1
        end
        return chosen
      end
      if up and (cancelled == true or (gone and not busy)) then
        VRFW.param.clear(Q.CANCELLED)
        return -1
      end
      if not up and f > Q.UP_WAIT then
        log("never came up after", f, "frames:", text)
        return nil
      end
    end
    log("still open after", Q.MAX_WAIT, "frames:", text)
    return -1
  end

  --- VRFW.question.ask(text[, opts]): a yes / no window. Returns true only for yes, then the button chosen (0 the first, 1 the second, -1 closed without one or by Back, nil never came up): a window whose second button does something (relabelled through VRFW.window_buttons) reads it. Call only from OnInit, Step or another callback.
  function Q.ask(text, opts)
    local chosen = show(text, 2, opts)
    log("answered", chosen == 0 and "yes" or (chosen == nil and "none (no window)" or (chosen == 1 and "no" or "closed")), text)
    return chosen == 0, chosen
  end

  -- The line between the messages of a pick window; the general window shows one message at a time
  -- (general_window/130_pick_window.lua).
  Q.PICK_MARK = "<VRFW_PICK>"

  -- The mark that starts the overlay line of a pick message (docs/framework/level-picker.md §7); the pick window strips it.
  Q.OVERLAY_MARK = "<VRFW_OVERLAY>"

  -- The marks of a pick message's card line, «<VRFW_CARD>name<VRFW_POWER>power» (VRFW.level_picker.card_line): the overlay
  -- writes the name and the power on the card's plate, else the window writes the line as text (§7 of level-picker.md).
  Q.CARD_MARK = "<VRFW_CARD>"
  Q.POWER_MARK = "<VRFW_POWER>"

  -- The token of item n on a pick message's cost row («<VRFW_ICONn>»), and the pattern that finds it with n as its capture.
  Q.ICON_PATTERN = "<VRFW_ICON(%d)>"

  --- VRFW.question.icon_mark(n): the token of item n on a pick message's cost row, drawn as that item's icon by the overlay.
  function Q.icon_mark(n)
    return "<VRFW_ICON" .. tostring(n) .. ">"
  end

  --- VRFW.question.pick_mark([keys]): the line between the messages of a pick window stepped by the key set `keys` ("arrows", the default, or "shoulder"); the window reads the key set from the mark.
  function Q.pick_mark(keys)
    if keys == nil or keys == "arrows" then
      return Q.PICK_MARK
    end
    return "<VRFW_PICK_" .. tostring(keys):upper() .. ">"
  end
  -- The menu parameter that holds the shown message of a pick window (1-based), shared with the general window.
  Q.PICK_PARAM = "VRFW.question.pick"

  --- VRFW.question.pick(texts[, chosen, opts]): a yes / no window showing one of `texts`, changed with the step keys (left / right, or L1 / R1 with opts.keys = "shoulder"), the wheel or a click beside the message; starts on `chosen` (default 1). Returns the shown index for yes, nil for no. Call only from OnInit, Step or another callback.
  function Q.pick(texts, chosen, opts)
    local count = #texts
    if count == 0 then return nil end
    chosen = math.max(1, math.min(count, math.floor(tonumber(chosen) or 1)))
    if count == 1 then
      return Q.ask(texts[1], opts) and 1 or nil
    end
    local wrapped = {}
    for i, text in ipairs(texts) do wrapped[i] = Q.wrap(text) end
    VRFW.param.replace(Q.PICK_PARAM, chosen)
    local answer = show(table.concat(wrapped, "\n" .. Q.pick_mark(opts ~= nil and opts.keys or nil) .. "\n"), 2, opts)
    local shown = tonumber(VRFW.param.take(Q.PICK_PARAM)) or chosen
    log("picked", answer == 0 and shown or "none", "of", count)
    if answer ~= 0 or shown < 1 or shown > count then return nil end
    return math.floor(shown)
  end

  --- VRFW.question.notice(text[, opts]): an OK window. Returns true when the window came up. Call only from OnInit, Step or another callback.
  function Q.notice(text, opts)
    return show(text, 1, opts) ~= nil
  end

  --- VRFW.question.name([initial, opts]): the game's text keyboard as the save slot screen's rename opens it, starting on
  --- `initial`. opts.title = the text id of its title, opts.max = the characters it takes (default Q.NAME_MAX),
  --- opts.confirm(live) = asked when the keyboard closes without its final text but its live buffer holds one (true
  --- keeps it; default: kept). Answers the name, nil when cancelled or empty, false when the keyboard never opened.
  --- Call only from OnInit, Step or another callback.
  function Q.name(initial, opts)
    opts = opts or NO_OPTIONS
    local C = VRFW.commands
    if call(C.KEYBOARD_BUSY) == true then
      call(C.KEYBOARD_FORCE_END, "")
      coroutine.yield()
    end
    local title = opts.title or 0
    local title_text = title ~= 0 and call(Q.TEXT, title) or ""
    local opened = false
    for _ = 1, Q.KEYBOARD_TRIES do
      call(C.KEYBOARD_OPEN, 0, initial or "", title, 0, opts.max or Q.NAME_MAX, 0, 0, 0, 0, 0, 0, true, true, 2,
        type(title_text) == "string" and title_text or "", 0, false, false)
      for _ = 1, Q.KEYBOARD_WAIT do
        if call(C.KEYBOARD_BUSY) == true then
          opened = true
          break
        end
        coroutine.yield()
      end
      if opened then break end
    end
    if not opened then
      log("the text keyboard never opened")
      return false
    end
    local live = ""
    while call(C.KEYBOARD_BUSY) == true do
      local typed = call(C.KEYBOARD_TEXT)   -- the live buffer: the final text is not reliable
      if type(typed) == "string" and typed ~= "" then live = typed end
      coroutine.yield()
    end
    local typed = call(C.KEYBOARD_TEXT)
    if (type(typed) ~= "string" or typed == "") and live ~= "" then
      if opts.confirm == nil or opts.confirm(live) == true then return live end
      return nil
    end
    if call(C.KEYBOARD_CANCELLED) == true or type(typed) ~= "string" or typed == ""
        or call(C.TEXT_ONLY_SPACES, typed) == true then
      return nil
    end
    return typed
  end

  --- VRFW.question.item_get(item): the game's item-obtained window. Returns true when it came up. Call only from OnInit, Step or another callback.
  function Q.item_get(item)
    return show(Q.ITEM_GET_TEXT, nil, {window = Q.ITEM_GET_WINDOW, object = item}) ~= nil
  end

  local function pattern(id, fallback, slots)
    local s = call(Q.TEXT, id)
    if type(s) ~= "string" or select(2, s:gsub("%%s", "")) ~= (slots or 2) then
      return fallback
    end
    return s
  end

  -- The first `last_index` names of `names` in lines of at most Q.LINE_UNITS, each break after a separator; `cut` joins the last one with `join` too.
  local function name_lines(names, last_index, cut, join, last)
    local units_of = VRFW.text_fold.units
    local lines, current = {}, tostring(names[1])
    for i = 2, last_index do
      local sep_pattern = (i == last_index and not cut) and last or join
      local joined = string.format(sep_pattern, current, tostring(names[i]))
      if units_of(joined) > Q.LINE_UNITS then
        local before = string.format(sep_pattern, current, "")
        lines[#lines + 1] = (before:gsub(" +$", ""))
        current = tostring(names[i])
      else
        current = joined
      end
    end
    lines[#lines + 1] = current
    return lines
  end

  --- VRFW.question.list(names[, max_lines]): names joined into lines that fit a dialog window. Safe at load.
  function Q.list(names, max_lines)
    local n = #names
    if n == 0 then return "" end
    local join, last = pattern(Q.JOIN, "%s, %s"), pattern(Q.LAST, "%s, %s")
    local lines = name_lines(names, n, false, join, last)
    if max_lines == nil or #lines <= max_lines then
      return table.concat(lines, "\n")
    end
    local shown = n
    repeat
      shown = shown - 1
      lines = name_lines(names, shown, true, join, last)
    until shown <= 1 or #lines < max_lines
    lines[#lines + 1] = string.format(pattern(Q.MORE, "… +%s", 1), tostring(n - shown))
    return table.concat(lines, "\n")
  end
end
