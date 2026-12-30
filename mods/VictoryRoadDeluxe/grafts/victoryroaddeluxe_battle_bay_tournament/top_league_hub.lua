-- Top menu part
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}


-- League career hub constants.
VictoryRoadDeluxe.battle_bay_tournament.HUB = {
  PAGE = 9,                     -- scripts/lib/tourney_view.lua V.HUB
  -- Action of Enter on side menu row k
  NAV = { "dashboard", "calendar", "competition", "roster", "new", "exit" },
  P_NAV = @crc:victoryroaddeluxe_battle_bay_league_nav@,
  -- Parameter ids of the hub focus and function keys.
  P_FOCUS = @crc:victoryroaddeluxe_battle_bay_league_focus@,
  FN_UP = @crc:victoryroaddeluxe_battle_bay_league_up@,
  FN_DOWN = @crc:victoryroaddeluxe_battle_bay_league_down@,
  FN_LEFT = @crc:victoryroaddeluxe_battle_bay_league_left@,
  FN_RIGHT = @crc:victoryroaddeluxe_battle_bay_league_right@,
  -- Dashboard panels in DrawHub order
  PANELS = {
    { act = "play", right = 2, down = 3, left = 0 },              -- next match
    { act = "competition", left = 1, down = 5 },                  -- standings
    { act = "scorers", up = 1, right = 4, down = 6, left = 0 },   -- top scorers
    { act = "results", up = 1, left = 3, right = 5, down = 6 },   -- last results
    { act = "roster", up = 2, left = 4, down = 6 },               -- squad
    { act = "calendar", up = 4, left = 0 },                       -- calendar
  },
  SCORERS_PAGE = 19,            -- scripts/lib/tourney_view.lua V.SCORERS
  CALENDAR_PAGE = 100, CAL_HALVES = 2,   -- V.CALENDAR, V.CAL_HALVES
  -- Parameter ids of the calendar.
  P_CAL_MD = @crc:victoryroaddeluxe_battle_bay_league_cal_md@,
  FIXTURES_FIRST = 90,          -- V.FIXTURES: the grid's first page
  -- The anchor's left-click row
  FN_CLICK = @crc:victoryroaddeluxe_battle_bay_league_click@,
  -- Y or a click on the next match's second button simulates the match.
  FN_SIM = @crc:victoryroaddeluxe_battle_bay_league_sim@,
  GUIDE = @crc:mainmenu01_06_base_button_guide@,
  SQUAD_PAGE = 8,               -- scripts/lib/tourney_view.lua V.SQUAD
  -- The league team in the game's team dock (VictoryRoadDeluxe.battle_bay_tournament_hub_team_editor).
  SQUAD_GET = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_LEAGUE_SQUAD@,
  SQUAD_SET = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_LEAGUE_SQUAD_SET@,
}

