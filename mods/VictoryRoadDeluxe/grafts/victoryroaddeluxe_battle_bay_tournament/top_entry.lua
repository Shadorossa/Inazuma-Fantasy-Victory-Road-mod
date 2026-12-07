-- Top menu part
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}


-- Tournament entry, in the decide coroutine
function VictoryRoadDeluxe.battle_bay_tournament_entry_tournament(flow, ...)
  VictoryRoadDeluxe.battle_bay_tournament_state.entry = true
  local ok, r = pcall(flow or VictoryRoadDeluxe.battle_bay_tournament_entry_flow, ...)
  VictoryRoadDeluxe.battle_bay_tournament_state.entry = false
  if not ok then
    error(r, 0)
  end
  return r
end

-- The menu parameters a Modes hub card sets when it presses the Campaign row (game_modes.toml, direct row mark), and
-- what each one asks for: the Campaign itself, or a mode with its own saved run (`mode`: the format that selects it,
-- 0 = the Tournament, 2 = the League) and the format of a new run (-1 = the options' default, 2 = League).
VictoryRoadDeluxe.battle_bay_tournament.CARD_MARKS = {
  { param = @crc:victoryroaddeluxe_battle_bay_card_campaign@, campaign = true },
  { param = @crc:victoryroaddeluxe_battle_bay_card_tournament@, mode = 0, format = -1 },
  { param = @crc:victoryroaddeluxe_battle_bay_card_league@, mode = 2, format = 2 },
}
VictoryRoadDeluxe.battle_bay_tournament.SELECT = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_SELECT@

-- The Modes hub card that pressed the row (its mark taken: {format, campaign}), or nil when no card pressed it.
function VictoryRoadDeluxe.battle_bay_tournament_card_format()
  local found = nil
  for _, card in ipairs(VictoryRoadDeluxe.battle_bay_tournament.CARD_MARKS) do
    if VRFW.param.take(card.param) ~= nil and found == nil then
      found = card
    end
  end
  if found ~= nil then
    VictoryRoadDeluxe.battle_bay_tournament_log("campaign row pressed by a Modes hub card:", found.campaign and "campaign" or "format",
      tostring(found.format))
  end
  return found
end

-- The option of the hub cards' question (Modes/game_modes.toml: Continue, New game, 0-based).
VictoryRoadDeluxe.battle_bay_tournament.CARD_CONTINUE = 0
VictoryRoadDeluxe.battle_bay_tournament.CARD_NEW_GAME = 1
-- The most Steps the running run's screen may take to open after a card's Continue.
VictoryRoadDeluxe.battle_bay_tournament.CARD_OPEN_STEPS = 120

-- A Modes hub card pressed the Campaign row (from its decide; `card` from battle_bay_tournament_card_format, `retail`
-- runs the row's own decide). Each Battle Bay mode keeps its own saved run (docs/framework/modes-hub.md section 20), and
-- the card asked Continue / New game over its own mode's run (Modes/game_modes.toml), so none of the stadium's own
-- questions is seen:
--   * the Campaign card: the row's own decide, its question answered with the card's option (VRFW.row_choice), whatever
--     Tournament or League is saved;
--   * the Tournament or League card selects its mode; with its run saved, Continue opens the run's screen inside this
--     menu as the card's own screen (VRFW.direct_row.inside; Back from it returns to the hub) and New game drops it for
--     a new run of the card's format; with none, a new run. The saved Campaign is never touched.
function VictoryRoadDeluxe.battle_bay_tournament_card_start(card, retail)
  local T = VictoryRoadDeluxe.battle_bay_tournament
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  local Row = type(VRFW.direct_row) == "table" and VRFW.direct_row or nil
  if card.campaign then
    VictoryRoadDeluxe.battle_bay_tournament_log("hub card: campaign")
    return retail()
  end
  VictoryRoadDeluxe.battle_bay_tournament_call(T.SELECT, card.mode)
  local option = Row ~= nil and Row.option() or nil
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  local running = info.active == true or info.ended == true
  VictoryRoadDeluxe.battle_bay_tournament_log("hub card: mode", card.mode, "format", card.format, "option", tostring(option),
    "running", running)
  if running and option ~= T.CARD_NEW_GAME then
    if Row ~= nil then
      Row.inside(true, "the running Battle Bay run's screen")
    end
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    S.card_inside, S.card_steps = "opening", 0
    S.co = coroutine.create(function()
      VictoryRoadDeluxe.battle_bay_tournament_entry_tournament(VictoryRoadDeluxe.battle_bay_tournament_card_continue)
    end)
    return 1
  end
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  S.co = coroutine.create(function()
    VictoryRoadDeluxe.battle_bay_tournament_entry_tournament(function()
      if running then
        VictoryRoadDeluxe.battle_bay_tournament_card_drop_run(info)
      end
      return VictoryRoadDeluxe.battle_bay_tournament_new_run(card.format, VictoryRoadDeluxe.battle_bay_tournament_card_new_screen)
    end)
  end)
  return 1
end

-- A new run a card started is running: its screen (the League hub, the bracket or table page) opens inside this menu as
-- the card's own screen, so the grid's close does not send the player back to the hub (battle_bay_tournament_card_step
-- goes on once that screen closed).
function VictoryRoadDeluxe.battle_bay_tournament_card_new_screen()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if type(VRFW.direct_row) == "table" then
    VRFW.direct_row.inside(true, "the new Battle Bay run's screen")
  end
  S.card_inside, S.card_steps = "opening", 0
end

-- The running run's own screen, without the panel the stadium's row asks first (the card asked it): the League hub of
-- a League, the bracket or table page of a Tournament.
function VictoryRoadDeluxe.battle_bay_tournament_card_continue()
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  if info.active and info.fmt == 2 then
    return VictoryRoadDeluxe.battle_bay_tournament_league_hub()
  end
  VictoryRoadDeluxe.battle_bay_tournament_open(VictoryRoadDeluxe.battle_bay_tournament_entry_page())
end

-- New game on a card: the running run is abandoned (an ended one put aside), as the stadium's New after its yes.
function VictoryRoadDeluxe.battle_bay_tournament_card_drop_run(info)
  if info.active then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.ABANDON)
    VictoryRoadDeluxe.battle_bay_tournament_log("hub card New game: the running run abandoned")
  else
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.CLOSE)
    VictoryRoadDeluxe.battle_bay_tournament_log("hub card New game: the ended run put aside")
  end
  VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, "")
