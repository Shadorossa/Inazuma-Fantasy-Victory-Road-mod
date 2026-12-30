-- BasicQOL Special Tactics picker (docs/mods/basicqol.md, B3), the list of the retail tactics screen
-- (equip_tactics_menu_list): every tactic as a tile of a honeycomb, the ones the team wears with the worn plate and the
-- tick, the ones the player does not have yet dimmed. The retail info panel shows the focused tactic, his or not; Accept
-- equips it (the retail code) or tells how to get it. Under the grid the line «Unlocked: X / Y»; one key leaves only the
-- player's own tactics.
BasicQOL = BasicQOL or {}
BasicQOL.tactic_picker = BasicQOL.tactic_picker or {}
local Tactic = BasicQOL.tactic_picker

Tactic.OWNER = "BasicQOL.tactic_picker"
Tactic.STEM = "equip_tactics_menu_list"
Tactic.GUIDE_LINE = @crc:mainmenu90_05_content_guide_line01@   -- the retail help line, shared with the slots' screen
Tactic.LINE = @crc:basicqol_tactic_line@                        -- the line under the grid (Pickers/tactic.toml)
Tactic.TITLE_NODE, Tactic.COUNT_NODE = @crc:_text_emblem01@, @crc:_text_detail01@
Tactic.TITLE_TEXT = 2042620756                                  -- the game's own text «Special Tactics»
Tactic.COUNT_TEXT = "BasicQOL.emblem_unlocked"
Tactic.FILTER_KEY = @crc:BasicQOL.tactic_filter@
Tactic.ICONS = VRFW.crc32("#/menu/200_icon/13_icon_tactics/icon_tactics.g4tx")
-- What CMND_GET_SPECIAL_TACTICS_INFO answers of a tactic: its icon's sprite, and whether some matches forbid it.
Tactic.INFO_ICON, Tactic.INFO_FORBIDDEN = 5, 10
Tactic.C = {
  INFO = VRFW.commands.GET_SPECIAL_TACTICS_INFO, ITEM_INFO = @crc:CMND_GET_SPECIAL_TACTICS_ITEM_INFO@,
  VISIBLE = @crc:CMND_SET_LAYER_VISIBLE@,
  MESH_VISIBLE = @crc:CMND_SET_MESH_VISIBLE@, SET_TEXT = @crc:CMND_SET_MENU_TEXT_STRING@, SOUND = 1917805374,
}
Tactic.FILTER_SOUND = 3848881948
-- The retail script's locals (Framework/Profiles, equip_tactics_menu_list.Host): the tactic of each slot, the tactic
-- Accept equips, and the kind of match the screen was opened for (1 = one that forbids some tactics).
Tactic.SLOTS, Tactic.CHOSEN, Tactic.MODE, Tactic.STRICT_MODE = "t", "n2", "n6", 1
-- The retail info panel and its pitch drawing.
Tactic.PANEL, Tactic.PITCH = @crc:team03_02_tactics_info_win_large@, @crc:team03_03_geoglyph_map@
-- The footer: the game's own «Filter» prompts and Accept. The dock's menu holds the button guide of this screen.
Tactic.PROMPT = {
  all = { text = 773924788, icon = 3490679554, command = @crc:CMD_FUNC1@ },
  own = { text = 2493238543, icon = 2019582706, command = @crc:CMD_FUNC1@ },
  equip = { text = 1847312674, icon = VRFW.menu_keys.GLYPH_ENTER, command = @crc:CMD_ENTER@ },
  how_to_get = { text = @crc:vrfw_how_to_get_title@, icon = VRFW.menu_keys.GLYPH_ENTER, command = @crc:CMD_ENTER@ },
  preview = { text = @crc:basicqol_tech_preview@, icon = @crc:basicqol_tech_preview_key@, command = @crc:CMD_BASICQOL_TECH_PREVIEW@ },
}