function VictoryRoadDeluxe.battle_bay_tournament_hub_team_editor()
  local H = VictoryRoadDeluxe.battle_bay_tournament.HUB
  if type(VRFW.team_editor) ~= "table" then
    VictoryRoadDeluxe.battle_bay_tournament_log("hub: no VRFW.team_editor (VRFW < 2.226.0): the squad page")
    return false
  end
  local sq = VictoryRoadDeluxe.battle_bay_tournament_call(H.SQUAD_GET)
  if type(sq) ~= "table" or not sq.ok then
    VictoryRoadDeluxe.battle_bay_tournament_log("hub: league squad not read:", type(sq) == "table" and tostring(sq.why) or "no answer")
    return false
  end
  if sq.kind == "draft" then
    VictoryRoadDeluxe.battle_bay_tournament_log("hub: the Draft team keeps its drafted order: the squad page")
    return false
  end
  if sq.kind ~= "own" then
    local can, why = VRFW.team_editor.can_open()
    if not can then
      VictoryRoadDeluxe.battle_bay_tournament_log("hub: team editor refused:", why)
      return false
    end
  end
  local name = VRFW.team.name(sq.team)
  VictoryRoadDeluxe.battle_bay_tournament_close()
  -- The top menu's own layers stay closed / hidden under the dock as under the overlay
  VictoryRoadDeluxe.battle_bay_tournament_switch_layers(VictoryRoadDeluxe.battle_bay_tournament_host.close, false)
  VictoryRoadDeluxe.battle_bay_tournament_show_layers(VictoryRoadDeluxe.battle_bay_tournament_host.hide, false)
  VictoryRoadDeluxe.battle_bay_tournament_bg_logo(false)
  for _, l in ipairs(VictoryRoadDeluxe.battle_bay_tournament_host.lists or {}) do
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, l, false)
  end
  -- No hub band under the dock (the editor gives it the retail background)
  local own = sq.kind == "own"
  local res, why = VRFW.team_editor.run({
    owner = "VictoryRoadDeluxe", host = VictoryRoadDeluxe.battle_bay_tournament_host.menu, own = own, foreign = not own, members = sq.members,
    formation = sq.formation, level = sq.level, emblem = sq.emblem, name = name ~= "" and name or nil,
    coach = sq.coach, kit = sq.kit, tactics = sq.tactics, synergies = sq.synergies, stadium = sq.stadium,
    -- The list offers the lineup, synergy links and hyper technique commands.
    rows = (VRFW.team_editor.ROW ~= nil) and { VRFW.team_editor.ROW.LINEUP, VRFW.team_editor.ROW.BONDS,
      VRFW.team_editor.ROW.HYPER_COMMANDS } or nil,
  })
  -- Card ids are unsigned 32-bit, past this Lua's "%d" range
  local okw, saved = pcall(function()
    if res and not res.own then
      local parts = {}
      for _, m in ipairs(res.members or {}) do
        parts[#parts + 1] = string.format("%.0f:%.0f", m[1], m[2])
      end
      local r = VictoryRoadDeluxe.battle_bay_tournament_call(H.SQUAD_SET, res.formation or 0, table.concat(parts, ","))
      local kept = type(r) == "table" and r.ok == true
      VictoryRoadDeluxe.battle_bay_tournament_log("hub: league lineup from the dock:", #parts, "players,", res.foreign or 0, "club players, kept",
        tostring(kept), type(r) == "table" and tostring(r.why or "") or "no answer")
      return kept
    elseif not res then
      VictoryRoadDeluxe.battle_bay_tournament_log("hub: team editor:", tostring(why))
    end
    return true
  end)
  if not okw then
    VictoryRoadDeluxe.battle_bay_tournament_log("hub: league lineup not kept:", tostring(saved))
    saved = false
  end
  for _, l in ipairs(VictoryRoadDeluxe.battle_bay_tournament_host.lists or {}) do
    funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, l, true)
  end
  VictoryRoadDeluxe.battle_bay_tournament_open(H.PAGE)
  if not saved and VictoryRoadDeluxe.battle_bay_tournament_state.open then
    VictoryRoadDeluxe.battle_bay_tournament_window(VictoryRoadDeluxe.battle_bay_tournament_id("squad_not_saved"), 1)
  end
  return true
end

-- Sends the side menu cursor and dashboard focus to the drawing menu.
function VictoryRoadDeluxe.battle_bay_tournament_hub_nav_param()
  VRFW.param.clear(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_NAV)
  VRFW.param.set(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_NAV, VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0)
  VRFW.param.clear(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_FOCUS)
  VRFW.param.set(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_FOCUS, VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus or 0)
end

-- Focuses dashboard panel k (0 = the side menu) and redraws
function VictoryRoadDeluxe.battle_bay_tournament_hub_focus(k, silent)
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus = (k or 0) > 0 and k or nil
  VictoryRoadDeluxe.battle_bay_tournament_hub_nav_param()
  if not silent then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0001@)
  end
  VictoryRoadDeluxe.battle_bay_tournament_groups_show(VictoryRoadDeluxe.battle_bay_tournament.HUB.PAGE)
end

-- Moves the side menu cursor by d (wraps) and redraws
function VictoryRoadDeluxe.battle_bay_tournament_hub_move(d, silent)
  local n = #VictoryRoadDeluxe.battle_bay_tournament.HUB.NAV
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav = ((VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0) + d) % n
  VictoryRoadDeluxe.battle_bay_tournament_hub_nav_param()
  if not silent then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0001@)
  end
  VictoryRoadDeluxe.battle_bay_tournament_groups_show(VictoryRoadDeluxe.battle_bay_tournament.HUB.PAGE)
end

--@lib vrfw_menu_kit.lua#Pointer

