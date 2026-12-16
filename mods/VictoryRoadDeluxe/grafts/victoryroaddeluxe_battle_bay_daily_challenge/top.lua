-- The Battle Bay daily challenge on the Estadio BB top menu: a «Daily challenge» row in the Campaign row's window (the
-- retail Continue / New game window gets it as a third row; with no saved Campaign, or with a Tournament or League running,
-- the row opens this graft's own window), the run's next match requested on the Campaign's lent fields, the sync back from
-- a run's match, and the Modes hub's Campaign card, whose question asks Continue / New game / Daily challenge over the card
-- and presses the Campaign row with a mark (Modes/game_modes.toml, docs/framework/modes-hub.md §14, §17).
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_daily_challenge = VictoryRoadDeluxe.battle_bay_daily_challenge or {}
VictoryRoadDeluxe.battle_bay_daily_challenge.PREPARE = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DAILY_PREPARE@
VictoryRoadDeluxe.battle_bay_daily_challenge.UNLOAD = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DAILY_UNLOAD@
VictoryRoadDeluxe.battle_bay_daily_challenge.SYNC = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DAILY_SYNC@
VictoryRoadDeluxe.battle_bay_daily_challenge.ROW_CONTINUE = 2856747853   -- the retail window's first row text (Continue)
VictoryRoadDeluxe.battle_bay_daily_challenge.ROW_NEW = 1851993283        -- the retail window's second row text (New game)
VictoryRoadDeluxe.battle_bay_daily_challenge.WINDOW_X = 1068             -- the retail window's centre x (sub window kind 20)
-- The Daily challenge row of the Campaign row's window (0-based), and the option of the Campaign card's question that
-- stands for it (Modes/game_modes.toml, battle_bay_campaign: its third option).
VictoryRoadDeluxe.battle_bay_daily_challenge.DAILY_ROW = 2
-- The menu parameters the Modes hub cards set when they press the Campaign row (their `mark`), and the one this menu sets
-- for the Campaign grid when the Draft card's press goes on to a new Campaign (graft victoryroaddeluxe_battle_bay_draft,
-- card.lua).
VictoryRoadDeluxe.battle_bay_daily_challenge.CARD_CAMPAIGN = @crc:victoryroaddeluxe_battle_bay_card_campaign@
VictoryRoadDeluxe.battle_bay_daily_challenge.CARD_DAILY = @crc:victoryroaddeluxe_battle_bay_card_daily@
VictoryRoadDeluxe.battle_bay_daily_challenge.CARD_DRAFT = @crc:victoryroaddeluxe_battle_bay_card_draft@
VictoryRoadDeluxe.battle_bay_daily_challenge.DRAFT_GO = @crc:victoryroaddeluxe_battle_bay_draft_card_go@
VictoryRoadDeluxe.battle_bay_daily_challenge_state = { sync = false, menu_open = false, no_daily = false }

function VictoryRoadDeluxe.battle_bay_daily_challenge_log(...)
  VictoryRoadDeluxe.battle_bay_tournament_log("daily:", ...)
end

function VictoryRoadDeluxe.battle_bay_daily_challenge_id(key)
  return VRFW.ids.crc32("VictoryRoadDeluxe.battle_bay_daily_challenge_" .. key)
end

