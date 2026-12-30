-- Campaign team grid while a tournament is armed
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament.ARM = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_ARM@
VictoryRoadDeluxe.battle_bay_tournament.START = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_START@
VictoryRoadDeluxe.battle_bay_tournament.GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@
VictoryRoadDeluxe.battle_bay_tournament.START_BTN = @crc:cmn03_05_cmn_button_b_graphic_text@
VictoryRoadDeluxe.battle_bay_tournament.GRID_MENU = @crc:enjoy_team_select_menu@
VictoryRoadDeluxe.battle_bay_tournament_grid = { co = nil, frames = 0, fmt = 0, size = 16, filter = 0, double = 0, national = 0,
  -- the Tournament script's state feed (battle_bay_tournament.lua STATE_FEED): news of armed / configured / pending / failed
  STATE_FEED = "VictoryRoadDeluxe.battle_bay_tournament_state" }
-- The group-stage menu never belongs over this grid
VictoryRoadDeluxe.battle_bay_tournament.GROUPS_MENU = @crc:victoryroaddeluxe_battle_bay_groups_menu@
-- Option rows per mode, top to bottom, and the start button's text key.
VictoryRoadDeluxe.battle_bay_tournament_grid_rows = {
  tournament = { rows = { "groups", "size", "filter" }, start = "opt_start" },
  league = { rows = { "size", "filter", "national", "double" }, start = "opt_start_league" },
}

-- Option row count of the current mode.
function VictoryRoadDeluxe.battle_bay_tournament_grid_row_count()
  return #VictoryRoadDeluxe.battle_bay_tournament_grid_rows[VictoryRoadDeluxe.battle_bay_tournament_grid_mode()].rows
end

VictoryRoadDeluxe.battle_bay_tournament.SUB_LR_TEXT = @crc:CMND_UPDATE_SUB_WINDOW_DATA@
-- Team counts offered per format, from INFO .sizes (no byes).
VictoryRoadDeluxe.battle_bay_tournament_grid.sizes = { knockout = {}, groups = {}, league = {} }
VictoryRoadDeluxe.battle_bay_tournament_grid.FORMATS = { [0] = "knockout", [1] = "groups", [2] = "league" }

-- Returns the options mode.
function VictoryRoadDeluxe.battle_bay_tournament_grid_mode()
  return VictoryRoadDeluxe.battle_bay_tournament_grid.fmt == 2 and "league" or "tournament"
end

-- What option the 0-based row shows in the current mode.
function VictoryRoadDeluxe.battle_bay_tournament_grid_row(row)
  return VictoryRoadDeluxe.battle_bay_tournament_grid_rows[VictoryRoadDeluxe.battle_bay_tournament_grid_mode()].rows[row + 1]
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_sizes()
  local key = VictoryRoadDeluxe.battle_bay_tournament_grid.FORMATS[VictoryRoadDeluxe.battle_bay_tournament_grid.fmt] or "knockout"
  -- A league without national teams offers the counts the rest of the pool fills.
  if key == "league" and VictoryRoadDeluxe.battle_bay_tournament_grid.national == 1 and type(VictoryRoadDeluxe.battle_bay_tournament_grid.sizes.league_no_national) == "table" then
    key = "league_no_national"
  end
  local l = VictoryRoadDeluxe.battle_bay_tournament_grid.sizes[key]
  if type(l) ~= "table" then
    return {}
  end
  return l
end

-- Snaps the size to the format's list
function VictoryRoadDeluxe.battle_bay_tournament_grid_snap_size()
  local l = VictoryRoadDeluxe.battle_bay_tournament_grid_sizes()
  if #l == 0 then
    return
  end
  local best = nil
  for _, v in ipairs(l) do
    if v == VictoryRoadDeluxe.battle_bay_tournament_grid.size then
      return
    end
    if v <= VictoryRoadDeluxe.battle_bay_tournament_grid.size then
      best = v
    end
  end
  VictoryRoadDeluxe.battle_bay_tournament_grid.size = best or l[1]
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_option_id(row)
  local what = VictoryRoadDeluxe.battle_bay_tournament_grid_row(row)
  if what == "groups" then
    return VictoryRoadDeluxe.battle_bay_tournament_id("opt_groups_" .. tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.fmt))
  elseif what == "filter" then
    return VictoryRoadDeluxe.battle_bay_tournament_id("opt_teams_" .. tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.filter))
  elseif what == "double" then
    return VictoryRoadDeluxe.battle_bay_tournament_id("opt_double_" .. tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.double))
  elseif what == "national" then
    return VictoryRoadDeluxe.battle_bay_tournament_id("opt_national_" .. tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.national))
  end
  return VictoryRoadDeluxe.battle_bay_tournament_id("opt_size_" .. tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.size))