-- Pointer zones sent by the drawing menu after each hub drawing (called by name, cross-menu: the global named
-- "VictoryRoadDeluxe.battle_bay_tournament_hub_zones", one key with the dot in it)
rawset(_ENV, "VictoryRoadDeluxe.battle_bay_tournament_hub_zones", function(s)
  local zones = {}
  for kind, n, x0, y0, x1, y1 in tostring(s or ""):gmatch("(%a),(%d+),([%d.-]+),([%d.-]+),([%d.-]+),([%d.-]+)") do
    zones[#zones + 1] = { tonumber(x0), tonumber(y0), tonumber(x1), tonumber(y1),
      nav = kind == "n" and tonumber(n) or nil, panel = kind == "p" and tonumber(n) or nil,
      md = kind == "c" and tonumber(n) or nil }
    -- Handles the zone kind "s" (format "s,0,...").
    if kind == "s" then
      zones[#zones].panel, zones[#zones].sim = 1, true
    end
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_zones = zones
end)

-- Focuses zone z as the keys would (side menu row, dashboard panel or calendar card)
function VictoryRoadDeluxe.battle_bay_tournament_hub_point_to(z, silent)
  if z.md ~= nil then
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_focus(z.md, silent)
  elseif z.panel ~= nil then
    if VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus ~= z.panel then
      VictoryRoadDeluxe.battle_bay_tournament_hub_focus(z.panel, silent)
    end
  elseif VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus ~= nil or (VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0) ~= z.nav then
    VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus = nil
    VictoryRoadDeluxe.battle_bay_tournament_hub_move(z.nav - (VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0), silent)
  end
end

-- Every Step while the dashboard or calendar grid waits
function VictoryRoadDeluxe.battle_bay_tournament_hub_pointer_step()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local grid = S.cal_wait == true and S.cal_act == nil
  if not (S.open and ((S.hub_wait and S.hub_act == nil) or grid)) or S.hub_zones == nil then
    S.hub_ptr_idle = true
    return
  end
  local P = S.hub_ptr
  if P == nil then
    P = VRFW.pointer.new()
    S.hub_ptr = P
    S.hub_ptr_idle = true
  end
  if S.hub_ptr_idle then
    S.hub_ptr_idle = false
    P.reset()
  end
  P.begin()
  for k, z in ipairs(S.hub_zones) do
    P.rect(z[1], z[2], z[3] - z[1], z[4] - z[2], k)
  end
  local ev = P.poll()
  if grid and ev.wheel ~= nil then
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_turn(ev.wheel)
    return
  end
  local k = ev.click or ev.hover
  local z = k and S.hub_zones[k]
  if z == nil or (grid and z.md == nil) or (not grid and z.md ~= nil) then
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_hub_point_to(z, ev.click ~= nil)
  if ev.click ~= nil then
    if grid then
      S.cal_act = "open"
    else
      S.hub_act = (z.sim and "sim") or (z.panel ~= nil and VictoryRoadDeluxe.battle_bay_tournament.HUB.PANELS[z.panel].act) or VictoryRoadDeluxe.battle_bay_tournament.HUB.NAV[z.nav + 1]
    end
  end
end

-- The hub's key events (OnDecideFocus / OnBack / OnFunction while it waits)
function VictoryRoadDeluxe.battle_bay_tournament_hub_key(kind, fn)
  if not VictoryRoadDeluxe.battle_bay_tournament_state.hub_wait then
    return false
  end
  local H = VictoryRoadDeluxe.battle_bay_tournament.HUB
  local P = VictoryRoadDeluxe.battle_bay_tournament_state.hub_ptr
  -- The left-click row and a pointer-click Accept belong to VictoryRoadDeluxe.battle_bay_tournament_hub_pointer_step.
  if fn == H.FN_CLICK or (kind == "enter" and P ~= nil and P.owns()) then
    return true
  end
  -- A key moves the focus
  if P ~= nil and kind == "function" then
    P.key_step()
  end
  if fn == H.FN_SIM then
    VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = "sim"
    return true
  end
  if fn == VictoryRoadDeluxe.battle_bay_tournament.FN_WATCH then
    if VictoryRoadDeluxe.battle_bay_tournament_hub_can_watch() then
      VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = "watch"
    end
    return true
  end
  -- Returns the panel that has the focus inside the dashboard.
  local p = VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus and H.PANELS[VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus]
  if p then
    if kind == "enter" then
      VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = p.act
    elseif kind == "back" then
      VictoryRoadDeluxe.battle_bay_tournament_hub_focus(0)
    else
      local dir = (fn == H.FN_UP and "up") or (fn == H.FN_DOWN and "down") or (fn == H.FN_LEFT and "left")
        or (fn == H.FN_RIGHT and "right") or nil
      local to = dir and p[dir]
      if to ~= nil then
        VictoryRoadDeluxe.battle_bay_tournament_hub_focus(to)
      end
    end
    return true
  end
  if kind == "enter" then
    VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = H.NAV[(VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0) + 1]
  elseif kind == "back" then
    VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = "exit"
  elseif fn == H.FN_RIGHT and (VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0) == 0 then
    VictoryRoadDeluxe.battle_bay_tournament_hub_focus(1)
  elseif fn == H.FN_UP or fn == VictoryRoadDeluxe.battle_bay_tournament.FN_PREV then
    VictoryRoadDeluxe.battle_bay_tournament_hub_move(-1)
  elseif fn == H.FN_DOWN or fn == VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT then
    VictoryRoadDeluxe.battle_bay_tournament_hub_move(1)
  end
  return true
end

-- Whether the matchday has open matches of other teams to watch.
function VictoryRoadDeluxe.battle_bay_tournament_hub_can_watch()
  local v = VictoryRoadDeluxe.battle_bay_tournament_state.view
  return v ~= nil and #(v.watch or {}) > 0
end

-- Footer while the dashboard waits
function VictoryRoadDeluxe.battle_bay_tournament_hub_guide(on)
  if VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" then
    return
  end
  if not on then
    pcall(VictoryRoadDeluxe.battle_bay_tournament_host.guide, true)
    return
  end
  local G = VictoryRoadDeluxe.battle_bay_tournament.HUB.GUIDE
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, G, 0, true)
  local prompts = {
    {text = VRFW.menu_keys.TEXT_ACCEPT --[[Accept]], icon = VRFW.menu_keys.GLYPH_ENTER --[[<CMD_ENTER>]], command = @crc:CMD_ENTER@, offset = 0},
    {text = VictoryRoadDeluxe.battle_bay_tournament_id("hub_sim"), icon = VictoryRoadDeluxe.battle_bay_tournament_id("key_sim"), command = @crc:CMD_FUNC3@, offset = 0},
    {text = VictoryRoadDeluxe.battle_bay_tournament_id("hub_exit"), icon = VictoryRoadDeluxe.battle_bay_tournament_id("key_back"), command = @crc:CMD_BACK@, offset = 0},
  }
  if VictoryRoadDeluxe.battle_bay_tournament_hub_can_watch() then
    table.insert(prompts, #prompts, VictoryRoadDeluxe.battle_bay_tournament_watch_prompt())
  end
  VRFW.footer_prompts.set(VictoryRoadDeluxe.battle_bay_tournament_host.name, VictoryRoadDeluxe.battle_bay_tournament_host.menu, prompts,
    {guide = G, declared = false})
end

-- Next dashboard action ("play" | "watch" | "calendar" | "competition" | "roster" | "new" | "exit")
function VictoryRoadDeluxe.battle_bay_tournament_hub_wait()
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = nil
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_wait = true
  while VictoryRoadDeluxe.battle_bay_tournament_state.hub_act == nil and VictoryRoadDeluxe.battle_bay_tournament_state.open do
    coroutine.yield()
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_wait = nil
  local a = VictoryRoadDeluxe.battle_bay_tournament_state.hub_act or "exit"
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_act = nil
  return a
end

-- A section's pages until Enter / Back (they clear VictoryRoadDeluxe.battle_bay_tournament_state.section).
function VictoryRoadDeluxe.battle_bay_tournament_hub_section(page)
  VictoryRoadDeluxe.battle_bay_tournament_draw(page)
  VictoryRoadDeluxe.battle_bay_tournament_state.section = true
  while VictoryRoadDeluxe.battle_bay_tournament_state.section and VictoryRoadDeluxe.battle_bay_tournament_state.open do
    coroutine.yield()
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.section = nil
end

-- Calendar page of the last matchday played
function VictoryRoadDeluxe.battle_bay_tournament_hub_results_page(v)
  local played = tonumber(v.played) or 0
  if played < 1 then
    return nil
  end
  return VictoryRoadDeluxe.battle_bay_tournament.HUB.CALENDAR_PAGE + (played - 1) * VictoryRoadDeluxe.battle_bay_tournament.HUB.CAL_HALVES
end

-- Shows the calendar section.

-- Redraws the grid.
function VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_show(silent)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local v = S.view or {}
  local page = VictoryRoadDeluxe.battle_bay_tournament.HUB.FIXTURES_FIRST + math.floor((S.cal_md - 1) / math.max(1, S.cal_per))
  VRFW.param.clear(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_CAL_MD)
  VRFW.param.set(VictoryRoadDeluxe.battle_bay_tournament.HUB.P_CAL_MD, S.cal_md)
  if not silent then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0001@)
  end
  if v.kind == "fixtures" and v.page == page then
    VictoryRoadDeluxe.battle_bay_tournament_groups_show(page)
  else
    VictoryRoadDeluxe.battle_bay_tournament_draw(page)
  end