-- The UTC day of the framework's daily service as YYYYMMDD; nil without it.
function VictoryRoadDeluxe.battle_bay_daily_challenge_today()
  if type(VRFW.daily) ~= "table" or type(VRFW.daily.period) ~= "function" then
    return nil
  end
  local _, _, label = VRFW.daily.period("day")
  local y, m, d = tostring(label or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
  if y == nil then
    return nil
  end
  return tonumber(y) * 10000 + tonumber(m) * 100 + tonumber(d)
end

function VictoryRoadDeluxe.battle_bay_daily_challenge_is_campaign_row(l, i)
  local T = VictoryRoadDeluxe.battle_bay_tournament
  if (l ~= T.LIST_MID and l ~= T.LIST_SMALL) or VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" then
    return false
  end
  local ok, row = pcall(GetLitItemInfo, l, i)
  return ok and row ~= nil and row.menuObjectName == T.ROW_CAMPAIGN
end

-- Waits until the sub window is fully gone (else the closing one reads as a cancel).
function VictoryRoadDeluxe.battle_bay_daily_challenge_window_gone()
  local g = 0
  while funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) == true and g < 300 do
    g = g + 1
    coroutine.yield()
  end
  for _ = 1, 6 do
    coroutine.yield()
  end
end

-- This graft's window on the Campaign row: New game / Daily challenge, or with a running run Continue / New (the
-- Tournament's or League's texts) / Daily challenge. Answers "campaign", "daily", "started" or nil (closed).
function VictoryRoadDeluxe.battle_bay_daily_challenge_campaign_menu()
  while true do
    local t = VictoryRoadDeluxe.battle_bay_tournament_info_no_ended()
    local run = t.active == true
    local league = t.fmt == 2
    local daily = VictoryRoadDeluxe.battle_bay_daily_challenge_id("daily")
    local ids = { VictoryRoadDeluxe.battle_bay_daily_challenge_id("new"), daily }
    if run then
      ids = { VictoryRoadDeluxe.battle_bay_tournament_id(VictoryRoadDeluxe.battle_bay_tournament_run_key("continue", league)),
        VictoryRoadDeluxe.battle_bay_tournament_id(VictoryRoadDeluxe.battle_bay_tournament_run_key("new", league)), daily }
    end
    local c = VictoryRoadDeluxe.battle_bay_tournament_choose(ids, 0, false, VictoryRoadDeluxe.battle_bay_daily_challenge.WINDOW_X)
    local id = ids[c + 1]
    if c < 0 or id == nil then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0006@)
      VictoryRoadDeluxe.battle_bay_daily_challenge_window_gone()
      return nil
    end
    if id == daily then
      return "daily"
    end
    if not run or c == 0 then
      return "campaign"
    end
    if VictoryRoadDeluxe.battle_bay_tournament_entry_tournament(VictoryRoadDeluxe.battle_bay_tournament_entry_new, t) then
      return "started"
    end
  end
end

-- The one-row notice when the day's run cannot be prepared.
function VictoryRoadDeluxe.battle_bay_daily_challenge_unavailable(why)
  VictoryRoadDeluxe.battle_bay_daily_challenge_log("not available:", tostring(why))
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
  VictoryRoadDeluxe.battle_bay_tournament_choose({ VictoryRoadDeluxe.battle_bay_daily_challenge_id("unavailable") }, 0)
end

-- The run's next match: prepared on the Campaign's lent fields, then requested as the Campaign's next match; false when it
-- does not start (the notice was shown, or the request failed and the fields came back).
function VictoryRoadDeluxe.battle_bay_daily_challenge_play()
  local T = VictoryRoadDeluxe.battle_bay_tournament
  local host = VictoryRoadDeluxe.battle_bay_tournament_host
  local date = VictoryRoadDeluxe.battle_bay_daily_challenge_today()
  if date == nil then
    VictoryRoadDeluxe.battle_bay_daily_challenge_unavailable("no daily service")
    return false
  end
  local prep = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_daily_challenge.PREPARE, date)
  if type(prep) ~= "table" or not prep.ok then
    VictoryRoadDeluxe.battle_bay_daily_challenge_unavailable(type(prep) == "table" and prep.why or "busy")
    return false
  end
  VRFW.host.command(T.RULE_SELECT, "")
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
  local ret = funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_run_match_ids.NEXT_MATCH)
  VictoryRoadDeluxe.battle_bay_daily_challenge_log("match", (prep.k or 0) + 1, "requested", tostring(ret))
  if not ret then
    VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_daily_challenge.UNLOAD)
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
    return false
  end
  pcall(host.before_match)
  -- The top menu is not switched off before the fade (owner decision 2, port plan 4.0a): the fade covers the screen.
  if type(BrightFadeAllMenu) == "function" then
    BrightFadeAllMenu(@crc:fade_menu_encount_campaign@, true)
  end
  funcLuaCommand(VRFW.commands.SCENE_END_WAIT --[[the scene end wait, seconds]], 0.5)
  if host.menu ~= @crc:soccer_top_menu@ then
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, host.menu, true)
  end
  funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, @crc:soccer_top_menu@)
  return true
