-- lua_patch.scope: lazy

if VRFW.question == nil then
  local Q = {
    OPEN = VRFW.commands.MESSAGE_OPEN,      -- (text, …) the general window
    KIND = VRFW.commands.MESSAGE_BUTTONS,      -- (kind, 0): 1 = one button, 2 = yes / no
    RESULT = 1523741473,
    -- Set by the general window when Back closed it (general_window/125_window_buttons.lua): a closed window, never a button.
    CANCELLED = VRFW.crc32("vrfw_window_cancelled"),
    -- The window type of the open question (0 = the default window): the general window places the buttons of a card
    -- window (general_window/125_window_buttons.lua, [config.window_buttons]).
    WINDOW_TYPE = VRFW.crc32("vrfw_window_type"),
    GONE = VRFW.commands.GENERAL_WINDOW_GONE,   -- () -> true when no general window is open
    BUSY = 898725220,       -- () -> true while a general window opens or closes
    TEXT = VRFW.commands.TEXT_GET,
    JOIN = 3451366411,
    LAST = 2936921468,
    MORE = 1854178976,      -- VRFW.Text.ListMore: the last line of a cut list ("… and {1} more")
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
    -- The keyboard's kinds (keyboard_input_menu): its field alone under the window's title, or with a guide line under
    -- the field; the guide is its own line, so a title written there too shows twice.
    KEYBOARD_PLAIN = 1,
    KEYBOARD_GUIDED = 2,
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
  -- `wrapped`: the text's lines already fit (a packed pick text, whose lines must stay as packed)
  local function show_window(text, kind, opts, wrapped)
    opts = opts or NO_OPTIONS
    if not wrapped then
      text = Q.wrap(text)
    end
    free()
    Q.uncover()
    VRFW.param.clear(Q.CANCELLED)
    VRFW.param.replace(Q.WINDOW_TYPE, opts.window or 0)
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
          return -1
        end
        return chosen
      end
      if up and (cancelled == true or (gone and not busy)) then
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

  -- The general window's first and second button text rows (general_window/125_window_buttons.lua).
  local BUTTON_TEXT_PARAMS = {VRFW.crc32("vrfw_window_yes_text"), VRFW.crc32("vrfw_window_no_text")}

  -- A button label of opts.buttons as the text id the window's setButtonText takes: a text row name or its id.
  local function button_text_id(label)
    if type(label) == "string" then
      return VRFW.crc32(label)
    end
    return label
  end

  -- show_window with opts.buttons = {first, second} as the buttons' texts (nil keeps that button's game text), the
  -- texts, the window type and the Back mark cleared once the window is gone (no later window is taken for this one)
  local function show(text, kind, opts, wrapped)
    local labels = opts ~= nil and opts.buttons or nil
    if labels ~= nil then
      for i, param in ipairs(BUTTON_TEXT_PARAMS) do
        if labels[i] ~= nil then
          VRFW.param.replace(param, button_text_id(labels[i]))
        end
      end
    end
    local chosen = show_window(text, kind, opts, wrapped)
    if labels ~= nil then
      for _, param in ipairs(BUTTON_TEXT_PARAMS) do
        VRFW.param.clear(param)
      end
    end
    VRFW.param.clear(Q.WINDOW_TYPE)
    VRFW.param.clear(Q.CANCELLED)
    return chosen
  end

  --- VRFW.question.ask(text[, opts]): a yes / no window. Returns true only for yes, then the button chosen (0 the first, 1 the second, -1 closed without one or by Back, nil never came up): a window whose second button does something reads it. opts.buttons = {first, second} relabels the two buttons for this window only (text row names or ids; nil keeps that button's game text): a choice of two actions in the game's own window. Call only from OnInit, Step or another callback.
  function Q.ask(text, opts)
    local chosen = show(text, 2, opts)
    log("answered", chosen == 0 and "yes" or (chosen == nil and "none (no window)" or (chosen == 1 and "no" or "closed")), text)
    return chosen == 0, chosen
  end

  -- The first line of a pick window's text, before its packed messages (Q.pick_pack); the general window shows one
  -- message at a time (general_window/130_pick_window.lua).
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

  -- The first of the lines a pick message leaves blank for its item grid (Q.ask_items): the overlay draws the icons there,
  -- and without the overlay the window writes the items' names on it.
  Q.GRID_MARK = "<VRFW_GRID>"

  --- VRFW.question.card_fields(card): the overlay fields of the technique card: card.move, card.chara and card.grade, with card.power the power it shows in place of the move's own.
  function Q.card_fields(card)
    local text = VRFW.ids.decimal_text
    local fields = {"move=" .. text(card.move), "chara=" .. text(card.chara), "grade=" .. text(card.grade or 0)}
    if card.power ~= nil then
      fields[#fields + 1] = string.format("power=%d", math.floor(card.power))
    end
    return fields
  end

  --- VRFW.question.tiles_line(values, at, line[, lines, opts]): the overlay line of a pick message that draws the choice tiles: one tile per whole number of `values` (at most [config.pick_overlay] tile_count) on the game's move plate end, tile `at` in the game's focus frame, the row centred on the message's lines `line` .. `line + lines - 1` (counted after the overlay line; the message leaves them blank for the row). opts.cubes: per tile, how many of the game's tension squares go under it (whole numbers; one row under the tile). opts.shoulder: the L1 / R1 key glyphs left and right of the row (a pick with keys = "shoulder"). opts.card: the technique card on the message's card line too (VRFW.question.card_fields).
  function Q.tiles_line(values, at, line, lines, opts)
    opts = opts or {}
    local fields = opts.card ~= nil and Q.card_fields(opts.card) or {}
    for index, value in ipairs(values) do
      fields[#fields + 1] = "tile" .. index .. "=" .. string.format("%d", value)
      local cubes = opts.cubes ~= nil and tonumber(opts.cubes[index]) or nil
      if cubes ~= nil then
        fields[#fields + 1] = "cubes" .. index .. "=" .. string.format("%d", math.max(0, cubes))
      end
    end
    fields[#fields + 1] = string.format("tile_at=%d;tile_line=%d;tile_lines=%d;tile_keys=%d", at, line, lines or 1,
      opts.shoulder and 1 or 0)
    return Q.OVERLAY_MARK .. table.concat(fields, ";")
  end

  --- VRFW.question.pick_mark([keys]): the first line of a pick window's text, naming the key set that steps it: `keys` ("arrows", the default, "shoulder" or "vertical"); the window reads the key set from the mark.
  function Q.pick_mark(keys)
    if keys == nil or keys == "arrows" then
      return Q.PICK_MARK
    end
    return "<VRFW_PICK_" .. tostring(keys):upper() .. ">"
  end
  -- The menu parameter that holds the shown message of a pick window (1-based), shared with the general window.
  Q.PICK_PARAM = "VRFW.question.pick"
  --- Internal: the menu parameter that tells the pick window to hide its yes / no buttons (VRFW.question.pick opts.plain).
  Q.PICK_PLAIN_PARAM = "VRFW.question.pick_plain"

  -- The general window holds its text in a 4096-byte field (nie.exe 0x1082610 copies 0x1000 bytes to the window's +0x240,
  -- the text SetupGeneralWindow is called with): a longer text is cut. Every message of a pick window travels in that
  -- one text, so Q.pick_pack writes them packed (101 level-orb messages, about 14 KB written whole, came out cut and
  -- the window showed an empty message, owner 2026-12-05).
  Q.WINDOW_TEXT_BYTES = 4095
  -- The marks of a packed pick text: a form (a message with its varying numbers left out) and the rows that fill it.
  Q.FORM_MARK = "<VRFW_PICK_FORM>"
  Q.ROWS_MARK = "<VRFW_PICK_ROWS>"
  local SLOT = string.char(1)    -- where a form takes the next number of its row
  local PICK_KEY_MODES = {"arrows", "shoulder", "vertical"}

  -- A list pick text (Q.choose): after the key set's mark, LIST_MARK then the fields below joined by LIST_SEP, the rows
  -- last; the general window turns it into one message per row (the row's page with that row in the focus colour).
  Q.LIST_MARK = "<VRFW_PICK_LIST>"
  local LIST_SEP = string.char(2)
  local LIST_FIELDS = {"page_rows", "focus_open", "focus_close", "page_form", "title"}
  local MARKUP_ANY = "%[C%u*%]"

  -- Message `index` of a list: the title, the rows of its page (row `index` in the focus colour, its own colour tags
  -- dropped) and «page / pages» when there is more than one page.
  local function list_message(list, index)
    local per = list.page_rows
    local page = math.floor((index - 1) / per)
    local pages = math.ceil(#list.rows / per)
    local lines = {}
    if list.title ~= "" then lines[1] = list.title end
    for row = page * per + 1, math.min(#list.rows, (page + 1) * per) do
      local label = list.rows[row]
      lines[#lines + 1] = row == index and (list.focus_open .. label:gsub(MARKUP_ANY, "") .. list.focus_close) or label
    end
    if pages > 1 then
      lines[#lines + 1] = VRFW.text_fold.fill_template(list.page_form, page + 1, pages)
    end
    return table.concat(lines, "\n")
  end

  -- The messages of a list pick body (the text after the key set's mark), nil when it is not one.
  local function list_unpack(body)
    if body:sub(1, #Q.LIST_MARK) ~= Q.LIST_MARK then return nil end
    local fields = {}
    for field in (body:sub(#Q.LIST_MARK + 1) .. LIST_SEP):gmatch("(.-)" .. LIST_SEP) do
      fields[#fields + 1] = field
    end
    local list = {rows = {}}
    for i, name in ipairs(LIST_FIELDS) do list[name] = fields[i] or "" end
    list.page_rows = math.max(1, math.floor(tonumber(list.page_rows) or 1))
    for i = #LIST_FIELDS + 1, #fields do list.rows[#list.rows + 1] = fields[i] end
    if #list.rows == 0 then return nil end
    local texts = {}
    for i = 1, #list.rows do texts[i] = list_message(list, i) end
    return texts
  end

  -- The text cut at its digit runs: the parts between them and the runs themselves.
  local function digit_runs(text)
    local parts, runs, at = {}, {}, 1
    while true do
      local first, last = text:find("%d+", at)
      if first == nil then
        parts[#parts + 1] = text:sub(at)
        return parts, runs
      end
      parts[#parts + 1] = text:sub(at, first - 1)
      runs[#runs + 1] = text:sub(first, last)
      at = last + 1
    end
  end

  local function same_parts(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do
      if a[i] ~= b[i] then return false end
    end
    return true
  end

  -- One packed group: the form of messages that differ only in their numbers (a number that never changes stays in the
  -- form) and one row of the changing numbers per message, each row ended by «;».
  local function pack_group(parts, rows)
    local varies = {}
    for k = 1, #rows[1] do
      for r = 2, #rows do
        if rows[r][k] ~= rows[1][k] then
          varies[k] = true
          break
        end
      end
    end
    local form = {parts[1]}
    for k = 1, #rows[1] do
      form[#form + 1] = varies[k] and SLOT or rows[1][k]
      form[#form + 1] = parts[k + 1]
    end
    local lines = {}
    for r, row in ipairs(rows) do
      local values = {}
      for k = 1, #row do
        if varies[k] then values[#values + 1] = row[k] end
      end
      lines[r] = table.concat(values, ",") .. ";"
    end
    return Q.FORM_MARK .. table.concat(form) .. Q.ROWS_MARK .. table.concat(lines)
  end

  --- Internal: VRFW.question.pick_pack(texts[, keys]): the window text of a pick window: the key set's mark, then the messages grouped by form (consecutive messages that differ only in their numbers share one form and send one row of numbers each); VRFW.question.pick_unpack reads it back.
  function Q.pick_pack(texts, keys)
    local out, parts, rows = {Q.pick_mark(keys), "\n"}, nil, nil
    for _, text in ipairs(texts) do
      local p, runs = digit_runs(text)
      if parts ~= nil and same_parts(parts, p) then
        rows[#rows + 1] = runs
      else
        if parts ~= nil then out[#out + 1] = pack_group(parts, rows) end
        parts, rows = p, {runs}
      end
    end
    if parts ~= nil then out[#out + 1] = pack_group(parts, rows) end
    return table.concat(out)
  end

  --- Internal: VRFW.question.pick_unpack(text): the messages of a packed pick text and its key mode ("arrows", "shoulder" or "vertical"); a list pick text (Q.choose) gives one message per row; nil for any other window text.
  function Q.pick_unpack(text)
    if type(text) ~= "string" then return nil end
    local mode, body = nil, nil
    for _, candidate in ipairs(PICK_KEY_MODES) do
      local mark = Q.pick_mark(candidate) .. "\n"
      if text:sub(1, #mark) == mark then
        mode, body = candidate, text:sub(#mark + 1)
        break
      end
    end
    if mode == nil then return nil end
    local listed = list_unpack(body)
    if listed ~= nil then return listed, mode end
    local texts, at = {}, 1
    while true do
      local _, form_end = body:find(Q.FORM_MARK, at, true)
      local rows_at, rows_end = body:find(Q.ROWS_MARK, (form_end or #body) + 1, true)
      if form_end == nil or rows_at == nil then break end
      local form = body:sub(form_end + 1, rows_at - 1)
      local next_form = body:find(Q.FORM_MARK, rows_end + 1, true)
      for row in body:sub(rows_end + 1, (next_form or (#body + 1)) - 1):gmatch("([^;]*);") do
        local values, k = {}, 0
        for value in row:gmatch("%d+") do values[#values + 1] = value end
        texts[#texts + 1] = (form:gsub(SLOT, function()
          k = k + 1
          return values[k] or ""
        end))
      end
      if next_form == nil then break end
      at = next_form
    end
    if #texts == 0 then return nil end
    return texts, mode
  end

  --- VRFW.question.pick(texts[, chosen, opts]): a yes / no window showing one of `texts`, changed with the step keys (left / right, L1 / R1 with opts.keys = "shoulder", Up / Down with "vertical"), the wheel or a click beside the message; starts on `chosen` (default 1). opts.plain: the yes / no buttons stay hidden and either of them picks, so Accept always picks and only Back closes without a pick (for a message whose own key line names both). Returns the shown index for yes, nil for no. Call only from OnInit, Step or another callback.
  function Q.pick(texts, chosen, opts)
    local count = #texts
    if count == 0 then return nil end
    chosen = math.max(1, math.min(count, math.floor(tonumber(chosen) or 1)))
    local wrapped = {}
    for i, text in ipairs(texts) do wrapped[i] = Q.wrap(text) end
    local packed = Q.pick_pack(wrapped, opts ~= nil and opts.keys or nil)
    if #packed > Q.WINDOW_TEXT_BYTES then
      log("ERROR the pick text of", count, "messages packs to", #packed, "bytes, over the window's",
        Q.WINDOW_TEXT_BYTES, ": the window cuts it")
    end
    VRFW.param.replace(Q.PICK_PARAM, chosen)
    VRFW.param.replace(Q.PICK_PLAIN_PARAM, opts ~= nil and opts.plain and 1 or 0)
    local answer = show(packed, 2, opts, true)
    local plain = VRFW.param.take(Q.PICK_PLAIN_PARAM) == 1
    local shown = tonumber(VRFW.param.take(Q.PICK_PARAM)) or chosen
    -- a plain pick shows no buttons: Accept on the second one (1) is a yes too. Back is never a button (-1).
    local accepted = answer == 0 or (plain and answer == 1)
    log("picked", accepted and shown or "none", "of", count, "answer", tostring(answer))
    if not accepted or shown < 1 or shown > count then return nil end
    return math.floor(shown)
  end

  local LIST_TEXT = {PAGE = "VRFW.Text.QuestionListPage", MORE = "VRFW.Text.QuestionListMore"}

  --- VRFW.question.pick_notice(text[, opts]): an OK window showing one pick message, or several (a list of texts) changed with the step keys as in VRFW.question.pick: a text may start with an overlay line (VRFW.question.OVERLAY_MARK) and hold an icons cost row, drawn by the pick overlay. Returns true when the window came up. Call only from OnInit, Step or another callback.
  function Q.pick_notice(text, opts)
    local texts = {}
    for i, one in ipairs(type(text) == "table" and text or {text}) do texts[i] = Q.wrap(one) end
    VRFW.param.replace(Q.PICK_PARAM, 1)
    local answer = show(Q.pick_pack(texts, opts ~= nil and opts.keys or nil), 1, opts, true)
    VRFW.param.take(Q.PICK_PARAM)
    return answer ~= nil
  end

  -- [config.pick_overlay] (VRFW options.toml): the item grid's sizes and the glyphs beside its page, read at the first grid.
  local grid_config = nil
  local GRID_NUMBERS = {"line_pitch", "grid_columns", "grid_rows", "grid_icon", "grid_step_x", "grid_step_y", "grid_few",
    "grid_few_icon", "grid_few_step_x", "grid_few_step_y"}

  local function read_grid_config()
    if grid_config == nil then
      grid_config = {}
      for _, key in ipairs(GRID_NUMBERS) do
        grid_config[key] = VRFW.host.config("VRFW", "pick_overlay." .. key, "number")
      end
      grid_config.key_left = VRFW.host.config("VRFW", "pick_overlay.key_left", "string")
      grid_config.key_right = VRFW.host.config("VRFW", "pick_overlay.key_right", "string")
    end
    return grid_config
  end

  -- The pick messages that show the first `count` of `items` ({item, amount}) as icons under `title`, one message per
  -- page: the overlay line with the page's items, the title, the lines left blank for the icons and, with more than one
  -- page or items left out, the page line.
  local function grid_messages(title, items, count)
    local c = read_grid_config()
    title = Q.wrap(title)
    local _, breaks = title:gsub("\n", "")
    local few = count <= c.grid_few
    local icon = few and c.grid_few_icon or c.grid_icon
    local step_x, step_y = few and c.grid_few_step_x or c.grid_step_x, few and c.grid_few_step_y or c.grid_step_y
    local columns = few and count or math.min(count, c.grid_columns)
    local per = columns * (few and 1 or c.grid_rows)
    local pages = math.ceil(count / per)
    -- every page has the rows of a full one, so the window keeps its size from page to page
    local rows = pages > 1 and c.grid_rows or math.ceil(count / columns)
    local lines = math.ceil(rows * step_y / c.line_pitch)
    local blank = "\n" .. VRFW.host.text("VRFW.Text.LevelPickerBlankLine")
    local texts = {}
    for page = 1, pages do
      local fields = {string.format("grid_line=%d;grid_lines=%d;grid_columns=%d;grid_rows=%d;grid_icon=%d;grid_x=%d;grid_y=%d",
        breaks + 2, lines, columns, rows, icon, step_x, step_y)}
      for i = 1, math.min(per, count - (page - 1) * per) do
        local x = items[(page - 1) * per + i]
        fields[#fields + 1] = "g" .. i .. "=" .. VRFW.ids.decimal_text(x.item)
        if (x.amount or 1) > 1 then fields[#fields + 1] = string.format("n%d=%d", i, x.amount) end
      end
      local text = Q.OVERLAY_MARK .. table.concat(fields, ";") .. "\n" .. title .. "\n" .. Q.GRID_MARK
        .. blank:rep(lines - 1)
      local foot = {}
      if pages > 1 then
        foot[1] = c.key_left .. " " .. VRFW.text_fold.fill_template(VRFW.host.text(LIST_TEXT.PAGE), page, pages) .. " "
          .. c.key_right
      end
      if count < #items then
        foot[#foot + 1] = VRFW.text_fold.fill_template(VRFW.host.text(Q.MORE), #items - count)
      end
      texts[page] = #foot > 0 and text .. "\n" .. table.concat(foot, "  ") or text
    end
    return texts, per
  end

  -- grid_messages for as many of `items` as the window's text holds.
  local function grid_texts(title, items)
    local count = #items
    while true do
      local texts, per = grid_messages(title, items, count)
      if #Q.pick_pack(texts, "shoulder") <= Q.WINDOW_TEXT_BYTES or count <= per then return texts end
      count = count - per
    end
  end

  local function grid_opts(opts)
    return setmetatable({keys = "shoulder"}, {__index = opts or NO_OPTIONS})
  end

  --- VRFW.question.ask_items(title, items[, opts]): a yes / no window that shows a list of items as a grid of their own icons under `title`. items = {{item = item id, amount = n}, …}: an amount over 1 is written on the icon's corner. More than one page of icons is turned with L1 / R1, the wheel or a click beside the middle. opts as in VRFW.question.ask. Returns true only for yes. Call only from OnInit, Step or another callback.
  function Q.ask_items(title, items, opts)
    if #items == 0 then return Q.ask(title, opts) end
    return Q.pick(grid_texts(title, items), 1, grid_opts(opts)) ~= nil
  end

  --- VRFW.question.notice_items(title, items[, opts]): the OK form of VRFW.question.ask_items. Returns true when the window came up. Call only from OnInit, Step or another callback.
  function Q.notice_items(title, items, opts)
    if #items == 0 then return Q.notice(title, opts) end
    return Q.pick_notice(grid_texts(title, items), grid_opts(opts))
  end

  -- [config.question_pick] list_page_rows, list_focus_open, list_focus_close (VRFW options.toml), read at the first list window.
  local list_config = nil
  local LIST_CONFIG = {"page_rows", "focus_open", "focus_close"}

  local function read_list_config()
    if list_config == nil then
      list_config = {}
      for _, key in ipairs(LIST_CONFIG) do
        list_config[key] = VRFW.host.config("VRFW", "question_pick.list_" .. key, key == "page_rows" and "number" or "string")
      end
    end
    return list_config
  end

  -- Label `label` cut to one line of the window (an ellipsis ends a cut label): a list row never breaks into two lines.
  local function one_line(label)
    label = tostring(label or ""):gsub("[\r\n]+", " "):gsub(LIST_SEP, "")
    local units_of = VRFW.text_fold.units
    if units_of(label) <= Q.LINE_UNITS then return label end
    local cut, ellipsis = "", "…"
    for ch in label:gmatch(UTF8_CHAR) do
      if units_of(cut .. ch .. ellipsis) > Q.LINE_UNITS then break end
      cut = cut .. ch
    end
    return cut .. ellipsis
  end

  -- The window text of one list (Q.LIST_MARK form) of `title` and `rows` (labels already one line each).
  local function list_pack(title, rows, keys)
    local c = read_list_config()
    local fields = {tostring(c.page_rows), tostring(c.focus_open), tostring(c.focus_close),
      VRFW.host.text(LIST_TEXT.PAGE), Q.wrap(title or "")}
    for _, row in ipairs(rows) do fields[#fields + 1] = row end
    return Q.pick_mark(keys) .. "\n" .. Q.LIST_MARK .. table.concat(fields, LIST_SEP)
  end

  -- The rows cut into lists whose window text fits Q.WINDOW_TEXT_BYTES; with more than one list, each ends with the
  -- «More (n / m)» row that shows the next one. Answers { { first = index of its first row, rows } }.
  local function list_chunks(title, rows, keys)
    local more_room = #one_line(VRFW.text_fold.fill_template(VRFW.host.text(LIST_TEXT.MORE), 999, 999)) + #LIST_SEP
    local room = Q.WINDOW_TEXT_BYTES - #list_pack(title, {}, keys) - more_room
    local chunks, current, used = {}, nil, 0
    for i, row in ipairs(rows) do
      if current == nil or (used + #row + #LIST_SEP > room and #current.rows > 0) then
        current, used = {first = i, rows = {}}, 0
        chunks[#chunks + 1] = current
      end
      current.rows[#current.rows + 1] = row
      used = used + #row + #LIST_SEP
    end
    return chunks
  end

  --- VRFW.question.choose(title, labels[, chosen, opts]): the game's message window as a list: `title` above, one row per label (cut to one line), the focused row in the focus colour, pages of [config.question_pick] list_page_rows rows; Up / Down (opts.keys, default "vertical"), the wheel or a click beside the rows move the focus, the first button picks, the second or Back closes. A list too long for the window's text ends with a «More» row. opts.buttons default to «Accept» / «Back». Returns the picked label's index, nil when closed. Call only from OnInit, Step or another callback.
  function Q.choose(title, labels, chosen, opts)
    if #labels == 0 then return nil end
    opts = opts or {}
    local keys = opts.keys or "vertical"
    local ask_opts = setmetatable({buttons = opts.buttons or {VRFW.menu_keys.TEXT_ACCEPT, VRFW.menu_keys.TEXT_BACK}},
      {__index = opts})
    local rows = {}
    for i, label in ipairs(labels) do rows[i] = one_line(label) end
    local chunks = list_chunks(title, rows, keys)
    chosen = math.max(1, math.min(#rows, math.floor(tonumber(chosen) or 1)))
    local at = 1
    for c, chunk in ipairs(chunks) do
      if chosen >= chunk.first then at = c end
    end
    while true do
      local chunk = chunks[at]
      local shown = chunk.rows
      if #chunks > 1 then
        shown = {table.unpack(chunk.rows)}
        shown[#shown + 1] = one_line(VRFW.text_fold.fill_template(VRFW.host.text(LIST_TEXT.MORE), at, #chunks))
      end
      VRFW.param.replace(Q.PICK_PARAM, math.max(1, math.min(#chunk.rows, chosen - chunk.first + 1)))
      local answer = show(list_pack(title, shown, keys), 2, ask_opts, true)
      local pick = math.floor(tonumber(VRFW.param.take(Q.PICK_PARAM)) or 0)
      if answer ~= 0 or pick < 1 or pick > #shown then
        log("list closed with no pick:", title)
        return nil
      end
      if pick <= #chunk.rows then
        log("list picked", chunk.first + pick - 1, "of", #rows, ":", title)
        return chunk.first + pick - 1
      end
      at = at % #chunks + 1
      chosen = chunks[at].first
    end
  end

  --- VRFW.question.notice(text[, opts]): an OK window. Returns true when the window came up. Call only from OnInit, Step or another callback.
  function Q.notice(text, opts)
    return show(text, 1, opts) ~= nil
  end

  --- VRFW.question.name([initial, opts]): the game's text keyboard as the save slot screen's rename opens it, starting on
  --- `initial`. opts.title = the text id of its title, opts.guide = the text id of a guide line under the field (none:
  --- the field alone), opts.max = the characters it takes (default Q.NAME_MAX),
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
    local guide = opts.guide ~= nil and call(Q.TEXT, opts.guide) or nil
    local kind = type(guide) == "string" and Q.KEYBOARD_GUIDED or Q.KEYBOARD_PLAIN
    local opened = false
    for _ = 1, Q.KEYBOARD_TRIES do
      call(C.KEYBOARD_OPEN, 0, initial or "", title, 0, opts.max or Q.NAME_MAX, 0, 0, 0, 0, 0, 0, true, true, kind,
        kind == Q.KEYBOARD_GUIDED and guide or "", 0, false, false)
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
    if type(s) ~= "string" or select(2, s:gsub("{%d}", "")) ~= (slots or 2) then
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
      local joined = VRFW.text_fold.fill_template(sep_pattern, current, tostring(names[i]))
      if units_of(joined) > Q.LINE_UNITS then
        local before = VRFW.text_fold.fill_template(sep_pattern, current, "")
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
    local join, last = pattern(Q.JOIN, "{1}, {2}"), pattern(Q.LAST, "{1}, {2}")
    local lines = name_lines(names, n, false, join, last)
    if max_lines == nil or #lines <= max_lines then
      return table.concat(lines, "\n")
    end
    local shown = n
    repeat
      shown = shown - 1
      lines = name_lines(names, shown, true, join, last)
    until shown <= 1 or #lines < max_lines
    lines[#lines + 1] = VRFW.text_fold.fill_template(pattern(Q.MORE, "… +{1}", 1), n - shown)
    return table.concat(lines, "\n")
  end
end
