-- BasicQOL kit picker (docs/mods/basicqol.md, B3), the retail «Cambiar equipación» screen equip_uniform_menu_list:
-- the kit list as a honeycomb of kit icons under a series tab bar (VRFW.equip_grid), the kit's name under the four
-- models, the models moved right of the grid, Y = Home / Away (the kit's away twin, CMND_BASICQOL_KIT_AWAY_TWIN) and
-- X = the kit's declared variant (CMND_VRFW_KIT_VARIANT).
BasicQOL = BasicQOL or {}
BasicQOL.kit_picker = BasicQOL.kit_picker or {}
local Kit = BasicQOL.kit_picker

--@lib vrfw_model_view.lua#ModelView

Kit.OWNER = "BasicQOL.kit_picker"
-- The function keys of the list (Interface/Menus/equip_pickers/kit.toml binds Y and X to them).
Kit.AWAY_KEY = @crc:BasicQOL.kit_away_switch@
Kit.VARIANT_KEY = @crc:BasicQOL.kit_variant_switch@
Kit.AWAY_TWIN = @crc:CMND_BASICQOL_KIT_AWAY_TWIN@
Kit.TEAM_UNIFORM = @crc:CMND_VRFW_TEAM_UNIFORM@
Kit.VARIANT = @crc:CMND_VRFW_KIT_VARIANT@
Kit.VARIANT_CHOICE = @crc:CMND_VRFW_KIT_VARIANT_CHOICE@
Kit.TEXT_ID = @crc:CMND_VRFW_TEXT_ID@
Kit.TEAM_SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@
-- The fields of CMND_GET_TEAM_SET_INFO (team set, 0, field): the kit the team wears, the kit item it has equipped.
Kit.WORN_UNIFORM, Kit.EQUIPPED_ITEM = 7, 12
Kit.SOUND = @crc:CMND_SND_PLAY_SE@
Kit.SOUND_DECIDE, Kit.SOUND_REFUSED = @crc:sy0000@, @crc:sy0003@
-- The texts of the Y prompt (Framework/Texts/equip_pickers.toml).
Kit.HOME_TEXT, Kit.AWAY_TEXT = @crc:BasicQOL.kit_home@, @crc:BasicQOL.kit_away@
-- The picker's menu camera (m_menuCameraNameCrc of team06_01_uniform_list): its offset moves the four models.
Kit.CAMERA = 3927086919
-- The models move this far right (metres; about 30 px at 1080p), so the leftmost one clears the grid.
Kit.MODELS_SHIFT = 0.12
-- The name plate under the four models: the retail kit detail card with its text only.
Kit.NAME_PLATE = @crc:team07_03_uniform_info@
Kit.NAME_TEXT = @crc:_text_detail01@
Kit.NAME_ICONS = { @crc:_icon_uniform_dmy01@, @crc:_icon_uniform_dmy02@ }

-- Per screen: kit -> its variant entry (false = none), base kit -> variant chosen, the shown preview of a row.
Kit.variants, Kit.choices = {}, {}
Kit.preview_handle, Kit.preview_away = 0, false
Kit.swap_from, Kit.swap_to = nil, nil
Kit.on, Kit.dock, Kit.named, Kit.models_shifted = false, 0, 0, false
-- Per session: kit -> its away twin (false = none); variant text key -> text id.
Kit.twins, Kit.text_ids = {}, {}

function Kit.log(...)
  Kit.logger = Kit.logger or VRFW.logger.new("BasicQOL kit picker:")
  Kit.logger(...)
end

function Kit.play(sound)
  VRFW.host.command(Kit.SOUND, sound)
end

function Kit.text_id(key)
  if Kit.text_ids[key] == nil then
    Kit.text_ids[key] = VRFW.host.command(Kit.TEXT_ID, key) or 0
  end
  return Kit.text_ids[key]
end

function Kit.twin(uniform)
  if type(uniform) ~= "number" or uniform == 0 then
    return nil
  end
  if Kit.twins[uniform] == nil then
    local twin = VRFW.host.command(Kit.AWAY_TWIN, uniform)
    Kit.twins[uniform] = type(twin) == "number" and twin ~= 0 and twin or false
  end
  return Kit.twins[uniform] or nil
end

-- The kit the dock's team wears and the kit item it has equipped.
function Kit.worn_uniform()
  local ok, uniform = VRFW.host.command(Kit.TEAM_SET_INFO, n4, 0, Kit.WORN_UNIFORM)
  return ok and uniform or 0
end

function Kit.equipped_item()
  local ok, handle = VRFW.host.command(Kit.TEAM_SET_INFO, n4, 0, Kit.EQUIPPED_ITEM)
  return ok and handle or 0
end

-- The kit (uniform id) of an inventory handle; 0 when none.
function Kit.uniform_of(handle)
  if handle == nil or handle == 0 then
    return 0
  end
  local item = VRFW.host.command(VRFW.equip_grid.C.ITEM_ID, handle, 0)
  if not item or item == 0 then
    return 0
  end
  local ok, uniform = VRFW.host.command(845816129 --[[(item) -> has, uniform]], item)
  return ok and uniform or 0
end

-- The declared variant of kit `uniform`: { base, variant, label, variant_label }; nil when it has none.
function Kit.variant(uniform)
  if not Kit.on or type(uniform) ~= "number" or uniform == 0 then
    return nil
  end
  if Kit.variants[uniform] == nil then
    local base, variant, label, variant_label = VRFW.host.command(Kit.VARIANT, uniform)
    local found = type(base) == "number" and base ~= 0 and type(variant) == "number" and variant ~= 0
    Kit.variants[uniform] = found and { base = base, variant = variant, label = label, variant_label = variant_label }
      or false
  end
  return Kit.variants[uniform] or nil
end

-- The kit without its variant.
function Kit.plain(uniform)
  local variant = Kit.variant(uniform)
  if variant ~= nil and uniform == variant.variant then
    return variant.base
  end
  return uniform
end

function Kit.variant_chosen(base)
  if Kit.choices[base] == nil then
    Kit.choices[base] = VRFW.host.command(Kit.VARIANT_CHOICE, base) == true
  end
  return Kit.choices[base]
end

-- The base kit of a row whose kit has a variant; nil for the other rows.
function Kit.variant_base(handle)
  if not Kit.on or handle == nil or handle == 0 then
    return nil
  end
  local uniform = Kit.uniform_of(handle)
  local variant = Kit.variant(uniform)
  if variant == nil or uniform ~= variant.base then
    return nil
  end
  return uniform
end

function Kit.shows_variant(handle)
  local base = Kit.variant_base(handle)
  return base ~= nil and Kit.variant_chosen(base)
end

-- The kit worn for kit `uniform`: its away twin when `away`, then that one's variant when `variant`.
function Kit.dressed(uniform, away, variant)
  local dressed = uniform
  if away and Kit.twin(uniform) ~= nil then
    dressed = Kit.twin(uniform)
  end
  if variant then
    local declared = Kit.variant(dressed)
    if declared ~= nil then
      dressed = declared.variant
    end
  end
  return dressed
end

-- True when the team wears the away twin of its kit item (any candidate twin maps back to the kit).
function Kit.wears_away()
  if not Kit.on then
    return false
  end
  local kit = Kit.uniform_of(Kit.equipped_item())
  local worn = Kit.plain(Kit.worn_uniform())
  return kit ~= 0 and worn ~= 0 and worn ~= kit and Kit.twin(kit) ~= nil and Kit.twin(worn) == kit
end

-- True when row `handle` shows its away look: the one picked with Y, else what the team wears.
function Kit.shows_away(handle)
  if not Kit.on or handle == nil or handle == 0 then
    return false
  end
  if Kit.preview_handle == handle then
    return Kit.preview_away
  end
  return handle == Kit.equipped_item() and Kit.wears_away()
end

-- The list's first focus: a team wearing the away twin of its kit item is on that item's row.
function Kit.focus_uniform(uniform)
  if Kit.on and uniform ~= nil and uniform ~= 0 then
    uniform = Kit.plain(uniform)
    local kit = Kit.uniform_of(Kit.equipped_item())
    if kit ~= 0 and kit ~= uniform and Kit.twin(kit) ~= nil and Kit.twin(uniform) == kit then
      return kit
    end
  end
  return uniform
end

-- The text key of the X prompt of a row; nil when its kit has no variant.
function Kit.variant_label(handle)
  local base = Kit.variant_base(handle)
  if base == nil then
    return nil
  end
  local variant = Kit.variant(base)
  return Kit.variant_chosen(base) and variant.variant_label or variant.label
end

-- The footer prompts of the focused row, as last shown: they are set again when the row's state changes.
Kit.prompts_shown = nil

function Kit.prompts_state()
  return tostring(Kit.shows_away(n3)) .. "|" .. tostring(Kit.variant_label(n3))
end

function Kit.refresh_prompts()
  if Kit.on and Kit.prompts_shown ~= nil and Kit.prompts_shown ~= Kit.prompts_state() then
    UpdateButtonGuide()
  end
end

-- The retail screen forgets the row whose models it holds: told that no row is focused, it frees them and loads the
-- next row it is given, the same one included.
function Kit.forget_focused_row()
  if Kit.retail_preview ~= nil then
    Kit.retail_preview(0)
  end
end

-- The focused row loads its models again (its preview depends on Y and X).
function Kit.refresh_preview()
  VRFW.equip_grid.reload_models(Kit.screen, n3, Kit.forget_focused_row)
end

-- Y: the focused row shows its kit's away twin or its kit; the choice is worn on accept.
function Kit.toggle_away()
  local handle = n3
  if not Kit.on or handle == nil or handle == 0 or Kit.twin(Kit.uniform_of(handle)) == nil then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  Kit.preview_handle, Kit.preview_away = handle, not Kit.shows_away(handle)
  Kit.log("row", handle, "shows", Kit.preview_away and "its away twin" or "its kit")
  Kit.play(Kit.SOUND_DECIDE)
  Kit.refresh_preview()
  Kit.refresh_prompts()
end

-- X: the focused kit switches to or from its variant (kept per kit); the team wears it at once when it is its kit.
function Kit.toggle_variant()
  local base = Kit.variant_base(n3)
  if base == nil then
    return
  end
  local wanted = not Kit.variant_chosen(base)
  Kit.choices[base] = VRFW.host.command(Kit.VARIANT_CHOICE, base, wanted) == true
  if Kit.choices[base] ~= wanted then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  if n3 == Kit.equipped_item() then
    local worn = Kit.worn_uniform()
    local dressed = Kit.dressed(Kit.plain(worn), false, wanted)
    if worn ~= 0 and dressed ~= worn and not VRFW.host.command(Kit.TEAM_UNIFORM, n4, 0, dressed) then
      Kit.log("variant refused for set", n4, ":", worn, "->", dressed)
    end
  end
  Kit.play(Kit.SOUND_DECIDE)
  Kit.refresh_preview()
  Kit.refresh_prompts()
end

-- Accept: the retail screen equips the kit item; the team then wears the look the row shows.
function Kit.wear_shown(handle, away, variant)
  local uniform = Kit.uniform_of(handle)
  local dressed = Kit.dressed(uniform, away, variant)
  if dressed ~= uniform and not VRFW.host.command(Kit.TEAM_UNIFORM, n4, 0, dressed) then
    Kit.play(Kit.SOUND_REFUSED)
    Kit.log("kit refused for set", n4, ":", uniform, "->", dressed)
  else
    Kit.log("set", n4, "wears", dressed, "for the kit", uniform, away and "(away)" or "(home)")
  end
  Kit.preview_handle, Kit.preview_away = 0, false
  Kit.refresh_preview()
end

-- The four models stand right of the grid: the camera offset is set with each model build (absolute, no drift) and
-- given back when the screen ends, because the item screen shares the camera.
function Kit.shift_models(meters)
  VRFW.host.command(MV.CAM_OFS, Kit.CAMERA, -meters, 0, 0)
end

-- The name plate shows the name of the kit of `handle`; an empty list has no plate.
function Kit.show_name(handle)
  Kit.named = handle
  local item = handle ~= 0 and VRFW.host.command(VRFW.equip_grid.C.ITEM_ID, handle, 0) or nil
  local name = item and VRFW.host.command(@crc:CMND_GET_ITEM_PARAM@, item, 0) or nil
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, Kit.NAME_PLATE, 0, name ~= nil)
  if name ~= nil then
    VRFW.host.menu_command(@crc:CMND_SET_MENU_TEXT_STRING@, Kit.NAME_PLATE, Kit.NAME_TEXT, name, 0)
  end
