-- lua_patch.scope: every (enables its plate wrap at load when wanted)

-- The header shows the player's own position badge on the screens that ask for it (personal_plate_menu,
-- equip_menu_select).
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.header_position == nil and type(rawget(_ENV, "UpdateCharaStatusPlateInfoByCharaStHdl")) == "function" then
  local P = {
    -- The header plate layers.
    LAYERS = {[VRFW.crc32("soccer11_04_formation_chara_status")] = true, [VRFW.crc32("soccer11_04_chara_status")] = true},
    wrapped = false,
  }
  VictoryRoadDeluxe.header_position = P

  -- Puts the player's own position badge on the header after the game filled it.
  function P.after_fill(layer, inst, hdl)
    if not P.LAYERS[layer] then
      return
    end
    local rows = type(VRFW.ui_plates) == "table" and VRFW.ui_plates.header_row or nil
    if rows == nil then
      return
    end
    local staff, icon = rows.natural(hdl)
    if staff == false and icon ~= nil then
      rows.badge(layer, inst or 0, icon)
    end
  end

  -- Wraps the header fill of this script once.
  function VictoryRoadDeluxe.enable_header_position()
    if P.wrapped then
      return
    end
    P.wrapped = true
    VRFW.host.wrap("UpdateCharaStatusPlateInfoByCharaStHdl", function(game_fill)
      return function(layer, inst, hdl, ...)
        local result = table.pack(game_fill(layer, inst, hdl, ...))
        pcall(P.after_fill, layer, inst, hdl)
        return table.unpack(result, 1, result.n)
      end
    end, {id = "VictoryRoadDeluxe.header_position"})
  end

  if VictoryRoadDeluxe.header_position_wanted then
    VictoryRoadDeluxe.enable_header_position()
  end
end
