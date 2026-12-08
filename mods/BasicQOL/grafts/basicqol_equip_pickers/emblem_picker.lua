-- BasicQOL emblem picker (docs/mods/basicqol.md, B3), the retail emblem screen equip_emblem_menu_list: the emblem
-- list as a full-width honeycomb of whole rows; under it the series tab row (the game's series, then the mods' emblem
-- tabs, VRFW emblem_tab), stepped with LB / RB over every tab, and the info line: the focused emblem (its team and
-- series), the emblem the team wears and «Desbloqueado: X / Y» of the open tab.
BasicQOL = BasicQOL or {}
BasicQOL.emblem_picker = BasicQOL.emblem_picker or {}
local Emblem = BasicQOL.emblem_picker

Emblem.OWNER = "BasicQOL.emblem_picker"
Emblem.MOD = "BasicQOL"
-- The retail info card, three instances on the info line (Interface/Menus/equip_pickers/emblem.toml): 0 the focused emblem
-- (the retail code fills it), 1 the worn emblem, 2 the unlocked count (its name text alone).
Emblem.INFO = @crc:team06_03_emblem_info@
Emblem.FOCUSED, Emblem.WORN, Emblem.UNLOCKED = 0, 1, 2
Emblem.NAME_TEXT = @crc:_text_emblem01@
Emblem.LINE_TEXT = @crc:_text_detail01@
Emblem.ICON_MESH = @crc:_icon_emblem_dmy01@
Emblem.ICON_SLOT = @crc:icon_emblem_dmy01@
Emblem.C = {
  POS = @crc:CMND_SET_LAYER_LOCAL_POS@, VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@, SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,
  TEXT_VISIBLE = VRFW.commands.TEXT_VISIBLE, MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@,
  CONFIG_GET = @crc:CMND_VRFW_CONFIG_GET@, NAMES = @crc:CMND_BASICQOL_EMBLEM_NAMES@,
  TOTAL = @crc:CMND_BASICQOL_EMBLEM_TOTAL@, ITEM_NAME = @crc:CMND_GET_ITEM_PARAM@, EMBLEM = VRFW.commands.SET_ICON_TEXTURE,
}
-- The texts of the info line (Framework/Texts/equip_pickers.toml).
Emblem.TEXT_WORN = "BasicQOL.emblem_worn"
Emblem.TEXT_UNLOCKED = "BasicQOL.emblem_unlocked"
Emblem.dock = 0

Emblem.RULES = BasicQOL.equip_pickers.rules({
  log_tag = "BasicQOL emblem grid:",
  item_word = "emblems",
  stem = "equip_emblem_menu_list",
  menu = @crc:equip_emblem_menu@,
  list = @crc:team06_01_emblem_list@,
  item = @crc:team06_02_emblem_list_item@,
  tabs_command = @crc:CMND_BASICQOL_EMBLEM_TABS@,
  -- The grid's tiles a row and rows shown (Features/KitPicker/Pickers/emblem.toml: mLineNum, mViewNum of
  -- basicqol_emblem_grid).
  view = { columns = 18, rows = 6 },
  -- The tabs mods declare follow the game's series; a mod tab selects its emblem set in the framework's list filter.
  mod_tabs = { list_command = @crc:CMND_VRFW_EMBLEM_TABS@, select_command = @crc:CMND_VRFW_EMBLEM_TAB_SELECT@ },
  -- LB / RB (keyboard Z / C) step through every tab (Interface/Menus/equip_pickers/emblem.toml binds them on the list layer).
  tab_keys = { previous = @crc:BasicQOL.emblem_tab_previous@, next = @crc:BasicQOL.emblem_tab_next@ },
  -- A tile's emblem is asked for again only when its emblem changes: the engine applies it once its texture is in, and
  -- every tile asked again every frame (owner log 2026-12-05: ~27,000 traced emblem requests).
  keep_icons = true,
})

function Emblem.RULES.draw_icon(layer, instance, emblem)
  local tiles = VRFW.emblem_grid
  VRFW.host.menu_command(tiles.C.EMBLEM, layer, instance, tiles.ICON_MESH, tiles.ICON_TEX, emblem, 0)
end

function Emblem.RULES.is_worn(emblem)
  return CheckTeamDockEmblemEquip(Emblem.dock, emblem)
end

Emblem.screen = VRFW.equip_grid.attach(Emblem.OWNER, Emblem.RULES, function()
  Emblem.dock = BasicQOL.equip_pickers.dock()
  Emblem.line = nil
end)

local function menu_command(...)
  return VRFW.host.menu_command(...)
end

