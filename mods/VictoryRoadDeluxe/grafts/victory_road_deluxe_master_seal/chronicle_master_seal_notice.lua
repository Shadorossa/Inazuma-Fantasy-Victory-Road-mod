VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.master_seal = VictoryRoadDeluxe.master_seal or {
  KEY = "VictoryRoadDeluxe.Item.Master_Seal",
  TEXT = @crc:victory_road_deluxe_master_seal_obtained@,           -- menu_text
  SE = @crc:CMND_SND_PLAY_SE@, SE_GET = @crc:sy0003@,   -- the board's message sound
  PENDING = "victory_road_deluxe_master_seal_pending", -- the game parameter that holds an unshown notice; it outlives a board re-created before the notice shows (an open event's map change, a trigger's event)
  before = false,
  pending = nil,               -- nil until this board read the parameter
  co = nil,                    -- the notice's coroutine while its window is up
}
local Seal = VictoryRoadDeluxe.master_seal

function Seal.owned()
  if type(VRFW.copies) ~= "table" then
    return false
  end
  VRFW.copies.reset()
  local ok, owned = pcall(VRFW.copies.owned, Seal.KEY)
  return ok and owned == true
end

-- The notice window, from the notice's coroutine (VRFW.question waits for the window).
function Seal.show()
  VRFW.host.command(Seal.SE, Seal.SE_GET)
  VRFW.question.notice(Seal.TEXT)
end

if VRFW.host ~= nil then
  local stem = "vs_route_town_menu"
  local id = "VictoryRoadDeluxe.master_seal"
  VRFW.host.on(stem, "VRFW.route_board.clear", {id = id, phase = "before", fn = function(c)
    Seal.before = c ~= nil and c.ok == true and Seal.owned()
  end})
  VRFW.host.on(stem, "VRFW.route_board.cleared", {id = id, phase = "after", fn = function(r, c)
    if not Seal.before and Seal.owned() and VRFW.copies.slot_ok() then
      Seal.pending = true
      VRFW.param.replace(Seal.PENDING, 1)
    end
    Seal.before = true
  end})
  -- frame-calls: reads the pending parameter once per board; the busy checks run only while a notice is pending, the coroutine only while its window is up
  VRFW.host.on(stem, "PreStep", {id = id, phase = "after", fn = function()
    if Seal.co ~= nil then
      coroutine.resume(Seal.co)
      if coroutine.status(Seal.co) == "dead" then
        Seal.co = nil
      end
      return
    end
    if Seal.pending == nil then
      Seal.pending = VRFW.param.has(Seal.PENDING)
    end
    if not Seal.pending or VRFW.route_board == nil or VRFW.route_board.L.n21 ~= 0 then
      return
    end
    if BrightIsFade() or MenuIsFade() or VRFW.host.command(VRFW.question.BUSY) == true then
      return
    end
    Seal.pending = false
    VRFW.param.clear(Seal.PENDING)
    Seal.co = coroutine.create(Seal.show)
    coroutine.resume(Seal.co)
  end})
end