Tactic.RULES = BasicQOL.equip_pickers.rules({
  log_tag = "BasicQOL tactics grid:",
  item_word = "tactics",
  stem = Tactic.STEM,
  menu = @crc:equip_tactics_menu@,
  list = @crc:team06_01_tactics_list@,
  item = @crc:team03_05_tactics_list_item@,
  -- The grid's tiles a row and rows shown (Pickers/tactic.toml: mLineNum, mViewNum of basicqol_tactic_grid).
  view = { columns = 11, rows = 8 },
  -- The retail list has one tab: its bar is not drawn. The help line is hidden while the grid is up (Tactic.enter).
  hidden_layers = { @crc:cmn06_01_list_tab_attach@, @crc:cmn06_20_list_tab_item@ },
  accept_command = 4067673008,
  keep_icons = true,
  missing = "tactic",
})

local function menu_command(...)
  return VRFW.host.menu_command(...)
end

-- The tactic each item gives, asked once per item (game data): the tiles hold items (ht…), while the team's slots, the
-- info panel and CMND_GET_SPECIAL_TACTICS_INFO take the tactic (wht…). 0 for an item that gives none.
Tactic.of_item = {}
function Tactic.tactic_of(item)
  local tactic = Tactic.of_item[item]
  if tactic == nil then
    local ok, id = VRFW.host.command(Tactic.C.ITEM_INFO, item, 0)
    tactic = ok == true and type(id) == "number" and id or 0
    Tactic.of_item[item] = tactic
  end
  return tactic
end

function Tactic.RULES.draw_icon(layer, instance, item)
  local tiles = VRFW.emblem_grid
  local ok, sprite = VRFW.host.command(Tactic.C.INFO, Tactic.tactic_of(item), Tactic.INFO_ICON)
  if ok then
    menu_command(tiles.C.SPRITE, layer, Tactic.ICONS, sprite, tiles.ICON_TEX, 0, instance)
  end
  menu_command(Tactic.C.MESH_VISIBLE, layer, tiles.ICON_MESH, ok == true, instance)
end

function Tactic.RULES.is_worn(item)
  local tactic = Tactic.tactic_of(item)
  for _, worn in ipairs(VRFW.host.local_value(Tactic.STEM, Tactic.SLOTS) or {}) do
    if tactic ~= 0 and worn == tactic then
      return true
    end
  end
  return false
end

-- A tactic this match forbids stays dim, as its retail row: the retail Accept says why it cannot be worn.
function Tactic.RULES.is_dimmed(item)
  if VRFW.host.local_value(Tactic.STEM, Tactic.MODE) ~= Tactic.STRICT_MODE then
    return false
  end
  local ok, forbidden = VRFW.host.command(Tactic.C.INFO, Tactic.tactic_of(item), Tactic.INFO_FORBIDDEN)
  return ok == true and forbidden == true
end

Tactic.screen = VRFW.equip_grid.attach(Tactic.OWNER, Tactic.RULES, function()
  BasicQOL.equip_pickers.ask_album(Tactic.RULES.missing)
  Tactic.up, Tactic.only_own, Tactic.total, Tactic.shown = false, false, nil, nil
end)

--- The footer for the focused tactic, written when it changes: the preview's entry only on a tactic that has one.
function Tactic.prompts(missing)
  local preview = BasicQOL.tactic_preview.offered()
  local key = tostring(Tactic.only_own) .. tostring(missing) .. tostring(preview)
  if key == Tactic.prompted then
    return
  end
  Tactic.prompted = key
  VRFW.footer_prompts.set(Tactic.STEM, MENU_DEF.GetParentMenuID(), {
    Tactic.only_own and Tactic.PROMPT.own or Tactic.PROMPT.all,
    missing and Tactic.PROMPT.how_to_get or Tactic.PROMPT.equip,
    preview and Tactic.PROMPT.preview or nil,
  })
end

--- The grid opens: the help line under it goes, the line and the footer are written with the first focus.
function Tactic.enter()
  Tactic.up = true
  Tactic.handle, Tactic.focused, Tactic.prompted, Tactic.news = nil, nil, nil, nil
  menu_command(Tactic.C.VISIBLE, Tactic.GUIDE_LINE, 0, false)
end

--- The grid closes over the team's slots: their help line and footer come back.
function Tactic.leave()
  if not Tactic.up then
    return
  end
  Tactic.up = false
  menu_command(Tactic.C.VISIBLE, Tactic.GUIDE_LINE, 0, true)
  MENU_DEF.UpdateButtonGuideCommonEnter(MENU_DEF.GetParentMenuID())