end

-- Focuses matchday md (clamped to the league's matchdays).
function VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_focus(md, silent)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  md = math.max(1, math.min(S.cal_mds, md))
  if md ~= S.cal_md then
    S.cal_md = md
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_show(silent)
  end
end

-- The grid's key events while it waits
function VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_key(kind, fn)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if not S.cal_wait then
    return false
  end
  local H = VictoryRoadDeluxe.battle_bay_tournament.HUB
  local P = S.hub_ptr
  if fn == H.FN_CLICK or (kind == "enter" and P ~= nil and P.owns()) then
    return true
  end
  if P ~= nil and kind == "function" then
    P.key_step()
  end
  if kind == "enter" then
    S.cal_act = "open"
  elseif kind == "back" then
    S.cal_act = "back"
  elseif fn == H.FN_LEFT then
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_focus(S.cal_md - 1)
  elseif fn == H.FN_RIGHT then
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_focus(S.cal_md + 1)
  elseif fn == H.FN_UP or fn == H.FN_DOWN then
    -- Moves the calendar one row up or down.
    local to = S.cal_md + (fn == H.FN_UP and -S.cal_cols or S.cal_cols)
    if to >= 1 and to <= S.cal_mds then
      VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_focus(to)
    end
  elseif fn == VictoryRoadDeluxe.battle_bay_tournament.FN_PREV or fn == VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT then
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_turn(fn == VictoryRoadDeluxe.battle_bay_tournament.FN_NEXT and 1 or -1)
  end
  return true
end

-- Turns the grid page by d (wraps), keeping the focus position (the last card when shorter).
function VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_turn(d)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local pages = math.max(1, math.ceil(S.cal_mds / S.cal_per))
  if pages < 2 then
    return
  end
  local p = math.floor((S.cal_md - 1) / S.cal_per)
  local slot = (S.cal_md - 1) % S.cal_per
  local np = (p + d) % pages
  S.cal_md = math.min(S.cal_mds, np * S.cal_per + slot + 1)
  VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_show()
end

-- The grid until Back (in the hub coroutine)
function VictoryRoadDeluxe.battle_bay_tournament_hub_calendar(v)
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local H = VictoryRoadDeluxe.battle_bay_tournament.HUB
  local first = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.VIEW, v.fixtures_page or H.FIXTURES_FIRST)
  if type(first) ~= "table" or first.kind ~= "fixtures" then
    -- No grid in the view
    VictoryRoadDeluxe.battle_bay_tournament_hub_section(v.calendar_page or H.CALENDAR_PAGE)
    return
  end
  S.cal_mds = math.max(1, tonumber(first.mds) or 1)
  S.cal_cols = math.max(1, tonumber(first.cols) or 1)
  S.cal_per = math.max(1, tonumber(first.per) or S.cal_mds)
  S.cal_md = math.max(1, math.min(S.cal_mds, tonumber(v.fixtures_md) or 1))
  VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_show(true)
  while VictoryRoadDeluxe.battle_bay_tournament_state.open do
    S.cal_act = nil
    S.cal_wait = true
    while S.cal_act == nil and VictoryRoadDeluxe.battle_bay_tournament_state.open do
      coroutine.yield()
    end
    S.cal_wait = nil
    local a = S.cal_act
    S.cal_act = nil
    if a ~= "open" then
      break
    end
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    VictoryRoadDeluxe.battle_bay_tournament_hub_section(H.CALENDAR_PAGE + (S.cal_md - 1) * H.CAL_HALVES)
    if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
      break
    end
    -- Back on the grid, on the matchday the inner pages were turned to.
    local pg = tonumber(VictoryRoadDeluxe.battle_bay_tournament_state.page) or 0
    if pg >= H.CALENDAR_PAGE then
      S.cal_md = math.max(1, math.min(S.cal_mds, math.floor((pg - H.CALENDAR_PAGE) / H.CAL_HALVES) + 1))
    end
    VictoryRoadDeluxe.battle_bay_tournament_state.view = nil
    VictoryRoadDeluxe.battle_bay_tournament_hub_calendar_show(true)
  end
  if VictoryRoadDeluxe.battle_bay_tournament_state.open then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
  end
  S.cal_wait, S.cal_act = nil, nil
