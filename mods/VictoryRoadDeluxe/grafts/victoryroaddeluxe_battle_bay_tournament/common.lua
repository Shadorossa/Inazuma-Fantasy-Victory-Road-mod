-- The Battle Bay Tournament and League: the helpers every screen the run touches shares (the script commands, the run state,
-- the Campaign path answered from the run, the texts and the choice windows).
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament = VictoryRoadDeluxe.battle_bay_tournament or {
  INFO = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_INFO@,
  CI = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_TOURNAMENT_CAMPAIGN_INFO@,
  CAMPAIGN = @crc:CMND_GET_BB_STADIUM_CAMPAIGN_INFO@,
  SUB_WINDOW = @crc:sub_window@,
  TRIES = 90,
  CLOSE_STEPS = 300, -- the Steps a closing sub window may take
  SETTLE_STEPS = 6,  -- the Steps between its end and the next window
}
-- The logger is created on first use.
function VictoryRoadDeluxe.battle_bay_tournament_logger()
  VictoryRoadDeluxe.battle_bay_tournament.logger = VictoryRoadDeluxe.battle_bay_tournament.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_tournament")
  return VictoryRoadDeluxe.battle_bay_tournament.logger
end

function VictoryRoadDeluxe.battle_bay_tournament_log(...)
  VictoryRoadDeluxe.battle_bay_tournament_logger()(...)
end

-- Calls a mod script command
function VictoryRoadDeluxe.battle_bay_tournament_call(cmd, ...)
  local _, main = coroutine.running()
  local tries = main and 1 or VictoryRoadDeluxe.battle_bay_tournament.TRIES
  for k = 1, tries do
    local r = table.pack(VRFW.host.command(cmd, ...))
    if r[1] ~= nil then
      return table.unpack(r, 1, r.n)
    end
    if k < tries then
      coroutine.yield()
    end
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("busy: no answer", cmd)
  return nil
end

-- Reads the tournament state.
function VictoryRoadDeluxe.battle_bay_tournament_info()
  local t = VictoryRoadDeluxe.battle_bay_tournament_call(VictoryRoadDeluxe.battle_bay_tournament.INFO)
  if type(t) == "table" then
    VictoryRoadDeluxe.battle_bay_tournament_last_info = t
    return t
  end
  return VictoryRoadDeluxe.battle_bay_tournament_last_info or {}
end

function VictoryRoadDeluxe.battle_bay_tournament_campaign_info(sub, i)
  if sub ~= 1 and sub ~= 3 then
    return false
  end
  local handled, v = VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.CI, sub, i or 0)
  if handled ~= nil then
    if handled == true then
      return true, v
    end
    return false
  end
  -- Handles the case where the scripts are busy.
  local t = VictoryRoadDeluxe.battle_bay_tournament_last_info
  if type(t) == "table" and t.active and t.loaded and t.ci1 ~= nil then
    if sub == 1 then
      return true, t.ci1
    end
    return true, (t.ci3 and t.ci3[(i or 0) + 1]) or 0
  end
  return false
end

-- True when a tournament is armed or running
function VictoryRoadDeluxe.battle_bay_tournament_on()
  local t = VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.INFO)
  if type(t) == "table" then
    VictoryRoadDeluxe.battle_bay_tournament_last_info = t
    return t.active == true or t.armed == true
  end
  return false
end

-- Runs f(...) with funcLuaMenuCommand answering CMND_GET_BB_STADIUM_CAMPAIGN_INFO from the tournament first.
function VictoryRoadDeluxe.battle_bay_tournament_with_campaign_info(f, ...)
  if type(funcLuaMenuCommand) ~= "function" or not VictoryRoadDeluxe.battle_bay_tournament_on() then
    return f(...)
  end
  return VRFW.host.with_function("funcLuaMenuCommand", function(menu_cmd)
    return function(c, ...)
      if c == VictoryRoadDeluxe.battle_bay_tournament.CAMPAIGN then
        local sub, i = ...
        local h, v = VictoryRoadDeluxe.battle_bay_tournament_campaign_info(sub, i)
        if h then
          return v
        end
      end
      return menu_cmd(c, ...)
    end
  end, f, ...)
end

-- Wraps the retail campaign-info readers once per VM
if VictoryRoadDeluxe.battle_bay_tournament_wrapped_campaign_info == nil and SetupWindowParams == nil then
  VictoryRoadDeluxe.battle_bay_tournament_wrapped_campaign_info = true
  for _, name in ipairs({ "SetupParam", "OnSetupLayer" }) do
    Wrap("VictoryRoadDeluxe.battle_bay_tournament_campaign_info", name, { around = function(previous, ...)
      return VictoryRoadDeluxe.battle_bay_tournament_with_campaign_info(previous, ...)
    end })
  end
