-- lua_patch.scope: menus (the header's main icon is shown or hidden by retail and mod scripts of any menu that hosts the header)

-- BasicQOL header title place: the header's title texts start right of the main icon while it shows, at the layout's
-- own x while it is hidden ([config.header_title], docs/mods/basicqol.md «Compact header»). One rule for every header:
-- every show / hide of the icon is a CMND_SET_MESH_VISIBLE of its mesh, from SwapSoccerTopCommonHeaderMainIconTexture,
-- SetVisibleSoccerTopCommonHeaderMainIconTexture or a script's own call, so the titles move only then (no polling).
BasicQOL = BasicQOL or {}
if BasicQOL.header_title == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local HT = {
    OWNER = "BasicQOL.header_title",
    ICON = crc32("_icon_header_main_dmy01"),
    -- The title texts the header types with a main icon write (retail soccer_top_menu_inc).
    TITLES = { crc32("_text_sub_title02"), crc32("_text_sub_title05") },
    X_AXIS = 0,
    place = nil,          -- { icon = x, plain = x }, read once from [config.header_title]
  }
  BasicQOL.header_title = HT

  --- Internal: the two title x values (layout units) of [config.header_title] (an error names a missing one).
  function HT.places()
    if HT.place == nil then
      HT.place = { icon = VRFW.host.config("BasicQOL", "header_title.icon_x", "number"),
        plain = VRFW.host.config("BasicQOL", "header_title.plain_x", "number") }
    end
    return HT.place or nil
  end

  local function follow_icon(nxt, id, layer, mesh, on, inst, ...)
    local r = table.pack(nxt(id, layer, mesh, on, inst, ...))
    if mesh == HT.ICON and type(layer) == "number" then
      local place = HT.places()
      if place ~= nil then
        local x = on == true and place.icon or place.plain
        for _, node in ipairs(HT.TITLES) do
          VRFW.host.menu_command(C.NODE_POSITION, layer, inst or 0, node, HT.X_AXIS, x)
        end
      end
    end
    return table.unpack(r, 1, r.n)
  end
  VRFW.host.hook_command(C.SET_MESH_VISIBLE, follow_icon, HT.OWNER, {menu = true})
end