end

-- Runs the retail Continue / New game window of the Campaign row (WaitExecOtherMenu) with its second row named «New game»
-- and, `with_daily`, a third «Daily challenge» row; true when the daily row was chosen.
function VictoryRoadDeluxe.battle_bay_daily_challenge_retail_window(wait, a1, a2, with_daily)
  local dc = VictoryRoadDeluxe.battle_bay_daily_challenge
  local picked = false
  local open = MENU_DEF.OpenSubWindowDefault
  local swap_open
  swap_open = function(n, ids, size, cursor, enabled, ...)
    if type(ids) ~= "table" or ids[1] ~= dc.ROW_CONTINUE or ids[2] ~= dc.ROW_NEW then
      return open(n, ids, size, cursor, enabled, ...)
    end
    MENU_DEF.OpenSubWindowDefault = open
    if with_daily then
      return open(3, { ids[1], VictoryRoadDeluxe.battle_bay_daily_challenge_id("new"), VictoryRoadDeluxe.battle_bay_daily_challenge_id("daily") },
        VictoryRoadDeluxe.battle_bay_tournament_choose_size[3], cursor, { 1, 1, 1 }, ...)
    end
    return open(n, { ids[1], VictoryRoadDeluxe.battle_bay_daily_challenge_id("new") }, size, cursor, enabled, ...)
  end
  -- the window's result: the first answer (0 or more) says whether the daily row was chosen; later calls pass through
  local answered = false
  local function read_result(cmd)
    return function(c, ...)
      if answered or c ~= @crc:CMND_GET_SUB_WINDOW_RESULT@ then
        return cmd(c, ...)
      end
      local r = cmd(c, ...)
      if r >= 0 then
        picked = with_daily and r == dc.DAILY_ROW
        answered = true
      end
      return r
    end
  end
  MENU_DEF.OpenSubWindowDefault = swap_open
  local ok, err = pcall(VRFW.host.with_function, "funcLuaCommand", read_result, wait, a1, a2)
  if MENU_DEF.OpenSubWindowDefault == swap_open then
    MENU_DEF.OpenSubWindowDefault = open
  end
  if not ok then
    error(err, 0)
  end
  return picked
end

-- The window fully gone, then the run's next match.
function VictoryRoadDeluxe.battle_bay_daily_challenge_play_from_window()
  VictoryRoadDeluxe.battle_bay_daily_challenge_window_gone()
  local ok, err = pcall(VictoryRoadDeluxe.battle_bay_daily_challenge_play)
  if not ok then
    VictoryRoadDeluxe.battle_bay_daily_challenge_log("error", tostring(err))
  end
end

-- The Daily challenge card pressed the Campaign row (from its decide): the run's next match at once, in the top menu's
-- coroutine (graft victoryroaddeluxe_battle_bay_tournament resumes it from Step). The match or its notice is this menu's
-- own screen (VRFW.direct_row.inside); when no match starts, the hub comes back after the notice.
function VictoryRoadDeluxe.battle_bay_daily_challenge_play_from_card()
  local Row = type(VRFW.direct_row) == "table" and VRFW.direct_row or nil
  if Row ~= nil then
    Row.inside(true, "the daily challenge's match or notice")
  end
  VictoryRoadDeluxe.battle_bay_tournament_state.co = coroutine.create(function()
    local ok, started = pcall(VictoryRoadDeluxe.battle_bay_daily_challenge_play)
    if not ok then
      VictoryRoadDeluxe.battle_bay_daily_challenge_log("card: error", tostring(started))
    end
    if not (ok and started) and Row ~= nil then
      Row.inside(false, "the daily challenge did not start")
    end
  end)