end

-- Each Step of the top menu: once the card's screen inside this menu closed (or never opened), the card's
-- pass-through goes on (back to the hub, or on to the match the screen started).
function VictoryRoadDeluxe.battle_bay_tournament_card_step()
  local S = VictoryRoadDeluxe.battle_bay_tournament_state
  if S.card_inside == nil then
    return
  end
  if S.open then
    S.card_inside = "open"
    return
  end
  S.card_steps = (S.card_steps or 0) + 1
  if S.card_inside == "opening" and (S.co ~= nil or S.card_steps <= VictoryRoadDeluxe.battle_bay_tournament.CARD_OPEN_STEPS) then
    return
  end
  if S.co ~= nil then
    return
  end
  local why = S.card_inside == "open" and "the run's screen closed" or "the run's screen did not open"
  S.card_inside = nil
  if type(VRFW.direct_row) == "table" then
    VRFW.direct_row.inside(false, why)
  end
end

-- Tournament panel over the bracket
function VictoryRoadDeluxe.battle_bay_tournament_entry_flow()
  while true do
    local info = VictoryRoadDeluxe.battle_bay_tournament_info_no_ended()
    if not (info.active or info.ended) then
      return VictoryRoadDeluxe.battle_bay_tournament_new_run()
    end
    -- A running league opens its career hub.
    if info.active and info.fmt == 2 then
      return VictoryRoadDeluxe.battle_bay_tournament_league_hub()
    end
    VictoryRoadDeluxe.battle_bay_tournament_open(VictoryRoadDeluxe.battle_bay_tournament_entry_page())
    -- A league's panel uses the <key>_league texts.
    local lg = info.fmt == 2
    local cont, view, new = VictoryRoadDeluxe.battle_bay_tournament_id(VictoryRoadDeluxe.battle_bay_tournament_run_key("continue", lg)), VictoryRoadDeluxe.battle_bay_tournament_id(VictoryRoadDeluxe.battle_bay_tournament_run_key("view", lg)),
      VictoryRoadDeluxe.battle_bay_tournament_id(VictoryRoadDeluxe.battle_bay_tournament_run_key("new", lg))
    local ids = { cont, view, new }
    -- The host menu's input is never switched (it disturbs the engine's input).
    local c = VictoryRoadDeluxe.battle_bay_tournament_choose(ids, 0)
    local id = ids[c + 1]
    if c < 0 or id == nil then
      if VictoryRoadDeluxe.battle_bay_tournament_state.open then
        funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
        VictoryRoadDeluxe.battle_bay_tournament_close()
      end
      return
    end
    if id == cont then
      VictoryRoadDeluxe.battle_bay_tournament_on_enter()
      return
    end
    if id == view then
      return
    end
    if VictoryRoadDeluxe.battle_bay_tournament_entry_new(info) then
      return
    end
  end
