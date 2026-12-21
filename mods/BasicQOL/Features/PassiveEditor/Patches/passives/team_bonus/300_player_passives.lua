-- BasicQOL «Pasivas de jugador»: a page of «Bonificaciones de equipo» after «Pasivas de equipo» (VRFW.team_bonus_pages,
-- layers in Features/PassiveEditor/player_passives.toml). The cells of «Pasivas de equipo»: two a line, a player's cell
-- (miniface and name) first on a line of its own, then a row per passive effect of his (the same effect and condition are
-- one effect id: their values summed), drawn by the game's own UpdateListItem like the team passive rows. Only what
-- counts in a match (CMND_VRFW_TEAM_BONUS_MEMBERS, docs/framework/passive-bench.md): a starter his unlocked slots and his
-- own passive (CMND_VRFW_OWN_PASSIVE); a bench player his own passive alone at the bench's share, the row's number the
-- shared one and, small and grey, «(whole × 1/2)»; the staff the slots whose passive gives the players a staff passive.
-- A member with nothing that counts has no cell. Up / down (or the wheel) scroll by one line when the cells do not fit.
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
  local MEMBERS = C.VRFW_TEAM_BONUS_MEMBERS    -- (team set) -> bench share, then handle, place, staff slot bits per member
  local OWN = C.VRFW_OWN_PASSIVE               -- (hdl) -> his own passive id, open
  local SKILL_INFO, INFO_VALUE = C.GET_PASSIVE_SKILL_INFO, 1                -- (field, passive id): 1 its value
  local DESCRIPTION = C.PASSIVE_DESCRIPTION    -- (passive id, 0) -> has, its text
  local STARTER, BENCH, STAFF = 0, 1, 2        -- a member's place (CMND_VRFW_TEAM_BONUS_MEMBERS)
  local crc32 = VRFW.crc32
  local PART, PART_PERCENT = crc32("BasicQOL.PlayerPassivesPart"), crc32("BasicQOL.PlayerPassivesPartPercent")
  local PART_NODE = crc32("_text_archetype01") -- the row's small right text (VRFW Archetypes/Menus/team_bonus_row.toml)
  local GREY, PLAIN = "[CGRAYOUT04]", "[C]"
  local MENU_CTRL = { crc32("MENU_CTRL") }                               -- The controls the keys are asked on.
  local ANALOG_CTRL = { crc32("MENU_CTRL_WITH_ANALOG_MOVE_FOCUS") }      -- Diagnostics only.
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

  local S = { slots = nil, cards = {}, elems = {}, total = 0, scroll = 0, max_scroll = 0, active = false, opening = nil,
    ready = false, row_set = {}, head_set = {}, row_key = {}, head_key = {}, held = {} }

  local function cmd(...)
    return VRFW.host.command(...)
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  -- An amount as the row shows it (the game's decimals for that effect).
  local function shown(effect, value)
    if type(MENU_DEF) == "table" and type(MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue) == "function" then
      local digits, v = MENU_DEF.CalcPassiveEffectNeedDecimalDigitAndDisplayValue(effect, value)
      if type(digits) == "number" and type(v) == "number" then
        return string.format("%." .. math.max(0, math.floor(digits)) .. "f", v)
      end
    end
    return string.format("%g", value)
  end

  -- A share as a part: «1/2», else its number.
  local function part_of(share)
    local n = 1 / share
    return math.abs(n - math.floor(n + 0.5)) < 1e-6 and string.format("1/%d", math.floor(n + 0.5)) or string.format("%g", share)
  end

  -- The small grey «(whole × part)» of a shared row.
  local function part_text(passive, effect, whole, share)
    local has, text = cmd(DESCRIPTION, passive, 0)
    local percent = has == true and type(text) == "string" and string.find(text, "%", 1, true) ~= nil
    local form = cmd(C.TEXT_GET, percent and PART_PERCENT or PART)
    if type(form) ~= "string" then
      return ""
    end
    form = string.gsub(form, "{1}", (string.gsub(shown(effect, whole), "%%", "%%%%")))
    form = string.gsub(form, "{2}", part_of(share))
    return GREY .. form .. PLAIN
  end

  -- A row of passive `passive` of `value` into `card`: whole rows of one effect summed, a shared one a row of its own.
  local function add_row(card, by_effect, passive, value, share)
    local ok, effect = cmd(EFFECT_OF, passive)
    if not (ok == true and type(effect) == "number" and effect ~= 0 and type(value) == "number") then
      return false
    end
    if share < 1 then
      card.rows[#card.rows + 1] = { effect = effect, value = value * share, part = part_text(passive, effect, value, share) }
      return true
    end
    local row = by_effect[effect]
    if row == nil then
      row = { effect = effect, value = 0, part = "" }
      by_effect[effect] = row
      card.rows[#card.rows + 1] = row
    end
    row.value = row.value + value
    return true
  end

  -- The member's unlocked slots in `bits` (nil = all) as rows; a word per slot for the log.
  local function add_slots(card, by_effect, hdl, bits, why)
    for slot = 0, BasicQOL.passive_session.SLOT_COUNT - 1 do
      local ok, id = cmd(PASSIVE, hdl, slot, 0)
      local oku, unlocked = cmd(PASSIVE, hdl, slot, 2)
      local counts = bits == nil or math.floor(bits / 2 ^ slot) % 2 == 1
      if counts and ok == true and type(id) == "number" and id ~= 0 and oku == true and unlocked == true then
        local _, value = cmd(PASSIVE, hdl, slot, 1)
        why[#why + 1] = string.format("s%d %s=%s%s", slot, tostring(id), tostring(value), add_row(card, by_effect, id, value, 1) and "" or " (no effect)")
      end
    end
  end

  -- His own passive at `share` as a row.
  local function add_own(card, by_effect, hdl, share, why)
    local id, open = cmd(OWN, hdl)
    if type(id) ~= "number" or id == 0 or open ~= true then
      return
    end
    local value = cmd(SKILL_INFO, INFO_VALUE, id)
    why[#why + 1] = string.format("own %s=%s x%g%s", tostring(id), tostring(value), share, add_row(card, by_effect, id, value, share) and "" or " (no effect)")
  end

  -- The cells of the team the screen shows: { handle, name, rows = { { effect, value, part } } }, only what counts.
  local function read_cards()
    local ctx = Pages.context()
    if ctx == nil then
      return {}
    end
    local set = ctx.in_match and VRFW.team_loadout.active_set() or ctx.dock
    local answer = { cmd(MEMBERS, set) }
    local share = answer[1]
    if type(share) ~= "number" then
      log("team not readable:", tostring(set))
      return {}
    end
    local cards = {}
    for at = 2, #answer - 2, 3 do
      local hdl, place, bits = answer[at], answer[at + 1], answer[at + 2]
      local card, by_effect, why = { handle = hdl, rows = {} }, {}, {}
      if place == STARTER then
        add_slots(card, by_effect, hdl, nil, why)
        add_own(card, by_effect, hdl, 1, why)
      elseif place == BENCH then
        if share > 0 then add_own(card, by_effect, hdl, share, why) end
      elseif place == STAFF then
        add_slots(card, by_effect, hdl, bits, why)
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
    log(string.format("team set %s (in match %s), bench share %g: %d cell(s)", tostring(set), tostring(ctx.in_match), share, #cards))
    return cards
  end

  -- The cells, two a line like «Pasivas de equipo»: a player's cell first on a line of its own, then his rows (content
  -- y, down from the list's top).
  local function lay_out(cards)
    local elems, cell = {}, 0
    for _, card in ipairs(cards) do
      cell = cell + cell % 2
      local cells = { { kind = "head", card = card } }
      for _, row in ipairs(card.rows) do
        cells[#cells + 1] = { kind = "row", row = row }
      end
      for _, e in ipairs(cells) do
        local cx = COLUMN_X[cell % 2 + 1]
        e.x = e.kind == "head" and cx - ROW_HALF_W + HEAD_INSET or cx
        e.y = math.floor(cell / 2) * ROW_STEP + ROW_HALF_H
        elems[#elems + 1] = e
        cell = cell + 1
      end
    end
    local total = math.ceil(cell / 2) * ROW_STEP
    local over = total + TOP_PAD - (LIST_BOTTOM - LIST_TOP)
    return elems, total, over > 0 and math.ceil(over / ROW_STEP) * ROW_STEP or 0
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
      menu(C.SET_MENU_TEXT_STRING, ROW, PART_NODE, e.row.part, k)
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
    local rows, heads = 0, 0
    for _, e in ipairs(S.elems) do
      local sy = LIST_TOP + TOP_PAD + e.y - S.scroll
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
      log(string.format("drawn at scroll %d: %d head(s) of %d, %d row(s) of %d", S.scroll, heads, #S.cards, rows, ROW_COUNT))
    end
    hide_from(S.row_set, ROW, rows, ROW_COUNT)
    hide_from(S.head_set, HEAD, heads, HEAD_COUNT)
    for _, m in ipairs(SCROLL_MESHES) do
      menu(C.SET_MESH_VISIBLE, frame_layer(), m, S.max_scroll > 0, 0)
    end
  end

  local function pressed(name)
    local now = false
    for _, key in ipairs(KEYS[name]) do
      if VRFW.input_news.down(key, MENU_CTRL) then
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
      S.elems, S.total, S.max_scroll = lay_out(S.cards)
      log(string.format("layout: %d element(s), content %d px, list %d px, max scroll %d px", #S.elems, S.total,
        LIST_BOTTOM - LIST_TOP - TOP_PAD, S.max_scroll))
      S.scroll, S.active, S.ready, S.opening = 0, false, false, nil
      S.row_set, S.head_set, S.row_key, S.head_key, S.held = {}, {}, {}, {}, {}
      S.drawn, S.analog_seen = nil, false
      VRFW.face_icon.forget(HEAD)
      return #S.cards > 0
    end,
    enter = function()
      S.active, S.scroll, S.held = true, 0, { up = true, down = true }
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
      if S.max_scroll <= 0 then
        return
      end
      local step = (pressed("down") and ROW_STEP or 0) - (pressed("up") and ROW_STEP or 0)
      -- Diagnostics: the up / down presses the analog-focus control sees while the menu control does not.
      local analog = VRFW.input_news.down(KEYS.down[1], ANALOG_CTRL) or VRFW.input_news.down(KEYS.up[1], ANALOG_CTRL)
      if analog and not S.analog_seen and step == 0 and not S.held.up and not S.held.down then
        log("up / down seen on the analog-focus control only: no scroll")
      end
      S.analog_seen = analog
      local to = math.max(0, math.min(S.max_scroll, S.scroll + step))
      if to ~= S.scroll then
        S.scroll = to
        log(string.format("scroll %d / %d px", S.scroll, S.max_scroll))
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
