-- VRFW.question.pick, window side: a yes / no window whose text packs several messages (VRFW.question.pick_pack: the
-- key set's mark, then forms and rows of numbers, or a list of VRFW.question.choose) shows one of them at a time. The
-- step keys (left / right, L1 / R1 when the mark names the shoulder keys, Up / Down when it names the vertical ones;
-- held keys repeat), the mouse wheel and a click beside the message change it,
-- and the shown index goes to the menu parameter VRFW.question.PICK_PARAM (docs/framework/level-picker.md). A plain pick
-- (VRFW.question.pick opts.plain, the menu parameter VRFW.question.PICK_PLAIN_PARAM) shrinks the yes / no buttons and
-- their cursor to nothing (scale 0): Accept picks on either button (VRFW.question.pick), Back closes, as the message's
-- key line says. The layers stay shown (CMND_SET_LAYER_VISIBLE false on them left the cursor drawn, the game shows its mesh
-- again at the buttons' open end, and took the focus layer out of sight of the window's input).
-- The tunables are VRFW's options.toml [config.question_pick]. No engine call at load time.
do
  local YES_NO_LAYER = 1465363740                    -- general_win_yn_btn: the yes / no buttons
  local CURSOR_LAYER = VRFW.crc32("general_win_btn_cursor") -- the buttons' focus cursor
  local SCALE = VRFW.crc32("CMND_SET_LAYER_LOCAL_SCALE")      -- (layer, x, y, z, instance)
  local YES = 0                                      -- the yes button's focus index
  local MESSAGE_NODE = VRFW.crc32("_text_win01")      -- the window's message text node
  local TEXT_SET = 2215618103                        -- (layer, node, field, 0, value): retail updateGeneralWinMessageText
  local TEXT_FIELD, SHOWN_FIELD, SHOWN_ALL = 3975314486, 2576431085, -1
  local CONTROLS = {VRFW.name_ids.MENU_CTRL, VRFW.name_ids.MENU_CTRL_WITH_ANALOG_MOVE_FOCUS}
  local ZONE_LESS, ZONE_MORE = -1, 1                 -- the pointer zones' ids: the step they make
  local KEY_MODES = {"arrows", "shoulder", "vertical"} -- the step key sets of options.toml [config.question_pick] keys_<mode>_left / _right
  local TUNABLES = {"repeat_delay_frames", "repeat_every_frames", "click_gap_px", "click_half_width_px",
    "click_half_height_px", "click_offset_y_px"}

  local state = nil     -- the pick window while it is up: {texts, shown, layer, focus, beat, pointer}
  local tunables = nil  -- [config.question_pick], read at the first pick window
  local key_sets = nil  -- the input commands of each key mode: {arrows = {left, right}, shoulder = {left, right}}
  local log = nil

  local function warn(...)
    log = log or VRFW.logger.new("VRFW question pick window")
    log(...)
  end

  local function read_tunables()
    local values = {}
    for _, key in ipairs(TUNABLES) do
      values[key] = VRFW.host.config_or_warn("VRFW", "question_pick." .. key, "number")
      if values[key] == nil then
        return nil
      end
    end
    values.move_sound = VRFW.host.config_or_warn("VRFW", "question_pick.move_sound", "string")
    return values
  end

  -- The input commands of each key mode, read from the options at the first pick window; a missing name leaves the mode out.
  local function read_key_sets()
    local sets = {}
    for _, mode in ipairs(KEY_MODES) do
      local left = VRFW.host.config_or_warn("VRFW", "question_pick.keys_" .. mode .. "_left", "string")
      local right = VRFW.host.config_or_warn("VRFW", "question_pick.keys_" .. mode .. "_right", "string")
      if left ~= nil and right ~= nil then
        sets[mode] = {VRFW.crc32(left), VRFW.crc32(right)}
      else
        warn("options.toml [config.question_pick] has no keys_" .. mode .. "_left / _right: the mode is left out")
      end
    end
    return sets
  end

  -- The overlay line of a message ("<VRFW_OVERLAY>move=n;chara=n;grade=n;item1=n;..."): its fields as a table of numbers.
  local function parse_overlay(line)
    local fields = {}
    for key, value in line:gmatch("([%w_]+)=(%-?%d+)") do
      fields[key] = tonumber(value)
    end
    return fields
  end

  -- The messages of a packed pick text (VRFW.question.pick_unpack), their overlay fields (nil without an overlay line)
  -- and the key mode its mark names; nil for any other window.
  local function split_pick(text)
    local texts, mode = VRFW.question.pick_unpack(text)
    if texts == nil then
      return nil
    end
    local overlays = {}
    local overlay_mark = VRFW.question.OVERLAY_MARK
    for index, message in ipairs(texts) do
      if message:sub(1, #overlay_mark) == overlay_mark then
        local line_end = message:find("\n", 1, true) or (#message + 1)
        overlays[index] = parse_overlay(message:sub(#overlay_mark + 1, line_end - 1))
        texts[index] = message:sub(line_end + 1)
      end
    end
    return texts, mode, overlays
  end

  -- One line of a message with an overlay: while the overlay draws, its card line and its cost row are the blank line
  -- (the overlay writes them over the card and beside the icons); else the card line is the card text and each item
  -- token of the cost row is the item's name. The first line of an item grid is the blank line too, or the items' names.
  local function overlay_line_text(line, fields, drawn)
    local Q = VRFW.question
    local card_at = line:find(Q.CARD_MARK, 1, true)
    local has_icon = line:find(Q.ICON_PATTERN) ~= nil
    local grid = line == Q.GRID_MARK
    if drawn and (card_at ~= nil or has_icon or grid) then
      return VRFW.level_picker.fill("VRFW.Text.LevelPickerBlankLine")
    end
    if grid then
      local names, i = {}, 1
      while fields["g" .. i] ~= nil do
        names[i] = tostring(VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, fields["g" .. i], 0) or "?")
        i = i + 1
      end
      return Q.list(names, fields.grid_lines)
    end
    if card_at ~= nil then
      local card = line:sub(card_at + #Q.CARD_MARK)
      local power_at = card:find(Q.POWER_MARK, 1, true)
      local name = power_at ~= nil and card:sub(1, power_at - 1) or card
      local power = power_at ~= nil and card:sub(power_at + #Q.POWER_MARK) or ""
      return line:sub(1, card_at - 1) .. VRFW.level_picker.fill("VRFW.Text.LevelPickerCard", name, power)
    end
    return (line:gsub(Q.ICON_PATTERN, function(place)
      local item = fields["item" .. place]
      if item == nil then
        return ""
      end
      local name = VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, item, 0)
      return type(name) == "string" and name or ""
    end))
  end

  -- The text of message `index` as the window shows it (overlay_line_text for each line of a message with an overlay).
  local function message_text(texts, overlays, index)
    local fields = overlays[index]
    local text = texts[index]
    if fields == nil then
      return text
    end
    local drawn = type(VRFW.pick_overlay) == "table" and VRFW.pick_overlay.available() == true
    local lines = {}
    for line in (text:gsub("\\n", "\n") .. "\n"):gmatch("(.-)\n") do
      lines[#lines + 1] = overlay_line_text(line, fields, drawn)
    end
    return table.concat(lines, "\n")
  end

  --- VRFW.question.pick_view(): what the pick window shows now: the overlay fields of the shown message (nil without), its text as shown and as written, with its card line and item tokens, and its index (messages may share one text and differ only in their overlay) (nil when no pick window is up).
  function VRFW.question.pick_view()
    if state == nil then
      return nil
    end
    return state.overlays[state.shown], state.shown_text, state.texts[state.shown], state.shown
  end

  -- True while input `key` is down on a menu control, as a level (VRFW.key_repeat.held).
  local function held(key)
    return VRFW.key_repeat.held(key, CONTROLS)
  end

  -- Shows message `index`: the retail text change, then the text node written whole.
  local function show_message(index)
    state.shown = index
    VRFW.param.replace(VRFW.question.PICK_PARAM, index)
    local text = message_text(state.texts, state.overlays, index)
    state.shown_text = text
    if type(ChangeText) == "function" then
      ChangeText(text)
    end
    VRFW.host.menu_command(TEXT_SET, state.layer, MESSAGE_NODE, TEXT_FIELD, 0, text)
    VRFW.host.menu_command(TEXT_SET, state.layer, MESSAGE_NODE, SHOWN_FIELD, 0, SHOWN_ALL)
    local sound = tunables ~= nil and tunables.move_sound or nil
    if type(sound) == "string" and sound ~= "" then
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.crc32(sound))
    end
  end

  -- The step the held left / right key makes this frame: one at the press, then one on each repeat while held, after
  -- [config.question_pick] repeat_delay_frames and every repeat_every_frames (frames at 60 fps, timed in real time by
  -- VRFW.key_repeat: the same pace at any frame rate).
  local function key_step()
    local keys = state.keys
    if keys == nil then
      return 0
    end
    local direction = (held(keys[2]) and 1 or 0) - (held(keys[1]) and 1 or 0)
    if state.beat == nil then
      local R = VRFW.key_repeat
      state.beat = tunables ~= nil
        and R.new(R.frames_ms(tunables.repeat_delay_frames), R.frames_ms(math.max(1, tunables.repeat_every_frames)))
        or R.new()
    end
    local beat = state.beat:beat(direction ~= 0 and direction or nil, tunables ~= nil)
    return beat ~= nil and direction or 0
  end

  -- The step the mouse makes this frame: the wheel, or a left click left or right of the message's middle.
  local function pointer_step()
    if tunables == nil then
      return 0
    end
    if state.pointer == nil then
      state.pointer = VRFW.pointer.new()
      state.pointer.reset()
    end
    local pointer = state.pointer
    pointer.begin()
    local x, y = VRFW.host.menu_command(VRFW.commands.LAYER_GLOBAL_POSITION, state.layer, 0)
    if type(x) == "number" and type(y) == "number" then
      local half_width, half_height = tunables.click_half_width_px, tunables.click_half_height_px
      local middle_y = -y + tunables.click_offset_y_px
      local offset = tunables.click_gap_px + half_width
      pointer.box(x - offset, middle_y, half_width, half_height, ZONE_LESS)
      pointer.box(x + offset, middle_y, half_width, half_height, ZONE_MORE)
    end
    local event = pointer.poll()
    if event.wheel ~= nil then
      return -event.wheel
    end
    if event.left and event.click ~= nil then
      return event.click
    end
    return 0
  end

  local function listen()
    if type(IsWaitInput) == "function" and IsWaitInput() then
      return
    end
    local step = key_step()
    if step == 0 then
      step = pointer_step()
    end
    local index = math.max(1, math.min(#state.texts, state.shown + step))
    if index ~= state.shown then
      show_message(index)
    end
  end

  VRFW.host.wrap("SetupGeneralWindow", function(setup)
    return function(text, ...)
      local texts, mode, overlays = split_pick(text)
      if texts == nil then
        state = nil
        return setup(text, ...)
      end
      tunables = tunables or read_tunables()
      key_sets = key_sets or read_key_sets()
      local shown = math.floor(tonumber(VRFW.param.get(VRFW.question.PICK_PARAM)) or 1)
      shown = math.max(1, math.min(#texts, shown))
      local first = message_text(texts, overlays, shown)
      local layer = setup(first, ...)
      state = {texts = texts, overlays = overlays, shown = shown, layer = layer, focus = YES, keys = key_sets[mode], mode = mode,
        shown_text = first, plain = tonumber(VRFW.param.get(VRFW.question.PICK_PLAIN_PARAM)) == 1}
      return layer
    end
  end, { id = "VRFW.question_pick.SetupGeneralWindow" })

  -- frame-calls: only while a pick window is open, polls the keys and the pointer (with the window's position for the
  -- click boxes) each frame: no engine input event yet (native input event follow-up); a text write only on a change
  VRFW.host.wrap("Step", function(step)
    return function(...)
      local r = table.pack(step(...))
      if state ~= nil and state.layer ~= nil then
        listen()
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.question_pick.Step" })

  -- The arrow keys pick the message in the arrows and vertical modes, so the yes / no focus stays where it was while
  -- they are held; the shoulder mode leaves the arrows to the buttons.
  VRFW.host.wrap("OnChangeFocus", function(change)
    return function(layer, ...)
      -- a plain pick's focus goes back to yes for the sound of Accept only (the retail OnEnter plays the second button's
      -- as a «no»): the game has already kept the focused button as the answer by then
      if state ~= nil and state.plain and layer == YES_NO_LAYER then
        if VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, layer) ~= YES then
          VRFW.host.menu_command(VRFW.commands.FOCUS_MOVE, layer, YES)
        end
        return
      end
      if state ~= nil and layer == YES_NO_LAYER then
        if state.mode ~= "shoulder" and state.keys ~= nil and (held(state.keys[1]) or held(state.keys[2])) then
          if VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, layer) ~= state.focus then
            VRFW.host.menu_command(VRFW.commands.FOCUS_MOVE, layer, state.focus)
          end
          return
        end
        state.focus = tonumber((VRFW.host.menu_command(VRFW.commands.FOCUS_INDEX, layer))) or state.focus
      end
      return change(layer, ...)
    end
  end, { id = "VRFW.question_pick.OnChangeFocus" })

  -- A plain pick's button and cursor instances shrink to nothing as they open and again at their open end (after the
  -- game's own open end, which shows the cursor).
  local function shrink(layer, instance)
    if state ~= nil and state.plain and (layer == YES_NO_LAYER or layer == CURSOR_LAYER) then
      VRFW.host.menu_command(SCALE, layer, 0, 0, 1, instance or 0)
    end
  end
  VRFW.host.wrap_once("OnOpenLayer", "VRFW.question_pick.plain", function(open, layer, instance, ...)
    local r = table.pack(open(layer, instance, ...))
    shrink(layer, instance)
    return table.unpack(r, 1, r.n)
  end)
  VRFW.host.wrap_once("OnOpenEndLayer", "VRFW.question_pick.plain", function(open_end, layer, instance, ...)
    local r = table.pack(open_end(layer, instance, ...))
    shrink(layer, instance)
    return table.unpack(r, 1, r.n)
  end)
end