end

-- New tournament / league over the run in info
function VictoryRoadDeluxe.battle_bay_tournament_entry_new(info)
  if info.active then
    local a = VictoryRoadDeluxe.battle_bay_tournament_choose({ VictoryRoadDeluxe.battle_bay_tournament_id("new_yes"), VictoryRoadDeluxe.battle_bay_tournament_id("new_no") }, 1)
    VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: answer", a == 0 and "yes" or "no", a)
    if a ~= 0 then
      return false
    end
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.ABANDON)
    VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: the running one abandoned")
  else
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.CLOSE)
    VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: the ended one put aside")
  end
  VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.RULE_SELECT, "")
  if VictoryRoadDeluxe.battle_bay_tournament_state.open then
    VictoryRoadDeluxe.battle_bay_tournament_close()
  end
  VictoryRoadDeluxe.battle_bay_tournament_new_run(info.fmt == 2 and 2 or -1)
  return true
end

-- One saved run per slot
function VictoryRoadDeluxe.battle_bay_tournament_info_no_ended()
  local info = VictoryRoadDeluxe.battle_bay_tournament_info()
  if info.ended and not info.active then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.CLOSE)
    info = VictoryRoadDeluxe.battle_bay_tournament_info()
  end
  return info
end

-- Starts a new run of format `fmt` in its own mode's saved run (a saved Campaign stays as it is); `on_started`
-- (optional) runs once the grid closed with the run running, before its screen opens.
function VictoryRoadDeluxe.battle_bay_tournament_new_run(fmt, on_started)
  local armed, why = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.ARM, fmt or -1, 0, 0)
  if armed ~= true then
    VictoryRoadDeluxe.battle_bay_tournament_log("not armed", tostring(armed), tostring(why))
    return
  end
  -- The grid opens the host's way (VictoryRoadDeluxe.battle_bay_tournament_host.open_grid).
  VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: armed, team grid opens on", VictoryRoadDeluxe.battle_bay_tournament_host.name)
  VictoryRoadDeluxe.battle_bay_tournament_state.newrun = true
  local okg, errg = pcall(VictoryRoadDeluxe.battle_bay_tournament_host.open_grid)
  VictoryRoadDeluxe.battle_bay_tournament_state.newrun = false
  if not okg then
    error(errg, 0)
  end
  -- Grid not opened (the menu never settled)
  if errg == false then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.DISARM)
    VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: the team grid did not open, the run is disarmed")
    return
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("new tournament: team grid closed")
  -- Handles going back from the grid.
  local i3 = VictoryRoadDeluxe.battle_bay_tournament_info()
  if i3.active and on_started ~= nil then
    on_started()
  end
  if i3.active and i3.fmt == 2 then
    return VictoryRoadDeluxe.battle_bay_tournament_league_hub()
  elseif i3.active then
    VictoryRoadDeluxe.battle_bay_tournament_open(VictoryRoadDeluxe.battle_bay_tournament_entry_page())
  elseif i3.armed then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.DISARM)
  end
end

