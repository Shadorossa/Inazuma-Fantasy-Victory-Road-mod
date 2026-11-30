-- Loading telop path row (fade_menu_encount)
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_tournament_loading_path = {
  TELOP = @crc:vs11_02_next_enemy_telop_on_loading@,
  NODE = @crc:vs01_43_enjoy_team_select_emblem_icon@,
  -- Backdrop sprite of the 7 retail hexagons
  BACKDROP = { @crc:_campaign_list_base01@, @crc:_campaign_list_base02@ },
  -- Retail joint layout.
  STEP = 100, ZIG = 55, MID = 300, RETAIL = 7,
  ROW_MAX = 1400,
  k = nil, joints = nil,
}

-- The logger is created on first use.
function VictoryRoadDeluxe.battle_bay_tournament_encount_log(...)
  VictoryRoadDeluxe.battle_bay_tournament_loading_path.logger = VictoryRoadDeluxe.battle_bay_tournament_loading_path.logger or VRFW.logger.new("VictoryRoadDeluxe.battle_bay_tournament_path")
  VictoryRoadDeluxe.battle_bay_tournament_loading_path.logger(...)
end

-- Node count for this opening
function VictoryRoadDeluxe.battle_bay_tournament_encount_count()
  local E = VictoryRoadDeluxe.battle_bay_tournament_loading_path
  if E.k ~= nil then
    return E.k
  end
  local n
  local handled, v = VRFW.host.command(VictoryRoadDeluxe.battle_bay_tournament.CI, 4, 0)
  if handled == true and type(v) == "number" and v > 0 then
    n = v
  elseif type(VictoryRoadDeluxe.battle_bay_tournament_last_info) == "table" and type(VictoryRoadDeluxe.battle_bay_tournament_last_info.path) == "number" and VictoryRoadDeluxe.battle_bay_tournament_last_info.path > 0 then
    n = VictoryRoadDeluxe.battle_bay_tournament_last_info.path
  else
    n = E.RETAIL
  end
  local cap = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, E.NODE) or E.RETAIL
  if n > cap then
    VictoryRoadDeluxe.battle_bay_tournament_encount_log("path of", n, "nodes, the menu has", cap)
    n = cap
  end
  E.k = n
  VictoryRoadDeluxe.battle_bay_tournament_encount_log("path nodes", n)
  return n
end

-- spacing and node scale for k nodes
function VictoryRoadDeluxe.battle_bay_tournament_encount_spacing(k)
  local E = VictoryRoadDeluxe.battle_bay_tournament_loading_path
  local step = E.STEP
  if k > 1 and step * (k - 1) > E.ROW_MAX then
    step = E.ROW_MAX / (k - 1)
  end
  return step, step / E.STEP
end

function VictoryRoadDeluxe.battle_bay_tournament_encount_place(i)
  local E = VictoryRoadDeluxe.battle_bay_tournament_loading_path
  local k = VictoryRoadDeluxe.battle_bay_tournament_encount_count()
  if E.joints == nil then
    E.joints = {}
    for j = 1, funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, E.NODE) or E.RETAIL do
      E.joints[j] = VictoryRoadDeluxe.battle_bay_tournament_crc(string.format("_atc_list%02d", j))
    end
  end
  local step, s = VictoryRoadDeluxe.battle_bay_tournament_encount_spacing(k)
  for j = 1, k do
    local x = E.MID + (j - 1 - (k - 1) / 2) * step
    local y = (j % 2 == 0) and -E.ZIG * s or 0
    VRFW.host.menu_command(VRFW.commands.NODE_POSITION, E.TELOP, i or 0, E.joints[j], 0, x)
    VRFW.host.menu_command(VRFW.commands.NODE_POSITION, E.TELOP, i or 0, E.joints[j], 1, y)
  end
  for _, m in ipairs(E.BACKDROP) do
    VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, E.TELOP, m, k == E.RETAIL, i or 0)
  end
  -- Joints past the count go off screen.
  for j = k + 1, #E.joints do
    VRFW.host.menu_command(VRFW.commands.NODE_POSITION, E.TELOP, i or 0, E.joints[j], 0, -10000)
    VRFW.host.menu_command(VRFW.commands.NODE_POSITION, E.TELOP, i or 0, E.joints[j], 1, 0)
  end
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_encount", "SetupParam", { around = function(setup_param, ...)
    VictoryRoadDeluxe.battle_bay_tournament_loading_path.k = nil
    return setup_param(...)
  end })
  Wrap("VictoryRoadDeluxe.battle_bay_tournament_encount", "OnSetupLayer", { around = function(setup, a1, a2, ...)
    local r = table.pack(setup(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_tournament_loading_path.TELOP then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_tournament_encount_place, a2)
      if not ok then
        VictoryRoadDeluxe.battle_bay_tournament_encount_log("error", tostring(err))
      end
    elseif a1 == VictoryRoadDeluxe.battle_bay_tournament_loading_path.NODE then
      local ok, err = pcall(function()
        local k = VictoryRoadDeluxe.battle_bay_tournament_encount_count()
        if (a2 or 0) >= k then
          funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, a1, a2 or 0, false)
          return
        end
        local _, s = VictoryRoadDeluxe.battle_bay_tournament_encount_spacing(k)
        if s < 1 then
          funcLuaMenuCommand(@crc:CMND_SET_LAYER_LOCAL_SCALE@, a1, s, s, 1, a2 or 0)
        end
        VictoryRoadDeluxe.battle_bay_tournament_encount_place(0)
      end)
      if not ok then
        VictoryRoadDeluxe.battle_bay_tournament_encount_log("error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })
end