end

-- 0-based row showing `what` in the current mode, nil when none.
function VictoryRoadDeluxe.battle_bay_tournament_grid_row_of(what)
  for i, w in ipairs(VictoryRoadDeluxe.battle_bay_tournament_grid_rows[VictoryRoadDeluxe.battle_bay_tournament_grid_mode()].rows) do
    if w == what then
      return i - 1
    end
  end
  return nil
end

-- Snaps the size after a format or pool change and refreshes the size row when it changed.
function VictoryRoadDeluxe.battle_bay_tournament_grid_resnap_size_row()
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  local before = G.size
  VictoryRoadDeluxe.battle_bay_tournament_grid_snap_size()
  local srow = VictoryRoadDeluxe.battle_bay_tournament_grid_row_of("size")
  if G.size ~= before and srow ~= nil then
    funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.SUB_LR_TEXT, srow, VictoryRoadDeluxe.battle_bay_tournament_grid_option_id(srow), "", true)
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_option_move(row, dir)
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  local what = VictoryRoadDeluxe.battle_bay_tournament_grid_row(row)
  if what == "groups" then
    G.fmt = 1 - G.fmt
    -- The other format may not offer the count shown (a group stage needs 8 or more).
    VictoryRoadDeluxe.battle_bay_tournament_grid_resnap_size_row()
  elseif what == "size" then
    local l = VictoryRoadDeluxe.battle_bay_tournament_grid_sizes()
    local n, k = #l, 1
    if n == 0 then
      return
    end
    for i, v in ipairs(l) do
      if v == G.size then
        k = i
      end
    end
    k = k + ((dir == 1) and 1 or -1)
    if k > n then
      k = 1
    elseif k < 1 then
      k = n
    end
    G.size = l[k]
  elseif what == "filter" then
    G.filter = (G.filter + ((dir == 1) and 1 or 2)) % 3
  elseif what == "double" then
    G.double = 1 - G.double
  elseif what == "national" then
    G.national = 1 - G.national
    -- The pool without national teams may not fill the count shown.
    VictoryRoadDeluxe.battle_bay_tournament_grid_resnap_size_row()
  else
    return
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0004@)
  funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.SUB_LR_TEXT, row, VictoryRoadDeluxe.battle_bay_tournament_grid_option_id(row), "", true)
end

-- Sub window list-item refresh callback (called by name)
function VictoryRoadDeluxe.battle_bay_tournament_grid_option_item(a1, a2)
  VictoryRoadDeluxe.battle_bay_draft_panel_call("VictoryRoadDeluxe.battle_bay_draft_panel_dress", VictoryRoadDeluxe.battle_bay_tournament_grid_row_count())
end

-- Sub window end callback (called by name)
function VictoryRoadDeluxe.battle_bay_tournament_grid_option_done(r)
  VictoryRoadDeluxe.battle_bay_tournament_grid.opt_result = r
  if r ~= -1 then
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW)
  end
end

-- Shows or hides the grid menu's own cursor arrow (the popup is another menu).
function VictoryRoadDeluxe.battle_bay_tournament_grid_cursor(on)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn05_01_cursor@, 0, on)
end

-- Options panel in a coroutine
function VictoryRoadDeluxe.battle_bay_tournament_grid_options()
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  G.keep = false
  G.new_picks = true
  while true do
    local r = VictoryRoadDeluxe.battle_bay_tournament_grid_options_once()
    if r ~= "pick" then
      G.keep = false
      return r
    end
    G.keep = true
    local order = VictoryRoadDeluxe.battle_bay_tournament_grid_pick(G.size)
    if order ~= nil then
      G.keep = false
      return VictoryRoadDeluxe.battle_bay_tournament_grid_arm(G.size, order == "chosen" and 1 or 0)
    end
  end