-- The campaign row of the list
function VictoryRoadDeluxe.battle_bay_tournament_campaign_row()
  for _, l in ipairs({ VictoryRoadDeluxe.battle_bay_tournament.LIST_MID, VictoryRoadDeluxe.battle_bay_tournament.LIST_SMALL }) do
    local n = GetNumUsedButtons(l) or 0
    for i = 0, n - 1 do
      local info = GetLitItemInfo(l, i)
      if info ~= nil and info.menuObjectName == VictoryRoadDeluxe.battle_bay_tournament.ROW_CAMPAIGN then
        return l, i, n
      end
    end
  end
  return nil
end

-- Focuses the campaign row the retail way
function VictoryRoadDeluxe.battle_bay_tournament_focus_campaign_row()
  local l, i, n = VictoryRoadDeluxe.battle_bay_tournament_campaign_row()
  if l == nil then
    l, i, n = VictoryRoadDeluxe.battle_bay_tournament.LIST_MID, 0, GetNumUsedButtons(VictoryRoadDeluxe.battle_bay_tournament.LIST_MID) or 1
  end
  for _, other in ipairs({ VictoryRoadDeluxe.battle_bay_tournament.LIST_MID, VictoryRoadDeluxe.battle_bay_tournament.LIST_SMALL }) do
    if other ~= l then
      funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, other, false)
    end
  end
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, l, true)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, l, i, true)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@ --[[button anime]], l, i, @crc:Active@, 0 --[[lit]], @crc:button@)
  funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, l, @crc:cursor@, i, n)
  pcall(SelectListItem, l)
  pcall(UpdateContentGuide, i)
  return l, i
end

-- Next-stage badge under the campaign row
VictoryRoadDeluxe.battle_bay_tournament.BADGE = @crc:vs11_01_next_stage_guide@
VictoryRoadDeluxe.battle_bay_tournament.BADGE_TEXT = @crc:_text_btn_next01@
VictoryRoadDeluxe.battle_bay_tournament.NEXT_LINE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_NEXT_LINE@
function VictoryRoadDeluxe.battle_bay_tournament_next_badge(info, inst)
  if VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" or type(info) ~= "table" or not info.active then
    return false
  end
  -- the line and the rival come from the script command the Modes hub's cards share
  local line = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.NEXT_LINE)
  if type(line) ~= "table" then
    return false
  end
  inst = inst or 0
  local rival = line.rival
  funcLuaMenuCommand(@crc:CMND_SET_MENU_TEXT_STRING@, VictoryRoadDeluxe.battle_bay_tournament.BADGE, VictoryRoadDeluxe.battle_bay_tournament.BADGE_TEXT, line.text, inst, 0, true)
  funcLuaMenuCommand(@crc:CMND_UPDATE_TEXT_PLATE@ --[[fit the text]], VictoryRoadDeluxe.battle_bay_tournament.BADGE, inst, VictoryRoadDeluxe.battle_bay_tournament.BADGE_TEXT)
  if rival ~= 0 then
    local _, tex = VRFW.host.command(VRFW.commands.TEAM_INFO, rival, 6 --[[crest]], 0)
    if tex ~= nil then
      funcLuaMenuCommand(VRFW.commands.SET_ICON_TEXTURE, VictoryRoadDeluxe.battle_bay_tournament.BADGE, inst, @crc:_emblem_s_dmy01@, @crc:emblem_s_dmy01@, tex, 0, true, true)
    end
  end
  return true
end

-- Decides the campaign row in a coroutine
function VictoryRoadDeluxe.battle_bay_tournament_decide_campaign_row(mode)
  local l, i, n = VictoryRoadDeluxe.battle_bay_tournament_campaign_row()
  if l == nil then
    VictoryRoadDeluxe.battle_bay_tournament_log("no campaign row in the list:", mode)
    return false
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.row_mode = mode
  VictoryRoadDeluxe.battle_bay_tournament_focus_campaign_row()
  VictoryRoadDeluxe.battle_bay_tournament_state.co = coroutine.create(function()
    OnDecideFocus(l, i)
  end)
  VictoryRoadDeluxe.battle_bay_tournament_log("campaign row decided in mode", mode)
  return true
end

-- Top bar step victoryroaddeluxe_battle_bay_tournament
function VictoryRoadDeluxe.battle_bay_tournament_decide_row()
  VictoryRoadDeluxe.battle_bay_tournament_decide_campaign_row("tournament")
end
