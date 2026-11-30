-- Free-match settings list
--@lib vrfw_block_helpers.lua#Wrap
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
VictoryRoadDeluxe.battle_bay_difficulty.FIRST_ROW = 1 -- the first row shown: the stadium
VictoryRoadDeluxe.battle_bay_difficulty.CURSOR = @crc:cursor@ --[[cursor: the attach of the list rows]]

-- the focus (and the cursor) on row `row` of the settings list
function VictoryRoadDeluxe.battle_bay_difficulty_focus_row(row)
  local L = VictoryRoadDeluxe.battle_bay_difficulty.OPTIONS
  local n = funcLuaMenuCommand(@crc:CMND_GET_CREATE_LAYER_NUM@, L)
  if type(n) ~= "number" or row >= n then
    return
  end
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, L, 0, false)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@ --[[focus look]], L, 0, @crc:Focus@, 2, @crc:button@)
  funcLuaMenuCommand(VRFW.commands.FOCUS_SET, L, row, true)
  funcLuaMenuCommand(@crc:CMND_PLAY_ANIME_TYPE@ --[[focus look]], L, row, @crc:Focus@, 0, @crc:button@)
  funcLuaMenuCommand(@crc:CMND_SET_CURSOR_LOCATOR@, L, VictoryRoadDeluxe.battle_bay_difficulty.CURSOR, row, n)
end

-- the difficulty row hidden, the focus on the first row shown
function VictoryRoadDeluxe.battle_bay_difficulty_hide_row()
  local L = VictoryRoadDeluxe.battle_bay_difficulty.OPTIONS
  funcLuaMenuCommand(@crc:CMND_SET_LAYER_VISIBLE@, L, 0, false)
  funcLuaMenuCommand(@crc:CMND_END_BLY_DETAIL_TITLE@ --[[click zone]], L, 0, false)
  VictoryRoadDeluxe.battle_bay_difficulty_focus_row(VictoryRoadDeluxe.battle_bay_difficulty.FIRST_ROW)
  VictoryRoadDeluxe.battle_bay_difficulty_log("match settings: the difficulty row hidden")
end

do
  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "OnOpenLayer", { around = function(open, a1, a2, ...)
    local r = table.pack(open(a1, a2, ...))
    if a1 == VictoryRoadDeluxe.battle_bay_difficulty.OPTIONS then
      local okn, n = VRFW.host.try_menu_command(@crc:CMND_GET_CREATE_LAYER_NUM@, a1)
      local ok, owned = pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
      if okn and type(n) == "number" and a2 == n - 1 and ok and owned ~= nil then
        local okh, err = pcall(VictoryRoadDeluxe.battle_bay_difficulty_hide_row)
        if not okh then
          VictoryRoadDeluxe.battle_bay_difficulty_log("match settings error", tostring(err))
        end
      end
    end
    return table.unpack(r, 1, r.n)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "OnChangeFocus", { around = function(change, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_difficulty.OPTIONS then
      local ok, owned = pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
      if ok and owned ~= nil and VRFW.focus.get(a1) == 0 then
        pcall(VictoryRoadDeluxe.battle_bay_difficulty_focus_row, VictoryRoadDeluxe.battle_bay_difficulty.FIRST_ROW)
        return
      end
    end
    return change(a1, a2, ...)
  end })

  Wrap("VictoryRoadDeluxe.battle_bay_draft_difficulty_free", "OnDecideFocus", { around = function(decide, a1, a2, ...)
    if a1 == VictoryRoadDeluxe.battle_bay_difficulty.OPTIONS and a2 == 0 then
      local ok, owned = pcall(VictoryRoadDeluxe.battle_bay_difficulty_owned)
      if ok and owned ~= nil then
        return
      end
    end
    return decide(a1, a2, ...)
  end })
end
