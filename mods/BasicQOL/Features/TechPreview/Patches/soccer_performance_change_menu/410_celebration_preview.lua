-- BasicQOL goal celebration preview: in the celebration list of a player («Goal Celebration Settings») the preview key
-- (R3 / P) plays the focused celebration full screen with that player in his team's kit (BasicQOL.event_preview, the
-- special moves' player). The list is the sub window's: its key arrives from sub_window_group/410_celebration_preview_key.
-- docs/mods/basicqol.md B9.
BasicQOL = BasicQOL or {}
if BasicQOL.celebration_preview == nil and type(CallbackUpdatePerformanceThumbnailTexture) == "function" then
  local C = VRFW.commands
  local PLAYER_ROW = VRFW.name_ids.win05_36_performance_chara_list_item
  local WINDOW = VRFW.name_ids.sub_window
  local WINDOW_LIST = VRFW.name_ids.win05_11_sub_list_locator_15
  local GUIDE = VRFW.name_ids.mainmenu01_06_base_button_guide
  local SCREEN = "celebration_preview"          -- its section of the preview's tunables
  local LOCK = "BasicQOL.celebration_preview_key.lock"
  local OWNER = "BasicQOL.celebration_preview"
  -- CMND_REJECT_ALIGN_HUMAN item: a member's position slot in the team set.
  local POSITION_ITEM = 1

  -- team: the list's team set; focused: the list's focused player; hdl: the player the open window is for (nil = no
  -- window); row: the window's focused row (0 = «Auto»); shown: whether the guide shows the preview.
  local V = {team = -1, focused = nil, hdl = nil, row = 0, shown = false, requested = false, plans = {}}
  BasicQOL.celebration_preview = V

  -- The retail script's own list of the window's celebrations (row -> {eventId, ...}; row 0 is «Auto», with none): the
  -- one table the retail focus callback holds.
  local function window_rows(callback)
    local debug_library = VRFW.debug
    if type(debug_library) ~= "table" or type(debug_library.getupvalue) ~= "function" then return nil end
    for i = 1, math.huge do
      local name, value = debug_library.getupvalue(callback, i)
      if name == nil then return nil end
      if type(value) == "table" and not rawequal(value, _ENV) then return value end
    end
  end
  local ROWS = window_rows(CallbackUpdatePerformanceThumbnailTexture)
  if ROWS == nil then
    VRFW.logger.new("basicqol_event_preview")("ERROR celebration list not found in the retail script: no preview")
  end

  -- The player's position slot in the team set, -1 when the game gives none.
  local function position_of(hdl)
    local ok, index = VRFW.host.command(C.GET_TEAM_CHARA_INDEX, V.team, 0, hdl)
    if ok ~= true or type(index) ~= "number" then return -1 end
    local okp, position = VRFW.host.command(C.REJECT_ALIGN_HUMAN, V.team, 0, index, POSITION_ITEM)
    return okp == true and type(position) == "number" and position or -1
  end

  -- What the focused row plays, asked once per player and celebration; nil for «Auto» and while the window is closed.
  local function plan()
    local entry = V.hdl ~= nil and V.row > 0 and ROWS ~= nil and ROWS[V.row] or nil
    if entry == nil then return nil end
    local key = VRFW.ids.decimal_text(V.hdl) .. ":" .. VRFW.ids.decimal_text(entry.eventId)
    local p = V.plans[key]
    if p == nil then
      local ok, event, name, body, keeper = VRFW.host.command(C.BASICQOL_CELEBRATION_PREVIEW, entry.eventId, V.hdl,
        position_of(V.hdl))
      if ok == nil then return nil end
      p = {ok = ok == 1, event = event, name = name, body = body, keeper = keeper == 1}
      V.plans[key] = p
    end
    return p.ok and p or nil
  end

  local function want()
    local E = BasicQOL.event_preview
    return not E.busy and plan() ~= nil and E.context(E.config(SCREEN)) == ""
  end

  -- The parent's button guide as the retail list sets it (Accept), plus the prompts declared for this screen: sent
  -- only when the preview's own comes or goes.
  local function refresh_guide()
    if BasicQOL.event_preview.busy or want() == V.shown then return end
    V.shown = not V.shown
    VRFW.footer_prompts.set(VRFW.host.stem(), MENU_DEF.GetParentMenuID(), {{text = VRFW.menu_keys.TEXT_ACCEPT,
      icon = VRFW.menu_keys.GLYPH_ENTER, command = VRFW.name_ids.CMD_ENTER}}, {guide = GUIDE})
  end

  local function play()
    local p, row = plan(), V.row
    local E = BasicQOL.event_preview
    E.start({
      config = E.config(SCREEN), event = p.event, hdl = V.hdl, name = p.name, body = p.body, note = "celebration",
      cast = function() return {set = V.team, keeper = p.keeper} end,
      -- the window keeps its row and stays open while the preview plays
      on_busy = function(on)
        VRFW.host.command(C.CROSS_CALL, WINDOW, LOCK, on, row)
        if not on then refresh_guide() end
      end,
    })
  end

  -- The preview key in the window (cross-call of its input row's function): played on the next Step.
  rawset(_ENV, "BasicQOL.celebration_preview.press", function()
    V.requested = true
    return true
  end)

  VRFW.host.wrap_once("InitPerformanceChangeMenuInfo", OWNER, function(prev, team, ...)
    V.team, V.plans = type(team) == "number" and team or -1, {}
    return prev(team, ...)
  end)

  VRFW.host.wrap_once("UpdateListItem", OWNER, function(prev, layer, row, hdl, focused, ...)
    if layer == PLAYER_ROW and focused and type(hdl) == "number" then V.focused = hdl end
    return prev(layer, row, hdl, focused, ...)
  end)

  VRFW.host.wrap_once("OpenSelectPerforamanceSubWindow", OWNER, function(prev, ...)
    V.hdl, V.row = V.focused, 0
    return prev(...)
  end)

  VRFW.host.wrap_once("CallbackUpdatePerformanceThumbnailTexture", OWNER, function(prev, ...)
    local r = table.pack(prev(...))
    local row = VRFW.host.menu_command(C.FOCUSED_ROW, WINDOW_LIST, WINDOW)
    V.row = type(row) == "number" and row or 0
    refresh_guide()
    return table.unpack(r, 1, r.n)
  end)

  VRFW.host.wrap_once("CallbackCloseCondSelectPerformanceSubWin", OWNER, function(prev, ...)
    V.hdl, V.row, V.requested = nil, 0, false
    local r = table.pack(prev(...))
    refresh_guide()
    return table.unpack(r, 1, r.n)
  end)

  -- frame-calls: idle frames call nothing (the press comes from the window); a playing preview goes on here.
  VRFW.host.wrap_once("Step", OWNER, function(prev, ...)
    local r = table.pack(BasicQOL.event_preview.frame(prev, ...))
    if V.requested then
      V.requested = false
      if want() then play() end
    end
    return table.unpack(r, 1, r.n)
  end, {create = true})

  VRFW.footer_prompts.add({
    name = "BasicQOL.CelebrationPreview",
    menu = VRFW.host.stem(),
    text = VRFW.name_ids.basicqol_tech_preview,
    icon = VRFW.name_ids.basicqol_tech_preview_key,
    command = VRFW.name_ids.CMD_BASICQOL_TECH_PREVIEW,
    order = 200,
    role = "celebration_preview",
    when = want,
  })
end
