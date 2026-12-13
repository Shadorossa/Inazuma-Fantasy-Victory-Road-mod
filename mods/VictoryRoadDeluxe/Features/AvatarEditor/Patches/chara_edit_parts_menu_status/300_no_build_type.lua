-- Avatar editor › Estadísticas without the «Tipo de configuración» row (../../avatar_editor.toml keeps two rows of
-- avatar01_50_text_item): the memo box under the rows (avatar01_46_memo_text_3_line, the focused row's help) moves up
-- by one row, into the place the type row left, so the panel has no hole. The row step is read from the two rows'
-- screen places when the memo box opens (an event, once per open); the box moves only when it is below the rows.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VRFW.host ~= nil and VictoryRoadDeluxe.avatar_no_build_type == nil then
  local A = {
    STEM = "chara_edit_parts_menu_status",
    ROW = VRFW.crc32("avatar01_50_text_item"),
    MEMO = VRFW.crc32("avatar01_46_memo_text_3_line"),
    TYPE_ROW = 2,        -- the retail instance of the type row, the one the count of two leaves out
    base = nil,          -- the memo box's own local place { x, y, z }, read at its first open in this VM
  }
  VictoryRoadDeluxe.avatar_no_build_type = A
  local C = VRFW.commands
  local Log = VRFW.logger.new("VictoryRoadDeluxe avatar_editor")

  local function global_y(layer, idx)
    local _, y = VRFW.host.menu_command(C.LAYER_GLOBAL_POSITION, layer, idx)
    return type(y) == "number" and y or nil
  end

  local function close_gap()
    local y0, y1, ym = global_y(A.ROW, 0), global_y(A.ROW, 1), global_y(A.MEMO, 0)
    if y0 == nil or y1 == nil or ym == nil then
      Log("memo box not moved: row or box place unknown")
      return
    end
    local step = y1 - y0                        -- y up: negative when the rows go down the screen
    local below = (step < 0 and ym < y1) or (step > 0 and ym > y1)
    if step == 0 or not below then
      Log("memo box not moved: not below the rows", y0, y1, ym)
      return
    end
    if A.base == nil then
      local x, y, z = VRFW.host.menu_command(C.GET_LAYER_LOCAL_POS, A.MEMO, 0)
      if type(x) ~= "number" or type(y) ~= "number" then
        Log("memo box not moved: its local place unknown")
        return
      end
      A.base = { x, y, type(z) == "number" and z or 0 }
    end
    VRFW.host.menu_command(C.SET_LAYER_LOCAL_POS, A.MEMO, A.base[1], A.base[2] - step, A.base[3], 0)
  end

  -- The retail redraw of the edit window (OnUpdateLayer) still draws the type row: UpdateBuildTypeItem(value, 2) writes
  -- its texts on instance 2 and applies the same stored type again. The row is never made, so that call is skipped whole:
  -- no text on a missing instance, and the avatar's stored type stays as it was.
  VRFW.host.on(A.STEM, "UpdateBuildTypeItem", { id = "VictoryRoadDeluxe.avatar_no_build_type.row", phase = "around",
    fn = function(nxt, value, row, ...)
      if row == A.TYPE_ROW then return end
      return nxt(value, row, ...)
    end })

  VRFW.host.on(A.STEM, "OnOpenLayer", { id = "VictoryRoadDeluxe.avatar_no_build_type.memo", phase = "after",
    fn = function(_, layer, idx)
      if layer == A.MEMO and (idx or 0) == 0 then
        local ok, err = pcall(close_gap)
        if not ok then Log("memo box move failed", tostring(err)) end
      end
    end })
end