end

-- The rules of the shared picker grid (VRFW.equip_grid): this screen's layers, art and what a tile shows.
Kit.RULES = BasicQOL.equip_pickers.rules({
  log_tag = "BasicQOL kit grid:",
  item_word = "kits",
  stem = "equip_uniform_menu_list",
  menu = @crc:equip_uniform_menu@,
  list = @crc:team06_01_uniform_list@,
  item = @crc:team07_02_uniform_list_item@,
  tabs_command = @crc:CMND_BASICQOL_KIT_TABS@,
  -- A tile's kit icon is drawn again only when its kit changes, as the retail row does.
  keep_icons = true,
  -- The four models load when the cursor has stayed this many frames on a kit: a moving cursor loads none on its way.
  preview_rest_frames = 10,
})

-- The retail screen takes a kit's models once its list is built (its own Step reads the same answer).
function Kit.RULES.is_ready()
  return VRFW.host.menu_command(VRFW.commands.RESOURCES_BUILT, Kit.RULES.list, 0) == true
end

function Kit.RULES.draw_icon(layer, instance, item)
  local tiles = VRFW.emblem_grid
  VRFW.host.menu_command(3508889864 --[[(layer, instance, mesh, slot, item) item icon]], layer, instance,
    tiles.ICON_MESH, tiles.ICON_TEX, item)