end

-- Arms the tournament with the confirmed options
function VictoryRoadDeluxe.battle_bay_tournament_grid_arm(size, ordered)
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  local ok, why = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.ARM, G.fmt, size, 1, G.filter, G.double, G.national, ordered or 0)
  if ok == true then
    VictoryRoadDeluxe.battle_bay_tournament_log("options: start", G.fmt, size, G.filter, G.double, G.national, ordered or 0)
    VictoryRoadDeluxe.battle_bay_tournament_info()
    return true
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("options not armed", tostring(ok), tostring(why))
  return false
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_options_once()
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  if G.keep then
    info = { sizes = G.sizes }
  end
  if not G.keep then
    G.fmt = info.fmt or (info.defaults or {}).fmt or 0
    G.size = info.size or (info.defaults or {}).size or 16
    G.filter = info.filter or (info.defaults or {}).filter or 0
    G.double = info.double or (info.defaults or {}).double or 0
    G.national = info.no_national or (info.defaults or {}).no_national or 0
    if type(info.sizes) == "table" then
      G.sizes = info.sizes
    end
  end
  G.want_pick = false
  VictoryRoadDeluxe.battle_bay_tournament_grid_snap_size()
  -- The panel's row count
  local nrows = VictoryRoadDeluxe.battle_bay_tournament_grid_row_count()
  local ids = {}
  for row = 0, nrows - 1 do
    ids[row + 1] = VictoryRoadDeluxe.battle_bay_tournament_grid_option_id(row)
  end
  local r = VictoryRoadDeluxe.battle_bay_draft_panel_run({
    state = G,
    rows = nrows,
    ids = ids,
    move_cb = "VictoryRoadDeluxe.battle_bay_tournament_grid_option_move",
    item_cb = "VictoryRoadDeluxe.battle_bay_tournament_grid_option_item",
    done_cb = "VictoryRoadDeluxe.battle_bay_tournament_grid_option_done",
    refresh = function(row)
      funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.SUB_LR_TEXT, row, VictoryRoadDeluxe.battle_bay_tournament_grid_option_id(row), "", true)
    end,
    start_text = function()
      return VictoryRoadDeluxe.battle_bay_tournament_text(VictoryRoadDeluxe.battle_bay_tournament_grid_rows[VictoryRoadDeluxe.battle_bay_tournament_grid_mode()].start)
    end,
    accept = function(row)
      if VictoryRoadDeluxe.battle_bay_tournament_grid_row(row) == "filter" and G.filter == 2 then
        -- Accept on the filter row with "picked by hand" opens the team picker, like the confirmation.
        G.want_pick = true
        funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
        funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW)
      else
        VictoryRoadDeluxe.battle_bay_tournament_grid_option_move(row, 1)
      end
    end,
    waiting = function(waited)
      VictoryRoadDeluxe.battle_bay_tournament_log("options: window still open after", waited, "frames; group tables menu open",
        funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.GROUPS_MENU) == true)
      pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_close_groups, "options window waiting")
    end,
  })
  if G.want_pick then
    G.want_pick = false
    return "pick"
  end
  if r == nil or r == -1 then
    VictoryRoadDeluxe.battle_bay_tournament_log("options: back to the grid")
    return false
  end
  -- The player picked by hand.
  if G.filter == 2 then
    return "pick"
  end
  return VictoryRoadDeluxe.battle_bay_tournament_grid_arm(G.size, 0)
end


-- Hand-picked teams on the campaign grid
VictoryRoadDeluxe.battle_bay_tournament.PICK = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_PICK@
VictoryRoadDeluxe.battle_bay_tournament_picker = {
  MARK = @crc:victoryroaddeluxe_battle_bay_pick_mark@, SPR = @crc:victoryroaddeluxe_battle_bay_mode_art_check@, ATLAS = "#/menu/220_img/victoryroaddeluxe_battle_bay_mode_art/victoryroaddeluxe_battle_bay_mode_art.g4tx",
  NUMBER = @crc:victoryroaddeluxe_battle_bay_pick_number@,
  N = 40,                    -- instances of the mark and number layers
  DX = 30, DY = -30, SIZE = 40, Q = 36, NODE_QUAD = @crc:icon_new01@,
  NUMBER_DX = -34, NUMBER_SCALE = 0.8, NUMBER_PRIORITY = 698,   -- the pick number: left of the check mark
  KEY = @crc:CMD_VICTORYROADDELUXE_BATTLE_BAY_MODE_SWITCH@,
}

