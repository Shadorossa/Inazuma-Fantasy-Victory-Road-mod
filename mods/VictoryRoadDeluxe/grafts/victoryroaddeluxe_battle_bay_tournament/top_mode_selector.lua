-- Top menu part
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}


-- The Steps between two looks at the team grid, and the Steps the pressed row gets to open it.
local GRID_LOOK = 10
local GRID_OPENS = 60

-- After a team grid the pressed Campaign row opened (the decide starts the watch, S.grid_watch) closes
function VictoryRoadDeluxe.battle_bay_tournament_mode_after_grid()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if S.grid_watch == nil then
    return
  end
  S.grid_watch = S.grid_watch + 1
  if S.grid_watch % GRID_LOOK ~= 0 then
    return
  end
  local exists = funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, @crc:enjoy_team_select_menu@) == true
  if exists then
    if not S.grid_seen then
      S.grid_seen = true
      S.grid_own = S.newrun == true
      S.grid_active = VictoryRoadDeluxe.battle_bay_tournament_info().active == true
    end
    return
  end
  if not S.grid_seen then
    -- the row's own question was answered with Back: the list has the keys again and no grid comes
    if S.grid_watch >= GRID_OPENS and VictoryRoadDeluxe.battle_bay_tournament_host.ready() then
      S.grid_watch = nil
    end
    return
  end
  S.grid_seen, S.grid_watch = false, nil
  if S.grid_own then
    return
  end
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  if info.active and not S.grid_active then
    S.after_grid, S.frames_after = "bracket", 0
    VictoryRoadDeluxe.battle_bay_tournament_log("grid closed: a tournament started in it, its bracket")
  elseif info.armed then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.DISARM)
    VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, "")
  end
end

-- Action waiting for the menu focus after a grid.
function VictoryRoadDeluxe.battle_bay_tournament_mode_after_step()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if S.after_grid == nil or S.co ~= nil or S.open or S.entry then
    return
  end
  S.frames_after = (S.frames_after or 0) + 1
  if S.frames_after > 600 then
    VictoryRoadDeluxe.battle_bay_tournament_log("mode: gave up waiting for the menu:", S.after_grid)
    S.after_grid = nil
    return
  end
  if S.frames_after < 6 or not VictoryRoadDeluxe.battle_bay_tournament_host.ready() or funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) == true
    or funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) == true then
    return
  end
  local what = S.after_grid
  S.after_grid = nil
  if what == "bracket" then
    if VictoryRoadDeluxe.battle_bay_tournament_info().fmt == 2 then
      S.co = coroutine.create(VictoryRoadDeluxe.battle_bay_tournament_league_hub)
    else
      VictoryRoadDeluxe.battle_bay_tournament_open(VictoryRoadDeluxe.battle_bay_tournament_entry_page())
    end
  end
end

-- Step hook of this menu
function VictoryRoadDeluxe.battle_bay_tournament_mode_top_step()
  if VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" then
    return
  end
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  VictoryRoadDeluxe.battle_bay_tournament_card_step()
  VictoryRoadDeluxe.battle_bay_tournament_mode_after_grid()
  VictoryRoadDeluxe.battle_bay_tournament_mode_after_step()
end

-- Diagnostics, once per opening TournamentSetupFrames Steps after OnInit
VictoryRoadDeluxe.battle_bay_tournament_setup_frames = 180
function VictoryRoadDeluxe.battle_bay_tournament_setup_check()
  if VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" then
    return
  end
  local parts, short = {}, 0
  for k, n in pairs(VictoryRoadDeluxe.battle_bay_tournament.N) do
    local got = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, VictoryRoadDeluxe.battle_bay_tournament.L[k])
    got = type(got) == "number" and got or -1
    if got < n then
      short = short + 1
    end
    parts[#parts + 1] = string.format("%s %d/%d", k, got, n)
  end
  table.sort(parts)
  local bg = VRFW.host.layers.open(@crc:mainmenu90_00_background@, 0)
  local covered = funcLuaCommand(VRFW.commands.FADE_DONE) == true
  VictoryRoadDeluxe.battle_bay_tournament_log(string.format("top menu setup: %s; background open %s, covered %s (%s)", table.concat(parts, ", "),
    tostring(bg), tostring(covered), (short > 0 or covered) and "STUCK? pools short or screen covered" or "ok"))
end
