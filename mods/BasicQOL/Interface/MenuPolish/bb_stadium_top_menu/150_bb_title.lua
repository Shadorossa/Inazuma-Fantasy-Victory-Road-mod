-- BasicQOL Battle Bay title: the hub's header keeps only its logo; the retail sub-title text is cleared each time the
-- retail writes it.
BasicQOL = BasicQOL or {}
if BasicQOL.bb_title == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local T = {
    HEADER = crc32("mainmenu90_01_header"),
    TITLE = crc32("_text_sub_title02"),
    dirty = true,
  }
  BasicQOL.bb_title = T

  VRFW.host.hook_command(C.SET_MENU_TEXT_STRING, function(nxt, id, layer, node, ...)
    if layer == T.HEADER and node == T.TITLE then
      T.dirty = true
    end
    return nxt(id, layer, node, ...)
  end, "BasicQOL.bb_title", { menu = true })

  -- frame-calls: writes the title only when T.dirty is set by the text hooks; idle frames call nothing
  VRFW.host.wrap("Step", function(step)
    return function(...)
      local r = table.pack(step(...))
      if T.dirty then
        T.dirty = false
        -- Past the hooks: this write must not mark the title dirty again.
        VRFW.host.real_menu_command(C.SET_MENU_TEXT_STRING, T.HEADER, T.TITLE, "", 0)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "BasicQOL.bb_title.Step" })
end
