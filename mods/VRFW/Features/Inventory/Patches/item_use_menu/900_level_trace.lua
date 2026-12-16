if type(UpdateListItemGauge) == "function" then
  local retail_update_gauge = UpdateListItemGauge
  local logged = {}

  local function trace_level(handle)
    local level = funcLuaCommand(VRFW.commands.CHARA_STATUS, handle, 0)
    local exp = funcLuaCommand(VRFW.commands.CHARA_STATUS, handle, 5)
    local cap = funcLuaCommand(VRFW.commands.CHARA_STATUS, handle, 29)
    local need = funcLuaMenuCommand(VRFW.commands.LEVEL_EXP, handle, level)
    local pool = math.floor(handle / 0x1000) % 16
    if pool == 0 and level < cap and need > 0 then
      return
    end
    local line = string.format("VRFW item_use level trace: handle 0x%X pool %d level %d exp %d cap %d need %d",
      handle, pool, level, exp, cap, need)
    if not logged[line] then
      logged[line] = true
      funcLuaCommand(VRFW.commands.VRFW_LOG, line)
    end
  end

  function UpdateListItemGauge(layer, index, handle, focused, can_use)
    retail_update_gauge(layer, index, handle, focused, can_use)
    if focused == true and type(handle) == "number" and handle ~= 0 then
      pcall(trace_level, handle)
    end
  end
end
