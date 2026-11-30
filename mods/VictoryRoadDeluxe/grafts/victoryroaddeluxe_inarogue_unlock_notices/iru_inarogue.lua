-- top-level locals (Message, Log) are in scope.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
do
  local RU = {
    NEWS = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RU_NEWS@,
    TEXT = {@crc:VictoryRoadDeluxe.InaRogue.unlock.notice@},   -- {1} = the name
  }
  local function in_coroutine()
    local co, main = coroutine.running()
    return co ~= nil and not main
  end
  function VictoryRoadDeluxe.InaRogue.unlock_announce(why)
    if not in_coroutine() or type(Message) ~= "function" then
      return 0
    end
    local r = table.pack(true, VRFW.host.command(RU.NEWS, 0))
    if not r[1] or type(r[2]) ~= "number" or r[2] <= 0 then
      return 0
    end
    local n = 0
    for i = 1, r[2] do
      local name = r[2 + i]
      if type(name) == "string" and name ~= "" then
        if type(Log) == "function" then
          Log("unlock notice", why, name)
        end
        Message(T(RU.TEXT, name))
        n = n + 1
      end
    end
    return n
  end
  if type(IRM.OpenMap) == "function" then
    local prev = IRM.OpenMap
    function IRM.OpenMap(...)
      VictoryRoadDeluxe.InaRogue.unlock_announce("map")
      return prev(...)
    end
  end
  if type(IRM.AfterMatch) == "function" then
    local prev = IRM.AfterMatch
    function IRM.AfterMatch(...)
      local r = table.pack(prev(...))
      VictoryRoadDeluxe.InaRogue.unlock_announce("after match")
      return table.unpack(r, 1, r.n)
    end
  end
end
