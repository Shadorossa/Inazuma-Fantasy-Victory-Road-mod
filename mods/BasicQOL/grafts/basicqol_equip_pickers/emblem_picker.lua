-- BasicQOL emblem picker (docs/mods/basicqol.md, B3), the retail emblem screen equip_emblem_menu_list: the emblem
-- list as a full-width honeycomb of whole rows; under it the series tab row (the game's series, then the mods' emblem
-- tabs, VRFW emblem_tab, on the next pages), stepped with LB / RB over every tab, its pages turned with L2 / R2 as in the
-- character bank, and the info line: the focused emblem (its team and series; in a mod's tab the names the tab gives),
-- the emblem the team wears and «Desbloqueado: X / Y» of the open tab.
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
  NAMES = @crc:CMND_BASICQOL_EMBLEM_NAMES@,
  TOTAL = @crc:CMND_BASICQOL_EMBLEM_TOTAL@, ITEM_NAME = @crc:CMND_GET_ITEM_PARAM@, EMBLEM = VRFW.commands.SET_ICON_TEXTURE,
  TAB_NAMES = @crc:CMND_VRFW_EMBLEM_TAB_NAMES@,
}
-- The texts of the info line (Features/KitPicker/Pickers/equip_pickers_texts.toml).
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
  -- L2 / R2 (keyboard Q / E) turn the bar's page when it has more tabs than it holds, the game's series first and the
  -- mods' tabs after (VRFW's automatic tab pages); their prompts sit outside the LB / RB end caps.
  page_caps = { offset = 505 },
  -- A tile's emblem is asked for again only when its emblem changes: the engine applies it once its texture is in, and
  -- every tile asked again every frame (owner log 2026-12-05: ~27,000 traced emblem requests).
  keep_icons = true,
  -- The emblems the player does not have yet are tiles too, dimmed at their place (Scripts/picker_album.lua).
  missing = "emblem",
})

function Emblem.RULES.draw_icon(layer, instance, emblem)
  local tiles = VRFW.emblem_grid
  VRFW.host.menu_command(tiles.C.EMBLEM, layer, instance, tiles.ICON_MESH, tiles.ICON_TEX, emblem, 0)
end

function Emblem.RULES.is_worn(emblem)
  return CheckTeamDockEmblemEquip(Emblem.dock, emblem)
end

Emblem.screen = VRFW.equip_grid.attach(Emblem.OWNER, Emblem.RULES, function()
  BasicQOL.equip_pickers.ask_album(Emblem.RULES.missing)
  Emblem.dock = BasicQOL.equip_pickers.dock()
  Emblem.line, Emblem.missing_focus = nil, nil
  Emblem.crests = {}
end)

local function menu_command(...)
  return VRFW.host.menu_command(...)
end

-- The emblem each entry of the info line shows left of its text: { [instance] = emblem }.
Emblem.crests = {}

--- An entry's emblem at its setup and after each change; an entry without one (the unlocked count, an entry not filled
--- yet) hides the picture, whose placeholder is a white square. The game keeps a picture it already shows, and the
--- picture stays hidden until its texture is in (docs/framework/paint.md §4).
local function draw_crest(layer, instance)
  if layer ~= Emblem.INFO then
    return
  end
  local emblem = Emblem.crests[instance]
  if emblem ~= nil then
    menu_command(Emblem.C.EMBLEM, layer, instance, Emblem.ICON_MESH, Emblem.ICON_SLOT, emblem, 1)
  end
  menu_command(Emblem.C.MESH_VISIBLE, layer, Emblem.ICON_MESH, emblem ~= nil, instance)
end

VRFW.paint.every("BasicQOL.emblem_crest", draw_crest)

--- `emblem` (0 = none) beside the text of entry `instance`.
local function set_crest(instance, emblem)
  emblem = emblem ~= 0 and emblem or nil
  if Emblem.crests[instance] ~= emblem then
    Emblem.crests[instance] = emblem
    VRFW.paint.again(Emblem.INFO, instance)
  end
end

--- The info line's places (options.toml [config.emblem_picker], screen px, y down): { [instance] = { x, y } }; nil
--- (logged) when the config lacks one, and the line stays hidden.
function Emblem.places()
  local places = {}
  for instance, key in pairs({ [Emblem.FOCUSED] = "focused", [Emblem.WORN] = "worn", [Emblem.UNLOCKED] = "unlocked" }) do
    local x, y = VRFW.host.config(Emblem.MOD, "emblem_picker." .. key, "number")
    if type(y) ~= "number" then
      error("options.toml [config.emblem_picker] " .. key .. " must be [x, y]")
    end
    places[instance] = { x = x, y = y }
  end
  return places
end

