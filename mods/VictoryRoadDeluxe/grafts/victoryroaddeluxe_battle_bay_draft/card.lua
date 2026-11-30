-- The Modes hub's Draft card on the Campaign grid: the top menu (graft victoryroaddeluxe_battle_bay_daily_challenge) sets
-- a menu parameter when the card's press goes on to a new Campaign; this grid takes it at OnInit and, once the grid takes
-- input, decides the Draft tile itself (the Draft screen opens as when the player decides it). When the Draft tile is not
-- on the shown page the grid stays as it opened.
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_draft_card = {
  GO = @crc:victoryroaddeluxe_battle_bay_draft_card_go@,
  -- the Steps the grid may take to take input before the card gives up, and the Steps it waits afterwards
  MOST_STEPS = 300,
  SETTLE_STEPS = 20,
  steps = nil,
}

-- The grid tile holding the Draft team on the shown page, nil when none.
function VictoryRoadDeluxe.battle_bay_draft_card_tile()
  local B = VictoryRoadDeluxe.battle_bay_draft
  local count = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, B.GRID) or 0
  for tile = 0, count - 1 do
    local ok, mine = pcall(VictoryRoadDeluxe.battle_bay_draft_is_slot, tile)
    if ok and mine then
      return tile, count
    end
  end
  return nil, count
end

-- Each Step while the card waits: the grid ready, the Draft tile focused and decided.
function VictoryRoadDeluxe.battle_bay_draft_card_step()
  local C = VictoryRoadDeluxe.battle_bay_draft_card
  local B = VictoryRoadDeluxe.battle_bay_draft
  C.steps = C.steps + 1
  if C.steps > C.MOST_STEPS then
    C.steps = nil
    VictoryRoadDeluxe.battle_bay_draft_log("Draft card: the grid did not take input in", C.MOST_STEPS, "Steps: the grid stays")
    return
  end
  if C.steps < C.SETTLE_STEPS or B.mode ~= nil or B.filterCo ~= nil
    or funcLuaMenuCommand(@crc:CMND_IS_CTRL_FOCUS_ACTIVE@, B.GRID) ~= true or funcLuaCommand(@crc:CMND_BRIGHT_IS_FADE@) == true then
    return
  end
  C.steps = nil
  local tile, count = VictoryRoadDeluxe.battle_bay_draft_card_tile()
  if tile == nil then
    VictoryRoadDeluxe.battle_bay_draft_log("Draft card: no Draft tile among the", count, "tiles shown: the grid stays")
    return
  end
  funcLuaMenuCommand(@crc:CMND_SET_ENABLE_CTRL_FOCUS@, B.GRID, true)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, B.GRID, tile, true)
  funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, B.GRID, B.GRID_CURSOR, tile, count)
  VictoryRoadDeluxe.battle_bay_draft_log("Draft card: the Draft tile", tile, "decided")
  VictoryRoadDeluxe.battle_bay_draft_start(tile)
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_card", "OnInit", { around = function(init, ...)
    local C = VictoryRoadDeluxe.battle_bay_draft_card
    C.steps = VRFW.param.take(C.GO) ~= nil and 0 or nil
    if C.steps ~= nil then
      VictoryRoadDeluxe.battle_bay_draft_log("Draft card: the grid decides the Draft tile once it takes input")
    end
    return init(...)
  end })

  -- frame-calls: asks the grid only while the Draft card handover waits (C.steps set, at most MOST_STEPS Steps); idle frames call nothing
  Wrap("VictoryRoadDeluxe.battle_bay_draft_card", "Step", { around = function(step, ...)
    local r = table.pack(step(...))
    if VictoryRoadDeluxe.battle_bay_draft_card.steps ~= nil then
      local ok, err = pcall(VictoryRoadDeluxe.battle_bay_draft_card_step)
      if not ok then
        VictoryRoadDeluxe.battle_bay_draft_card.steps = nil
        VictoryRoadDeluxe.battle_bay_draft_log("Draft card: error", tostring(err))
      end
    end
    return table.unpack(r, 1, r.n)
  end })
end