end

function Kit.RULES.is_worn(item)
  local _, uniform = VRFW.host.command(845816129 --[[(item) -> has, uniform]], item)
  return CheckTeamDockUniformEquip(Kit.dock, uniform)
end

-- The prompts: Y names the look the row shows, X the variant the row can switch to. Each label follows the focused
-- row, so `when` writes the declaration's text before the guide is set. A glyph is the text id of the menu_text row
-- that holds the key tag (VRFW.menu_keys.GLYPH_*), never a hash of the tag itself: that id names no row and the
-- entry draws with no key.
function Kit.declare_prompts()
  local away = { name = "BasicQOL.kit_away_prompt", menu = "equip_uniform_menu_list", icon = VRFW.menu_keys.GLYPH_FUNC3,
    command = @crc:CMD_FUNC3@, order = 1, text = Kit.HOME_TEXT }
  function away.when()
    if not Kit.on then
      return false
    end
    Kit.prompts_shown = Kit.prompts_state()
    away.text = Kit.shows_away(n3) and Kit.AWAY_TEXT or Kit.HOME_TEXT
    return true
  end
  local variant = { name = "BasicQOL.kit_variant_prompt", menu = "equip_uniform_menu_list",
    icon = VRFW.menu_keys.GLYPH_FUNC4, command = @crc:CMD_FUNC4@, order = 2, text = 0 }
  function variant.when()
    local key = Kit.on and Kit.variant_label(n3) or nil
    if key == nil or key == "" then
      return false
    end
    variant.text = Kit.text_id(key)
    return true
  end
  VRFW.footer_prompts.add(away)
  VRFW.footer_prompts.add(variant)
  VRFW.footer_prompts.attach("equip_uniform_menu_list", "UpdateButtonGuide")
