-- Technique name search and status filters of the ability list (Habilidades): X opens the game's text entry instead of
-- «Cómo se usa»; the list then shows the moves whose name holds the text, in every tab, with the game's filter on top.
-- The status filters (owned, unequipped, can learn) are the rows of the «Estado» tab of the game's move
-- filter window (Techniques/SkillsMenu/HissatsuFilterTabs/status.toml, a `listed` tab): read when the window's filter comes back and
-- when the list opens, they are applied here with set_filter: a row stays when it passes the name search and every
-- ticked status.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.ability_search == nil and VRFW.host ~= nil then
  local STEM = VRFW.host.stem()
  local ID = "BasicQOL.AbilitySearch."
  local USAGE_FUNCTION = 1456809643    -- OnFunction id of the «Cómo se usa» balloon
  local USAGE_GLYPH = 950905002        -- the key glyph of that guide entry
  local FUNC4 = VRFW.crc32("CMD_FUNC4")             -- CMD_FUNC4 (X)
  local LIST, TAB_BAR, DETAIL = VRFW.crc32("team05_03_ability_list"), VRFW.crc32("cmn06_20_list_tab_item"), VRFW.crc32("team08_02_ability_list_item")
  local ITEM_SKILL = VRFW.commands.ITEM_TO_SKILL         -- list item id -> its move id
  -- unnamed menu commands: redraw a list, focus a row, mark a row, read the focused row, count a list's rows
  local LIST_REFRESH, LIST_FOCUS, LAYER_REFRESH, GET_FOCUS = 4114514990, 306610847, 1778826357, 2603265800
  local LIST_ROW_COUNT, LAYER_IS_VISIBLE = 2389020234, VRFW.commands.IS_LAYER_VISIBLE
  local EMPTY_LIST_MARK = VRFW.crc32("cmn01_40_list_base_empty")   -- cmn01_40_list_base_empty
  local SETTLE_FRAMES = 10             -- The list redraws its rows on a later frame than the rebuild.

  local S = { query = "", text = "", co = nil, serial = nil, first = false, settle = 0,
    filter = { status = {} }, sync = false }
  -- The text key that names the «Estado» tab of the move filter window.
  local STATUS_TAB = "BasicQOL.filter_tab_status"
  BasicQOL.ability_search = S

  -- the logger is made at the first line (VRFW.logger.new runs only in a callback)
  local logger = nil
  local function Log(...)
    logger = logger or VRFW.logger.new("BasicQOL ability_search")
    logger(...)
  end

  -- the list rebuilt as CallBackSort does, then the tab's focus handler (empty list, button guide)
  local function Rebuild()
    funcLuaMenuCommand(LIST_REFRESH, LIST, true)
    funcLuaMenuCommand(LIST_FOCUS, LIST, 0)
    funcLuaMenuCommand(LAYER_REFRESH, DETAIL, 0, true)
    local tab = funcLuaMenuCommand(GET_FOCUS, TAB_BAR)
    funcLuaMenuCommand(LAYER_REFRESH, TAB_BAR, tab, true)
    if type(OnChangeFocus) == "function" then
      OnChangeFocus(TAB_BAR, tab)
    end
  end

  -- Logs what the list shows once after a judged rebuild has settled.
  local function LogSettledList()
    Log("list settled", S.query, "rows", tostring(funcLuaMenuCommand(LIST_ROW_COUNT, LIST)),
      "first row shown", tostring(funcLuaMenuCommand(LAYER_IS_VISIBLE, DETAIL, 0)),
      "empty mark shown", tostring(funcLuaMenuCommand(LAYER_IS_VISIBLE, EMPTY_LIST_MARK, 0)),
      "row focus", tostring(funcLuaMenuCommand(GET_FOCUS, DETAIL)))
  end

  local function Stop()
    S.query, S.text, S.serial, S.first, S.settle = "", "", nil, false, 0
    S.filter = { status = {} }
    VRFW.host.command(VRFW.commands.BASICQOL_ABILITY_SEARCH_STOP)
  end

  -- True while a status filter is ticked.
  local function FilterOn()
    return next(S.filter.status) ~= nil
  end

  -- The rows of a pending text "item:owned:equipped,...": a list of { item, skill, owned, equipped }.
  local function PendingRows(pending)
    local rows = {}
    for item, owned, equipped in pending:gmatch("(%d+):(%d+):(%d+)") do
      local skill = VRFW.host.command(ITEM_SKILL, tonumber(item))
      rows[#rows + 1] = { item = item, skill = type(skill) == "number" and skill or 0, owned = tonumber(owned),
        equipped = tonumber(equipped) }
    end
    return rows
  end

  -- Each row's learnable mark (asked once for all rows), only while a filter is on.
  local function AddFacts(rows)
    if not FilterOn() then
      return
    end
    local ids = {}
    for i, row in ipairs(rows) do
      ids[i] = string.format("%.0f", VRFW.ids.unsigned(row.skill))
    end
    local text = VRFW.host.command(VRFW.commands.BASICQOL_SKILLS_MENU_FACTS, table.concat(ids, ","))
    local i = 0
    for learnable in tostring(text or ""):gmatch("%d+") do
      i = i + 1
      if rows[i] ~= nil then
        rows[i].learnable = learnable == "1"
      end
    end
  end

  -- The status filters, by the row names of the «Estado» tab: each one a test of a row.
  local STATUS = {
    owned = function(row) return row.owned > 0 end,
    unequipped = function(row) return row.owned > row.equipped end,
    can_learn = function(row) return row.learnable == true end,
  }

  local function PassesFilter(row)
    for status in pairs(S.filter.status) do
      if STATUS[status] ~= nil and not STATUS[status](row) then
        return false
      end
    end
    return true
  end

  local function MatchesName(row)
    return S.query == "" or (row.skill ~= 0 and BasicQOL.text_search.move_name(row.skill):find(S.query, 1, true) ~= nil)
  end

  -- Judges every row of the last build the search has not seen in one pass; a first search with no match is refused.
  local function Judge()
    local serial, pending = VRFW.host.command(VRFW.commands.BASICQOL_ABILITY_SEARCH_PENDING)
    if type(serial) ~= "number" or serial == S.serial then
      return
    end
    S.serial = serial
    if type(pending) ~= "string" or pending == "" then
      return
    end
    local list = PendingRows(pending)
    AddFacts(list)
    local rows, hits, named = #list, {}, 0
    for _, row in ipairs(list) do
      local name_ok = MatchesName(row)
      named = named + (name_ok and 1 or 0)
      if name_ok and PassesFilter(row) then
        hits[#hits + 1] = row.item
      end
    end
    Log("search", S.query, "rows", rows, "found", #hits)
    if S.first and S.query ~= "" and named == 0 then
      S.query, S.text = "", ""
      BasicQOL.text_search.refuse()
      if FilterOn() then
        S.set_filter(S.filter.status)
      else
        Stop()
        Rebuild()
      end
      return
    end
    S.first = false
    local judged = VRFW.host.command(VRFW.commands.BASICQOL_ABILITY_SEARCH_DECIDE, table.concat(hits, ","))
    if judged ~= rows then
      Log("search stopped: rows judged", tostring(judged), "of", rows)
      Stop()
      Rebuild()
      return
    end
    Rebuild()
    S.settle = SETTLE_FRAMES
  end

  -- what a confirmed text does: "" ends the name search (the status filters stay)
  local function Apply(query, text)
    if query == "" and not FilterOn() then
      Stop()
    elseif VRFW.host.command(VRFW.commands.BASICQOL_ABILITY_SEARCH_START) == true then
      S.query, S.text, S.serial, S.first = query, text, nil, true
      Rebuild()
      Judge()
      return
    else
      Log("search not applied: the ability list hook is off")
      BasicQOL.text_search.refuse()
      return
    end
    Rebuild()
  end

  --- Sets the status filters (status: [owned | unequipped | can_learn] = true) and rebuilds the list with
  --- them; answers false when the list's build hook is off.
  function S.set_filter(status)
    S.filter = { status = status or {} }
    if S.query == "" and not FilterOn() then
      Stop()
      Rebuild()
      return true
    end
    if VRFW.host.command(VRFW.commands.BASICQOL_ABILITY_SEARCH_START) ~= true then
      Log("filter not applied: the ability list hook is off")
      return false
    end
    S.serial, S.first = nil, false
    Rebuild()
    Judge()
    return true
  end

  local function Search()
    local title = VRFW.crc32("basicqol_technique_search_title")
    if not BasicQOL.text_search.run(VRFW.crc32(STEM), title, S.text, Apply) then
      Log("text entry did not open")
    end
  end

  local function Resume()
    local ok, err = coroutine.resume(S.co)
    if not ok then
      Log("error", tostring(err))
      funcLuaMenuCommand(VRFW.commands.SET_INPUT_ENABLE_MENU_OBJECT, VRFW.crc32(STEM), true)
    end
    if not ok or coroutine.status(S.co) == "dead" then
      S.co = nil
    end
  end

  local function on(point, fn, create)
    VRFW.host.on(STEM, point, { id = ID .. point, phase = "around", create = create == true, fn = fn })
  end

  on("OnInit", function(nxt, ...)
    local r = table.pack(nxt(...))
    S.co = nil
    Stop()
    -- the filter the list opens with may hold «Estado» rows (the window's ticked rows are kept for the session)
    S.sync = true
    return table.unpack(r, 1, r.n)
  end)

  -- The window's filter came back: its «Estado» rows are read on the next Step, after the game's rebuild.
  on("OnAfterReceiveFilterParam", function(nxt, ...)
    S.sync = true
    return nxt(...)
  end)

  -- Applies the ticked «Estado» rows when they differ from the status filters in force.
  local function SyncStatus()
    S.sync = false
    local ticked = VRFW.technique_filter.ticked(STATUS_TAB)
    for name in pairs(ticked) do
      if not S.filter.status[name] then
        return S.set_filter(ticked)
      end
    end
    for name in pairs(S.filter.status) do
      if not ticked[name] then
        return S.set_filter(ticked)
      end
    end
  end

  on("FinalizeMenu", function(nxt, ...)
    S.co = nil
    Stop()
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- X: the search instead of the usage balloon
  on("OnFunction", function(nxt, id, ...)
    if id ~= USAGE_FUNCTION then
      return nxt(id, ...)
    end
    if S.co == nil then
      S.co = coroutine.create(Search)
      Resume()
    end
  end)

  -- frame-calls: loop left: while a search or filter is on, asks BASICQOL_ABILITY_SEARCH_PENDING every frame for
  -- the list's new rows (the search plugin sends no event yet); idle with no search or filter, it calls nothing
  on("Step", function(nxt, ...)
    if S.sync and S.co == nil then
      local ok, err = pcall(SyncStatus)
      if not ok then
        Log("status filter error", tostring(err))
      end
    end
    if S.co ~= nil then
      Resume()
    elseif S.query ~= "" or FilterOn() then
      local ok, err = pcall(Judge)
      if not ok then
        Log("judge error", tostring(err))
      end
      if S.settle > 0 then
        S.settle = S.settle - 1
        if S.settle == 0 then
          pcall(LogSettledList)
        end
      end
    end
    if nxt ~= nil then
      return nxt(...)
    end
  end, true)

  -- the X entry of the button guide: "Search" in place of «Cómo se usa», shown on every row
  if VRFW.footer_prompts ~= nil then
    VRFW.footer_prompts.add({
      name = "BasicQOL.AbilitySearch",
      menu = STEM,
      text = VRFW.crc32("basicqol_technique_search"),
      icon = USAGE_GLYPH,
      replaces = USAGE_GLYPH,
      command = FUNC4,
      order = 100,
    })
    VRFW.footer_prompts.attach(STEM, "UpdateButtonGuide")
  end
end
