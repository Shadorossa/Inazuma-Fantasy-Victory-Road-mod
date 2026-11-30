-- BasicQOL equip pickers (docs/mods/basicqol.md, B3): what the kit picker and the emblem picker share.
BasicQOL = BasicQOL or {}
BasicQOL.equip_pickers = BasicQOL.equip_pickers or {}
local Pickers = BasicQOL.equip_pickers

-- The pickers' own atlas (Interface/Images/equip_pickers/image.toml), named by its game path.
Pickers.ART = "#/menu/102_team/basicqol_picker_art/basicqol_picker_art.g4tx"
-- The retail parameter that names the dock an equip screen equips.
Pickers.DOCK_PARAM = 3357163798

--- The rules of VRFW.equip_grid both pickers share, with the screen's own fields `own` added.
function Pickers.rules(own)
  local rules = {
    -- the grey hex of the items the team does not wear and the fade bands over the grid's edges
    art = VRFW.crc32(Pickers.ART),
    fade_top = @crc:basicqol_picker_fade_top@,
    fade_bottom = @crc:basicqol_picker_fade_bottom@,
    plate_other = @crc:basicqol_picker_hex_grey@,
    -- the colour preset of the grid object (Interface/Menus/equip_pickers), tinted with the theme's background
    fade_colour = @crc:basicqol_picker_fade@,
    -- The retail help line is not part of the pickers: the grid runs under the footer prompts.
    hidden_layers = { @crc:mainmenu90_05_content_guide_line01@ },
  }
  for key, value in pairs(own) do
    rules[key] = value
  end
  return rules
end

--- The dock the screen equips (0 when the parameter is not set); read before the retail OnInit.
function Pickers.dock()
  if VRFW.host.command(VRFW.commands.PARAM_HAS, Pickers.DOCK_PARAM) then
    return VRFW.host.command(VRFW.commands.PARAM_GET, Pickers.DOCK_PARAM) or 0
  end
  return 0
end
