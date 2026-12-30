-- «Free match» (soccer_vs_cpu_list_menu; docs/framework/free-match-tabs.md «The rival screen»): the rival is picked in a
-- carousel of crests (VRFW.crest_screen) under the season bar, with his line-up below it and the kit and the crest his
-- match can give at the left; X opens the game's «Drop Rate» window on that match (VRFW.drop_window). The game's list
-- stays open off the screen and keeps its job: it is moved to the rival at the centre once the carousel rests, and
-- everything that hangs on its focus (the panel, the class shown, the mods' listeners) runs then, once. The contact hub
-- uses the same screen without marks, prizes or drops.
-- Places, colours and times: BasicQOL's options.toml [config.free_match_screen]; layers and keys: ../../Menus/.
if VRFW.host ~= nil then
  local crc = VRFW.crc32
  local STEM = "soccer_vs_cpu_list_menu"
  local MOD, CONFIG, OWNER = "BasicQOL", "free_match_screen.", "BasicQOL.free_match_screen"
  local FIRST = -1000                -- the priority of the handlers that run before every other one
  local S = {
    LIST = crc("team05_03_soccer_cpu_opponent_list"),
    LIST_ROOT = crc("team05_03_output"),           -- the root node of the list's layout: its rows' places hang on it
    ITEM = crc("mainmenu90_19_vs_cpu_list_item"),
    TABS = crc("cmn06_01_list_tab_attach"),        -- the season bar, and its tabs
    TAB_ITEM = crc("cmn06_20_list_tab_item"),
    TABS_TEXTS = { crc("_text_list_tab01"), crc("_text_btn_l01"), crc("_text_btn_r01") },
    PANEL = crc("mainmenu90_34_cpu_team_formation"),
    FRAME = crc("soccer11_02_formation_frame"),
    CARD = crc("team00_01_chara_card_for_soccer"),
    GUIDE = crc("mainmenu90_05_content_guide_line01"),
    GUIDE_TEXT = crc("_text_guide01"),
    NAME_PILL = crc("team00_16_nickname"),         -- the plate of the key that now opens the «Drop Rate» window
    -- this screen's layers (Menus/free_match_screen.toml) and their instances
    PLATE = crc("basicqol_free_match_plate"), PLATE_COUNT = 44,
    CREST = crc("basicqol_free_match_crest"),
    ICON = crc("basicqol_free_match_icon"),
    TEXT = crc("basicqol_free_match_text"), TEXT_COUNT = 5,
    LINE = { NAME = 0, KEY_LEFT = 1, KEY_RIGHT = 2, KEY_PREV = 3, KEY_NEXT = 4 },
    REACH = 3,                       -- crests at each side of the centre one
    PRIZE_CREST = 8, TICK = 9, MARK = 11, MARKS = 5,   -- crest instances after the carousel's ring (2 ticks, the marks)
    -- key functions: the list tools' block jump, on up / down here (left / right move the carousel)
    BLOCK_PREV = crc("vrfw_fm_list_block_prev"), BLOCK_NEXT = crc("vrfw_fm_list_block_next"),
    UP = crc("BasicQOL.FreeMatch.Up"), DOWN = crc("BasicQOL.FreeMatch.Down"),
    LEFT_KEY = crc("CMD_LEFT"), RIGHT_KEY = crc("CMD_RIGHT"),
    TEAM = { NAME = 2, UNIFORM = 4, EMBLEM = 6 },  -- fields of TEAM_INFO
    TICK_ATLAS = "#/menu/10_win/win07/win07_04/win07_04.g4tx", TICK_SPRITE = crc("icon_check01"),
    SE_MOVE = crc("sy0005"),
    TOP_GUIDE = 11,                  -- the argument the game writes its button guide with; none = the guide goes
    TAB_CHECK_FRAMES = 3, TAB_CHECKS = 20,         -- the season bar is measured every 3 frames, at most 20 times
    active = false, games = {}, count = 0, index = 0,
    shown = nil,                     -- the row the panel shows; nil = none of this list yet
    last = nil,                      -- { team, game } of the panel's last draw
    drops = nil,                     -- { game, class, classes } of the «Drop Rate» window; nil = the match drops nothing
    guided = false,                  -- the key guide shows
    windowed = false,                -- the «Drop Rate» window is up
  }

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("BasicQOL free match")
    logger(...)
  end

  local function menu(...)
    return VRFW.host.menu_command(...)
  end

  local function on(point, phase, fn, spec)
    spec = spec or {}
    spec.id, spec.phase, spec.fn = OWNER .. "." .. point .. "." .. phase, phase, fn
    VRFW.host.on(STEM, point, spec)
  end

  local function unsigned(v)
    return type(v) == "number" and VRFW.ids.unsigned(v) or 0
  end

  -- True where the list plays no match (the contact hub): no marks or prizes.
  local function bare()
    return VRFW.free_match.off()
  end

  VRFW.crest_screen.hide_guide()

  local screen = VRFW.crest_screen.new({ menu = STEM, owner = OWNER, mod = MOD, config = CONFIG, log = log,
    numbers = { "settle_seconds", "crest_scale_1", "crest_scale_2", "crest_scale_3", "crest_alpha_1", "crest_alpha_2",
      "crest_alpha_3", "season_x", "season_y", "season_scale", "season_bar_x",
      "season_bar_y", "season_key_x", "season_key_scale", "arrow_key_scale", "season_page_x", "season_page_w", "season_page_dy", "line_w", "line_h",
      "line_fade", "line_alpha", "name_x", "name_y", "name_scale", "name_room", "mark_size", "mark_step",
      "mark_gap", "prize_x", "prize_y", "prize_size", "prize_step", "prize_corner",
      "prize_edge", "prize_kit_size", "prize_crest_size", "prize_tick_size", "prize_tick_inset", "note_dx", "note_dy",
      "priority_plate", "priority_edge", "priority_crest", "priority_tick", "priority_season_keys" },
    colours = { "prize_colour" },
    plate = S.PLATE, crest = S.CREST, text = S.TEXT, icon = S.ICON, plate_count = S.PLATE_COUNT, reach = S.REACH,
    looks = function(L)
      return { [0] = { scale = 1, alpha = 1 }, { scale = L.crest_scale_1, alpha = L.crest_alpha_1 },
        { scale = L.crest_scale_2, alpha = L.crest_alpha_2 }, { scale = L.crest_scale_3, alpha = L.crest_alpha_3 } }
    end })

  -- ---------------------------------------------------------------- the rivals of the season

  local function team_field(team, field, ...)
    local ok, value = VRFW.host.command(VRFW.commands.TEAM_INFO, team, field, ...)
    if ok then
      return value
    end
    return nil
  end

  -- The team a game's row shows: the one of the class the list previews it at.
  local function team_of(game)
    local class = not bare() and VRFW.free_match.preview(game) or nil
    local ok, team = VRFW.host.command(VRFW.commands.GAME_RIVAL_TEAM, game, class)
    return ok and team or nil
  end

  local function emblem_at(row)
    local game = S.games[row + 1]
    if game == nil then
      return 0
    end
    if S.emblems[game] == nil then
      local team = team_of(game)
      S.emblems[game] = team ~= nil and team_field(team, S.TEAM.EMBLEM, 0) or 0
    end
    return S.emblems[game]
  end

  -- The games of the list just built, in its order. Without them (the list hook is not live) a rival's crest shows once
  -- he has been at the centre.
  local function read_games()
    S.games = {}
    local _, count = pcall(menu, VRFW.commands.LIST_FOCUS_DATA, 1)
    S.count = type(count) == "number" and count or 0
    while #S.games < S.count do
      local r = table.pack(VRFW.host.command(VRFW.commands.VRFW_FM_LIST_GAMES, #S.games))
      if r[1] ~= S.count or r.n < 2 then
        log("the list has", S.count, "rows and its games answer", r[1], ": crests show as the rivals are pointed at")
        S.games = {}
        return
      end
      for i = 2, r.n do
        S.games[#S.games + 1] = r[i]
      end
    end
  end

  -- ---------------------------------------------------------------- the season bar

  -- The game's bar and tabs at the screen's place, without the season's name and the bar's own key glyphs.
  local function hide_tab_texts()
    for _, text in ipairs(S.TABS_TEXTS) do
      menu(VRFW.commands.SET_MENU_TEXT_VISIBLE, S.TABS, text, false, 0)
    end
  end

  local function move_tabs()
    local L = screen.L
    menu(VRFW.commands.SET_LAYER_LOCAL_POS, S.TABS, S.tabs_x, L.season_bar_y * L.season_scale - L.season_y, 0, 0)
  end

  local function place_tabs()
    local L = screen.L
    menu(VRFW.commands.SET_LAYER_LOCAL_SCALE, S.TABS, L.season_scale, L.season_scale, 1, 0)
    S.tabs_x = S.tabs_x or L.season_x - L.season_bar_x * L.season_scale
    move_tabs()
    hide_tab_texts()
    S.tab_checks, S.tab_frame = S.TAB_CHECKS, 0
  end

  -- The bar's middle depends on how many seasons it has: the tabs are measured where they stand and the bar moves by
  -- what is left, until they are centred.
  local function centre_tabs()
    S.tab_frame = S.tab_frame + 1
    if S.tab_frame % S.TAB_CHECK_FRAMES ~= 0 then
      return
    end
    S.tab_checks = S.tab_checks - 1
    local left, _, width = VRFW.free_match.tabs_place()
    if left == nil then
      if S.tab_checks <= 0 then
        S.tab_checks = nil
        log("the season bar could not be measured: it stays where the settings put it")
      end
      return
    end
    local off = screen.L.season_x - (left + width / 2)
    if math.abs(off) < 1 or S.tab_checks <= 0 then
      S.tab_checks = nil
      return
    end
    S.tabs_x = S.tabs_x + off
    move_tabs()
  end

  -- The keys of the season pages (L2 / R2) stand under L1 / R1.
  VRFW.free_match_tab_hooks[OWNER] = { cap = function()
    local L = S.active and screen.L or nil
    return L ~= nil and { offset = L.season_page_x, width = L.season_page_w, dy = L.season_page_dy } or nil
  end }

  -- ---------------------------------------------------------------- drawing

  local function draw_frame()
    local L = screen.L
    screen:begin()
    -- the line behind the crests, its ends fading out
    local left, top, fade = L.crest_x - L.line_w / 2, L.crest_y - L.line_h / 2, L.line_fade
    screen:plate("fade", L.text_colour, L.line_alpha, left, top, fade, L.line_h, L.priority_plate)
    screen:plate("square", L.text_colour, L.line_alpha, left + fade, top, L.line_w - 2 * fade, L.line_h, L.priority_plate)
    screen:plate("fade_r", L.text_colour, L.line_alpha, left + L.line_w - fade, top, fade, L.line_h, L.priority_plate)
    S.frame_plates = screen.plates
    screen:write(S.LINE.KEY_LEFT, "<CMD_FUNCL1>", L.season_x - L.season_key_x, L.season_y, L.season_key_scale, 0.5, L.text_colour,
      nil, L.priority_season_keys)
    screen:write(S.LINE.KEY_RIGHT, "<CMD_FUNCR1>", L.season_x + L.season_key_x, L.season_y, L.season_key_scale, 0.5, L.text_colour,
      nil, L.priority_season_keys)
    -- left / right at the two ends of the carousel: the keys of the device in use, and where the mouse clicks
    screen:write(S.LINE.KEY_PREV, "<CMD_LEFT>", L.crest_x - L.arrow_x, L.arrow_y, L.arrow_key_scale, 0.5, L.text_colour)
    screen:write(S.LINE.KEY_NEXT, "<CMD_RIGHT>", L.crest_x + L.arrow_x, L.arrow_y, L.arrow_key_scale, 0.5, L.text_colour)
    for i = 0, 1 do
      menu(VRFW.screen_kit.C.SET_PRIO, S.CREST, S.TICK + i, L.priority_tick, true)
    end
    menu(VRFW.screen_kit.C.SET_PRIO, S.CREST, S.PRIZE_CREST, L.priority_crest, true)
    for i = 0, S.MARKS - 1 do
      menu(VRFW.screen_kit.C.SET_PRIO, S.CREST, S.MARK + i, L.priority_crest, true)
    end
    menu(VRFW.screen_kit.C.SET_PRIO, S.ICON, 0, L.priority_crest, true)
  end

  -- The class shown for `game`: the one the script draws the panel at.
  local function class_of(game)
    local ok, class = pcall(function() return VRFW.host.locals(STEM).n8 end)
    return ok and type(class) == "number" and class > 0 and class or VRFW.free_match.preview(game)
  end

  -- The kit and the crest the match against `team` gives, read once per game and class.
  local function prizes_of(game, class, team)
    local row, row_class = VRFW.free_match.match_row(game, class)
    if row == nil or row_class == nil then
      return {}
    end
    local key = string.format("%.0f %.0f %.0f", unsigned(row), row_class, unsigned(team))
    if S.prizes[key] == nil then
      local kit, kit_owned, crest, crest_owned = VRFW.host.command(VRFW.commands.VRFW_MATCH_ITEMS, row, row_class,
        team_field(team, S.TEAM.EMBLEM, 0) or 0, team_field(team, S.TEAM.UNIFORM) or 0)
      if type(kit) ~= "number" or type(crest) ~= "number" then
        log("the match", unsigned(row), row_class, "answers no prizes:", tostring(kit_owned))
        kit, crest = 0, 0
      end
      S.prizes[key] = { kit = kit, kit_owned = kit_owned == true, crest = crest, crest_owned = crest_owned == true }
    end
    return S.prizes[key]
  end

  local function drops_total(row, class)
    local key = string.format("%.0f %.0f", unsigned(row), class)
    S.totals[key] = S.totals[key] or VRFW.drop_window.total(row, class)
    return S.totals[key]
  end

  -- What the «Drop Rate» window shows for `game` at `class`: the match that would be played, and the other classes of the
  -- rival that drop something; nil when the match drops nothing.
  local function drops_of(game, class)
    local row, row_class = VRFW.free_match.match_row(game, class)
    if row == nil or row_class == nil or drops_total(row, row_class) == 0 then
      return nil
    end
    local classes = { row_class }
    if row == game and row_class == class then      -- a pachanga plays one row, whatever the class
      classes = {}
      for _, other in ipairs(VRFW.free_match.diffs(game) or { class }) do
        if other == class or drops_total(game, other) > 0 then
          classes[#classes + 1] = other
        end
      end
    end
    return { game = row, class = row_class, classes = classes }
  end

  -- The squares of what the match can give: the kit, then the crest; a tick on one the player has.
  local function draw_prizes(prizes)
    local L, kit = screen.L, screen.kit
    screen:begin(S.frame_plates)
    local x, y = L.prize_x + L.prize_size / 2, L.prize_y + L.prize_size / 2
    local edge = L.prize_edge
    local function square(tick, owned)
      screen:box(L.prize_x + tick * L.prize_step, L.prize_y, L.prize_size, L.prize_size, L.prize_corner, L.gold_colour, 1,
        L.priority_plate)
      screen:box(L.prize_x + tick * L.prize_step + edge, L.prize_y + edge, L.prize_size - 2 * edge, L.prize_size - 2 * edge,
        L.prize_corner, L.prize_colour, 1, L.priority_edge)
      if owned then
        local size = L.prize_tick_size
        kit.textured_quad(S.CREST, S.TICK + tick, crc(S.TICK_ATLAS), S.TICK_SPRITE,
          L.prize_x + tick * L.prize_step + L.prize_size - L.prize_tick_inset, L.prize_y + L.prize_tick_inset, size, size)
      else
        kit.hide_off_screen(S.CREST, S.TICK + tick)
      end
    end
    local squares = 0
    if (prizes.kit or 0) ~= 0 then
      square(squares, prizes.kit_owned)
      kit.item_icon(S.ICON, 0, prizes.kit, x + squares * L.prize_step, y, L.prize_kit_size, L.prize_kit_size)
      squares = squares + 1
    else
      kit.hide_off_screen(S.ICON, 0)
    end
    local has_crest = (prizes.crest or 0) ~= 0
    if has_crest then
      square(squares, prizes.crest_owned)
    end
    screen:still_crest(S.PRIZE_CREST, prizes.crest, x + squares * L.prize_step, y, L.prize_crest_size)
    if has_crest then
      squares = squares + 1
    end
    for tick = squares, 1 do
      kit.hide_off_screen(S.CREST, S.TICK + tick)
    end
    screen:finish()
  end

  -- The class marks and the rank of a rival, from the left of his name on: { { atlas, sprite } ... }, the nearest first.
  local function marks_of(game)
    local marks = {}
    local rank, atlas, sprite = VRFW.host.command(VRFW.commands.VRFW_FM_ROW, game)
    if type(rank) == "number" and rank > 0 and atlas ~= 0 then
      marks[1] = { atlas = atlas, sprite = sprite }
    end
    local classes = VRFW.free_match.class_marks(game)
    for i = #classes, 1, -1 do
      marks[#marks + 1] = classes[i]
    end
    return marks
  end

  local function draw_marks(marks, right)
    local L = screen.L
    for i = 1, S.MARKS do
      local mark = marks[i]
      if mark ~= nil then
        screen.kit.textured_quad(S.CREST, S.MARK + i - 1, mark.atlas, mark.sprite,
          right - L.mark_gap - L.mark_size / 2 - (i - 1) * L.mark_step, L.name_y, L.mark_size, L.mark_size)
      else
        screen.kit.hide_off_screen(S.CREST, S.MARK + i - 1)
      end
    end
  end

  -- The key guide: in the top menu's button guide or, over the stadium, in the screen's own (Back is the return arrow).
  -- The keys that change the season and the rival stand beside what they move.
  local function draw_footer()
    local K = VRFW.menu_keys
    S.guided = true
    local entries = {
      { text = crc("basicqol_free_match_key_choose"), icon = K.GLYPH_ENTER, command = crc("CMD_ENTER") },
      { text = crc("basicqol_vs_my_teams_key_own_team"), icon = K.GLYPH_FUNC3, command = crc("CMD_FUNC3") },
    }
    if S.drops ~= nil then
      entries[#entries + 1] = { text = K.TEXT_DROP_RATE, icon = K.GLYPH_FUNC4, command = crc("CMD_FUNC4") }
    end
    VRFW.footer_prompts.set(STEM, screen.guide_menu, entries)
  end

  -- The «Drop Rate» entry comes and goes with what the rival at the centre drops.
  local function set_drops(drops)
    local changed = (drops ~= nil) ~= (S.drops ~= nil)
    S.drops = drops
    if changed and S.guided and not bare() then
      draw_footer()
    end
  end

  -- The rival's name with his marks, and his prizes: drawn with his line-up, never before it.
  local function draw_rival()
    if not S.ready then
      return
    end
    local L, last = screen.L, S.last
    if last == nil then
      screen:write(S.LINE.NAME, "", 0, 0, 1, 0, L.text_colour)
      draw_marks({}, 0)
      draw_prizes({})
      set_drops(nil)
      return
    end
    local team, game = last.team, last.game
    local name = team_field(team, S.TEAM.NAME)
    name = type(name) == "string" and name or ""
    local author = select(4, VRFW.host.command(VRFW.commands.VRFW_FM_ROW, game))
    if type(author) == "string" and author ~= "" then
      name = string.format("%s [@%s]", name, author)
    end
    local half = screen:write(S.LINE.NAME, name, L.name_x, L.name_y, L.name_scale, 0.5, L.text_colour, L.name_room) / 2
    local class = not bare() and class_of(game) or nil
    draw_marks(bare() and {} or marks_of(game), L.name_x - half)
    draw_prizes(class ~= nil and prizes_of(game, class, team) or {})
    set_drops(class ~= nil and drops_of(game, class) or nil)
  end

  -- The line the list's tools, the match challenges and the modes write under the list stands at the top left, only
  -- while it says something of theirs.
  local function place_note()
    if not bare() then
      menu(VRFW.commands.SET_LAYER_LOCAL_POS, S.GUIDE, screen.L.note_dx, -screen.L.note_dy, 0, 0)
    end
  end

  local function note_text(text)
    if text == nil or bare() then
      return
    end
    menu(VRFW.commands.SET_LAYER_VISIBLE, S.GUIDE, 0, text ~= "" and text ~= S.plain_note)
  end

  -- ---------------------------------------------------------------- moving over the rivals

  -- The rival at the centre becomes the list's focus: the panel, the class and the listeners follow it.
  local function commit()
    S.wait = nil
    if S.count == 0 or S.shown == S.index then
      return
    end
    menu(VRFW.commands.LIST_FOCUS_ROW, S.LIST, S.index)
    if S.shown == S.index then
      return      -- the game told the focus at once
    end
    local ok, game = menu(VRFW.commands.LIST_FOCUS_DATA, 0)
    local wanted = S.games[S.index + 1]
    if ok and (wanted == nil or unsigned(game) == unsigned(wanted)) then
      OnChangeFocus(S.ITEM, 0)
    else
      log("row", S.index, "holds game", tostring(game), "instead of", tostring(wanted), ": waiting for the list's own focus")
    end
  end

  local function wait_rest()
    S.wait = VRFW.key_repeat.wait_seconds(screen.L.settle_seconds)   -- counted again from every step
    S.wait:start()
  end

  local function move(direction)
    if S.count == 0 then
      return
    end
    local row = screen:slide(direction)
    if row ~= nil then
      S.index = row
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, S.SE_MOVE)
      wait_rest()
    end
  end

  local function go_to(row)
    if row ~= S.index then
      S.index = row
      screen:jump(row)
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, S.SE_MOVE)
    end
    commit()
  end

  local function open_drops()
    if S.windowed or S.drops == nil then
      return
    end
    S.windowed = VRFW.drop_window.open({ menu = crc(STEM), guide = screen.guide_menu, game = S.drops.game,
      class = S.drops.class, classes = S.drops.classes })
    S.guided = not S.windowed
  end

  local function open_crests()
    S.new_list = false
    local L = screen.L
    screen:open_carousel(S.count, S.index, emblem_at, L.priority_crest, 2 * S.REACH + 2)
    draw_rival()
  end

  -- Draws the whole screen again after its layers opened: an open puts every instance back where the layout has it.
  local function draw_all()
    S.dirty = false
    screen:forget()
    screen:place_panel()
    screen.park(S.LIST, S.LIST_ROOT)
    place_tabs()
    place_note()
    if not bare() then
      screen:hide_bars()
    end
    draw_frame()
    S.ready = true
    open_crests()
    commit()
    screen:lay_zones()
    if not bare() then
      menu(VRFW.commands.LAYER_VISIBLE_ALL, S.NAME_PILL, false)
      draw_footer()      -- what OnInit wrote is lost: the guide's layers were not open yet
    end
  end

  local function held_direction()
    local held = VRFW.key_repeat.held
    if held(S.LEFT_KEY) then
      return -1
    elseif held(S.RIGHT_KEY) then
      return 1
    end
    return nil
  end

  local function step()
    if S.windowed then
      if VRFW.drop_window.closed() then
        S.windowed = false
        draw_footer()
        S.beat:hold(held_direction())
      else
        screen:step()
        screen:poll_pointer(move, go_to)      -- without input it moves nothing; the clicks on the window are spent
      end
      return
    end
    if S.dirty then
      draw_all()
      S.beat:hold(held_direction())    -- a key still held from the screen before moves nothing
      return
    end
    if not S.ready then
      return
    end
    if S.tab_checks ~= nil then
      centre_tabs()
    end
    if S.new_list then
      open_crests()
      if S.count > 0 and S.shown ~= S.index then
        wait_rest()
      end
    end
    screen:step()
    local direction = held_direction()
    if S.beat:beat(direction, true) ~= nil and not screen.locked then
      move(direction)
    end
    screen:poll_pointer(move, go_to)
    if S.wait ~= nil and S.wait:over() then
      commit()
    end
  end

  -- ---------------------------------------------------------------- the screen

  local function setup()
    S.active, S.ready, S.dirty, S.new_list, S.failed = false, false, false, false, false
    S.games, S.count, S.index, S.shown, S.last, S.wait = {}, 0, 0, nil, nil, nil
    S.totals, S.drops, S.guided, S.windowed = {}, nil, false, false
    S.emblems, S.prizes, S.tabs_x, S.tab_checks, S.note = {}, {}, nil, nil, nil
    S.plain_note = VRFW.host.command(VRFW.commands.TEXT_GET, VRFW.free_match_tabs.RETAIL_GUIDE)
    screen:open()
    screen:show_guide(not bare())
    S.beat = VRFW.key_repeat.new()
    VRFW.free_match_list_tools.set_jump_keys("<CMD_UP><CMD_DOWN>")
    VRFW.host.command(VRFW.commands.VRFW_FM_LIST_GAMES, 0)   -- the first ask watches the list's builds
    VRFW.paint.texture(S.TICK_ATLAS, OWNER .. ".tick", draw_rival)
    BasicQOL.free_match_templates.guide_owner = screen.guide_menu     -- the template bank writes its keys there
    if not S.hooked then
      S.hooked = true
      VRFW.host.hook_command(VRFW.commands.SET_MENU_TEXT_STRING, function(nxt, id, layer, node, text, ...)
        local r = table.pack(nxt(id, layer, node, text, ...))
        if S.active and layer == S.GUIDE and node == S.GUIDE_TEXT then
          S.note = text
          note_text(text)
        end
        return table.unpack(r, 1, r.n)
      end, OWNER .. ".note", { menu = true })
    end
    S.active = true
  end

  -- after the contact hub's own handler, which tells whether the list plays matches
  on("OnInit", "before", function()
    local ok, why = pcall(setup)
    if not ok then
      S.active = false
      log("setup error", tostring(why))
    end
  end, { priority = 1000 })

  on("OnSetupLayer", "after", function(_, layer, inst)
    if not S.active then
      return
    elseif screen:setup_layer(layer, inst) then
      S.dirty = S.dirty or S.ready
    elseif layer == S.LIST then
      screen.park(S.LIST, S.LIST_ROOT)      -- before the list places its first rows
    end
  end)

  local MINE = { [S.PLATE] = true, [S.CREST] = true, [S.TEXT] = true, [S.ICON] = true, [S.LIST] = true, [S.PANEL] = true,
    [S.FRAME] = true, [S.CARD] = true, [S.TABS] = true, [S.TAB_ITEM] = true, [S.GUIDE] = true }

  on("OnOpenLayer", "after", function(_, layer)
    if S.active and MINE[layer] then
      S.dirty = true
      if layer == S.LIST then
        screen.park(S.LIST, S.LIST_ROOT)
      elseif layer == S.PANEL then
        screen:place_panel()
      elseif layer == S.GUIDE then
        place_note()
        note_text(S.note or S.plain_note)
      end
    end
  end, { priority = 1000 })

  -- frame-calls: the keys (VRFW.key_repeat, VRFW.input_news) and the pointer (VRFW.pointer) are asked of the game only on
  -- input news; the crests are placed only while they slide; the season bar is measured for a second after it opens.
  on("Step", "after", function()
    if S.active and not S.failed then
      local ok, why = pcall(step)
      if not ok then
        S.failed = true
        log("step error", tostring(why))
      end
    end
  end)

  -- The game asks every row of the list on every frame: they are off the screen, nothing of them is drawn.
  on("UpdateItem", "before", function()
    if S.active then
      return VRFW.host.HALT
    end
  end, { priority = FIRST })

  on("OnChangeFocus", "before", function(what)
    if not S.active then
      return
    elseif what == S.TAB_ITEM then
      S.shown, S.last, S.wait = nil, nil, nil
    elseif what == S.ITEM then
      local row = menu(VRFW.commands.FOCUSED_ROW, S.LIST)
      if type(row) ~= "number" or row < 0 then
        return
      elseif row == S.shown then
        return VRFW.host.HALT      -- the row is drawn already
      end
      if row ~= S.index and S.ready and not S.new_list then
        screen:jump(row)           -- the game's own move (a block jump)
      end
      S.shown, S.index, S.wait = row, row, nil
    end
  end, { priority = FIRST })

  on("OnChangeFocus", "after", function(_, what)
    if not S.active then
      return
    elseif what == S.TAB_ITEM then
      read_games()
      local row = menu(VRFW.commands.FOCUSED_ROW, S.LIST)
      S.index = type(row) == "number" and row >= 0 and row < S.count and row or 0
      S.new_list = true
      hide_tab_texts()
    elseif what == S.ITEM and S.ready then
      screen:hide_title()          -- the script writes the name and the crest after the line-up
      if S.last ~= nil and S.shown ~= nil and S.games[S.shown + 1] == nil then
        S.games[S.shown + 1] = S.last.game
        screen:jump(S.index)
      end
    end
  end, { priority = 1000 })

  -- The screen draws the panel's title itself, once the script and the mods have drawn the line-up.
  on("UpdateFormation", "around", function(nxt, team, game, ...)
    if not S.active then
      return nxt(team, game, ...)
    end
    local r = table.pack(screen:draw_panel(nxt, team, game, ...))
    if (team or 0) ~= 0 and (game or 0) ~= 0 then
      S.last = { team = team, game = game }
    else
      S.last = nil
    end
    return table.unpack(r, 2, r.n)
  end, { priority = FIRST })

  on("UpdateFormation", "after", function()
    if S.active and S.ready then
      screen:hide_title()
      draw_rival()
    end
  end, { priority = 1000 })

  -- Accept plays the rival at the centre, also before the panel has read him; a click on the carousel is no Accept.
  on("OnEnter", "before", function()
    if S.active and S.ready then
      if screen:clicked() then
        return VRFW.host.HALT, 1
      end
      commit()
    end
  end, { priority = FIRST })

  on("OnDecideFocus", "before", function(what)
    if S.active and S.ready and what == S.LIST then
      commit()
    end
  end, { priority = FIRST })

  -- The key of the players' names opens the «Drop Rate» window here.
  on("OnFunction", "before", function(what)
    if S.active and S.ready and what == VRFW.menu_keys.NAME_FORM_KEY and not bare() then
      commit()
      open_drops()
      return VRFW.host.HALT
    end
  end, { priority = FIRST })

  on("OnFunction", "around", function(nxt, what, ...)
    if not S.active then
      return nxt(what, ...)
    elseif what == S.BLOCK_PREV or what == S.BLOCK_NEXT then
      return      -- left / right: they move the carousel (step)
    end
    if S.ready then
      commit()
    end
    if what == S.UP then
      what = S.BLOCK_PREV
    elseif what == S.DOWN then
      what = S.BLOCK_NEXT
    end
    return nxt(what, ...)
  end, { priority = FIRST, before = { "menu_engine.free_match_list_tools.keys" } })

  on("UpdateButtonGuideFromTopMenu", "around", function(nxt, what, ...)
    if not S.active or bare() then
      return nxt(what, ...)
    elseif what == S.TOP_GUIDE then
      screen:show_guide(true)
      draw_footer()
      return
    end
    S.guided = false
    if screen.under then
      return nxt(what, ...)
    end
    screen:show_guide(false)
  end)

  -- The plate of the own team in the top menu's header goes with the header.
  on("SetVisibleHeaderTeamDoc", "around", function(nxt, visible, ...)
    if not S.active or bare() or not visible then
      return nxt(visible, ...)
    end
  end)

  on("OnBack", "around", function(nxt, ...)
    local r = table.pack(nxt(...))
    if S.active and r[1] ~= 1 then
      screen:show_bars()
    end
    return table.unpack(r, 1, r.n)
  end)
end