end

-- A sync answer (CMND_VICTORYROADDELUXE_BATTLE_BAY_DAILY_SYNC records the result itself).
function VictoryRoadDeluxe.battle_bay_daily_challenge_synced(r)
  VictoryRoadDeluxe.battle_bay_daily_challenge_state.sync = false
  if type(r) == "table" and r.event ~= nil and r.event ~= "none" then
    VictoryRoadDeluxe.battle_bay_daily_challenge_log("back from a run match:", tostring(r.event))
  end
end

-- The sync again while the scripts were busy at OnInit.
function VictoryRoadDeluxe.battle_bay_daily_challenge_step()
  if VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu" or not VictoryRoadDeluxe.battle_bay_daily_challenge_state.sync then
    return
  end
  local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_daily_challenge.SYNC)
  if r ~= nil then
    VictoryRoadDeluxe.battle_bay_daily_challenge_synced(r)
  end
end

-- The Campaign card pressed the Campaign row (its decide) with the option chosen on its question: true when that option
-- was Daily challenge, which is then this graft's to answer (the run's next match at once, as from the window). Continue
-- and New game stay VRFW.row_choice's to answer on the retail window, which asks only with a saved Campaign: with none,
-- New game's option is taken here, as no window will ask for it.
function VictoryRoadDeluxe.battle_bay_daily_challenge_campaign_card()
  local Row = type(VRFW.direct_row) == "table" and VRFW.direct_row or nil
  if Row == nil then
    return false
  end
  if Row.option(true) == VictoryRoadDeluxe.battle_bay_daily_challenge.DAILY_ROW then
    Row.option()
    VictoryRoadDeluxe.battle_bay_daily_challenge_log("card: the Campaign card's Daily challenge option")
    return true
  end
  if funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.CAMPAIGN, 0) ~= true then
    Row.option()
  end
  return false
end

-- The Modes hub card that pressed the Campaign row ("campaign", "daily", "draft", "tournament"), nil for a press of the
-- player. This graft's marks are taken, so none is left for a later press.
function VictoryRoadDeluxe.battle_bay_daily_challenge_card()
  local dc = VictoryRoadDeluxe.battle_bay_daily_challenge
  local card = nil
  for _, c in ipairs({ { dc.CARD_CAMPAIGN, "campaign" }, { dc.CARD_DAILY, "daily" }, { dc.CARD_DRAFT, "draft" } }) do
    if VRFW.param.take(c[1]) ~= nil and card == nil then
      card = c[2]
    end
  end
  -- the Tournament and League cards' marks are the Tournament graft's to take (left in place)
  for _, c in ipairs(VictoryRoadDeluxe.battle_bay_tournament.CARD_MARKS or {}) do
    if card == nil and VRFW.param.get(c.param) ~= nil then
      card = "tournament"
    end
  end
  if card ~= nil then
    VictoryRoadDeluxe.battle_bay_daily_challenge_log("campaign row pressed by the Modes hub card", card)
  end
  return card
end