-- The marks and pick numbers open and close with the grid (their layer group, default flags) and stay hidden until a
-- picked tile shows them: opened by hand outside the group, an open one held the closing grid for ever
-- (docs/framework/paint.md §5).
VRFW.paint.hidden({ VictoryRoadDeluxe.battle_bay_tournament_picker.MARK, VictoryRoadDeluxe.battle_bay_tournament_picker.NUMBER })

-- Pick order from the scripts' list (the player's team = 1).
function VictoryRoadDeluxe.battle_bay_tournament_grid_pick_order(pk, teams)
  pk.order = {}
  local player = VictoryRoadDeluxe.battle_bay_tournament_grid.player or 0
  if player ~= 0 then
    pk.order[player] = 1
  end
  for i, t in ipairs(type(teams) == "table" and teams or {}) do
    pk.order[t] = i + 1
  end
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_pick_number(i, on, number, x, y)
  local P, M = VictoryRoadDeluxe.battle_bay_tournament_picker, VictoryRoadDeluxe.battle_bay_tournament_mode_selector
  VRFW.paint.show(P.NUMBER, i, on)
  if not on then
    return
  end
  local s = P.NUMBER_SCALE
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, P.NUMBER, x + P.NUMBER_DX + M.TEXT_CX * s, -y, 0, i)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, P.NUMBER, s, s, 1, i)
  funcLuaMenuCommand(@crc:CMND_SET_DRAW_PRIORITY@, P.NUMBER, i, P.NUMBER_PRIORITY, true)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, P.NUMBER, M.BTN, "", i)
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, P.NUMBER, M.TEXT, tostring(number), i)
  funcLuaMenuCommand(@crc:CMND_UPDATE_TEXT_PLATE@, P.NUMBER, i, M.TEXT)
  funcLuaMenuCommand(@crc:CMND_SET_MESH_VISIBLE@, P.NUMBER, M.PLATE_BASE, false, i)
end

-- Marks and pick numbers on the grid tiles (written only when a tile's state changes).
function VictoryRoadDeluxe.battle_bay_tournament_grid_pick_marks(show)
  local P, pk = VictoryRoadDeluxe.battle_bay_tournament_picker, VictoryRoadDeluxe.battle_bay_tournament_grid.pick
  P.state = P.state or {}
  if P.atlas == nil then
    P.atlas = VictoryRoadDeluxe.battle_bay_tournament_crc(P.ATLAS)
  end
  local tiles = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, VictoryRoadDeluxe.battle_bay_tournament.GRID) or 0
  for i = 0, P.N - 1 do
    local on, x, y, number = false, 0, 0, 0
    if show and pk and i < tiles and VRFW.host.layers.open(VictoryRoadDeluxe.battle_bay_tournament.GRID, i) == true then
      local team = VictoryRoadDeluxe.battle_bay_roster_team_of(i)
      number = team ~= 0 and pk.order[team] or nil
      if number then
        local gx, gy = funcLuaMenuCommand(@crc:CMND_GET_LAYER_GLOBAL_POS@ --[[GPOS]], VictoryRoadDeluxe.battle_bay_tournament.GRID, i)
        if type(gx) == "number" and type(gy) == "number" then
          on, x, y = true, gx + P.DX, -gy + P.DY
        end
      end
    end
    local st = on and string.format("%.0f %.0f %d", x, y, number) or "off"
    if P.state[i] ~= st then
      P.state[i] = st
      VRFW.paint.show(P.MARK, i, on)
      if on then
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, P.MARK, P.SIZE / P.Q, P.SIZE / P.Q, 1, i)
        funcLuaMenuCommand(VRFW.commands.SET_SPRITE, P.MARK, P.atlas, P.SPR, P.NODE_QUAD, 0, i)
        funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, P.MARK, x, -y, 0, i)
        VRFW.screen_kit.tint(P.MARK, i, 1, 1, 1)
      end
      pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_pick_number, i, on, number, x, y)
    end
  end
end

