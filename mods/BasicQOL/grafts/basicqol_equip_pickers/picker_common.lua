-- BasicQOL equip pickers (docs/mods/basicqol.md, B3): what the kit, emblem and tactics pickers share.
BasicQOL = BasicQOL or {}
BasicQOL.equip_pickers = BasicQOL.equip_pickers or {}
local Pickers = BasicQOL.equip_pickers

-- The pickers' own atlas (Interface/Images/equip_pickers/image.toml), named by its game path.
Pickers.ART = "#/menu/102_team/basicqol_picker_art/basicqol_picker_art.g4tx"

--- The rules of VRFW.equip_grid the pickers share, with the screen's own fields `own` added.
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

--- The items of picker `kind` ("kit", "emblem", "tactic") the player does not have yet show as dimmed tiles (VRFW.equip_grid
--- rules.missing): the picker's album is handed to VRFW once (Scripts/picker_album.lua); before the retail OnInit.
function Pickers.ask_album(kind)
  VRFW.host.command(@crc:CMND_BASICQOL_PICKER_ALBUM@, kind)
end

--- The retail screen (its UpdateItemEquipMenu, `retail`) lets go of the item it holds, for a tile of an item the player
--- does not have yet. Its call with no item means an empty list and shows the list's empty mark (the big folder behind
--- the grid): hidden again at once, the list is not empty.
function Pickers.release_item(retail)
  retail(0)
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, @crc:cmn01_40_list_base_empty@, 0, false)
end

--- The dock the screen equips (0 when the parameter is not set); read before the retail OnInit.
function Pickers.dock()
  if VRFW.host.command(VRFW.commands.PARAM_HAS, VRFW.menu_keys.LINEUP_TEAM_SET) then
    return VRFW.host.command(VRFW.commands.PARAM_GET, VRFW.menu_keys.LINEUP_TEAM_SET) or 0
  end
  return 0
end