end

-- Hub loop, in a coroutine (VictoryRoadDeluxe.battle_bay_tournament_state.co or the entry's decide coroutine).
function VictoryRoadDeluxe.battle_bay_tournament_league_hub()
  VictoryRoadDeluxe.battle_bay_tournament_state.hub = true
  local H = VictoryRoadDeluxe.battle_bay_tournament.HUB
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav = VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav or 0
  VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus = nil
  while true do
    local info = VictoryRoadDeluxe.battle_bay_tournament_info()
    if not info.active or info.fmt ~= 2 then
      break
    end
    VictoryRoadDeluxe.battle_bay_tournament_hub_nav_param()
    if VictoryRoadDeluxe.battle_bay_tournament_state.open then
      VictoryRoadDeluxe.battle_bay_tournament_draw(H.PAGE)
    else
      VictoryRoadDeluxe.battle_bay_tournament_open(H.PAGE)
    end
    if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
      break
    end
    VictoryRoadDeluxe.battle_bay_tournament_hub_guide(true)
    local what = VictoryRoadDeluxe.battle_bay_tournament_hub_wait()
    VictoryRoadDeluxe.battle_bay_tournament_hub_guide(false)
    VictoryRoadDeluxe.battle_bay_tournament_log("hub:", what, "side menu row", VictoryRoadDeluxe.battle_bay_tournament_state.hub_nav)
    local v = VictoryRoadDeluxe.battle_bay_tournament_state.view or {}
    if what == "dashboard" then
      -- Handles the Home action.
      VictoryRoadDeluxe.battle_bay_tournament_hub_focus(1)
    elseif what == "scorers" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_hub_section(H.SCORERS_PAGE)
      if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        break
      end
    elseif what == "results" then
      -- The last matchday played, or the next one when none.
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_hub_section(VictoryRoadDeluxe.battle_bay_tournament_hub_results_page(v) or v.calendar_page or H.CALENDAR_PAGE)
      if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        break
      end
    elseif what == "play" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_state.hub = nil
      if VictoryRoadDeluxe.battle_bay_tournament_play_next() or not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        return
      end
      VictoryRoadDeluxe.battle_bay_tournament_state.hub = true
    elseif what == "watch" then
      local match = VictoryRoadDeluxe.battle_bay_tournament_watch_pick()
      if match ~= nil then
        VictoryRoadDeluxe.battle_bay_tournament_state.hub = nil
        VictoryRoadDeluxe.battle_bay_tournament_play_next(match)
        if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
          return
        end
        VictoryRoadDeluxe.battle_bay_tournament_state.hub = true
      end
    elseif what == "sim" then
      if VictoryRoadDeluxe.battle_bay_tournament_sim_next() then
        return
      end
    elseif what == "calendar" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_hub_calendar(v)
      if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        break
      end
    elseif what == "competition" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_tournament_hub_section(v.home_page or 10)
      if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        break
      end
    elseif what == "roster" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      if not VictoryRoadDeluxe.battle_bay_tournament_hub_team_editor() then
        VictoryRoadDeluxe.battle_bay_tournament_hub_section(H.SQUAD_PAGE)
      end
      if not VictoryRoadDeluxe.battle_bay_tournament_state.open then
        break
      end
    elseif what == "new" then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      local a = VictoryRoadDeluxe.battle_bay_tournament_choose({ VictoryRoadDeluxe.battle_bay_tournament_id("new_yes"), VictoryRoadDeluxe.battle_bay_tournament_id("new_no") }, 1)
      if a == 0 then
        if VictoryRoadDeluxe.battle_bay_tournament_state.open then
          VictoryRoadDeluxe.battle_bay_tournament_close()
        end
        VictoryRoadDeluxe.battle_bay_tournament_state.hub = nil
        VictoryRoadDeluxe.battle_bay_tournament_log("hub: a new league asked; the running one stays until it starts")
        return VictoryRoadDeluxe.battle_bay_tournament_new_run(2)
      end
    else
      if VictoryRoadDeluxe.battle_bay_tournament_state.open then
        funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
        VictoryRoadDeluxe.battle_bay_tournament_close()
      end
      break
    end
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.hub, VictoryRoadDeluxe.battle_bay_tournament_state.hub_wait, VictoryRoadDeluxe.battle_bay_tournament_state.hub_act, VictoryRoadDeluxe.battle_bay_tournament_state.hub_focus = nil, nil, nil, nil
end