end

-- crc32 of a text id built at run time (opt_size_16, ko_3, group_2...).
function VictoryRoadDeluxe.battle_bay_tournament_crc(s)
  return VRFW.ids.crc32(s)
end

function VictoryRoadDeluxe.battle_bay_tournament_id(key)
  return VRFW.ids.crc32("VictoryRoadDeluxe.battle_bay_tournament_" .. key)
end

function VictoryRoadDeluxe.battle_bay_tournament_text(key)
  return VRFW.host.text("VictoryRoadDeluxe.battle_bay_tournament_" .. key)
end

-- Text with <VALUE> filled by the retail text value command.
function VictoryRoadDeluxe.battle_bay_tournament_text_value(key, n)
  local t = VictoryRoadDeluxe.battle_bay_tournament_text(key)
  local r = VRFW.host.command(VRFW.commands.TEXT_FILL_VALUE, t, "VALUE", n or 0, 0, 0, true)
  return r or t
end

-- Sub window open size argument per row count.
VictoryRoadDeluxe.battle_bay_tournament_choose_size = { [1] = 5, [2] = 5, [3] = 1, [4] = 2, [5] = 6, [6] = 3 }
-- Waits, in a coroutine, until the sub window is fully gone (else the closing one reads as a cancel); answers whether it is
-- gone and the Steps waited.
function VictoryRoadDeluxe.battle_bay_tournament_window_gone()
  local T = VictoryRoadDeluxe.battle_bay_tournament
  return VRFW.menu.wait_closed(T.SUB_WINDOW, T.CLOSE_STEPS, T.SETTLE_STEPS)
end

-- Retail sub window list of text ids, in a coroutine
function VictoryRoadDeluxe.battle_bay_tournament_choose(ids, cursor, keep, x, texts)
  local enabled = {}
  for i = 1, #ids do
    enabled[i] = 1
  end
  local _, g = VictoryRoadDeluxe.battle_bay_tournament_window_gone()
  VRFW.param.clear(@crc:victoryroaddeluxe_battle_bay_tournament_panel_center@)
  VRFW.param.set(@crc:victoryroaddeluxe_battle_bay_tournament_panel_center@, #ids)
  VRFW.param.clear(@crc:victoryroaddeluxe_battle_bay_tournament_panel_x@)
  if x ~= nil then
    VRFW.param.set(@crc:victoryroaddeluxe_battle_bay_tournament_panel_x@, x)
  end
  MENU_DEF.OpenSubWindowDefault(#ids, ids, VictoryRoadDeluxe.battle_bay_tournament_choose_size[#ids] or 5, cursor or 0, enabled, 0, false, false, 20)
  local f = 0
  while not funcLuaMenuCommand(@crc:CMND_IS_OPEN_LAYER@, @crc:win05_03_sub_list_locator@, 0,
    VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) and f < 120 do
    f = f + 1
    coroutine.yield()
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("panel open", #ids, "rows, the previous one gone after", g, "frames, came up after", f)
  for i = 1, #ids do
    if texts ~= nil and type(texts[i]) == "string" and texts[i] ~= "" then
      VRFW.host.command(VRFW.commands.SET_STRING_BUFFER, i - 1, texts[i])
    end
  end
  local r = -1
  funcLuaCommand(@crc:CMND_RESET_SUB_WINDOW_RESULT@)
  while funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) and r < 0 do
    r = funcLuaCommand(@crc:CMND_GET_SUB_WINDOW_RESULT@)
    coroutine.yield()
  end
  VictoryRoadDeluxe.battle_bay_tournament_log("panel choice", r)
  if not keep or r < 0 then
    VictoryRoadDeluxe.battle_bay_tournament_choose_close()
  end
  return r
end

function VictoryRoadDeluxe.battle_bay_tournament_choose_close()
  if funcLuaMenuCommand(@crc:CMND_IS_EXIST_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW) then
    funcLuaCommand(@crc:CMND_CLOSE_MENU_OBJECT@, VictoryRoadDeluxe.battle_bay_tournament.SUB_WINDOW)
  end
  VRFW.param.clear(@crc:victoryroaddeluxe_battle_bay_tournament_panel_center@)
  VRFW.param.clear(@crc:victoryroaddeluxe_battle_bay_tournament_panel_x@)
  funcLuaCommand(@crc:CMND_RESET_SUB_WINDOW_RESULT@)
end

-- Retail one-button window with a text id, opened with the tournament's window sound
function VictoryRoadDeluxe.battle_bay_tournament_window(text_id)
  funcLuaCommand(@crc:CMND_SND_PLAY_SE@, @crc:sy0003@)
  VRFW.question.notice(text_id)
end
