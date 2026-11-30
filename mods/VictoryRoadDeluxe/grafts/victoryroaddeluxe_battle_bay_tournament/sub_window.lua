-- The Battle Bay Tournament's choice windows inside the retail sub window (sub_window_group): a list of 1-6 rows opened by
-- VictoryRoadDeluxe.battle_bay_tournament_choose is centred on the screen (or on the x the parameter names) without its
-- add icon.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament_sub_window = {
  CENTER = @crc:victoryroaddeluxe_battle_bay_tournament_panel_center@, -- parameter: a choice window is open (its row count)
  X = @crc:victoryroaddeluxe_battle_bay_tournament_panel_x@,           -- parameter: the window's centre x (the League hub's menu stands on the left)
  LOCATOR = @crc:win05_03_sub_list_locator@,
  ADD_ICON = @crc:win05_04_p1_sub_list_item_add_icon@,
  ROW_HEIGHT = 90, -- one row of the list window
  PAD = 27,        -- the window's frame above and below the rows
  SCREEN_CX = 960, SCREEN_HALF_H = 540,
}

-- The logger (VRFW.logger) is created on the first call.
function VictoryRoadDeluxe.battle_bay_tournament_sub_window_log(...)
  local W = VictoryRoadDeluxe.battle_bay_tournament_sub_window
  W.logger = W.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_tournament_sub_window")
  W.logger(...)
end

-- Centres the open choice window; false when no choice window is open.
function VictoryRoadDeluxe.battle_bay_tournament_sub_window_center()
  local W = VictoryRoadDeluxe.battle_bay_tournament_sub_window
  if not VRFW.param.has(W.CENTER) then
    return false
  end
  local n = VRFW.param.get(W.CENTER)
  n = (type(n) == "number" and n > 0) and n or 2
  local h = W.PAD + W.ROW_HEIGHT * n
  local cx = W.SCREEN_CX
  if VRFW.param.has(W.X) then
    local x = VRFW.param.get(W.X)
    if type(x) == "number" then
      cx = x
    end
  end
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_POS@, W.LOCATOR, cx, -(W.SCREEN_HALF_H - h / 2), 0)
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, W.ADD_ICON, 0, false)
  funcLuaMenuCommand(@crc:CMND_CLOSE_LAYER@, W.ADD_ICON, 0)
  return true
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_sub_window", "SetupWindowParams", { around = function(setup_params, ...)
    local r = table.pack(setup_params(...))
    local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_sub_window_center)
    if not ok then
      VictoryRoadDeluxe.battle_bay_tournament_sub_window_log("centre:", tostring(err))
    end
    return table.unpack(r, 1, r.n)
  end })
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_sub_window", "OnSetupLayer", { around = function(setup_layer, a1, a2, ...)
    local W = VictoryRoadDeluxe.battle_bay_tournament_sub_window
    if a1 == W.ADD_ICON and VRFW.param.has(W.CENTER) then
      funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2 or 0, false)
      return
    end
    return setup_layer(a1, a2, ...)
  end })
end
