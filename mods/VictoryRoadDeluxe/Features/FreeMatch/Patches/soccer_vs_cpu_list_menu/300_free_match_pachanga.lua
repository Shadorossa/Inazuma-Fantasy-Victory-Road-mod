-- Victory Road Deluxe, Chronicle part: the Pachanga mode of the free match list. Select (CMD_FUNC2, Tab on the keyboard) switches the list
-- between Match (the retail class menu) and Pachanga (a 5v5 friendly against the focused team). The key row is this
-- mod's own input row (content\menus\free_match_pachanga.toml) and arrives in OnFunction like every retail key. In
-- Pachanga mode the class menu picks the rival's class as in Match (soccer_vs_cpu_class_select_menu\
-- 300_free_match_pachanga.lua), each row's orb is painted by the framework's orb rule from the pachanga wins per class,
-- and the team panel shows the rival's five-a-side team (a [[VRFW.FormationFitTeams]] team, the team the pachanga
-- plays) on the retail 5-a-side pitch with the formation INCLUDE's own 5-a-side drawing (VRFW.formation.
-- five_a_side_view). The mode and the wins are kept in the save engine's per-save data of this mod;
-- scripts\free_match_pachanga.lua records the wins. No engine call at load time.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.FreeMatchPachanga = VictoryRoadDeluxe.FreeMatchPachanga or {}
if VRFW.host ~= nil then
  local P = VictoryRoadDeluxe.FreeMatchPachanga
  local STEM = VRFW.host.script()
  local OWNER = "VictoryRoadDeluxe"
  local K = {
    FUNCTION = VRFW.ids.crc32("chronicle_deluxe_free_match_mode"),        -- the Select row's function
    KEY = VRFW.ids.crc32("CMD_FUNC2"),             -- Select on the pad, Tab on the keyboard
    GLYPH = VRFW.menu_keys.GLYPH_FUNC2,  -- the guide glyph the retail menus show with CMD_FUNC2
    LIST = VRFW.ids.crc32("team05_03_soccer_cpu_opponent_list"),
    MENU = VRFW.ids.crc32("soccer_vs_cpu_list_menu"),
    PANEL = VRFW.ids.crc32("mainmenu90_34_cpu_team_formation"),   -- the team panel, whose locator holds the pitches
    CARD_ICON = VRFW.ids.crc32("team00_01_chara_card_for_soccer"),       -- the team panel's player icons, one instance per roster slot
    CARD_BLANK = VRFW.ids.crc32("team00_01_p1_chara_card_blank"),      -- the team panel's empty places, one instance per roster slot
    CARD_LEADER = VRFW.ids.crc32("team00_01_chara_card_for_leader"),          -- the coach card
    CARD_LEADER_BLANK = VRFW.ids.crc32("team00_01_p1_chara_card_blank_for_leader"),  -- the coach's empty place
    GUIDE_LINE = VRFW.ids.crc32("mainmenu90_05_content_guide_line01"),
    GUIDE_TEXT = VRFW.ids.crc32("_text_guide01"),
    TEAM_INFO = VRFW.team.TEAM_INFO,       -- (team, field) -> has, value
    SAVED_TAB = VRFW.menu_keys.FREE_MATCH_TAB_BYTE, -- The screen keeps its tab in this temp byte.
    SE_OK = VRFW.ids.crc32("sy0000"),
    CLASS = VictoryRoadDeluxe.FreeMatchPachanga.CLASS_PARAM,   -- The parameter the class menu answers the chosen class in.
    TOP_MENU_MATCH = VRFW.menu_keys.TOP_MENU_MATCH,   -- the param that tells soccer_top_menu.OpenList a match starts
    ARM = VRFW.commands.VICTORYROADDELUXE_FREE_MATCH_PACHANGA_ARM,
    FIVE = VRFW.commands.VICTORYROADDELUXE_FREE_MATCH_PACHANGA_FIVE,
    TEAM_LEVEL = VRFW.commands.VRFW_TEAM_LEVEL,                 -- (team, row, difficulty, level): re-levels a team
    ROW_LEVEL = VRFW.commands.VRFW_TEAM_ROW_LEVEL,              -- (game, difficulty) -> has, the level the class card shows
    TEAM_LEVEL_RESTORE = VRFW.commands.VRFW_TEAM_LEVEL_RESTORE, -- (team): its level offsets go back
    TEXT_MATCH = VRFW.ids.crc32("VictoryRoadDeluxe.FreeMatchModeMatch"),
    TEXT_PACHANGA = VRFW.ids.crc32("VictoryRoadDeluxe.FreeMatchModePachanga"),
    TEXT_HINT = VRFW.ids.crc32("VictoryRoadDeluxe.FreeMatchPachangaHint"),
    TEXT_ASK = VRFW.ids.crc32("VictoryRoadDeluxe.FreeMatchPachangaAsk"),
    TEXT_NO_FIVE = VRFW.ids.crc32("VictoryRoadDeluxe.FreeMatchPachangaNoFive"),
  }
  local MODE_KEY, WON_KEY = "free_match.mode", "free_match_pachanga.won."
  P.K = K
  P.rows = {}            -- list item instance -> the arguments of its last UpdateItem
  P.won = {}             -- game -> class -> won on this save (read once per list open)
  P.panel = nil          -- the arguments (team, game) of the team panel's last UpdateFormation
  P.fives = {}           -- free match team -> its five-a-side team, false when it has none (read once per list open)
  P.five_view = false    -- true while the team panel draws on the 5-a-side pitch (a new list opens in the 11 view)
  P.wait = nil           -- {layer, phase}: the pitch whose "close" or "open" end the panel's change of view waits for
  P.panel_open = false   -- true once the team panel of this list opened
  P.no_five = false      -- true once this menu refused the 5-a-side drawing (the panel keeps the 11 view)
  P.mode_cache = nil     -- "match" or "pachanga" (read once per list open)
  P.class_open = false   -- true while the class menu is over the list
  P.levelled = P.levelled or {}   -- five-a-side teams CMND_VRFW_TEAM_LEVEL re-levelled for a pachanga (their offsets go back at the next list open)

  local log = VRFW.logger.new("VictoryRoadDeluxe free_match_pachanga")

  local function store()
    return VRFW.save ~= nil and VRFW.save.open(OWNER) or nil
  end

  local function free_match()
    local FM = VRFW.free_match
    if type(FM) ~= "table" or type(FM.off) ~= "function" or FM.off() then return nil end
    return FM
  end

  --- The list's current mode: "match" or "pachanga".
  function P.mode()
    if free_match() == nil then return "match" end
    if P.mode_cache == nil then
      local s = store()
      local saved = s ~= nil and s.get(MODE_KEY, "match") or "match"
      P.mode_cache = saved == "pachanga" and "pachanga" or "match"
    end
    return P.mode_cache
  end

  -- the lowest class `game` offers (nil when the framework does not answer)
  local function lowest_class(game)
    local FM = free_match()
    local classes = FM ~= nil and FM.diffs(game) or nil
    return classes ~= nil and classes[1] or nil
  end

  --- True when a pachanga against `game` at class `d` was won on this save.
  function P.cleared(game, d)
    P.won[game] = P.won[game] or {}
    local won = P.won[game]
    if won[d] == nil then
      local s = store()
      local key = WON_KEY .. string.format("%.0f", game)
      -- A win stored without a class was played at the lowest offered class.
      won[d] = s ~= nil and (s.get(key .. "." .. d, false) == true
        or (s.get(key, false) == true and d == lowest_class(game))) or false
    end
    return won[d]
  end

  local function text(id)
    local s = VRFW.host.text(id)
    if s ~= "" then return s end
    return nil
  end

  --- The five-a-side team a pachanga against free match team `team` plays; nil when it has none.
  function P.five(team)
    local five = P.fives[team]
    if five == nil then
      local id = VRFW.host.command(K.FIVE, team)
      five = type(id) == "number" and id ~= 0 and id or false
      if not five then log("no five-a-side team for team", string.format("0x%08X", VRFW.ids.unsigned(team))) end
      P.fives[team] = five
    end
    return five or nil
  end

  -- The 5-a-side pitch opens with the list's first draw, before the team panel that holds it: without its locator the
  -- field stood at the corner of the screen for some frames. It shows only from the panel's opening on.
  local function show_five_with_panel()
    funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, VRFW.formation.pitch("five"), 0, P.panel_open)
  end

  -- Opens or closes one pitch layer of the panel when it is not already in that state.
  local function set_pitch_open(layer, open)
    local is_open = VRFW.host.layers.open(layer, 0) == true
    if is_open ~= open then
      -- Logged: a free match that never leaves the loading screen shows whether the panel reopened a pitch after the request.
      log("team panel pitch", tostring(layer), open and "opened" or "closed", "mode", tostring(P.mode_cache), "five view", tostring(P.five_view))
      funcLuaMenuCommand(open and VRFW.commands.OPEN_LAYER or VRFW.commands.CLOSE_LAYER, layer, 0)
      if open and layer == VRFW.formation.pitch("five") then show_five_with_panel() end
    end
  end

  -- Both pitches attach the same cards, so like the retail team docks only the view's pitch is open: the other closes first.
  local function show_pitch(five)
    local F = VRFW.formation
    set_pitch_open(F.pitch(five and "eleven" or "five"), false)
    set_pitch_open(F.pitch(five and "five" or "eleven"), true)
  end

  -- the team panel drawn in the 5-a-side view (`five`) or the 11-a-side one; answers true when the view is the asked one.
  -- The retail 11-a-side panel this open never left is not touched: Match mode keeps the retail pitches (a pitch opened
  -- while the menu hands over to the match keeps it on the loading screen).
  local function panel_view(five)
    local ok, changed = VRFW.formation.five_a_side_view(five)
    if not ok then
      log("team panel view not switched", tostring(five), tostring(changed))
      if five then P.no_five = true end
      return false
    end
    local was = P.five_view
    P.five_view = five
    if five or was or changed then show_pitch(five) end
    return true
  end

  -- the places past the five's players hidden (the card instances are roster slots; the INCLUDE places only starters)
  local function hide_past(five)
    local ok, formation = VRFW.host.command(K.TEAM_INFO, five, 3)
    local players = ok == true and VRFW.formation.players(formation) or nil
    local n = VRFW.host.menu_command(VRFW.commands.GET_CREATE_LAYER_NUM, K.CARD_ICON)
    if type(players) ~= "number" or players <= 0 or type(n) ~= "number" then
      log("no five-a-side size for the team panel", tostring(players), tostring(n))
      return
    end
    for slot = players, n - 1 do
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, K.CARD_ICON, slot, false)
      funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, K.CARD_BLANK, slot, false)
    end
  end

  -- the team panel drawn again by the retail UpdateFormation (forced past its cache; no team = the empty panel)
  local function redraw_panel()
    if type(UpdateFormation) ~= "function" then return end
    local team, game = 0, 0
    if P.panel ~= nil then team, game = P.panel[1], P.panel[2] end
    pcall(UpdateFormation, team, game, true)
  end

  -- true when the panel should draw the 5-a-side view: Pachanga mode and the focused team has a five
  local function wants_five()
    return not P.no_five and P.panel ~= nil and P.mode() == "pachanga" and P.five(P.panel[1]) ~= nil
  end

  -- every card, empty place and coach card of the panel hidden (the BasicQOL pieces on them follow their visibility)
  local function hide_cards()
    for _, layer in ipairs({K.CARD_ICON, K.CARD_BLANK, K.CARD_LEADER, K.CARD_LEADER_BLANK}) do
      for slot = 0, VRFW.host.layers.count(layer) - 1 do
        funcLuaMenuCommand(VRFW.commands.SET_LAYER_VISIBLE, layer, slot, false)
      end
    end
  end

  -- A change of view goes out and in with the pitches' own motions, one pitch at a time (both attach the same cards):
  -- the cards hide, the shown pitch closes; at its close end the INCLUDE switches view and the other pitch opens; at its
  -- open end the retail UpdateFormation places the cards on it. Switching both pitches in one frame left the cards on
  -- the closing pitch's locators during its close motion, piled under the field (owner, 2026-12-20).
  local switch_view

  local function pitch_closed()
    P.wait = nil
    if not (wants_five() and panel_view(true)) then panel_view(false) end
    local pitch = VRFW.formation.pitch(P.five_view and "five" or "eleven")
    P.wait = {layer = pitch, phase = "open"}
    show_pitch(P.five_view)
  end

  function switch_view()
    if P.wait ~= nil then return end
    if wants_five() == P.five_view then return redraw_panel() end
    hide_cards()
    local pitch = VRFW.formation.pitch(P.five_view and "five" or "eleven")
    if not VRFW.host.layers.open(pitch, 0) then return pitch_closed() end
    P.wait = {layer = pitch, phase = "close"}
    set_pitch_open(pitch, false)
  end

  -- the help line under the list: the pachanga hint in Pachanga mode, the retail line in Match mode
  local function draw_hint()
    local s = P.mode() == "pachanga" and text(K.TEXT_HINT) or text(VRFW.free_match_tabs.RETAIL_GUIDE)
    if s ~= nil then
      VRFW.host.menu_command(VRFW.commands.SET_MENU_TEXT_STRING, K.GUIDE_LINE, K.GUIDE_TEXT, s, 0)
    end
  end

  -- the guide of the list again (the retail call of OnInit), with this mode's entry
  local function draw_guide()
    if type(UpdateButtonGuideFromTopMenu) == "function" then pcall(UpdateButtonGuideFromTopMenu, 11) end
  end

  local function shown_in(mode)
    return function() return not P.class_open and free_match() ~= nil and P.mode() == mode end
  end

  -- every row shown again through the retail UpdateItem (its name, crest and orbs)
  local function redraw_rows()
    for _, args in pairs(P.rows) do
      if type(UpdateItem) == "function" then pcall(UpdateItem, table.unpack(args, 1, 4)) end
    end
  end

  local function toggle()
    local mode = P.mode() == "pachanga" and "match" or "pachanga"
    P.mode_cache = mode
    local s = store()
    if s ~= nil then s.set(MODE_KEY, mode, true) end
    VRFW.host.command(VRFW.commands.SND_PLAY_SE, K.SE_OK)
    redraw_rows()
    switch_view()
    draw_hint()
    draw_guide()
    log("mode", mode)
  end

  local function story_of(game)
    local ok, row = funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_DATA, 3)
    if not ok then row = 0 end
    local tab = funcLuaCommand(VRFW.commands.GET_TEMP_BYTE_FLAG, K.SAVED_TAB)
    if IsStory ~= nil and IsStory(tab) and row == 0 then return 0 end
    return 1
  end

  local function ask(team)
    local ask_text = text(K.TEXT_ASK)
    local ok, name = VRFW.host.command(K.TEAM_INFO, team, 2)
    if ask_text == nil or ok ~= true or type(name) ~= "string" or name == "" then return true end
    VRFW.menu_input.set(K.MENU, false)
    local yes = VRFW.question.ask(VRFW.text_fold.fill_template(ask_text, name),
      {on_open = function() funcLuaCommand(VRFW.commands.QUESTION_OPEN_CUE, 0, 1, 0) end})
    if not yes then VRFW.menu_input.set(K.MENU, true) end
    return yes
  end

  -- Tells the player that `team` has no five-a-side team, so the pachanga against it cannot start.
  local function no_five(team)
    local no_five_text = text(K.TEXT_NO_FIVE)
    local ok, name = VRFW.host.command(K.TEAM_INFO, team, 2)
    if no_five_text == nil or ok ~= true or type(name) ~= "string" or name == "" then return end
    VRFW.menu_input.set(K.MENU, false)
    VRFW.question.notice(VRFW.text_fold.fill_template(no_five_text, name))
    VRFW.menu_input.set(K.MENU, true)
  end

  -- the pachanga against the focused team: the team of class `class` at that class's level, on the declared row
  local function launch(FM, game, class)
    local team = class ~= nil and FM.team(game, class) or nil
    if team == nil then
      log("no rival team for game", game)
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.ids.crc32("sy0003"))
      return
    end
    local five = P.five(team)
    if five == nil then
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.ids.crc32("sy0003"))
      no_five(team)
      return
    end
    if not ask(team) then return end
    local plan = VRFW.host.command(K.ARM, game, class)
    if type(plan) ~= "table" or type(plan.friendly) ~= "string" or type(plan.game) ~= "string" then
      log("no pachanga declaration answered for game", game)
      VRFW.menu_input.set(K.MENU, true)
      VRFW.host.command(VRFW.commands.SND_PLAY_SE, VRFW.ids.crc32("sy0003"))
      return
    end
    local row, difficulty = VRFW.ids.crc32(plan.game), tonumber(plan.difficulty) or 1
    -- The 5-a-side pitch is opened by this panel, outside the list's layer group (one pitch at a time holds the cards),
    -- so the list's close never closes it: an open one kept the list closing for ever and the match never loaded
    -- (2026-12-04). It closes before the match starts and opens again when the start fails.
    local five_pitch = P.five_view and VRFW.formation.pitch("five") or nil
    if five_pitch ~= nil then set_pitch_open(five_pitch, false) end
    local has_level, level = VRFW.host.command(K.ROW_LEVEL, game, class)
    if has_level == true then
      local ok, why = VRFW.host.command(K.TEAM_LEVEL, five, row, difficulty, level)
      log("rival five", five, "of team", team, "game", game, "class", class, "level", level, tostring(ok), tostring(why))
      if ok == true then P.levelled[five] = true end
    end
    local started, reason = VRFW.match_start.start{
      friendly = plan.friendly, game = row, difficulty = difficulty, rival = five, black = false,
      overrides = { { "teams.rival.team", five } },
      set = function() return VRFW.match_start.pachanga_team(plan.friendly_active_team) end,
      on_reserved = function()
        if VRFW.param.has(K.TOP_MENU_MATCH) then VRFW.param.clear(K.TOP_MENU_MATCH) end
        VRFW.param.set(K.TOP_MENU_MATCH, 1)
      end,
      on_failed = function(why)
        log("pachanga start failed", tostring(why))
        if five_pitch ~= nil then set_pitch_open(five_pitch, true) end
        VRFW.menu_input.set(K.MENU, true)
      end,
    }
    log("pachanga start", tostring(started), tostring(reason), "game", game, "team", team, "five", five)
    if started ~= true then
      if five_pitch ~= nil then set_pitch_open(five_pitch, true) end
      VRFW.host.command(K.TEAM_LEVEL_RESTORE, five)
      P.levelled[five] = nil
      VRFW.menu_input.set(K.MENU, true)
    end
  end

  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({name = "VictoryRoadDeluxe.FreeMatchModeMatch", menu = STEM, text = K.TEXT_MATCH, icon = K.GLYPH,
      command = K.KEY, order = 50, when = shown_in("match")})
    VRFW.footer_prompts.add({name = "VictoryRoadDeluxe.FreeMatchModePachanga", menu = STEM, text = K.TEXT_PACHANGA,
      icon = K.GLYPH, command = K.KEY, order = 50, when = shown_in("pachanga")})
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuideFromTopMenu")
  end

  -- a new list: the mode and the wins are read again for this open
  VRFW.host.on(STEM, "OnInit", {id = "VictoryRoadDeluxe.free_match_pachanga.open", phase = "before", fn = function()
    -- the list draws a five at the focused class row + its offsets: the offsets a pachanga wrote go back to the data's
    for five in pairs(P.levelled) do VRFW.host.command(K.TEAM_LEVEL_RESTORE, five) end
    P.levelled = {}
    P.rows, P.won, P.mode_cache, P.class_open, P.panel, P.fives, P.five_view = {}, {}, nil, false, nil, {}, false
    P.wait, P.no_five, P.panel_open = nil, false, false
  end})

  VRFW.host.on(STEM, "OnFunction", {id = "VictoryRoadDeluxe.free_match_pachanga.key", phase = "around",
    fn = function(nxt, a1, ...)
      if a1 ~= K.FUNCTION then return nxt(a1, ...) end
      if free_match() == nil then return end
      toggle()
    end})

  -- the rows' orbs are the framework's (VRFW.free_match.draw_orb): in Pachanga mode they read the pachanga wins
  if type(VRFW.free_match) == "table" and type(VRFW.free_match.set_row_rule) == "function" then
    VRFW.free_match.set_row_rule(OWNER, function()
      return P.mode() == "pachanga" and P.cleared or nil
    end)
    -- a pachanga plays the declared row, so its prizes are that row's
    VRFW.free_match.set_match_rule(OWNER, function()
      if P.mode() ~= "pachanga" then return nil end
      local game, difficulty = VRFW.host.command(VRFW.commands.VICTORYROADDELUXE_FREE_MATCH_PACHANGA_ROW)
      return game or false, difficulty
    end)
  end

  -- the rows' last arguments, for redraw_rows when the mode changes
  VRFW.host.on(STEM, "UpdateItem", {id = "VictoryRoadDeluxe.free_match_pachanga.rows", phase = "after",
    fn = function(r, a1, a2, a3, a4)
      if a2 ~= nil then P.rows[a2] = {a1, a2, a3, a4} end
    end})

  -- In Pachanga mode the panel draws the focused team's five on the 5-a-side pitch; in Match mode the retail panel.
  -- A team that needs the other view starts the change of view (switch_view), whose end draws the team.
  VRFW.host.on(STEM, "UpdateFormation", {id = "VictoryRoadDeluxe.free_match_pachanga.panel", phase = "around",
    after = {"menu_engine.free_match_difficulty"},
    fn = function(nxt, a1, a2, a3, ...)
      P.panel = (a1 ~= nil and a1 ~= 0) and {a1, a2} or nil
      if P.wait ~= nil then return end
      local five = wants_five()
      if five ~= P.five_view or (five and not panel_view(true)) then return switch_view() end
      if not five then
        panel_view(false)
        return nxt(a1, a2, a3, ...)
      end
      local team = P.five(a1)
      local r = table.pack(nxt(team, a2, true, ...))
      hide_past(team)
      return table.unpack(r, 1, r.n)
    end})

  -- the change of view goes on at the end of the waited pitch's close, then of its open
  VRFW.host.on(STEM, "OnCloseEndLayer", {id = "VictoryRoadDeluxe.free_match_pachanga.pitch_closed", phase = "after",
    create = true, fn = function(r, a1)
      if P.wait ~= nil and P.wait.phase == "close" and a1 == P.wait.layer then pitch_closed() end
    end})

  VRFW.host.on(STEM, "OnOpenEndLayer", {id = "VictoryRoadDeluxe.free_match_pachanga.pitch_opened", phase = "after",
    create = true, fn = function(r, a1)
      if P.wait ~= nil and P.wait.phase == "open" and a1 == P.wait.layer then
        P.wait = nil
        switch_view()
      end
    end})

  -- A pitch the menu opens while the panel shows the other view closes again, so one pitch holds the cards;
  -- the 5-a-side one shows once its panel is open.
  VRFW.host.on(STEM, "OnOpenLayer", {id = "VictoryRoadDeluxe.free_match_pachanga.pitch", phase = "after",
    fn = function(r, a1)
      local F = VRFW.formation
      if a1 == K.PANEL then P.panel_open = true end
      if P.five_view and (a1 == K.PANEL or a1 == F.pitch("five")) then show_five_with_panel() end
      if P.mode() == "pachanga" and a1 == F.pitch(P.five_view and "eleven" or "five") then
        set_pitch_open(a1, false)
      end
    end})

  VRFW.host.on(STEM, "OnOpenLayer", {id = "VictoryRoadDeluxe.free_match_pachanga.hint", phase = "after",
    fn = function(r, a1)
      if a1 == K.GUIDE_LINE and P.mode() == "pachanga" then draw_hint() end
    end})

  VRFW.host.on(STEM, "OpenClassSelect", {id = "VictoryRoadDeluxe.free_match_pachanga.class_menu", phase = "around",
    fn = function(nxt, ...)
      P.class_open = true
      local r = table.pack(pcall(nxt, ...))
      P.class_open = false
      if not r[1] then error(r[2], 0) end
      return table.unpack(r, 2, r.n)
    end})

  VRFW.host.on(STEM, "OnDecideFocus", {id = "VictoryRoadDeluxe.free_match_pachanga.decide", phase = "around",
    before = {"menu_engine.free_match_difficulty"},
    fn = function(nxt, a1, a2, ...)
      -- no match or pachanga starts while the panel changes view (a pitch half open or closed)
      if a1 == K.LIST and P.wait ~= nil then return end
      local FM = free_match()
      if a1 ~= K.LIST or FM == nil or P.mode() ~= "pachanga" then return nxt(a1, a2, ...) end
      local ok, game = funcLuaMenuCommand(VRFW.commands.LIST_FOCUS_DATA, 0)
      if not ok or type(game) ~= "number" or game == 0 then return nxt(a1, a2, ...) end
      if FM.locked(game, story_of(game)) then return nxt(a1, a2, ...) end
      local classes = FM.diffs(game)
      if classes ~= nil and #classes == 1 then return launch(FM, game, classes[1]) end
      -- The retail decide opens the class menu, which answers the chosen class in the parameter and closes.
      VRFW.param.replace(K.CLASS, 0)
      local r = table.pack(pcall(nxt, a1, a2, ...))
      local class = VRFW.param.take(K.CLASS)
      if not r[1] then error(r[2], 0) end
      if type(class) == "number" and class > 0 then launch(FM, game, class) end
      return table.unpack(r, 2, r.n)
    end})
end
