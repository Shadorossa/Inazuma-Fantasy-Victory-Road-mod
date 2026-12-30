-- ability_list_menu: the right side of an awakening's row (owner 2026-12-28, the mockups he chose), [card.awakening]:
-- two panels at a fixed place under the name band, whatever they hold.
-- * «Awakening Effects»: what effects_box.lua reads from the rules, the main ones in big boxes with their number big, the
--   stats in small rows (two columns when they are many).
-- * Under it «Description», as tall as its text; on an awakening for a list of players (Spirit Miximax) «Usable By»
--   instead: how many they are, a page of them in two columns (face and name, as the users of a miximax), the one shown
--   lit and the others dimmed, who his miximax is with, the page dots. L2 / R2 turn through them, the right stick turns the
--   page (its first player shows) and a click on a row picks him (keshin_skill_model.lua K.turn_user): the model in the
--   middle becomes that player with his miximax on.
-- The panels are copies of the card (VictoryRoadDeluxe.keshin_passive_box.open_copy: the card's own plate and title row);
-- what is on them is drawn with panel_draw.lua (plain quads and text lines) and on the user plates of skill_users.lua for
-- the players (Keshin/Menus/aura_users.toml). Every text is measured, made smaller, broken and at last cut to its room, so
-- any language stays inside. Colours: the VRFW UI palette and the menus' contrast colour.
-- Event-driven: a card fill, L2 / R2, the right stick, a click, the band's moves, Back; the step only waits for the
-- stick to be let go. No engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.awakening_panel = VictoryRoadDeluxe.awakening_panel or {}
do
  local P = VictoryRoadDeluxe.awakening_panel
  local CARD = @CARD@
  local G = CARD.awakening
  local USERS, CARDS, D = VictoryRoadDeluxe.skill_users, VictoryRoadDeluxe.skill_card, VictoryRoadDeluxe.panel_draw
  local C = {
    VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,               -- (layer, instance, on)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,               -- (layer, text node, string, instance)
  }
  local N = { PLATE = @crc:_fs_win_base01@, TITLE_ROW = @crc:_pos_page_title01@, TITLE = @crc:_text_page_title01@ }
  local AXIS = { X = 0, Y = 1 }
  local EFFECTS, INFO_PANEL = VRFW.crc32(G.effects_panel), VRFW.crc32(G.info_panel)
  local DOTS = VRFW.crc32(G.dots.layer)
  local OWNER = "awakening"
  --- The function of the click's input rows (Keshin/Menus/aura_users.toml).
  local CLICK = @crc:VictoryRoadDeluxe.AwakeningFace.Click@
  --- The functions of the right stick's input rows (Keshin/Menus/awakening_pages.toml): a push left, a push right.
  local PAGE_TURN = { [@crc:VictoryRoadDeluxe.AwakeningPage.Prev@] = -1, [@crc:VictoryRoadDeluxe.AwakeningPage.Next@] = 1 }
  --- The input that is on while the stick is held that way.
  local PAGE_INPUT = { [-1] = @crc:CMD_VICTORYROADDELUXE_AWAKENING_PAGE_PREV@, [1] = @crc:CMD_VICTORYROADDELUXE_AWAKENING_PAGE_NEXT@ }
  -- where the panels stand on the screen: px of a 1920 x 1080 menu, y down
  local LEFT = CARD.panel.left

  local function menu(cmd, ...)
    return VRFW.host.menu_command(cmd, ...)
  end

  --- What shows on this opening: nil = not built, else { shown = { move, lines } or nil, rows = the players
  --- drawn ({ at, chara, x, y, lit }, x and y = their faces' centres) }.
  P.state = nil

  -- Panel `layer` (a copy of the card on the cards' anchor) with its top at screen y `top`, `height` px tall.
  local function panel(layer, top, height, title)
    local st = CARDS.state
    -- card px, y up from the card's centre, which the anchor moved `down` px
    local y = CARD.centre[2] + (st ~= nil and st.down or 0) - top
    menu(VRFW.commands.NODE_POSITION, layer, 0, N.PLATE, AXIS.Y, y)
    menu(VRFW.commands.NODE_SIZE, layer, 0, N.PLATE, CARD.panel.width, height)
    menu(VRFW.commands.NODE_POSITION, layer, 0, N.TITLE_ROW, AXIS.X, G.title_row[1] - CARD.size[1] / 2)
    menu(VRFW.commands.NODE_POSITION, layer, 0, N.TITLE_ROW, AXIS.Y, y - G.title_row[2])
    menu(C.TEXT, layer, N.TITLE, title, 0)
    menu(C.VISIBLE, layer, 0, true)
  end

  -- ---------------------------------------------------------------- the effects

  -- The name of effect `line`, with how long it lasts after it.
  local function name_of(line)
    return line.extra ~= nil and line.name .. CARD.effects.separator .. line.extra or line.name
  end

  local function big_box(line, y)
    local B, room = G.big, G.width
    D.quad(B.fill, G.left + B.mark, y, room - B.mark, B.height)
    D.quad(B.mark_role, G.left, y, B.mark, B.height)
    local wide = D.width_of(line.value, B.value_px)
    D.text(line.value, G.left + room - B.pad, y + B.height / 2, B.value_px, 1, B.role)
    D.block(name_of(line), G.left + B.pad, y + B.height / 2, B.name_px, 0, B.role, room - wide - 3 * B.pad, B.lines)
  end

  local function small_row(line, x, y, room)
    local R = G.small
    local wide = D.width_of(line.value, R.value_px)
    D.text(line.value, x + room, y + R.pitch / 2, R.value_px, 1, R.role)
    D.block(name_of(line), x, y + R.pitch / 2, R.name_px, 0, R.role, room - wide - R.gap, 1)
  end

  -- An effect in a box of its half of the panel: its name over its number.
  local function pair_box(line, x, y, room)
    local B = G.pair
    D.quad(B.fill, x, y, room, B.height)
    D.block(name_of(line), x + room / 2, y + B.name_y, B.name_px, 0.5, B.role, room - 2 * B.pad, B.lines)
    D.text(line.value, x + room / 2, y + B.value_y, B.value_px, 0.5, B.role)
  end

  -- Draws the effects from y `y` down and answers where they end. `users`: the awakening is for a list of players.
  local function draw_effects(lines, y, users)
    if users then
      local columns = G.pair.columns
      local room = (G.width - (columns - 1) * G.pair.gap) / columns
      for i, line in ipairs(lines) do
        local column = (i - 1) % columns
        pair_box(line, G.left + column * (room + G.pair.gap), y, room)
        if column == columns - 1 or i == #lines then
          y = y + G.pair.height + G.pair.gap
        end
      end
      local note = G.note
      local rows, size = D.fit(tostring(VRFW.host.text(note.text) or ""), note.px, G.width, note.lines)
      return D.lines({ lines = rows, size = size }, G.left, y, 0, note.role)
    end
    local big, small = {}, {}
    for _, line in ipairs(lines) do
      local list = (line.stat or #big >= G.big.most) and small or big
      list[#list + 1] = line
    end
    for _, line in ipairs(big) do
      big_box(line, y)
      y = y + G.big.height + G.big.gap
    end
    local columns = #small > G.small.one_column and G.small.columns or 1
    local room = (G.width - (columns - 1) * G.small.column_gap) / columns
    for i, line in ipairs(small) do
      local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
      small_row(line, G.left + column * (room + G.small.column_gap), y + row * G.small.pitch, room)
    end
    return y + math.ceil(#small / columns) * G.small.pitch
  end

  -- ---------------------------------------------------------------- the description, the players

  local function description_of(move)
    local INFO = VictoryRoadDeluxe.skill_info
    local id = INFO.get(move, INFO.FIELD.desc)
    local text = type(id) == "number" and VRFW.host.command(VRFW.commands.SKILL_TEXT, id) or nil
    return type(text) == "string" and VictoryRoadDeluxe.keshin_passive_box.plain_text(text) or ""
  end

  -- «Description» from screen y `top`, as tall as its text.
  local function draw_description(move, top)
    local T = G.description
    local text = description_of(move)
    if text == "" then
      menu(C.VISIBLE, INFO_PANEL, 0, false)
      return
    end
    local lines, size = D.fit(text, T.px, G.width, T.lines)
    for i, line in ipairs(lines) do
      D.line(line, G.left, top + G.content + (i - 0.5) * T.pitch, size, 0, T.role)
    end
    panel(INFO_PANEL, top, G.content + #lines * T.pitch + G.bottom, VRFW.host.text(T.title))
  end

  local function chara_name(chara)
    local name = chara ~= 0 and VRFW.host.command(VRFW.commands.CHARA_NAME, chara) or nil
    return type(name) == "string" and name or ""
  end

  -- The players on a page of «Usable By».
  local PER_PAGE = #G.users.columns * G.users.rows

  -- The place in entry `entry` of the player shown, his page (from 0) and how many pages there are.
  local function page_of(entry)
    local count = #entry.list
    local at = math.max(1, math.min(entry.at, count))
    return at, math.floor((at - 1) / PER_PAGE), math.ceil(count / PER_PAGE)
  end

  -- «Usable By» from screen y `top`: the page of entry `entry` that holds the player shown.
  local function draw_users(entry, top)
    local U = G.users
    local count = #entry.list
    D.text(VRFW.text_fold.fill_template(VRFW.host.text(U.count), count), G.left + G.width, top + G.title_y, U.count_px,
      1, U.count_role)
    local at, page, pages = page_of(entry)
    local rows = {}
    for i = 1, math.min(PER_PAGE, count - page * PER_PAGE) do
      local column, row = (i - 1) % #U.columns, math.floor((i - 1) / #U.columns)
      local index = page * PER_PAGE + i
      rows[i] = { at = index, chara = entry.list[index].user, lit = index == at,
        x = LEFT + P.away() + G.left + U.columns[column + 1], y = top + G.content + U.first + row * U.pitch }
    end
    USERS.draw_page(rows, function(layer, inst)
      D.raise(layer, inst, D.ABOVE.FACE)
    end)
    P.state.rows = rows
    -- who the miximax of the player shown is with
    local y = top + G.content + U.rows * U.pitch + U.bar_gap
    D.quad(U.fill, G.left, y, G.width, U.bar_height)
    local shown = entry.list[at]
    local partner = chara_name(shown.partner)
    if partner ~= "" then
      if shown.count > 1 then
        partner = partner .. string.format(" +%d", shown.count - 1)
      end
      local text = VRFW.text_fold.fill_template(VRFW.host.text(U.miximax), partner)
      D.block(text, G.left + G.width / 2, y + U.bar_height / 2, U.miximax_px, 0.5, U.miximax_role, G.width - 2 * U.pad, 1)
    end
    y = y + U.bar_height + U.dots_gap
    VRFW.page_dots.show(DOTS, pages, page, LEFT + P.away() + G.left + G.width / 2, -y,
      D.priority(D.ABOVE.QUAD))
    panel(INFO_PANEL, top, y - top + U.bottom, VRFW.host.text(U.title))
  end

  -- ---------------------------------------------------------------- showing

  -- Opens the copies, once per opening.
  local function build()
    if P.state ~= nil then
      return P.state
    end
    local copies = VictoryRoadDeluxe.keshin_passive_box
    for _, layer in ipairs({ EFFECTS, INFO_PANEL }) do
      copies.open_copy(layer, 0, 0, { VRFW.crc32(G.title_page) }, { N.TITLE }, true)
    end
    P.state = { rows = {} }
    return P.state
  end

  -- Hides everything drawn over the panels.
  local function clear()
    D.stop(OWNER)
    USERS.draw_page({})
    VRFW.page_dots.hide(DOTS)
  end

  local function draw()
    local state = P.state
    local shown = state ~= nil and state.shown or nil
    if shown == nil then
      return
    end
    local entry = USERS.of(shown.move)
    local users = entry ~= nil and #entry.list > 0
    local top = G.top
    if #shown.lines > 0 or users then
      local ends = draw_effects(shown.lines, top + G.content, users)
      panel(EFFECTS, top, ends - top + G.bottom, VRFW.host.text(G.title))
      top = ends + G.bottom + G.gap
    else
      menu(C.VISIBLE, EFFECTS, 0, false)
    end
    if users then
      draw_users(entry, top)
    else
      USERS.draw_page({})
      VRFW.page_dots.hide(DOTS)
      state.rows = {}
      draw_description(shown.move, top)
    end
  end

  --- The px the panels stand right of their place (the model viewer moves the cards off the screen).
  function P.away()
    return CARDS.state ~= nil and CARDS.state.away or 0
  end

  -- Draws the panels again.
  local function request()
    D.start(OWNER, EFFECTS, LEFT + P.away(), draw)
  end

  --- Shows the panels of awakening `move` with its effects `lines` ({ name, value, extra, stat }).
  function P.show(move, lines)
    build().shown = { move = move, lines = lines }
    request()
  end

  --- Hides the panels (another kind of move, the retail card, Back).
  function P.hide()
    local state = P.state
    if state == nil or state.shown == nil then
      return
    end
    state.shown, state.rows = nil, {}
    menu(C.VISIBLE, EFFECTS, 0, false)
    menu(C.VISIBLE, INFO_PANEL, 0, false)
    clear()
  end

  -- Another player of the move shown (L2 / R2, the right stick, a click): his row lit, his page.
  USERS.follow(function(move)
    local shown = P.state ~= nil and P.state.shown or nil
    if shown ~= nil and VRFW.ids.unsigned(shown.move) == VRFW.ids.unsigned(move) then
      request()
    end
  end)

  -- the model viewer moves the cards away and back: what is drawn on the pools goes with them
  CARDS.follow_away(function()
    if P.state ~= nil and P.state.shown ~= nil then
      request()
    end
  end)

  -- The entry of the awakening shown when it is for a list of players, or nil.
  local function users_shown()
    local shown = P.state ~= nil and P.state.shown or nil
    return shown ~= nil and USERS.of(shown.move) or nil
  end

  --- True while «Usable By» has more than one page.
  function P.has_pages()
    local entry = users_shown()
    if entry == nil then
      return false
    end
    local _, _, pages = page_of(entry)
    return pages > 1
  end

  -- The way the stick is held since the last page turned (-1 / 1), nil once it was let go: the game calls the function
  -- of an analogue input on every frame it is held, and one push turns one page.
  local pushed = nil

  -- The page before or after (`dir` -1 / 1), round the end: its first player shows.
  local function turn_page(dir)
    if pushed == dir then
      return
    end
    pushed = dir
    if P.has_pages() then
      local _, page, pages = page_of(users_shown())
      VictoryRoadDeluxe.keshin_skill_model.turn_user(0, (page + dir) % pages * PER_PAGE + 1)
    end
  end

  -- The player whose row is under the pointer, or nil.
  local function row_at_pointer()
    local x, y = VRFW.screen_space.pointer(G.anchor[1], G.anchor[2])
    if x == nil then
      return nil
    end
    for _, row in ipairs(P.state.rows) do
      local right = x - row.x
      if right >= -G.users.pitch / 2 and right <= G.users.row_width and math.abs(y - row.y) <= G.users.pitch / 2 then
        return row.at
      end
    end
    return nil
  end

  -- the right stick: the page; a click of the mouse: the player whose row is under it, anywhere else it is the screen's
  VRFW.host.wrap("OnFunction", function(game_function)
    return function(id, ...)
      if PAGE_TURN[id] ~= nil then
        turn_page(PAGE_TURN[id])
        return
      end
      if id == CLICK then
        local at = P.state ~= nil and P.state.shown ~= nil and row_at_pointer() or nil
        if at ~= nil then
          VictoryRoadDeluxe.keshin_skill_model.turn_user(0, at)
        end
        return
      end
      if game_function ~= nil then
        return game_function(id, ...)
      end
    end
  end)

  -- frame-calls: the stick let go, asked only after a push, and only when the player's input changed (VRFW.input_news)
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if pushed ~= nil and not VRFW.input_news.down(PAGE_INPUT[pushed]) then
        pushed = nil
      end
      return game_step(...)
    end
  end)

  -- «Page» with the right stick in the button guide (keshin_skill_model.lua attaches it) while there are more pages
  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "VictoryRoadDeluxe.AwakeningPage",
      menu = VRFW.host.stem(),
      text = VRFW.crc32(G.users.page_text),
      icon = VRFW.crc32(G.users.page_glyph),
      order = G.users.page_order,
      mouse = false,
      when = P.has_pages,
    })
  end

  -- a new opening builds its layers again
  VRFW.host.wrap("OnInit", function(game_init)
    return function(...)
      if P.state ~= nil then
        clear()
        P.state = nil
      end
      pushed = nil
      return game_init(...)
    end
  end)
end