do
  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_top", "OnInit", { around = function(init, ...)
    local S = VictoryRoadDeluxe.battle_bay_daily_challenge_state
    S.sync = false
    S.no_daily = false
    -- A Draft card's grid request left by a press that never opened the grid (Continue of a saved Campaign).
    VRFW.param.clear(VictoryRoadDeluxe.battle_bay_daily_challenge.DRAFT_GO)
    local r = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_daily_challenge.SYNC)
    if r ~= nil then
      VictoryRoadDeluxe.battle_bay_daily_challenge_synced(r)
    else
      S.sync = true   -- the scripts were busy: again from Step
    end
    return init(...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_top", "WaitExecOtherMenu", { around = function(wait, a1, a2)
    local S = VictoryRoadDeluxe.battle_bay_daily_challenge_state
    local no_daily = S.no_daily
    S.no_daily = false
    if a1 ~= VictoryRoadDeluxe.battle_bay_tournament.ROW_CAMPAIGN or VictoryRoadDeluxe.battle_bay_tournament_host.name ~= "bb_stadium_top_menu"
      or funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.CAMPAIGN, 0) ~= true then
      return wait(a1, a2)
    end
    if VictoryRoadDeluxe.battle_bay_daily_challenge_retail_window(wait, a1, a2, not no_daily) then
      VictoryRoadDeluxe.battle_bay_tournament_choose_close()
      VictoryRoadDeluxe.battle_bay_daily_challenge_play_from_window()
    end
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_top", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    local S = VictoryRoadDeluxe.battle_bay_daily_challenge_state
    local state = VictoryRoadDeluxe.battle_bay_tournament_state
    if state.open or not VictoryRoadDeluxe.battle_bay_daily_challenge_is_campaign_row(a1, a2) then
      return decide(a1, a2, ...)
    end
    -- A Modes hub card: the Daily challenge card, and the Campaign card's Daily challenge option, play the run's next
    -- match; otherwise the Campaign, Draft, Tournament and League cards go the row's own way without this graft's window
    -- or daily row (the card asked its own question), the Draft card's new Campaign grid deciding the Draft tile itself.
    local card = VictoryRoadDeluxe.battle_bay_daily_challenge_card()
    if card == "daily" or (card == "campaign" and VictoryRoadDeluxe.battle_bay_daily_challenge_campaign_card()) then
      funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
      VictoryRoadDeluxe.battle_bay_daily_challenge_play_from_card()
      return 1
    end
    if card ~= nil then
      S.no_daily = true
      if card == "draft" and not VictoryRoadDeluxe.battle_bay_tournament_on() then
        VRFW.param.replace(VictoryRoadDeluxe.battle_bay_daily_challenge.DRAFT_GO, 1)
      end
      return decide(a1, a2, ...)
    end
    S.no_daily = state.row_mode ~= nil
    if state.row_mode ~= nil then
      return decide(a1, a2, ...)
    end
    local t = VictoryRoadDeluxe.battle_bay_tournament_info_no_ended()
    if t.active ~= true and funcLuaMenuCommand(VictoryRoadDeluxe.battle_bay_tournament.CAMPAIGN, 0) == true then
      return decide(a1, a2, ...)
    end
    funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0000@)
    S.menu_open = true
    local ok, pick = pcall(VictoryRoadDeluxe.battle_bay_daily_challenge_campaign_menu)
    S.menu_open = false
    if not ok then
      VictoryRoadDeluxe.battle_bay_daily_challenge_log("menu error", tostring(pick))
    elseif pick == "campaign" then
      VictoryRoadDeluxe.battle_bay_daily_challenge_window_gone()
      return decide(a1, a2, ...)
    elseif pick == "daily" then
      VictoryRoadDeluxe.battle_bay_daily_challenge_play_from_window()
    end
    return 1
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_top", "OnBack", { around = function(back, ...)
    if VictoryRoadDeluxe.battle_bay_daily_challenge_state.menu_open and not VictoryRoadDeluxe.battle_bay_tournament_state.open then
      return 1
    end
    return back(...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_daily_challenge_top", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    local S = VictoryRoadDeluxe.battle_bay_daily_challenge_state
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_daily_challenge_step)
    if not ok and S.step_error ~= err then
      S.step_error = err
      VictoryRoadDeluxe.battle_bay_daily_challenge_log("step error", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })
end
