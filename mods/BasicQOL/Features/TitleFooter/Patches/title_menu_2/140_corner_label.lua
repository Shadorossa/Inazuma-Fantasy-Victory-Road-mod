-- BasicQOL title footer: the community corner label (retail «[Alt] Inazuma Post», a mod's community link) shows only
-- its key; its bar is hidden, its face stays (places in title_footer.toml). Opening it with the key or a click is the
-- game's / VRFW's, unchanged.
BasicQOL = BasicQOL or {}
if BasicQOL.corner_label == nil then
  local C = VRFW.commands
  local K = {
    LAYER = VRFW.crc32("title00_10_inazuma_post"),
    TEXT = VRFW.crc32("_text_inazumapost01"),
    BAR = VRFW.crc32("_inazumapost_base01"),
    KEY_TEXT = "BasicQOL.TitleCornerKey",
    -- After VRFW's community label fills the text (default priority 0).
    PRIORITY = 10,
  }
  BasicQOL.corner_label = K
  local log = VRFW.logger.new("BasicQOL corner_label")

  VRFW.host.on("title_menu_2", "OnOpenLayer", {
    id = "BasicQOL.corner_label",
    phase = "after",
    priority = K.PRIORITY,
    fn = function(_, layer, index)
      if layer ~= K.LAYER then
        return
      end
      local key = VRFW.host.text(K.KEY_TEXT)
      if type(key) ~= "string" or key == "" then
        log("text", K.KEY_TEXT, "missing: the corner label keeps its text")
      else
        VRFW.host.menu_command(C.SET_MENU_TEXT_STRING, K.LAYER, K.TEXT, key, index or 0)
      end
      VRFW.host.menu_command(C.SET_MESH_VISIBLE, K.LAYER, K.BAR, false, index or 0)
    end,
  })
end