--- A text of the menu text table in the game's language, its {1}, {2}... filled with `...`.
local function filled(text_name, ...)
  return VRFW.text_fold.fill_template(VRFW.host.text(text_name), ...)
end

--- The team (else the emblem item's own name) and the series of `emblem`; in a series' tab the team of the series
--- that wears it and the series.
local function names_of(emblem, tab)
  local team_text, series_text = 0, 0
  if tab ~= nil and tab.key ~= nil then
    team_text, series_text = VRFW.host.command(Emblem.C.TAB_NAMES, tab.key, emblem)
  end
  local names = VRFW.host.command(Emblem.C.NAMES, emblem, team_text or 0, series_text or 0)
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

--- The emblem the team of this screen wears. The retail emblem script names its reader GetTeamDockUniformId, but there
--- it reads the team set's emblem field (GET_TEAM_SET_INFO field 5; the kit screen's function of the same name reads
--- field 7, the kit): this is the emblem, never the kit (checked against the decompiled equip_emblem_menu_list).
local function worn_emblem()
  return GetTeamDockUniformId(Emblem.dock)
end

--- The info line state of this screen, made on its first update: the three instances placed and dressed.
function Emblem.open_line()
  local places = Emblem.places()
  if places == nil then
    return nil
  end
  local line = { focused = -1, named_tab = nil, worn = -1, shown = -1, tab = nil, news = nil }
  for instance, at in pairs(places) do
    menu_command(Emblem.C.POS, Emblem.INFO, at.x, -at.y, 0, instance)
    menu_command(Emblem.C.VISIBLE, Emblem.INFO, instance, true)
  end
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, false, Emblem.UNLOCKED)
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, true, Emblem.FOCUSED)
  menu_command(Emblem.C.TEXT_VISIBLE, Emblem.INFO, Emblem.LINE_TEXT, true, Emblem.WORN)
  menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.LINE_TEXT, filled(Emblem.TEXT_WORN), Emblem.WORN)
  return line
end

--- The info line after the retail focus update: the focused emblem, its team and series,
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
  -- the same emblem is named again in another tab: a mod's tab may give it other names
  if handle ~= line.focused or picker.current ~= line.named_tab then
    line.focused, line.named_tab = handle, picker.current
    local emblem = picker:item_of(handle)
    if picker:missing_item(handle) ~= nil then
      -- an emblem the player does not have yet: the retail code let go of its item and hid the entry
      menu_command(Emblem.C.VISIBLE, Emblem.INFO, Emblem.FOCUSED, true)
    end
    set_crest(Emblem.FOCUSED, emblem)
    if emblem ~= 0 then
      local team, series = names_of(emblem, picker.current)
      menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, team, Emblem.FOCUSED)
      menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.LINE_TEXT, series, Emblem.FOCUSED)
    end
  end
  -- The worn emblem and the list's count change only with the player's input (an equip, a tab, a filter) or a menu
  -- opening or closing (the sort / filter window): read again only when VRFW.input_news moved, never in a quiet frame
  -- (the engine calls this on every frame the focus rests).
  local news = VRFW.input_news.version()
  if news == line.news then
    return
  end
  line.news = news
  local worn = worn_emblem()
  if worn ~= line.worn then
    line.worn = worn
    set_crest(Emblem.WORN, worn)
    menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, (names_of(worn)), Emblem.WORN)
  end
  -- the player's own emblems: the list's rows less the ones he does not have yet
  local shown = (VRFW.host.menu_command(VRFW.equip_grid.C.LIST_COUNT, Emblem.RULES.list) or 0) - picker:missing_rows()
  if shown ~= line.shown or picker.current ~= line.tab then
    line.shown, line.tab = shown, picker.current
    local unlocked = filled(Emblem.TEXT_UNLOCKED, shown, tab_total(picker.current))
    menu_command(Emblem.C.SET_TEXT, Emblem.INFO, Emblem.NAME_TEXT, unlocked, Emblem.UNLOCKED)
  end
end

-- The retail code fills instance 0 of the info card on every focus; the info line follows it. An emblem the player does
-- not have yet is no inventory item: the retail code lets go of the one it held once, when the focus reaches it, and the
-- info line names it (the engine calls this on every frame the focus rests).
VRFW.host.wrap_once("UpdateItemEquipMenu", Emblem.OWNER, function(retail, handle)
  local picker = Emblem.screen.picker
  if picker ~= nil and picker:missing_item(handle) ~= nil then
    if handle ~= Emblem.missing_focus then
      Emblem.missing_focus = handle
      BasicQOL.equip_pickers.release_item(retail)
    end
  else
    Emblem.missing_focus = nil
    retail(handle)
  end
  Emblem.update_line(handle)
end)