-- A tile decided while picking
function VictoryRoadDeluxe.battle_bay_tournament_grid_pick_tile(tile)
  local pk = VictoryRoadDeluxe.battle_bay_tournament_grid.pick
  local team = VictoryRoadDeluxe.battle_bay_roster_team_of(tile)
  -- The Draft tile is never a picked team (its id is asked from the Draft graft, not read before it is known).
  if team == 0 or (type(VictoryRoadDeluxe.battle_bay_draft_team) == "function" and team == VictoryRoadDeluxe.battle_bay_draft_team()) then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return
  end
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.PICK, 1, VictoryRoadDeluxe.battle_bay_tournament_grid.fmt, team, VictoryRoadDeluxe.battle_bay_tournament_grid.player or 0)
  if type(r) ~= "table" then
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return
  end
  if r.ok then
    VictoryRoadDeluxe.battle_bay_tournament_grid_pick_order(pk, r.teams)
    pk.n = r.n or pk.n
    pk.notice = nil
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0004@)
    if r.on and pk.n >= pk.max then
      pk.done = "full"
    end
  else
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    pk.notice = r.why == "club" and "pick_club" or nil
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("picker: tile", tile, "team", VRFW.ids.hex_text(team), r.ok and (r.on and "in" or "out")
    or ("refused " .. tostring(r.why)), "count", pk.n)
end

-- The Steps the marks follow the tiles closely after a pick or a page turn, and the Steps between two looks when idle.
local P_SETTLE, MARKS_EVERY = 45, 15

-- Picker for `need` teams (the player's included), in the options coroutine
function VictoryRoadDeluxe.battle_bay_tournament_grid_pick(need)
  local G = VictoryRoadDeluxe.battle_bay_tournament_grid
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.PICK, G.new_picks and 5 or 0, G.fmt, need, G.player or 0)
  if type(r) ~= "table" then
    VictoryRoadDeluxe.battle_bay_tournament_log("picker: the scripts did not answer")
    return nil
  end
  G.new_picks = false
  local pk = { order = {}, n = r.n or 1, max = r.max or need, done = nil, prev = true, frames = 0, moving = P_SETTLE }
  VictoryRoadDeluxe.battle_bay_tournament_grid_pick_order(pk, r.teams)
  G.pick = pk
  VictoryRoadDeluxe.battle_bay_tournament_grid_cursor(true)
  VictoryRoadDeluxe.battle_bay_tournament_log("picker open: format", G.fmt, "count", pk.n, "of", pk.max)
  local answer = nil
  while answer == nil do
    while pk.done == nil do
      local key = VRFW.input_news.down(VictoryRoadDeluxe.battle_bay_tournament_picker.KEY)
      if key and not pk.prev then
        if pk.n >= pk.max then
          pk.done = "full"
        else
          funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
        end
      end
      pk.prev = key
      -- the tiles move only after a key (a pick, a page turn): the marks follow them then, else now and then
      pk.frames, pk.moving = pk.frames + 1, pk.moving - 1
      if pk.moving > 0 or pk.frames % MARKS_EVERY == 0 then
        pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_pick_marks, true)
      end
      coroutine.yield()
    end
    if pk.done ~= "full" then
      break
    end
    pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_pick_marks, true)
    VictoryRoadDeluxe.battle_bay_tournament_log("picker: count reached", pk.n, "of", pk.max)
    pk.asking = true
    VictoryRoadDeluxe.battle_bay_tournament_grid_cursor(false)
    local c = VictoryRoadDeluxe.battle_bay_tournament_choose({ VictoryRoadDeluxe.battle_bay_tournament_id("pick_order_chosen"), VictoryRoadDeluxe.battle_bay_tournament_id("pick_order_random") }, 0)
    pk.asking = false
    VictoryRoadDeluxe.battle_bay_tournament_grid_cursor(true)
    if c == 0 then
      answer = "chosen"
    elseif c == 1 then
      answer = "random"
    else
      pk.done, pk.prev = nil, true
    end
    VictoryRoadDeluxe.battle_bay_tournament_log("picker: order", answer or "back to the picks")
  end
  local c = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.PICK, answer and 2 or 3, G.fmt, 0, G.player or 0)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, answer and @crc:sy0000@ or @crc:sy0006@)
  G.pick = nil
  pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_pick_marks, false)
  VictoryRoadDeluxe.battle_bay_tournament_log("picker closed:", answer or "cancel", "count", type(c) == "table" and c.n or "?")
  return answer
