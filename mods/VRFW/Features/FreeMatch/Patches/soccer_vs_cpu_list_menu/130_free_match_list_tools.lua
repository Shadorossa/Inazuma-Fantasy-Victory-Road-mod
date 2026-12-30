-- The free-match list tools (docs/framework/free-match-tabs.md §15): on a tab declared with `ListTools`, left / right
-- on the list jump it by blocks of `JumpRows` rows, Start (Alt) cycles the saga filter (every saga the tab's entries
-- come from, then «All») and R3 turns «Remaining rivals» on or off (only the rivals not beaten in their top class, the
-- legendary battle). Both choices are kept per tab in the save (save engine, owner VRFW). The help line under the list
-- shows them, counted on the rows the game really listed. The rows are hidden by the script side
-- (scripts\free_match_list_tools.lua) after the game builds the list. LB / RB keep their retail job on every tab: they
-- switch tabs, as the tab bar's L1 / R1 caps say.
VRFW.free_match_list_tools = VRFW.free_match_list_tools or {}

if VRFW.host ~= nil then
  local LT = VRFW.free_match_list_tools
  local STEM = VRFW.host.script()   -- the free match list screen (this folder's script)
  local K = {
    BLOCK_PREV = VRFW.ids.crc32("vrfw_fm_list_block_prev"),   -- CMD_FUNCTION of left on the list
    BLOCK_NEXT = VRFW.ids.crc32("vrfw_fm_list_block_next"),   -- CMD_FUNCTION of right on the list
    SAGA = VRFW.ids.crc32("vrfw_fm_list_saga"),           -- CMD_FUNCTION of Start (Alt) on the list
    REMAINING = VRFW.ids.crc32("vrfw_fm_list_remaining"), -- CMD_FUNCTION of R3 on the list
    TOOLS = VRFW.commands.VRFW_FM_TAB_TOOLS,     -- CMND_VRFW_FM_TAB_TOOLS (tab) -> jump rows, saga filter, remaining toggle, entries
    GROUPS = VRFW.commands.VRFW_FM_TAB_GROUPS,   -- CMND_VRFW_FM_TAB_GROUPS (tab, first) -> (game, group) pairs
    HIDE = VRFW.commands.VRFW_FM_LIST_HIDE,      -- CMND_VRFW_FM_LIST_HIDE (tab, reset, game...) -> live
    COUNTS = VRFW.commands.VRFW_FM_LIST_COUNTS,  -- CMND_VRFW_FM_LIST_COUNTS (tab) -> rows listed, rows built (last build)
    CLEAR = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,   -- (game, class) -> won
    TEXT_GET = VRFW.commands.TEXT_GET,
    SET_TEXT = VRFW.commands.SET_MENU_TEXT_STRING,
    SE = VRFW.commands.SND_PLAY_SE,
    SE_MOVE = VRFW.ids.crc32("sy0005"),          -- the cursor move sound
    SE_PAGE = VRFW.ids.crc32("sy0009"),          -- the page sound
    LIST = VRFW.ids.crc32("team05_03_soccer_cpu_opponent_list"),
    FOCUSED_ROW = VRFW.commands.FOCUSED_ROW,     -- (list) -> the focused row
    SET_ROW = VRFW.commands.LIST_FOCUS_ROW,      -- (list, row): the list's focused row (the retail OnChangeFocus restores the saved row with it)
    GUIDE_LINE = VRFW.ids.crc32("mainmenu90_05_content_guide_line01"),
    GUIDE_TEXT = VRFW.ids.crc32("_text_guide01"),
    RETAIL_HELP = VRFW.free_match_tabs.RETAIL_GUIDE,   -- the retail help line under the list
    SERIES_TAB_TYPE = 43,                        -- LISTVIEW.SetupTabText type of retail tab 0 (43-51: the series tabs, named by their series)
    NO_GROUP = 255,                              -- an entry whose source game no Chronicle route holds (fm_tabs.rs NO_GROUP)
    PAIRS_PER_CALL = 64,                         -- the pairs one CMND_VRFW_FM_TAB_GROUPS call answers (fm_tabs.rs GROUPS_PER_CALL)
    HIDE_PER_CALL = 64,                          -- the games one CMND_VRFW_FM_LIST_HIDE call carries
    TXT_ALL = VRFW.ids.crc32("vrfw_fm_tools_all"),
    TXT_ON = VRFW.ids.crc32("vrfw_fm_tools_on"),
    TXT_OFF = VRFW.ids.crc32("vrfw_fm_tools_off"),
    TXT_FILTERS = VRFW.ids.crc32("vrfw_fm_tools_filters"),   -- «{1} Saga: {2}   {3} Remaining rivals: {4}   {5} / {6}»
    TXT_BLOCK = VRFW.ids.crc32("vrfw_fm_tools_block"),       -- «{1} Block {2} / {3}»
    KEY_SAGA = "<CMD_FUNC1>", KEY_REMAINING = "<CMD_FUNC6>", KEY_JUMP = "<CMD_LEFT><CMD_RIGHT>",
  }

  --- Internal: the key glyphs the help line shows for the jump by blocks, for a screen that moves it to other keys.
  function LT.set_jump_keys(glyphs)
    K.KEY_JUMP = glyphs
  end

  LT.tabs = nil       -- tab index -> { id, jump, groups, remaining, entries = { {game, group} }, sagas = { group... } }
  LT.labels = {}      -- group -> its series name
  LT.drawn = false    -- true while the help line shows the tools

  local log = VRFW.logger.new("VRFW fm_list_tools")

  local function text(id)
    local s = VRFW.host.command(K.TEXT_GET, id)
    return type(s) == "string" and s or ""
  end

  local function store()
    return VRFW.save ~= nil and VRFW.save.open(VRFW.save.FRAMEWORK) or nil
  end

  -- the list is someone else's now (the office's contact hub, a mod that bypasses the free-match rules)
  local function borrowed()
    local FM = VRFW.free_match
    return (VRFW.contact_hub ~= nil and VRFW.contact_hub.set ~= nil) or (type(FM) == "table" and type(FM.off) == "function" and FM.off())
  end

  -- the tools of every declared tab (read once per list open)
  local function tools()
    if LT.tabs ~= nil then return LT.tabs end
    LT.tabs = {}
    local all = VRFW.free_match_tabs ~= nil and VRFW.free_match_tabs.all ~= nil and VRFW.free_match_tabs.all() or {}
    for _, t in ipairs(all) do
      local jump, groups, remaining, n = VRFW.host.command(K.TOOLS, t.index)
      if type(jump) == "number" and (jump > 0 or groups == true or remaining == true) then
        local tab = { id = t.id, jump = jump, groups = groups == true, remaining = remaining == true, entries = {}, sagas = {} }
        local seen = {}
        local first = 1
        while type(n) == "number" and first <= n do
          local r = table.pack(VRFW.host.command(K.GROUPS, t.index, first))
          if r.n < 2 then break end
          for i = 1, r.n - 1, 2 do
            local game, group = r[i], r[i + 1]
            if type(game) == "number" and type(group) == "number" then
              tab.entries[#tab.entries + 1] = { game = game, group = group }
              if group ~= K.NO_GROUP and not seen[group] then
                seen[group] = true
                tab.sagas[#tab.sagas + 1] = group
              end
            end
          end
          first = first + K.PAIRS_PER_CALL
        end
        table.sort(tab.sagas)
        LT.tabs[t.index] = tab
        log("tab", t.id, "jump", jump, "sagas", #tab.sagas, "entries", #tab.entries)
      end
    end
    return LT.tabs
  end

  -- the saved choice of a tab: its saga (nil = all) and the remaining toggle
  local function choice(tab)
    local s = store()
    local saga = s ~= nil and s.get("free_match_list_tools." .. tab.id .. ".saga", -1) or -1
    local remaining = s ~= nil and s.get("free_match_list_tools." .. tab.id .. ".remaining", false) or false
    if type(saga) ~= "number" or saga < 0 or not tab.groups then saga = nil end
    return saga, remaining == true and tab.remaining
  end

  local function keep(tab, saga, remaining)
    local s = store()
    if s == nil then return end
    s.set("free_match_list_tools." .. tab.id .. ".saga", saga or -1, false)
    s.set("free_match_list_tools." .. tab.id .. ".remaining", remaining == true, true)
  end

  -- true when `game` was won in its top class (the highest orb rank: the legendary battle)
  local function beaten(game)
    local FM = VRFW.free_match
    if type(FM) ~= "table" or type(FM.won_classes) ~= "function" then return false end
    local top, rank = nil, nil
    for _, d in ipairs(FM.won_classes(game) or {}) do
      local r = FM.orb_rank(d)
      if rank == nil or r > rank then top, rank = d, r end
    end
    return top ~= nil and funcLuaCommand(K.CLEAR, game, top) == true
  end

  -- the games of the tab that the choice hides, and the shown / total counts
  local function hidden(tab)
    local saga, remaining = choice(tab)
    local out = {}
    for _, e in ipairs(tab.entries) do
      if (saga ~= nil and e.group ~= saga) or (remaining and beaten(e.game)) then out[#out + 1] = e.game end
    end
    return out, #tab.entries - #out, #tab.entries
  end

  -- the hidden games of `index` sent to the script side
  local function send(index, tab)
    local games = hidden(tab)
    local live = VRFW.host.command(K.HIDE, index, 1)
    for first = 1, #games, K.HIDE_PER_CALL do
      live = VRFW.host.command(K.HIDE, index, 0, table.unpack(games, first, math.min(#games, first + K.HIDE_PER_CALL - 1)))
    end
    if live ~= true then log("tab", tab.id, "rows neither hidden nor counted: the list hook is not live") end
  end

  -- the rows of `index` the game listed in its last build and the rows it built (the rows a won tile unlocks; a saga or
  -- the remaining toggle hides some of them); the declared entries only while no build was counted (no list hook)
  local function rows(index, tab)
    local listed, built = VRFW.host.command(K.COUNTS, index)
    if type(listed) == "number" and type(built) == "number" then return listed, built end
    local _, shown, total = hidden(tab)
    return shown, total
  end

  -- the series name of retail tab `group`, as the retail tab bar draws it (LISTVIEW.SetupTabText, text caught)
  local function label(group)
    if LT.labels[group] ~= nil then return LT.labels[group] end
    local got = nil
    if group ~= K.NO_GROUP and LISTVIEW ~= nil and type(LISTVIEW.SetupTabText) == "function" then
      local catch = function(real)
        return function(cmd, ...)
          if cmd == K.SET_TEXT then
            got = select(3, ...)
            return
          end
          return real(cmd, ...)
        end
      end
      pcall(VRFW.host.with_function, "funcLuaMenuCommand", catch, LISTVIEW.SetupTabText, K.SERIES_TAB_TYPE + group, 0)
    end
    LT.labels[group] = type(got) == "string" and got ~= "" and got or tostring(group + 1)
    return LT.labels[group]
  end

  local function current()
    local index = VRFW.free_match_tabs ~= nil and VRFW.free_match_tabs.current ~= nil and VRFW.free_match_tabs.current() or nil
    local tab = type(index) == "number" and tools()[index] or nil
    return index, tab
  end

  -- the help line: the tools of the shown tab, or the retail line again when the tools leave it
  local function draw()
    local index, tab = current()
    if tab == nil or borrowed() then
      if LT.drawn then
        VRFW.host.menu_command(K.SET_TEXT, K.GUIDE_LINE, K.GUIDE_TEXT, text(K.RETAIL_HELP), 0)
        LT.drawn = false
      end
      return
    end
    local saga, remaining = choice(tab)
    local listed, built = rows(index, tab)
    local parts = {}
    if tab.groups or tab.remaining then
      parts[#parts + 1] = VRFW.text_fold.fill_template(text(K.TXT_FILTERS), K.KEY_SAGA, saga ~= nil and label(saga) or text(K.TXT_ALL),
        K.KEY_REMAINING, text(remaining and K.TXT_ON or K.TXT_OFF), listed, built)
    end
    -- The block part shows only while there is more than one block to jump to (an empty list has none).
    if tab.jump > 0 and listed > tab.jump then
      local row = VRFW.host.menu_command(K.FOCUSED_ROW, K.LIST)
      local blocks = math.ceil(listed / tab.jump)
      local at = type(row) == "number" and row >= 0 and row < listed and math.floor(row / tab.jump) + 1 or 1
      parts[#parts + 1] = VRFW.text_fold.fill_template(text(K.TXT_BLOCK), K.KEY_JUMP, at, blocks)
    end
    VRFW.host.menu_command(K.SET_TEXT, K.GUIDE_LINE, K.GUIDE_TEXT, table.concat(parts, "   "), 0)
    LT.drawn = true
  end
  LT.draw = draw

  -- a changed choice: the rows hidden again, the list rebuilt at its first row
  local function apply(index, tab, saga, remaining)
    keep(tab, saga, remaining)
    send(index, tab)
    VRFW.free_match_tabs.refocus()
    funcLuaMenuCommand(K.SET_ROW, K.LIST, 0)
    draw()
    local listed, built = rows(index, tab)
    log("tab", tab.id, "saga", tostring(saga), "remaining", tostring(remaining), "rows", listed, "of", built)
  end

  -- the next saga of the cycle: every saga of the tab in order, then «All»
  local function next_saga(tab, saga)
    if saga == nil then return tab.sagas[1] end
    for k, g in ipairs(tab.sagas) do
      if g == saga then return tab.sagas[k + 1] end
    end
    return nil
  end

  -- Left / right on a tab with block jumps: `JumpRows` rows back or on, from the last block back to the top and the other
  -- way. Nothing happens on a list of one block or less (the rows the game listed, not the tab's declared entries).
  local function jump(index, tab, delta)
    local n = rows(index, tab)
    if n <= tab.jump then return end
    local row = VRFW.host.menu_command(K.FOCUSED_ROW, K.LIST)
    if type(row) ~= "number" or row < 0 or row >= n then row = 0 end
    local to = row + delta * tab.jump
    if to > n - 1 then to = row == n - 1 and 0 or n - 1 end
    if to < 0 then to = row == 0 and n - 1 or 0 end
    funcLuaMenuCommand(K.SET_ROW, K.LIST, to)
    funcLuaCommand(K.SE, K.SE_PAGE)
    draw()
  end

  VRFW.host.on(STEM, "OnInit", { id = "menu_engine.free_match_list_tools.open", phase = "before", fn = function()
    LT.tabs, LT.drawn = nil, false
    if borrowed() then return end
    for index, tab in pairs(tools()) do send(index, tab) end
  end })

  VRFW.host.on(STEM, "OnFunction", { id = "menu_engine.free_match_list_tools.keys", phase = "around",
    fn = function(nxt, a1, ...)
      if a1 ~= K.BLOCK_PREV and a1 ~= K.BLOCK_NEXT and a1 ~= K.SAGA and a1 ~= K.REMAINING then return nxt(a1, ...) end
      local index, tab = current()
      if borrowed() then tab = nil end
      if tab == nil then return end
      if a1 == K.BLOCK_PREV or a1 == K.BLOCK_NEXT then
        if tab.jump > 0 then jump(index, tab, a1 == K.BLOCK_NEXT and 1 or -1) end
        return
      end
      local saga, remaining = choice(tab)
      if a1 == K.SAGA and tab.groups and #tab.sagas > 0 then
        apply(index, tab, next_saga(tab, saga), remaining)
        funcLuaCommand(K.SE, K.SE_MOVE)
      elseif a1 == K.REMAINING and tab.remaining then
        apply(index, tab, saga, not remaining)
        funcLuaCommand(K.SE, K.SE_MOVE)
      end
    end })

  -- after every focus change (a tab, a row): the tools line of the shown tab (over a mode hint drawn at the opening)
  VRFW.host.on(STEM, "OnChangeFocus", { id = "menu_engine.free_match_list_tools.line", phase = "after",
    fn = function() draw() end })
end
