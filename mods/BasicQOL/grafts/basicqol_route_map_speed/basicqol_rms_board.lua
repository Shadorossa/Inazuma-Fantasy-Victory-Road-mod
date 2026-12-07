if VRFW.footer_prompts ~= nil then
  VRFW.footer_prompts.add({
    name = "BasicQOL.RouteMapSpeed",
    menu = "vs_route_town_menu",
    text = 2217037856,      -- menu_text of the game: the Players' Universe speed-up prompt
    icon = VRFW.menu_keys.GLYPH_FUNCR2,      -- <CMD_FUNCR2> (pad R2, keyboard E)
    command = @crc:CMD_FUNCR2@,   -- CMD_FUNCR2
    order = 100,
    when = @crc:CMND_BASICQOL_ROUTE_MAP_SPEED@,
  })
end