end

-- Sends the difficulty and the grid's settings (graft victoryroaddeluxe_battle_bay_draft, run_settings.lua) to the
-- tournament, then closes the grid.
function VictoryRoadDeluxe.battle_bay_tournament_grid_start()
  local idx = 0
  local okd, d = pcall(GetSelectDifficultyIdx)
  if okd and type(d) == "number" then
    idx = d
  end
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.START, idx + 1,
    VictoryRoadDeluxe.battle_bay_run_settings.text)
  VictoryRoadDeluxe.battle_bay_tournament_log("start: difficulty", idx + 1, type(r) == "table" and tostring(r.ok) or "busy")
  if type(r) == "table" and r.ok == false and not r.waiting then
    VictoryRoadDeluxe.battle_bay_tournament_grid_fail("start refused: " .. tostring(r.why))
    return
  end
  local info
  for _ = 1, 120 do
    info = VictoryRoadDeluxe.battle_bay_tournament_info()
    if info.active or info.campaign then
      break
    end
    coroutine.yield()
  end
  if info.active then
    VictoryRoadDeluxe.battle_bay_tournament_log("start: the tournament runs, the grid closes (the bracket on the top menu)")
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.GRID_MENU)
    return
  end
  -- The game's own Campaign start ran instead of the draw (the Decide hook failed): never played as a plain Campaign
  -- under the tournament's name; the grid stays and the Campaign's block comes back at the stadium menu's sync.
  if info.campaign then
    VictoryRoadDeluxe.battle_bay_tournament_grid_fail("the game started its own Campaign: the Decide hook did not draw the run (log of battle_bay_tournament.lua)")
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_grid_fail("no tournament after the start (log of battle_bay_tournament.lua)")
end

function VictoryRoadDeluxe.battle_bay_tournament_grid_close_groups(why)
  if not VRFW.child_menu.close(VictoryRoadDeluxe.battle_bay_tournament.GROUPS_MENU, "over the team grid") then
    VictoryRoadDeluxe.battle_bay_tournament_grid.groups_left = nil
    return false
  end
  if not VictoryRoadDeluxe.battle_bay_tournament_grid.groups_left then
    VictoryRoadDeluxe.battle_bay_tournament_grid.groups_left = true
    VictoryRoadDeluxe.battle_bay_tournament_log("grid: the group tables were still open over the team grid (" .. tostring(why) .. "): closed")
  end
  return true
end

