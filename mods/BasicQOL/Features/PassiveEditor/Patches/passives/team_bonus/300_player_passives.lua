-- BasicQOL «Pasivas de jugador»: a page of «Bonificaciones de equipo» after «Pasivas de equipo» (VRFW.team_bonus_pages,
-- layers in Features/PassiveEditor/player_passives.toml). Two players side by side, each a block: his miniface and name,
-- and under them one row per passive his card shows and the match counts, drawn by the game's own UpdateListItem like the
-- team passive rows. A starter shows his unlocked slots (VRFW.passive_rows: the slot rules' count), the staff the slots
-- whose passive gives the players a staff passive (CMND_VRFW_TEAM_BONUS_MEMBERS, docs/framework/passive-bench.md). A
-- player's own passive is no slot of his card and stays out, so a bench player has no block, nor a member with no row.
-- Up / down (or the wheel) scroll by one line of blocks when they do not fit.
-- The team is read once per screen open (when the page is asked whether it shows).
-- When this file runs before the framework's library, the page waits in the library's queue.
local function register(Pages)
  local C = VRFW.commands
  local log = VRFW.logger.new("BasicQOL player passives")

  local FRAME = "basicqol_player_passives_page"
  local ROW = VRFW.crc32("basicqol_player_passives_row")
  local HEAD = VRFW.crc32("basicqol_player_passives_head")
  local ROW_COUNT, HEAD_COUNT = 20, 8          -- The layers' instances (Features/PassiveEditor/player_passives.toml).
  -- The screen opens and closes the heads and rows with its frames (their layer group, default flags); each is hidden
  -- at its setup until the page places it: one opened by hand held the closing screen for ever.
  VRFW.paint.hidden({ ROW, HEAD })
  local PASSIVE = C.GET_CHARA_TEAM_PASSIVE_INFO   -- (hdl, slot, field): 0 passive id, 1 value, 2 unlocked
  local EFFECT_OF = C.PASSIVE_EFFECT           -- (passive id) -> ok, its effect id (retail soccer_common).
  local NAME = C.GET_CHARA_NAME_TEXT           -- (hdl) -> the player's name
  local MEMBERS = C.VRFW_TEAM_BONUS_MEMBERS    -- (team set) -> handle, place, staff slot bits per member
  local STARTER, STAFF = 0, 2                  -- a member's place (CMND_VRFW_TEAM_BONUS_MEMBERS)
  local crc32 = VRFW.crc32
  local KEYS = { up = { crc32("CMD_UP"), crc32("CMD_VRFW_WHEEL_UP") }, down = { crc32("CMD_DOWN"), crc32("CMD_VRFW_WHEEL_DOWN") } }
  local ANIME_ACTIVE, ANIME_DEFAULT = crc32("Active"), crc32("Default")   -- The row's «Active» look, as the game's rows get it.
  local TEXT_NAME = crc32("_text_name01")
  local FACE, FACE_SLOT = crc32("_icon_chr_dmy01"), crc32("icon_chr_dmy01")
  local HEAD_HIDE = { crc32("_icon_check_box01"), crc32("_icon_check01"), crc32("_icon_series_dmy01"), crc32("_icon_series_dmy02"), crc32("_icon_series_dmy03") }   -- Check box, check, series icons x3.
  local SCROLL_MESHES = { crc32("_scr_line01"), crc32("_scr_obj01") }
  -- The instances may take options.toml [config.passives] page_load_seconds (real seconds) to load before the page
  -- gives up, logged.
  local function load_wait()
    local w = VRFW.key_repeat.wait_seconds(VRFW.host.config("BasicQOL", "passives.page_load_seconds", "number"))
    w:start()
    return w
  end

  -- Layout (screen px, y down): the frame's list area (soccer11_21: scroll bar 251..939, first row at x 539; the
  -- second column mirrors it about the screen centre), the row (soccer11_20: 828 x 92, rows 84 apart as in the list),
  -- the head (team16_03: face 100 px, line 788 px from x -17).
  local LIST_TOP, LIST_BOTTOM, TOP_PAD = 251, 939, 10
  local COLUMN_X = { 539, 1920 - 539 }
  local ROW_HALF_W, ROW_HALF_H, ROW_STEP = 414, 46, 84
  local HEAD_HALF_H, HEAD_INSET = 50, 24

  local S = { slots = nil, cards = {}, elems = {}, total = 0, stops = { 0 }, stop = 1, active = false, opening = nil,
    ready = false, row_set = {}, head_set = {}, row_key = {}, head_key = {}, held = {} }

  local function cmd(...)
    return VRFW.host.command(...)
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  -- The member's unlocked slots in `bits` (nil = the ones his card shows), a row each; a word per slot for the log.
  local function add_slots(card, hdl, bits, why)
    for slot = 0, BasicQOL.passive_session.SLOT_COUNT - 1 do
      local ok, id = cmd(PASSIVE, hdl, slot, 0)
      local oku, unlocked = cmd(PASSIVE, hdl, slot, 2)
      local counts
      if bits == nil then
        counts = VRFW.passive_rows.shown(hdl, slot)
      else
        counts = math.floor(bits / 2 ^ slot) % 2 == 1
      end
      if counts and ok == true and type(id) == "number" and id ~= 0 and oku == true and unlocked == true then
        local _, value = cmd(PASSIVE, hdl, slot, 1)
        local oke, effect = cmd(EFFECT_OF, id)
        local drawn = oke == true and type(effect) == "number" and effect ~= 0 and type(value) == "number"
        if drawn then
          card.rows[#card.rows + 1] = { effect = effect, value = value }
        end
        why[#why + 1] = string.format("s%d %s=%s%s", slot, tostring(id), tostring(value), drawn and "" or " (no effect)")
      end
    end
  end

  -- The blocks of the team the screen shows: { handle, name, rows = { { effect, value } } }, only what counts.
  local function read_cards()
    local ctx = Pages.context()
    if ctx == nil then
      return {}
    end
    local set = ctx.in_match and VRFW.team_loadout.active_set() or ctx.dock
    local answer = { cmd(MEMBERS, set) }
    if type(answer[1]) ~= "number" then
      log("team not readable:", tostring(set))
      return {}
    end
    local cards = {}
    for at = 1, #answer - 2, 3 do
      local hdl, place, bits = answer[at], answer[at + 1], answer[at + 2]
      local card, why = { handle = hdl, rows = {} }, {}
      if place == STARTER then
        add_slots(card, hdl, nil, why)
      elseif place == STAFF then
        add_slots(card, hdl, bits, why)
      end
      local name = cmd(NAME, hdl)
      card.name = type(name) == "string" and name or ""
      if #card.rows > 0 then
        cards[#cards + 1] = card
      end
      -- Diagnostics: each member's place and what of his counts.
      log(string.format("%08X %s (place %s): %d row(s); %s", VRFW.ids.unsigned_or(hdl, 0), card.name, tostring(place),
        #card.rows, table.concat(why, "; ")))
    end
    log(string.format("team set %s (in match %s): %d block(s)", tostring(set), tostring(ctx.in_match), #cards))
    return cards
  end

  -- The blocks, two a line, each a player's head and his rows under it (content y, down from the list's top); then the
  -- content's height and the scroll stops: the tops of the lines of blocks, up to the first one with the rest in view.
  local function lay_out(cards)
    local elems, tops, top = {}, {}, 0
    for first = 1, #cards, 2 do
      tops[#tops + 1] = top
      local lines = 0
      for column = 1, 2 do
        local card = cards[first + column - 1]
        if card ~= nil then
          local x = COLUMN_X[column]
          elems[#elems + 1] = { kind = "head", card = card, x = x - ROW_HALF_W + HEAD_INSET, y = top + ROW_HALF_H }
          for line, row in ipairs(card.rows) do
            elems[#elems + 1] = { kind = "row", row = row, x = x, y = top + line * ROW_STEP + ROW_HALF_H }
          end
          lines = math.max(lines, 1 + #card.rows)
        end
      end
      top = top + lines * ROW_STEP
    end
    local stops = {}
    for _, y in ipairs(tops) do
      stops[#stops + 1] = y
      if top - y <= LIST_BOTTOM - LIST_TOP - TOP_PAD then
        break
      end
    end
    return elems, top, stops
  end

  local function frame_layer()
    return VRFW.crc32(FRAME)
  end

  -- Every instance open (the screen opens them) and loaded, then set up once.
  local function ready()
    if S.ready then
      return true
    end
    local all = true
    for _, pool in ipairs({ { ROW, ROW_COUNT }, { HEAD, HEAD_COUNT } }) do
      for k = 0, pool[2] - 1 do
        if menu(C.IS_OPEN_LAYER, pool[1], k) ~= true then
          all = false
        end
      end
      if menu(C.IS_LOADING_LAYER, pool[1]) == true then
        all = false
      end
    end
    if not all then
      return false
    end
    for k = 0, ROW_COUNT - 1 do
      menu(C.SET_LAYER_VISIBLE, ROW, k, false)
      menu(C.PLAY_ANIME_TYPE, ROW, k, ANIME_ACTIVE, 0, ANIME_DEFAULT)
    end
    for k = 0, HEAD_COUNT - 1 do
      menu(C.SET_LAYER_VISIBLE, HEAD, k, false)
      for _, m in ipairs(HEAD_HIDE) do
        menu(C.SET_MESH_VISIBLE, HEAD, m, false, k)
      end
    end
    S.ready = true
    return true
  end

  local function put_row(k, e, sy)
    if S.row_key[k] ~= e.row then
      S.row_key[k] = e.row
      UpdateListItem(ROW, k, e.row.effect, e.row.value, 0, 0)
    end
    menu(C.SET_LAYER_LOCAL_POS, ROW, e.x, -sy, 0, k)
    menu(C.SET_LAYER_VISIBLE, ROW, k, true)
    S.row_set[k] = true
  end

  local function put_head(k, e, sy)
    if S.head_key[k] ~= e.card then
      S.head_key[k] = e.card
      VRFW.face_icon.face(HEAD, k, { handle = e.card.handle }, FACE, FACE_SLOT)
      menu(C.SET_MENU_TEXT_STRING, HEAD, TEXT_NAME, e.card.name, k)
    end
    menu(C.SET_LAYER_LOCAL_POS, HEAD, e.x, -sy, 0, k)
    menu(C.SET_LAYER_VISIBLE, HEAD, k, true)
    S.head_set[k] = true
  end

  local function hide_from(set, layer, first, count)
    for k = first, count - 1 do
      if set[k] then
        set[k] = nil
        menu(C.SET_LAYER_VISIBLE, layer, k, false)
      end
    end
  end

  -- The cards at the current scroll: every head / row wholly inside the list area takes the next free instance.
  local function draw()
    if not S.active or not ready() then
      return
    end
    local rows, heads, scroll = 0, 0, S.stops[S.stop]
    for _, e in ipairs(S.elems) do
      local sy = LIST_TOP + TOP_PAD + e.y - scroll
      local half = e.kind == "row" and ROW_HALF_H or HEAD_HALF_H
      if sy - half >= LIST_TOP and sy + half <= LIST_BOTTOM then
        if e.kind == "row" and rows < ROW_COUNT then
          put_row(rows, e, sy)
          rows = rows + 1
        elseif e.kind == "head" and heads < HEAD_COUNT then
          put_head(heads, e, sy)
          heads = heads + 1
        end
      end
    end
    if S.drawn ~= heads * 100 + rows then
      S.drawn = heads * 100 + rows
      log(string.format("drawn at scroll %d: %d head(s) of %d, %d row(s) of %d", scroll, heads, #S.cards, rows, ROW_COUNT))
    end
    hide_from(S.row_set, ROW, rows, ROW_COUNT)
    hide_from(S.head_set, HEAD, heads, HEAD_COUNT)
    for _, m in ipairs(SCROLL_MESHES) do
      menu(C.SET_MESH_VISIBLE, frame_layer(), m, #S.stops > 1, 0)
    end
  end

  local function pressed(name)
    local now = false
    for _, key in ipairs(KEYS[name]) do
      if VRFW.input_news.down(key) then
        now = true
      end
    end
    local was = S.held[name]
    S.held[name] = now
    return now and not was
  end

  Pages.add({
    id = "BasicQOL.player_passives",
    frame = FRAME,
    title = VRFW.crc32("BasicQOL.PlayerPassivesTitle"),
    after = 1,
    valid = function()
      S.cards = read_cards()
      S.elems, S.total, S.stops = lay_out(S.cards)
      log(string.format("layout: %d element(s), content %d px, list %d px, %d scroll stop(s)", #S.elems, S.total,
        LIST_BOTTOM - LIST_TOP - TOP_PAD, #S.stops))
      S.stop, S.active, S.ready, S.opening = 1, false, false, nil
      S.row_set, S.head_set, S.row_key, S.head_key, S.held = {}, {}, {}, {}, {}
      S.drawn = nil
      VRFW.face_icon.forget(HEAD)
      return #S.cards > 0
    end,
    enter = function()
      S.active, S.stop, S.held = true, 1, { up = true, down = true }
      if ready() then
        draw()
      else
        S.opening = load_wait()
      end
    end,
    leave = function()
      S.active = false
      hide_from(S.row_set, ROW, 0, ROW_COUNT)
      hide_from(S.head_set, HEAD, 0, HEAD_COUNT)
    end,
    step = function()
      if S.opening ~= nil then
        if ready() then
          S.opening = nil
          draw()
        elseif S.opening:over() then
          log("rows did not load within", S.opening.seconds, "s: page left empty")
          S.opening = nil
        end
        return
      end
      if #S.stops <= 1 then
        return
      end
      local step = (pressed("down") and 1 or 0) - (pressed("up") and 1 or 0)
      local to = math.max(1, math.min(#S.stops, S.stop + step))
      if to ~= S.stop then
        S.stop = to
        log(string.format("scroll stop %d of %d", S.stop, #S.stops))
        draw()
      end
    end,
  })
end

if VRFW.team_bonus_pages ~= nil then
  register(VRFW.team_bonus_pages)
else
  VRFW.team_bonus_pages_queue = VRFW.team_bonus_pages_queue or {}
  table.insert(VRFW.team_bonus_pages_queue, register)
end