--- The info line's places (options.toml [config.emblem_picker], screen px, y down): { [instance] = { x, y } }; nil
--- (logged) when the config lacks one, and the line stays hidden.
function Emblem.places()
  local places = {}
  for instance, key in pairs({ [Emblem.FOCUSED] = "focused", [Emblem.WORN] = "worn", [Emblem.UNLOCKED] = "unlocked" }) do
    local x, y = VRFW.host.command(Emblem.C.CONFIG_GET, Emblem.MOD, "emblem_picker." .. key)
    if type(x) ~= "number" or type(y) ~= "number" then
      VRFW.logger.new("BasicQOL emblem info:")("options.toml [config.emblem_picker] " .. key .. " missing: no info line")
      return nil
    end
    places[instance] = { x = x, y = y }
  end
  return places
end

--- A text of the menu text table in the game's language, its {1}, {2}... filled with `...`.
local function filled(text_name, ...)
  return VRFW.text_fold.fill_template(VRFW.host.text(text_name), ...)
end

--- The team (else the emblem item's own name) and the series of `emblem`.
local function names_of(emblem)
  local names = VRFW.host.command(Emblem.C.NAMES, emblem)
  local team = type(names) == "table" and names.team or nil
  local series = type(names) == "table" and names.series or nil
  if type(team) ~= "string" or team == "" then
    team = VRFW.host.command(Emblem.C.ITEM_NAME, emblem, 0)
  end
  return type(team) == "string" and team or "", type(series) == "string" and series or ""
end

--- The emblems the open tab has in the game: a series tab its series, «Todos» every emblem, a mod tab its own set.
local function tab_total(tab)
  if tab == nil then
    return 0
  end
  if tab.key ~= nil then
    return tab.count or 0
  end
  return VRFW.host.command(Emblem.C.TOTAL, tab.series_type or 0) or 0
end

--- The info line state of this screen, made on its first update: the three instances placed and dressed.
function Emblem.open_line()
  local places = Emblem.places()
  if places == nil then
    return nil
  end
  local line = { focused = -1, worn = -1, shown = -1, tab = nil }
  for instance, at in pairs(places) do
    menu_command(Emblem.C.POS, Emblem.INFO, at.x, -at.y, 0, instance)
    menu_command(Emblem.C.VISIBLE, Emblem.INFO, instance, true)
  end
  menu_command(Emblem.C.MESH_VISIBLE, Emblem.INFO, Emblem.ICON_MESH, false, Emblem.UNLOCKED)
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, false, Emblem.UNLOCKED)
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, true, Emblem.FOCUSED)
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, true, Emblem.WORN)
  menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.LINE_TEXT, filled(Emblem.TEXT_WORN), Emblem.WORN)
  return line
end

--- The info line after the retail focus update: the focused emblem's team and series (the retail code drew its icon),
--- the worn emblem when it changed, the unlocked count when the shown list or the tab changed.
function Emblem.update_line(handle)
  local picker = Emblem.screen.picker
  if picker == nil then
    return
  end
  if Emblem.line == nil then
    Emblem.line = Emblem.open_line() or false     -- false: the config lacks a place, the line stays hidden
  end
  local line = Emblem.line
  if not line then
    return
  end
  if handle ~= line.focused then
    line.focused = handle
    local emblem = handle ~= 0 and VRFW.host.command(VRFW.equip_grid.C.ITEM_ID, handle, 0) or 0
    if emblem ~= 0 then
      local team, series = names_of(emblem)
      menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, team, Emblem.FOCUSED)
      menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.LINE_TEXT, series, Emblem.FOCUSED)
    end
  end
  local worn = GetTeamDockUniformId(Emblem.dock)
  if worn ~= line.worn then
    line.worn = worn
    menu_command(Emblem.C.EMBLEM, Emblem.INFO, Emblem.WORN, Emblem.ICON_MESH, Emblem.ICON_SLOT, worn, 1)
    menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, (names_of(worn)), Emblem.WORN)
  end
  local shown = VRFW.host.menu_command(VRFW.equip_grid.C.LIST_COUNT, Emblem.RULES.list) or 0
  if shown ~= line.shown or picker.current ~= line.tab then
    line.shown, line.tab = shown, picker.current
    local unlocked = filled(Emblem.TEXT_UNLOCKED, shown, tab_total(picker.current))
    menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, unlocked, Emblem.UNLOCKED)
  end
end

-- The retail code fills instance 0 of the info card on every focus; the info line follows it.
VRFW.host.wrap_once("UpdateItemEquipMenu", Emblem.OWNER, function(retail, handle)
  retail(handle)
  Emblem.update_line(handle)
end)