-- Handles a failed start.
function VictoryRoadDeluxe.battle_bay_tournament_grid_fail(why)
  VictoryRoadDeluxe.battle_bay_tournament_log("start failed:", tostring(why))
  pcall(VictoryRoadDeluxe.battle_bay_tournament_window, VictoryRoadDeluxe.battle_bay_tournament_id("start_failed"))
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_grid", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    local info = VictoryRoadDeluxe.battle_bay_tournament_last_info or {}
    -- The team picker owns the tiles.
    if VictoryRoadDeluxe.battle_bay_tournament_grid.pick then
      if VictoryRoadDeluxe.battle_bay_tournament_grid.pick.asking then
        return 1
      end
      VictoryRoadDeluxe.battle_bay_tournament_grid.pick.moving = P_SETTLE
      if a1 == VictoryRoadDeluxe.battle_bay_tournament.GRID then
        pcall(VictoryRoadDeluxe.battle_bay_tournament_grid_pick_tile, a2)
      else
        funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
      end
      return 1
    end
    -- Log the accept path (layer, index, tournament state, menus over the grid).
    if a1 == VictoryRoadDeluxe.battle_bay_tournament.GRID or a1 == VictoryRoadDeluxe.battle_bay_tournament.START_BTN then
      pcall(function()
        local groups = VictoryRoadDeluxe.battle_bay_tournament_grid_close_groups("team accept")
        VictoryRoadDeluxe.battle_bay_tournament_log("grid accept: layer " .. tostring(a1) .. " index " .. tostring(a2) .. ", armed " .. tostring(info.armed) ..
          ", configured " .. tostring(info.configured) .. ", pending " .. tostring(info.pending) .. ", running coroutine " ..
          tostring(VictoryRoadDeluxe.battle_bay_tournament_grid.co ~= nil) .. ", group tables were open " .. tostring(groups) .. ", sub window open " ..
          tostring(funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) == true))
      end)
    end
    if VictoryRoadDeluxe.battle_bay_tournament_grid.co == nil and info.armed then
      if a1 == VictoryRoadDeluxe.battle_bay_tournament.GRID and not info.configured then
        -- The player's team (always in the hand-picked list).
        local okp, team = pcall(VictoryRoadDeluxe.battle_bay_roster_team_of, a2)
        VictoryRoadDeluxe.battle_bay_tournament_grid.player = okp and team or 0
        local args = table.pack(a1, a2, ...)
        VictoryRoadDeluxe.battle_bay_tournament_grid.co = coroutine.create(function()
          if VictoryRoadDeluxe.battle_bay_tournament_grid_options() then
            decide(table.unpack(args, 1, args.n))
          end
        end)
        return 1
      end
      if a1 == VictoryRoadDeluxe.battle_bay_tournament.START_BTN and info.configured then
        VictoryRoadDeluxe.battle_bay_tournament_grid.start_sent = true
        VictoryRoadDeluxe.battle_bay_tournament_grid.co = coroutine.create(function()
          VictoryRoadDeluxe.battle_bay_tournament_grid_start()
        end)
        return 1
      end
    end
    return decide(a1, a2, ...)
  end })

  -- A page turn moves the tiles under the picker's marks.
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_grid", "OnFunction", { before = function()
    if VictoryRoadDeluxe.battle_bay_tournament_grid.pick then
      VictoryRoadDeluxe.battle_bay_tournament_grid.pick.moving = P_SETTLE
    end
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_tournament_grid", "OnBack", { around = function(back, a1, ...)
    if VictoryRoadDeluxe.battle_bay_tournament_grid.pick then
      if not VictoryRoadDeluxe.battle_bay_tournament_grid.pick.asking then
        VictoryRoadDeluxe.battle_bay_tournament_grid.pick.done = "cancel"
      end
      return 1
    end
    return back(a1, ...)
  end })

  -- frame-calls: asks the tournament INFO only when the script's state feed changed (VRFW.feed:<STATE_FEED>; without the
  -- feed every 10 or 30 frames while the grid is open); the start and the failure run once
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_grid", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local G = VictoryRoadDeluxe.battle_bay_tournament_grid
    if G.co ~= nil then
      local ok, err = coroutine.resume(G.co)
      if not ok then
        VictoryRoadDeluxe.battle_bay_tournament_log("grid error", tostring(err))
      end
      if not ok or coroutine.status(G.co) == "dead" then
        G.co = nil
      end
    else
      -- Refresh the tournament state for the decides (scripts may be busy then)
      G.frames = G.frames + 1
      if G.listening == nil then
        G.listening = VRFW.menu_event.listen(G.STATE_FEED, "VictoryRoadDeluxe.battle_bay_tournament_grid", function()
          G.stale = true
        end)
      end
      local info = VictoryRoadDeluxe.battle_bay_tournament_last_info or {}
      local every = (info.armed and info.configured) and 10 or 30
      local due = G.stale or (not G.listening and G.frames % every == 1)
      if VictoryRoadDeluxe.battle_bay_tournament_last_info == nil or due then
        local t = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.INFO)
        if type(t) == "table" then
          G.stale = false
          VictoryRoadDeluxe.battle_bay_tournament_last_info = t
          info = t
        end
      end
      if not info.pending then
        G.start_sent = false
      end
      if info.pending and not G.start_sent then
        G.start_sent = true
        VictoryRoadDeluxe.battle_bay_tournament_log("start: the run is drawn (the start pressed), the difficulty goes to the tournament")
        G.co = coroutine.create(function()
          VictoryRoadDeluxe.battle_bay_tournament_grid_start()
        end)
      elseif type(info.failed) == "string" and info.failed ~= "" then
        local why = info.failed
        info.failed = nil
        G.co = coroutine.create(function()
          VictoryRoadDeluxe.battle_bay_tournament_grid_fail(why)
        end)
      end
    end
    return table.unpack(r, 1, r.n)
  end })
end