end

-- The away look and the variant (inner wrappers: the grid's wrappers below run first and hand them the call).
function Kit.wrap_looks()
  local wrap = VRFW.host.wrap_once
  local owner = Kit.OWNER .. ".looks"
  wrap("OnInit", owner, function(retail, ...)
    Kit.variants, Kit.choices = {}, {}
    Kit.preview_handle, Kit.preview_away, Kit.prompts_shown = 0, false, nil
    Kit.on = VRFW.host.command(Kit.AWAY_TWIN, 0) ~= nil
    return retail(...)
  end)
  wrap("OnEnter", owner, function(retail, ...)
    local handle = n3
    local away, variant = Kit.shows_away(handle), Kit.shows_variant(handle)
    local results = table.pack(retail(...))
    if Kit.on and handle ~= nil and handle ~= 0 then
      Kit.wear_shown(handle, away, variant)
    end
    Kit.refresh_prompts()
    return table.unpack(results, 1, results.n)
  end)
  wrap("OnFunction", owner, function(retail, command, ...)
    if command == Kit.AWAY_KEY then
      return Kit.toggle_away()
    end
    if command == Kit.VARIANT_KEY then
      return Kit.toggle_variant()
    end
    return retail(command, ...)
  end)
  -- A kit is the worn one when the team wears it, its variant, or its away twin from this kit item.
  wrap("CheckTeamDockUniformEquip", owner, function(retail, dock, uniform)
    if retail(dock, uniform) then
      return true
    end
    if not Kit.on or uniform == nil then
      return false
    end
    local worn = GetTeamDockUniformId(dock)
    if worn == nil then
      return false
    end
    local plain = Kit.plain(worn)
    if plain == uniform then
      return plain ~= worn
    end
    return Kit.twin(uniform) ~= nil and Kit.twin(plain) == uniform and Kit.uniform_of(Kit.equipped_item()) == uniform
  end)
  wrap("UpdateItemEquipMenu", owner, function(retail, handle)
    Kit.retail_preview = retail
    Kit.swap_from, Kit.swap_to = nil, nil
    if Kit.preview_handle ~= 0 and handle ~= Kit.preview_handle then
      Kit.preview_handle, Kit.preview_away = 0, false
    end
    local uniform = Kit.uniform_of(handle)
    if uniform ~= 0 then
      local dressed = Kit.dressed(uniform, Kit.shows_away(handle), Kit.shows_variant(handle))
      if dressed ~= uniform then
        Kit.swap_from, Kit.swap_to = uniform, dressed
      end
    end
    local results = table.pack(retail(handle))
    Kit.refresh_prompts()
    return table.unpack(results, 1, results.n)
  end)
  wrap("UpdateCharaModel", owner, function(retail, slot, a2, uniform, ...)
    if Kit.swap_from ~= nil and uniform == Kit.swap_from then
      uniform = Kit.swap_to
    end
    local results = table.pack(retail(slot, a2, uniform, ...))
    if not Kit.models_shifted then
      Kit.models_shifted = true
      Kit.shift_models(Kit.MODELS_SHIFT)
    end
    return table.unpack(results, 1, results.n)
  end)
  wrap("FinalizeMenu", owner, function(retail, ...)
    if Kit.models_shifted then
      Kit.models_shifted = false
      Kit.shift_models(0)
    end
    return retail(...)
  end)
end

-- The grid (outer wrappers): the shared picker, the name plate, and the preview that waits for the cursor to rest.
function Kit.wrap_grid()
  Kit.screen = VRFW.equip_grid.attach(Kit.OWNER, Kit.RULES, function()
    Kit.dock, Kit.named = BasicQOL.equip_pickers.dock(), 0
  end)
  local wrap = VRFW.host.wrap_once
  local owner = Kit.OWNER .. ".name"
  wrap("OnOpenLayer", owner, function(retail, layer, instance)
    retail(layer, instance)
    if Kit.screen.picker ~= nil and layer == Kit.NAME_PLATE then
      for _, icon in ipairs(Kit.NAME_ICONS) do
        VRFW.host.menu_command(@crc:CMND_SET_MESH_VISIBLE@, layer, icon, false, instance)
      end
      -- The retail screen hides the card when it opens: the focused kit's name is shown again.
      Kit.show_name(Kit.named)
    end
  end)
  -- The engine calls this on every frame with the focused kit: the name follows the cursor at once, the models load
  -- through the picker when the cursor rests.
  wrap("UpdateItemEquipMenu", owner, function(retail, handle)
    local picker = Kit.screen.picker
    if picker == nil then
      return retail(handle)
    end
    Kit.screen.load = retail
    if handle ~= Kit.named then
      Kit.show_name(handle)
    end
    picker:preview(handle, retail, "UpdateItemEquipMenu")
  end)
  wrap("Step", owner, function(retail, ...)
    retail(...)
    if Kit.screen.picker ~= nil then
      Kit.screen.picker:step(Kit.screen.load)
    end
  end)
end

Kit.declare_prompts()
Kit.wrap_looks()
Kit.wrap_grid()
