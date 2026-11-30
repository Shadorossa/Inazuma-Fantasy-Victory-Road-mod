-- Otherwise (the retail Players Universe scene) the retail answers.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
VictoryRoadDeluxe.InaRogue.welcome_scene = VictoryRoadDeluxe.InaRogue.welcome_scene or {}
do
  local S = VictoryRoadDeluxe.InaRogue.welcome_scene
  S.STATE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_STATE@
  S.BALLS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_WELCOME_BALLS@
  S.balls = nil

  function S.load()
    if S.balls ~= nil then
      return S.balls
    end
    S.balls = false
    local st = VRFW.host.command(S.STATE)
    local ok = st ~= nil
    if not (ok and type(st) == "number" and st == 1) then
      return S.balls
    end
    local t = VRFW.host.command(S.BALLS)
    local okb = t ~= nil
    if okb and type(t) == "table" and type(t[1]) == "number" then
      S.balls = t
    end
    return S.balls
  end

  VRFW.host.wrap("OnInit", function(prevInit)
    return function(...)
      prevInit(...)
      S.balls = nil
      S.load()
    end
  end)

  VRFW.host.wrap("SetBustupIconCharaId", function(prevBust)
    return function(a1, a2, ...)
      local b = type(funcLuaCommand) == "function" and S.load() or false
      if b then
        local i = math.floor(tonumber(a1) or 0)
        return prevBust(a1, b[2 + b[1] + i] or 0, ...)
      end
      return prevBust(a1, a2, ...)
    end
  end)

  VRFW.host.wrap("GetBustupIconRarityType", function(prev)
    return function(a1, ...)
      local b = type(funcLuaCommand) == "function" and S.load() or false
      if b then
        local i = math.floor(tonumber(a1) or 0)
        if i < 0 or i >= b[1] then
          return 0
        end
        return b[2 + i] or 0
      end
      return prev(a1, ...)
    end
  end)
end
