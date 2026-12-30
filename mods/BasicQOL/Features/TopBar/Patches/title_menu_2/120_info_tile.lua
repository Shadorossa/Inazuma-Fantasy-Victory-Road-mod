-- BasicQOL title info tile: when VRFW serves «Guardar» on the lower row, «Información» leaves that row, and its blue
-- "!" with it.
BasicQOL = BasicQOL or {}
if BasicQOL.info_tile == nil then
  local C = VRFW.commands
  local I = {
    NEW_ICON = VRFW.crc32("cmn01_13_new_icon_middle"),
    -- The retail title item «Información» in the lower row list.
    INFO_ITEM = 8,
    -- The new-icon instance the retail opens on the information tile.
    INFO_INSTANCE = 2,
    -- The lower row position of «Guardar» when VRFW moved it there (CMND_VRFW_MM_STATE, 10th value), counted in the
    -- game's own row: without the buttons the mods declare first (14th value), with the ones they hide (15th value).
    SAVE_POSITION = 2,
    removed = false,
  }
  BasicQOL.info_tile = I
  local log = VRFW.logger.new("BasicQOL info_tile")

  -- True when the title got the Mods row and «Guardar» sits on the freed place.
  local function save_moved()
    local state = table.pack(VRFW.host.command(C.VRFW_MM_STATE))
    local save, own = tonumber(state[10]), (tonumber(state[14]) or 0) - (tonumber(state[15]) or 0)
    return state[1] == 1 and save ~= nil and save - own == I.SAVE_POSITION
  end

  VRFW.host.on("title_menu_2", "@edit", {
    id = "BasicQOL.info_tile",
    fn = function(L)
      local lower = L.t4
      if type(lower) ~= "table" or not save_moved() then
        log("lower row kept as served (no «Guardar» on the freed place)")
        return
      end
      for i = #lower, 1, -1 do
        if lower[i] == I.INFO_ITEM then
          table.remove(lower, i)
          I.removed = true
        end
      end
      log("«Información» out of the lower row,", #lower, "tiles left")
    end,
  })

  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "BasicQOL.info_tile.new_icon",
    phase = "after",
    fn = function(_, a1, a2)
      if I.removed and a1 == I.NEW_ICON and a2 == I.INFO_INSTANCE then
        VRFW.host.menu_command(C.SET_LAYER_VISIBLE, a1, a2, false)
      end
    end,
  })
end