end

--- «Unlocked: X / Y» when the list's count changed: read again only when the input news moved, never in a quiet frame.
function Tactic.update_count(picker)
  local news = VRFW.input_news.version()
  if news == Tactic.news then
    return
  end
  Tactic.news = news
  local rows = menu_command(VRFW.equip_grid.C.LIST_COUNT, Tactic.RULES.list) or 0
  local own = rows - picker:missing_rows()
  if not Tactic.only_own then
    Tactic.total = rows
  end
  local line = VRFW.text_fold.fill_template(VRFW.host.text(Tactic.COUNT_TEXT), own, Tactic.total or rows)
  if line ~= Tactic.shown then
    Tactic.shown = line
    menu_command(Tactic.C.SET_TEXT, Tactic.LINE, Tactic.COUNT_NODE, line, 0)
  end
end

--- The focus reached another tile: the info panel shows its tactic and Accept acts on it.
function Tactic.focus(picker, handle)
  local tactic = Tactic.tactic_of(picker:item_of(handle))
  Tactic.focused = tactic
  if tactic == 0 then
    return
  end
  VRFW.host.set_local(Tactic.STEM, Tactic.CHOSEN, tactic)
  SetTacticsInfoWinLarge(Tactic.PANEL, 0, Tactic.PITCH, 0, tactic)
  Tactic.prompts(picker:missing_item(handle) ~= nil)
end

--- The filter key: every tactic, or only the player's own (refused while he has none).
function Tactic.toggle_filter(picker)
  local rows = menu_command(VRFW.equip_grid.C.LIST_COUNT, Tactic.RULES.list) or 0
  if not Tactic.only_own and rows <= picker:missing_rows() then
    VRFW.disabled_rows.refuse()
    return
  end
  Tactic.only_own = not Tactic.only_own
  VRFW.host.command(Tactic.C.SOUND, Tactic.FILTER_SOUND)
  picker:show_missing(not Tactic.only_own)
  picker:rebuild(false)
  Tactic.handle, Tactic.news = nil, nil
end

VRFW.host.wrap_once("OnFunction", Tactic.OWNER .. ".filter", function(retail, command, ...)
  local picker = Tactic.screen.picker
  if picker ~= nil and command == Tactic.FILTER_KEY then
    Tactic.toggle_filter(picker)
    return
  end
  return retail(command, ...)
end)

VRFW.host.wrap_once("OnOpenLayer", Tactic.OWNER .. ".line", function(retail, layer, instance)
  retail(layer, instance)
  if Tactic.screen.picker == nil then
    return
  end
  if layer == Tactic.RULES.list then
    Tactic.enter()
  elseif layer == Tactic.LINE then
    Tactic.shown = nil
    menu_command(Tactic.C.SET_TEXT, Tactic.LINE, Tactic.TITLE_NODE, VRFW.host.command(VRFW.commands.TEXT_OF_ID, Tactic.TITLE_TEXT) or "", 0)
  elseif layer == Tactic.GUIDE_LINE and Tactic.up then
    menu_command(Tactic.C.VISIBLE, Tactic.GUIDE_LINE, 0, false)
  end
end)

VRFW.host.wrap_once("OnBack", Tactic.OWNER, function(retail, ...)
  Tactic.leave()
  return retail(...)
end)

-- The engine names the focused handle on every frame. A tactic the player does not have yet is no inventory item: the
-- retail code lets go of the one it held once, when the focus reaches it.
VRFW.host.wrap_once("UpdateItemEquipMenu", Tactic.OWNER, function(retail, handle)
  local picker = Tactic.screen.picker
  if picker == nil then
    return retail(handle)
  end
  local missing = picker:missing_item(handle) ~= nil
  if not missing then
    retail(handle)
  end
  if Tactic.up and handle ~= Tactic.handle then
    Tactic.handle = handle
    if missing then
      BasicQOL.equip_pickers.release_item(retail)
    end
    Tactic.focus(picker, handle)
  end
  Tactic.update_count(picker)
end)
