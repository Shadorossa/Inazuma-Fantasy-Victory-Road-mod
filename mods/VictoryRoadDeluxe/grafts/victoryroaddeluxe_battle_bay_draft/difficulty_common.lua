--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_difficulty = {
  OWNED = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_OWNED@,
  START = @crc:CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_START@,
  GRID = @crc:vs01_43_enjoy_team_select_emblem_icon@,
  OPTIONS = @crc:vs01_21_room_setting_button@ --[[the 1 vs 1's match settings list: row 0 difficulty, 1 stadium, 2 BGM, 3 commentator]],
  index = nil,
}

function VictoryRoadDeluxe.battle_bay_logger(owner, name)
  owner.logger = owner.logger or VRFW.logger.new(name)
  return owner.logger
end

function VictoryRoadDeluxe.battle_bay_difficulty_log(...)
  VictoryRoadDeluxe.battle_bay_logger(VictoryRoadDeluxe.battle_bay_difficulty, "VictoryRoadDeluxe.battle_bay_difficulty")(...)
end

-- the owned difficulty index, nil = the player picks it (or the scripts did not answer yet)
function VictoryRoadDeluxe.battle_bay_difficulty_owned()
  local D = VictoryRoadDeluxe.battle_bay_difficulty
  if D.index == nil then
    local ok, v = VRFW.host.try_command(D.OWNED)
    if ok and type(v) == "number" then
      if v >= 0 then
        D.index = v
        VictoryRoadDeluxe.battle_bay_difficulty_log("owned by a mod: index " .. tostring(v) .. ", no difficulty asked")
      else
        D.index = false
      end
    end
  end
  if D.index == false then
    return nil
  end
  return D.index
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_common", "OnInit", { around = function(init, ...)
    local r = table.pack(init(...))
    pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_common", "GetSelectDifficultyIdx", { around = function(getter, ...)
    local ok, owned = pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
    if ok and owned ~= nil then
      return owned
    end
    return getter(...)
  end })
end
