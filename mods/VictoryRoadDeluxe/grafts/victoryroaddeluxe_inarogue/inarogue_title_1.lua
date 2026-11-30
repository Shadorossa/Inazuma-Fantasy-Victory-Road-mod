VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.InaRogue = VictoryRoadDeluxe.InaRogue or {}
local rogue_title = {
  ROGUE = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,        -- () -> rogueSlot, active, returnSlot, rogueHasGame
  LAYER_VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
}

function VictoryRoadDeluxe.InaRogue.log(...)
  VRFW.logger.new("inarogue slot")(...)
end

-- Slot 4 is the loaded game.
rogue_title.in_rogue = nil
function VictoryRoadDeluxe.InaRogue.in_rogue_slot()
  if rogue_title.in_rogue == nil then
    local rs, act = VRFW.host.command(rogue_title.ROGUE)
    rogue_title.in_rogue = type(rs) == "number" and act == rs
  end
  return rogue_title.in_rogue
end

function VictoryRoadDeluxe.InaRogue.slot_changed()
  rogue_title.in_rogue = nil
end

-- every layer of the title stays hidden in INAROGUE's slot (OnOpenLayer hides each one as it opens)
function VictoryRoadDeluxe.InaRogue.hide_layer(layer)
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, layer) or 0
  for i = 0, math.max(n, 1) - 1 do
    funcLuaMenuCommand(rogue_title.LAYER_VISIBLE, layer, i, false)
  end
end

-- a base-game popup the title opens by itself (notices, tutorial pages, network invites) never runs in INAROGUE's slot
function VictoryRoadDeluxe.InaRogue.block_in_rogue_slot(name)
  local orig = _ENV[name]
  if type(orig) ~= "function" then
    return
  end
  _ENV[name] = function(...)
    if VictoryRoadDeluxe.InaRogue.in_rogue_slot() then
      return
    end
    return orig(...)
  end
  if type(VRFW) == "table" and type(VRFW.host) == "table" then VRFW.host.record_wrapper(_ENV[name], orig) end
end
