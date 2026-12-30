-- BasicQOL kit picker (docs/mods/basicqol.md, B3), the retail «Cambiar equipación» screen equip_uniform_menu_list:
-- the kit list as a honeycomb of kit icons under a series tab bar (the game's series, then the mods' kit tabs; VRFW.equip_grid), the crest
-- of the team that wears the focused kit under the four models (CMND_BASICQOL_KIT_CREST), the models moved right of the grid, Y = Home / Away (the kit's away twin, CMND_BASICQOL_KIT_AWAY_TWIN; on the
-- «C» tile the combination's two sides exchanged),
-- X = the kit's declared variant (CMND_VRFW_KIT_VARIANT), and the «C» tile before the kits: the kit combination
-- (CMND_VRFW_KIT_COMBINATION, docs/framework/kit-combination.md), four kits picked in four steps in the same grid
-- (home player, home keeper, away player, away keeper), Back one step back. The tile after it, the kit designs, is
-- kit_designs.lua.
BasicQOL = BasicQOL or {}
BasicQOL.kit_picker = BasicQOL.kit_picker or {}
local Kit = BasicQOL.kit_picker

--@lib vrfw_model_view.lua#ModelView

Kit.OWNER = "BasicQOL.kit_picker"
-- The function keys of the list (Interface/Menus/equip_pickers/kit.toml binds Y and X to them).
Kit.AWAY_KEY = @crc:BasicQOL.kit_away_switch@
Kit.VARIANT_KEY = @crc:BasicQOL.kit_variant_switch@
Kit.COMBINATION = @crc:CMND_VRFW_KIT_COMBINATION@
Kit.COMBINATION_PREVIEW = @crc:CMND_VRFW_KIT_COMBINATION_PREVIEW@
Kit.LEAD_TILES = @crc:CMND_VRFW_KIT_LEAD_TILES@
-- (team set, 0, 2, kit item handle): equips the kit item, the call of the retail OnEnter.
Kit.EQUIP = @crc:CMND_SET_TEAM_SET_INFO@
Kit.AWAY_TWIN = @crc:CMND_BASICQOL_KIT_AWAY_TWIN@
Kit.TEAM_UNIFORM = @crc:CMND_VRFW_TEAM_UNIFORM@
Kit.VARIANT = @crc:CMND_VRFW_KIT_VARIANT@
Kit.VARIANT_CHOICE = @crc:CMND_VRFW_KIT_VARIANT_CHOICE@
Kit.TEXT_ID = @crc:CMND_VRFW_TEXT_ID@
Kit.TEAM_SET_INFO = @crc:CMND_GET_TEAM_SET_INFO@
-- The fields of CMND_GET_TEAM_SET_INFO (team set, 0, field): the kit the team wears, the kit item it has equipped.
Kit.WORN_UNIFORM, Kit.EQUIPPED_ITEM = 7, 12
Kit.SOUND = @crc:CMND_SND_PLAY_SE@
Kit.SOUND_DECIDE, Kit.SOUND_REFUSED, Kit.SOUND_EQUIP = @crc:sy0000@, @crc:sy0003@, @crc:sy0010@
-- The texts of the Y prompt (Features/KitPicker/Pickers/equip_pickers_texts.toml).
Kit.HOME_TEXT, Kit.AWAY_TEXT = @crc:BasicQOL.kit_home@, @crc:BasicQOL.kit_away@
-- The kit combination: the «C» tile's name and Accept prompt, each step's Accept prompt (home player, home keeper, away
-- player, away keeper) and the Back prompt of the steps after the first. The Accept prompt replaces the retail entry
-- with the retail Accept glyph.
Kit.COMBINATION_START = @crc:BasicQOL.kit_combination_start@
Kit.STEP_TEXTS = { @crc:BasicQOL.kit_combination_field_home@, @crc:BasicQOL.kit_combination_keeper_home@,
  @crc:BasicQOL.kit_combination_field_away@, @crc:BasicQOL.kit_combination_keeper_away@ }
Kit.STEP_BACK_TEXT = @crc:BasicQOL.kit_combination_back@
Kit.ACCEPT_GLYPH = 326695642
-- The «C» tile's picture in the pickers' atlas.
Kit.COMBINATION_SPRITE = @crc:basicqol_picker_combination@
-- The picker's menu camera (m_menuCameraNameCrc of team06_01_uniform_list): its offset moves the four models.
Kit.CAMERA = 3927086919
-- The models move this far right (metres; about 30 px at 1080p), so the leftmost one clears the grid.
Kit.MODELS_SHIFT = 0.12
Kit.MOD = "BasicQOL"
-- A game command whose name is not known: (item) -> has, the uniform the item puts on.
Kit.UNIFORM_OF_ITEM = 845816129
-- (kit item handle): the retail call for the item the focus leaves.
Kit.ITEM_LEFT = 2288537707
-- The retail kit detail card under the models: hidden while the picker is on, the crest takes its place.
Kit.NAME_PLATE = @crc:team07_03_uniform_info@
-- The crest under the models: layer basicqol_kit_crest (Features/KitPicker/Pickers/kit.toml), one quad showing the
-- crest's own large texture (VRFW.screen_kit crest), placed by options.toml [config.kit_picker]; drawn by a screen kit
-- of its own (the texture loads once, the quad is redrawn when it is in).
Kit.CREST = @crc:basicqol_kit_crest@
Kit.CREST_OF = @crc:CMND_BASICQOL_KIT_CREST@

-- Per screen: kit -> its variant entry (false = none), base kit -> variant chosen, the shown preview of a row.
Kit.variants, Kit.choices = {}, {}
Kit.preview_handle, Kit.preview_away = 0, false
Kit.swap_from, Kit.swap_to = nil, nil
Kit.on, Kit.dock, Kit.named, Kit.models_shifted = false, 0, 0, false
-- The crest the layer shows (its emblem key, "" = none), where it stands (read once from the config) and its kit.
Kit.crest, Kit.crest_place, Kit.crest_kit, Kit.crest_drawing = "", nil, nil, false
-- The kit combination: the «C» tile's handle (0 = no tile), the focused row's handle, the step (0 = no steps, 1-4 the
-- look being picked), the kits picked so far (step -> uniform) and the step 1 row, and whether the team set has a saved
-- combination and whether it is worn the other way round (Y on the «C» tile: its home player not in the team's kit);
-- both read at the screen's start and after each change, never per frame.
Kit.lead, Kit.focused, Kit.step, Kit.picks, Kit.home_row, Kit.combined = 0, 0, 0, {}, 0, false
-- Whether the team sets wear their combinations and designs (VRFW options.toml [config.kit_combination] worn, read at
-- the screen's start): off, both tiles before the kits are disabled and the picker treats the team as wearing its kit,
-- the saved choices untouched.
Kit.leads_on = true
Kit.combined_away = false
-- The kit each model slot shows instead of the retail one (slot -> uniform), set for the preview being loaded.
Kit.slot_kits = nil
-- The kits the grid ticks for the combination (uniform -> true): during the steps the kits picked so far, else the
-- saved combination's kits; nil = the retail worn kit only. Set when the steps or the saved combination change.
Kit.ticked = nil
-- Per session: kit -> its away twin (false = none); variant text key -> text id.
Kit.twins, Kit.text_ids = {}, {}

function Kit.log(...)
  Kit.logger = Kit.logger or VRFW.logger.new("BasicQOL kit picker:")
  Kit.logger(...)
end

function Kit.play(sound)
  VRFW.host.command(Kit.SOUND, sound)
end

-- The text id of variant text `key` for the footer prompt (the game draws the row): an id handed over, no text read.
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

-- The kit (uniform id) of a tile's handle (an inventory item, or a kit the player does not have yet); 0 when none.
function Kit.uniform_of(handle)
  if handle == nil or handle == 0 then
    return 0
  end
  local picker = Kit.screen ~= nil and Kit.screen.picker or nil
  local item = picker ~= nil and picker:item_of(handle) or VRFW.host.command(VRFW.equip_grid.C.ITEM_ID, handle, 0)
  if not item or item == 0 then
    return 0
  end
  local ok, uniform = VRFW.host.command(Kit.UNIFORM_OF_ITEM, item)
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

-- True when row `handle` is worn as its variant: not for a kit design, a variant has no palette to colour.
function Kit.wears_variant(handle)
  return not Kit.designing and Kit.shows_variant(handle)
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

-- Kit `kit` of a combination as its role wears it on the other side: its away twin, a variant the twin's variant. A kit
-- with no such twin keeps its one look.
function Kit.other_side(kit)
  local plain = Kit.plain(kit)
  local twin = Kit.twin(plain)
  if twin == nil or plain == kit then
    return twin or kit
  end
  local declared = Kit.variant(twin)
  return declared ~= nil and declared.variant or kit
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

-- True when row `handle` shows its away look: the one picked with Y, else what the team wears; the «C» tile while its
-- combination is worn the other way round.
function Kit.shows_away(handle)
  if not Kit.on or handle == nil or handle == 0 then
    return false
  end
  if Kit.lead ~= 0 and handle == Kit.lead then
    return Kit.combined_away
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
  return tostring(Kit.step) .. "|" .. tostring(Kit.on_lead()) .. "|" .. tostring(Kit.combined) .. "|"
    .. tostring(Kit.shows_away(Kit.focused)) .. "|" .. tostring(Kit.on_designs()) .. "|"
    .. tostring(Kit.variant_label(Kit.focused)) .. "|" .. tostring(Kit.on_design_kit(Kit.focused))
end

function Kit.refresh_prompts()
  if Kit.on and Kit.prompts_shown ~= nil and Kit.prompts_shown ~= Kit.prompts_state() then
    UpdateButtonGuide()
  end
end

-- The focused row loads its models again (its preview depends on Y, X and the combination's step).
function Kit.refresh_preview()
  if Kit.screen.picker ~= nil then
    Kit.screen.picker:reload()
  end
end

-- True when the focus is on the «C» tile.
function Kit.on_lead()
  return Kit.lead ~= 0 and Kit.focused == Kit.lead
end

-- True while Y and X act on the focused row: a kit row outside the combination's steps.
function Kit.keys_on()
  return Kit.on and Kit.step == 0 and not Kit.on_lead() and not Kit.on_designs()
end

-- True while Y acts on the focused row: a kit row (Kit.keys_on) or the «C» tile of a saved combination.
function Kit.away_key_on()
  return Kit.keys_on() or (Kit.on and Kit.step == 0 and Kit.on_lead() and Kit.combined)
end

-- Y: the focused row shows its kit's away twin or its kit; the choice is worn on accept. On the «C» tile the saved
-- combination's sides are exchanged and worn at once (Accept there starts the steps).
function Kit.toggle_away()
  local handle = Kit.focused
  if Kit.away_key_on() and Kit.on_lead() then
    return Kit.swap_combination()
  end
  if not Kit.keys_on() or handle == nil or handle == 0 or Kit.twin(Kit.uniform_of(handle)) == nil then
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
  local base = Kit.variant_base(Kit.focused)
  if base == nil or not Kit.keys_on() then
    return
  end
  local wanted = not Kit.variant_chosen(base)
  Kit.choices[base] = VRFW.host.command(Kit.VARIANT_CHOICE, base, wanted) == true
  if Kit.choices[base] ~= wanted then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  if Kit.focused == Kit.equipped_item() then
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

-- The saved combination of the team set: { field_home, keeper_home, field_away, keeper_away } (0 = the team's kit), nil
-- when it has none.
function Kit.saved_combination()
  local has, field_home, keeper_home, field_away, keeper_away = VRFW.host.command(Kit.COMBINATION, n4)
  if has ~= true then
    return nil
  end
  return { field_home, keeper_home, field_away, keeper_away }
end

-- The combination worn the other way round: each look takes the kit of its role on the other side, as that kit's away
-- twin (Kit.other_side, the twin Y gives a kit), so it looks on this side as it looked on the other; a kit with no twin keeps
-- its one look. 0 is the team's kit `team` and a kit equal to it is kept as 0. Applied twice it gives the combination
-- back.
function Kit.swap_sides(kits, team)
  local swapped = {}
  for look = 1, 4 do
    local other = kits[(look + 1) % 4 + 1]
    local kit = other ~= 0 and other or team
    kit = Kit.other_side(kit)
    swapped[look] = kit == team and 0 or kit
  end
  return swapped
end

-- What the team set wears in place of a whole kit: the saved combination's state (Kit.combined, Kit.combined_away) or its
-- design (Kit.read_designs), read at the screen's start and after each change.
function Kit.read_combination()
  local kits = Kit.leads_on and Kit.lead ~= 0 and Kit.saved_combination() or nil
  Kit.combined = kits ~= nil
  Kit.combined_away = kits ~= nil and kits[1] ~= 0
  Kit.read_designs()
  if not Kit.leads_on then
    Kit.design_worn = nil
  end
end

-- Y on the «C» tile: the saved combination is saved with its sides exchanged (home wears the away pair, away the home
-- pair); the models, the ticks and the Local / Visitante prompt follow.
function Kit.swap_combination()
  local kits = Kit.saved_combination()
  local team = Kit.worn_uniform()
  if kits == nil or team == 0 then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  local swapped = Kit.swap_sides(kits, team)
  if VRFW.host.command(Kit.COMBINATION, n4, swapped[1], swapped[2], swapped[3], swapped[4]) ~= true then
    Kit.play(Kit.SOUND_REFUSED)
    Kit.log("kit combination sides not exchanged for set", n4)
    return
  end
  Kit.read_combination()
  Kit.log("set", n4, "wears its kit combination", Kit.combined_away and "the other way round" or "home and away",
    swapped[1], swapped[2], swapped[3], swapped[4])
  Kit.play(Kit.SOUND_DECIDE)
  Kit.refresh_ticks()
  Kit.refresh_preview()
  Kit.refresh_prompts()
end

-- The kits the four models show for the preview of row `handle` (model slot -> uniform; nil = the retail kits): on the
-- «C» tile the saved combination, during the steps the kits picked so far, else the design shown (kit_designs.lua).
function Kit.combination_slots(handle)
  local kits = nil
  if Kit.step > 0 then
    kits = Kit.picks
  elseif Kit.design_shown ~= nil then
    kits = Kit.design_shown.dressed or Kit.design_shown.kits
  elseif Kit.lead ~= 0 and handle == Kit.lead and Kit.combined then
    kits = Kit.saved_combination()
  end
  if kits == nil then
    return nil
  end
  local slots = {}
  for step = 1, 4 do
    local kit = kits[step]
    if type(kit) == "number" and kit ~= 0 then
      slots[step - 1] = kit
    end
  end
  return slots
end

-- The kit item the retail screen holds for row `handle`: its own, and for the tiles before the kits and the kits the
-- player does not have yet, which have none of his, the team's.
function Kit.item_of_row(handle)
  if Kit.is_missing(handle) or (Kit.lead ~= 0 and (handle == Kit.lead or handle == Kit.designs)) then
    return Kit.equipped_item()
  end
  return handle
end

function Kit.is_missing(handle)
  return Kit.screen.picker:missing_item(handle) ~= nil
end

-- The focus is on row `handle`: the retail screen acts on its kit item (n3) and the prompts are its own, before its
-- models load.
function Kit.take_focus(handle)
  Kit.focused = handle
  if Kit.preview_handle ~= 0 and handle ~= Kit.preview_handle then
    if Kit.preview_away then
      -- the models hold the away look: the kit that had it loads again if the focus comes back before they change
      Kit.refresh_preview()
    end
    Kit.preview_handle, Kit.preview_away = 0, false
  end
  local item = Kit.item_of_row(handle)
  if n3 ~= 0 and n3 ~= item then
    VRFW.host.menu_command(Kit.ITEM_LEFT, n3)
  end
  n3 = item
  Kit.refresh_prompts()
end

-- The four models show row `handle`; true when they now build (an empty list shows none).
function Kit.load_models(handle)
  Kit.swap_from, Kit.swap_to = nil, nil
  Kit.follow_design(handle)
  Kit.slot_kits = Kit.combination_slots(handle)
  local item, missing = Kit.item_of_row(handle), Kit.is_missing(handle)
  local uniform = Kit.uniform_of(item)
  local shown_kit = missing and Kit.uniform_of(handle) or uniform
  if (item == handle or missing) and uniform ~= 0 and shown_kit ~= 0 then
    local dressed = Kit.dressed(shown_kit, Kit.step == 0 and Kit.shows_away(handle), Kit.wears_variant(handle))
    if dressed ~= uniform then
      Kit.swap_from, Kit.swap_to = uniform, dressed
    end
  end
  -- The retail function loads only an item other than the one it holds (n3), and then holds it.
  n3 = 0
  if missing and item == 0 then
    -- a kit the player does not have yet on a team that wears no kit item: no item, and no empty-list mark
    BasicQOL.equip_pickers.release_item(Kit.retail_focus)
  else
    Kit.retail_focus(item)
  end
  return item ~= 0
end

-- True when the four models are in (t3: the retail screen's four characters; a slot with none never completes).
function Kit.models_built()
  for slot = 0, 3 do
    if t3[slot + 1] ~= 0 and VRFW.host.menu_command(VRFW.commands.MODEL_COMPLETE, Kit.RULES.list, 0, slot) ~= true then
      return false
    end
  end
  return true
end

-- The steps start, go on or end; the models and the prompts follow.
function Kit.set_step(step)
  Kit.step = step
  for later = math.max(step, 1), 4 do
    Kit.picks[later] = nil
  end
  if step <= 1 then
    Kit.home_row = 0
  end
  if step == 0 then
    Kit.designing = false
  end
  Kit.refresh_ticks()
  Kit.refresh_preview()
  Kit.refresh_prompts()
end

-- The grid's ticks follow the combination: during the steps each kit picked so far, after them (and at the screen's
-- start) every kit of the saved combination, its 0 looks being the team's kit item, or of the design the team wears; a
-- combination worn the other way round ticks the kits as picked (its sides exchanged back). The grid asks its tiles
-- again.
function Kit.refresh_ticks()
  local kits = nil
  if Kit.step > 0 then
    kits = Kit.picks
  elseif Kit.combined then
    kits = Kit.saved_combination()
    if kits ~= nil and Kit.combined_away then
      kits = Kit.swap_sides(kits, Kit.worn_uniform())
    end
  elseif Kit.design_worn ~= nil then
    kits = Kit.design_worn.kits
  end
  Kit.ticked = nil
  if kits ~= nil then
    Kit.ticked = {}
    for step = 1, 4 do
      local kit = kits[step]
      if Kit.step == 0 and kit == 0 then
        kit = Kit.uniform_of(Kit.equipped_item())
      end
      if type(kit) == "number" and kit ~= 0 then
        Kit.ticked[Kit.plain(kit)] = true
      end
    end
  end
  if Kit.screen ~= nil and Kit.screen.picker ~= nil then
    Kit.screen.picker:forget_worn()
  end
end

-- Accept on the «C» tile, or on the designs tile for the kits of a design (`designing`): the steps start.
function Kit.start_steps(designing)
  if n4 == nil then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  Kit.log("set", n4, designing and "starts a kit design" or "starts a kit combination")
  Kit.picks, Kit.designing = {}, designing
  Kit.set_step(1)
end

-- Equips the kit item of row `handle` and wears it as kit `dressed`, the item's own or its variant; the kit the team then
-- wears.
function Kit.equip_as(handle, dressed)
  VRFW.host.command(Kit.EQUIP, n4, 0, 2, handle)
  local uniform = Kit.uniform_of(handle)
  if dressed == uniform or VRFW.host.command(Kit.TEAM_UNIFORM, n4, 0, dressed) then
    return dressed
  end
  Kit.log("kit refused for set", n4, ":", uniform, "->", dressed)
  return uniform
end

-- Step 4 picked: the team set wears the home player's kit and the combination is saved (a kit equal to the team's
-- kit is kept as 0, the team's kit).
function Kit.finish_combination()
  local team = Kit.equip_as(Kit.home_row, Kit.picks[1])
  Kit.play(Kit.SOUND_EQUIP)
  local kits, other = {}, false
  for step = 1, 4 do
    kits[step] = Kit.picks[step] == team and 0 or Kit.picks[step]
    other = other or kits[step] ~= 0
  end
  if not other then
    Kit.log("set", n4, "picked one kit for every look:", team)
    Kit.erase_combination()
  elseif VRFW.host.command(Kit.COMBINATION, n4, kits[1], kits[2], kits[3], kits[4]) ~= true then
    Kit.log("kit combination refused for set", n4, ":", kits[1], kits[2], kits[3], kits[4])
  else
    Kit.log("set", n4, "wears the kit combination", team, kits[2], kits[3], kits[4])
  end
  Kit.read_combination()
  if Kit.screen.picker ~= nil then
    Kit.screen.picker:forget_worn()
  end
  Kit.set_step(0)
end

-- Accept during the steps: the focused kit, as its row shows it, is the step's pick; the tiles before the kits are not one.
function Kit.pick_step(handle)
  local uniform = Kit.uniform_of(handle)
  if Kit.on_lead() or Kit.on_designs() or uniform == 0 then
    Kit.play(Kit.SOUND_REFUSED)
    return
  end
  Kit.picks[Kit.step] = Kit.dressed(uniform, false, Kit.wears_variant(handle))
  if Kit.step == 1 then
    Kit.home_row = handle
  end
  Kit.log("set", n4, "combination step", Kit.step, "picks", Kit.picks[Kit.step])
  if Kit.step == 4 and Kit.designing then
    return Kit.finish_design()
  end
  if Kit.step == 4 then
    return Kit.finish_combination()
  end
  Kit.play(Kit.SOUND_DECIDE)
  Kit.set_step(Kit.step + 1)
end

-- Back during the steps: one step back; on the first step the steps end without a change.
function Kit.step_back()
  Kit.play(Kit.SOUND_DECIDE)
  Kit.log("set", n4, Kit.step == 1 and "leaves the kit combination unchanged" or "goes back to combination step",
    Kit.step - 1)
  Kit.set_step(Kit.step - 1)
end

-- A whole kit is worn: the team set's combination is erased, and a design it wears is taken off (it stays in the list).
function Kit.erase_combination()
  if not Kit.combined and Kit.design_worn == nil then
    return
  end
  if VRFW.host.command(Kit.COMBINATION, n4, false) ~= false then
    Kit.log("kit combination of set", n4, "not erased")
    return
  end
  Kit.read_combination()
  Kit.refresh_ticks()
  Kit.log("set", n4, "wears a whole kit: kit combination or design taken off")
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
  Kit.refresh_prompts()
end

-- The four models stand right of the grid: the camera offset is set with each model build (absolute, no drift) and
-- given back when the screen ends, because the item screen shares the camera.
function Kit.shift_models(meters)
  VRFW.host.command(MV.CAM_OFS, Kit.CAMERA, -meters, 0, 0)
end

-- Where the crest stands (options.toml [config.kit_picker], screen px of a 1920 x 1080 screen, y down): its centre
-- and its side.
function Kit.crest_layout()
  if Kit.crest_place == nil then
    local x, y = VRFW.host.config(Kit.MOD, "kit_picker.crest_centre", "number")
    local size = VRFW.host.config(Kit.MOD, "kit_picker.crest_size", "number")
    if type(y) ~= "number" or type(size) ~= "number" then
      error("options.toml [config.kit_picker] needs crest_centre = [x, y] and crest_size")
    end
    Kit.crest_place = { x = x, y = y, size = size }
  end
  return Kit.crest_place
end

-- Draws the crest layer: the large texture of Kit.crest at its place (nothing for none). A texture still loading draws
-- it again once it is in (the kit's redraw). The open the kit sends for the quad does not draw it a second time.
function Kit.draw_crest()
  local kit = Kit.crest_kit
  if kit == nil or Kit.crest_drawing then
    return
  end
  Kit.crest_drawing = true
  kit.begin()
  if Kit.crest ~= "" then
    local at = Kit.crest_layout()
    kit.crest(Kit.CREST, Kit.crest, at.x - at.size / 2, at.y - at.size / 2, at.size, at.size)
  end
  kit.finish()
  Kit.crest_drawing = false
end

-- The crest under the models shows the team that wears the kit of `handle` (none on the tiles before the kits, under the
-- designs screen, for a kit no team wears and for an empty list); the retail kit detail card stays hidden.
function Kit.show_crest(handle)
  Kit.named = handle
  local crest = ""
  if handle ~= 0 and handle ~= Kit.lead and handle ~= Kit.designs and Kit.designs_page == 0 then
    local key = VRFW.host.command(Kit.CREST_OF, Kit.uniform_of(handle))
    crest = type(key) == "string" and key or ""
  end
  VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, Kit.NAME_PLATE, 0, false)
  if crest == Kit.crest then
    return
  end
  Kit.crest = crest
  Kit.draw_crest()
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
  -- The grid's tiles a row and rows shown (Features/KitPicker/Pickers/kit.toml: mLineNum, mViewNum of basicqol_kit_grid).
  view = { columns = 10, rows = 7 },
  -- The kit tabs mods declare (VRFW kit_tab, a series of their own) follow the game's series; a mod tab selects its
  -- kit set in the framework's list filter.
  mod_tabs = { list_command = @crc:CMND_VRFW_KIT_TABS@, select_command = @crc:CMND_VRFW_KIT_TAB_SELECT@ },
  -- LB / RB (keyboard Z / C) step through every tab (Features/KitPicker/Pickers/kit.toml binds them on the list layer).
  tab_keys = { previous = @crc:BasicQOL.kit_tab_previous@, next = @crc:BasicQOL.kit_tab_next@ },
  -- L2 / R2 (keyboard Q / E) turn the bar's page when it has more tabs than it holds, the game's series first and the
  -- mods' tabs after (VRFW's automatic tab pages); their prompts sit outside the LB / RB end caps.
  page_caps = { offset = 505 },
  -- A tile's kit icon is drawn again only when its kit changes, as the retail row does.
  keep_icons = true,
  -- The four models load when the cursor has stayed this many frames on a kit: a moving cursor loads none on its way.
  preview_rest_frames = 10,
  take_focus = Kit.take_focus,
  load_models = Kit.load_models,
  models_built = Kit.models_built,
  -- The kits the player does not have yet are tiles too, dimmed at their place (Scripts/picker_album.lua).
  missing = "kit",
})

-- The retail screen takes a kit's models once its list is built (its own Step reads the same answer).
function Kit.RULES.is_ready()
  return VRFW.host.menu_command(VRFW.commands.RESOURCES_BUILT, Kit.RULES.list, 0) == true
end

function Kit.RULES.draw_icon(layer, instance, item)
  local tiles = VRFW.emblem_grid
  VRFW.host.menu_command(VRFW.commands.SET_ITEM_ICON, layer, instance,
    tiles.ICON_MESH, tiles.ICON_TEX, item)
end

-- A tile before the kits (VRFW.equip_grid rules.leads; its handle is set at the screen's start): `sprite` of the pickers'
-- atlas, its plate worn while `worn()`, disabled while the combinations are not worn (Kit.leads_on).
function Kit.lead_tile(sprite, worn)
  return {
    off = function()
      return not Kit.leads_on
    end,
    draw = function(layer, instance)
      local tiles = VRFW.emblem_grid
      VRFW.host.menu_command(tiles.C.SPRITE, layer, Kit.RULES.art, sprite, tiles.ICON_TEX, 0, instance)
      VRFW.host.menu_command(tiles.C.MESH_VISIBLE, layer, tiles.ICON_MESH, true, instance)
    end,
    worn = worn,
  }
end

-- The «C» tile, then the kit designs: worn while the team set has a combination / wears a design, or its steps run.
Kit.RULES.leads = {
  Kit.lead_tile(Kit.COMBINATION_SPRITE, function()
    return Kit.combined or (Kit.step > 0 and not Kit.designing)
  end),
  Kit.lead_tile(Kit.DESIGNS_SPRITE, function()
    return Kit.design_worn ~= nil or (Kit.step > 0 and Kit.designing)
  end),
}

--- Advanced: Where the tiles before the kits (the combination's «C» and the kit designs) stand on screen: left, top,
--- width, height round both tiles (px of the 1920x1080 screen, y down), read from the tiles where the list draws them
--- (VRFW.emblem_grid.TILE_HALF each side of a tile's centre); nothing when the list has no such tiles or does not show
--- its top. A guide stop's `find` (docs/framework/guide.md).
function BasicQOL.kit_picker.lead_place()
  local rules = Kit.RULES
  local row = funcLuaMenuCommand(VRFW.commands.FOCUSED_ROW, rules.list)
  local focused = funcLuaMenuCommand(VRFW.commands.FOCUS_INDEX, rules.item)
  if Kit.lead == 0 or Kit.designs == 0 or type(row) ~= "number" or type(focused) ~= "number" or row ~= focused then
    return nil
  end
  local half = VRFW.emblem_grid.TILE_HALF
  local l, t, r, b
  for instance = 0, 1 do
    local x, y = funcLuaMenuCommand(VRFW.commands.LAYER_GLOBAL_POSITION, rules.item, instance)
    if type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    l, r = math.min(l or x - half, x - half), math.max(r or x + half, x + half)
    t, b = math.min(t or -y - half, -y - half), math.max(b or -y + half, -y + half)
  end
  return l, t, r - l, b - t
end

-- Asks for the `count` tiles before the kits (0 = none): their handles.
function Kit.ask_lead_tiles(count)
  Kit.lead, Kit.designs = 0, 0
  if count > 0 then
    local lead, designs = VRFW.host.command(Kit.LEAD_TILES, count)
    Kit.lead, Kit.designs = lead or 0, designs or 0
  else
    VRFW.host.command(Kit.LEAD_TILES, 0)
  end
  Kit.RULES.leads[1].handle = Kit.lead ~= 0 and Kit.lead or nil
  Kit.RULES.leads[2].handle = Kit.designs ~= 0 and Kit.designs or nil
end

-- A kit tile is ticked when the team wears its kit; with a combination (or during its steps) when it is one of
-- Kit.ticked, the steps ticking only the kits picked so far.
function Kit.RULES.is_worn(item)
  local _, uniform = VRFW.host.command(Kit.UNIFORM_OF_ITEM, item)
  if Kit.ticked ~= nil and Kit.ticked[uniform] then
    return true
  end
  if Kit.step > 0 then
    return false
  end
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
    Kit.prompts_shown = Kit.prompts_state()
    if not Kit.away_key_on() then
      return false
    end
    Kit.prompts_shown = Kit.prompts_state()
    away.text = Kit.shows_away(Kit.focused) and Kit.AWAY_TEXT or Kit.HOME_TEXT
    return true
  end
  local variant = { name = "BasicQOL.kit_variant_prompt", menu = "equip_uniform_menu_list",
    icon = VRFW.menu_keys.GLYPH_FUNC4, command = @crc:CMD_FUNC4@, order = 2, text = 0 }
  function variant.when()
    local key = Kit.keys_on() and Kit.variant_label(Kit.focused) or nil
    if key == nil or key == "" then
      return false
    end
    variant.text = Kit.text_id(key)
    return true
  end
  -- Accept names the step, or what the tile before the kits does.
  local accept = { name = "BasicQOL.kit_combination_prompt", menu = "equip_uniform_menu_list", icon = Kit.ACCEPT_GLYPH,
    command = @crc:CMD_ENTER@, order = 0, text = Kit.COMBINATION_START, replaces = Kit.ACCEPT_GLYPH }
  function accept.when()
    if Kit.step > 0 then
      accept.text = Kit.STEP_TEXTS[Kit.step]
      return true
    end
    if Kit.on_design_kit(Kit.focused) then
      accept.text = Kit.DESIGN_KEEP
      return true
    end
    accept.text = Kit.on_designs() and Kit.DESIGNS_START or Kit.COMBINATION_START
    return Kit.leads_on and (Kit.on_lead() or Kit.on_designs())
  end
  local back = { name = "BasicQOL.kit_combination_back_prompt", menu = "equip_uniform_menu_list",
    icon = VRFW.menu_keys.GLYPH_BACK, command = VRFW.name_ids.CMD_CANCEL, order = 3, text = Kit.STEP_BACK_TEXT }
  function back.when()
    return Kit.step > 1
  end
  VRFW.footer_prompts.add(accept)
  VRFW.footer_prompts.add(away)
  VRFW.footer_prompts.add(variant)
  VRFW.footer_prompts.add(back)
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
    Kit.focused, Kit.step, Kit.picks, Kit.home_row, Kit.slot_kits = 0, 0, {}, 0, nil
    Kit.leads_on = VRFW.host.config("VRFW", "kit_combination.worn", "boolean")
    Kit.ask_lead_tiles(#Kit.RULES.leads)
    Kit.listen_designs()
    local results = table.pack(retail(...))
    -- The models show what the screen previews: the team set's saved combination is set aside while it runs.
    Kit.read_combination()
    Kit.refresh_ticks()
    if Kit.lead ~= 0 then
      VRFW.host.command(Kit.COMBINATION_PREVIEW, n4, false)
    end
    return table.unpack(results, 1, results.n)
  end)
  wrap("OnEnter", owner, function(retail, ...)
    local handle = Kit.focused
    if Kit.designs_up() then
      return
    end
    if Kit.step > 0 then
      return Kit.pick_step(handle)
    end
    if Kit.on_lead() then
      Kit.play(Kit.SOUND_DECIDE)
      return Kit.start_steps(false)
    end
    if Kit.on_designs() then
      return Kit.enter_designs()
    end
    local away, variant = Kit.shows_away(handle), Kit.shows_variant(handle)
    local before = Kit.design_worn ~= nil and Kit.design_worn.id or 0
    local results = table.pack(retail(...))
    if Kit.on_design_kit(handle) then
      Kit.log("set", n4, "accept on kit", Kit.uniform_of(handle), ": the design it wears stays,", before, "->", before)
    elseif handle ~= nil and handle ~= 0 then
      Kit.erase_combination()
      if Kit.on then
        Kit.wear_shown(handle, away, variant)
      end
      Kit.log("set", n4, "accept on kit", Kit.uniform_of(handle), ": design", before, "->",
        Kit.design_worn ~= nil and Kit.design_worn.id or 0)
    end
    Kit.refresh_prompts()
    return table.unpack(results, 1, results.n)
  end)
  -- Back during the combination's steps goes one step back and keeps the screen open (a true answer).
  wrap("OnBack", owner, function(retail, ...)
    if Kit.designs_up() then
      return 1
    end
    if Kit.step > 0 then
      Kit.step_back()
      return 1
    end
    return retail(...)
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
  wrap("UpdateCharaModel", owner, function(retail, slot, a2, uniform, ...)
    if Kit.swap_from ~= nil and uniform == Kit.swap_from then
      uniform = Kit.swap_to
    end
    if Kit.slot_kits ~= nil and uniform ~= nil and uniform ~= 0 and Kit.slot_kits[slot] ~= nil then
      uniform = Kit.slot_kits[slot]
    end
    local results = table.pack(retail(slot, a2, uniform, ...))
    if not Kit.models_shifted then
      Kit.models_shifted = true
      Kit.shift_models(Kit.MODELS_SHIFT)
    end
    return table.unpack(results, 1, results.n)
  end)
  wrap("FinalizeMenu", owner, function(retail, ...)
    Kit.step, Kit.picks, Kit.slot_kits, Kit.ticked = 0, {}, nil, nil
    if Kit.lead ~= 0 then
      Kit.ask_lead_tiles(0)
      Kit.design_shown = nil
      VRFW.host.command(Kit.COMBINATION_PREVIEW, n4)
    end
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
    BasicQOL.equip_pickers.ask_album(Kit.RULES.missing)
    Kit.dock, Kit.named, Kit.crest = BasicQOL.equip_pickers.dock(), 0, ""
    Kit.crest_kit = VRFW.screen_kit.new({ caps = { [Kit.CREST] = 1 }, redraw = Kit.draw_crest })
  end)
  local wrap = VRFW.host.wrap_once
  local owner = Kit.OWNER .. ".name"
  wrap("OnOpenLayer", owner, function(retail, layer, instance)
    retail(layer, instance)
    if Kit.screen.picker ~= nil and layer == Kit.NAME_PLATE then
      -- the retail card opens with the screen: hidden again, the crest stands in its place
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_VISIBLE@, layer, instance, false)
    elseif layer == Kit.CREST and Kit.crest_kit ~= nil then
      -- an open undoes what was sent to the quad: sent again
      Kit.crest_kit.forget()
      Kit.draw_crest()
    end
  end)
  -- The engine calls this on every frame with the focused kit: the crest follows the cursor at once (asked only when the
  -- focused kit changes), the models load through the picker when the cursor rests (Kit.load_models).
  wrap("UpdateItemEquipMenu", owner, function(retail, handle)
    local picker = Kit.screen.picker
    if picker == nil then
      Kit.focused = handle
      return retail(handle)
    end
    Kit.retail_focus = retail
    if handle ~= Kit.named then
      Kit.show_crest(handle)
    end
    picker:preview(handle)
  end)
  wrap("Step", owner, function(retail, ...)
    retail(...)
    if Kit.screen.picker ~= nil then
      Kit.screen.picker:step()
    end
  end)
end

Kit.declare_prompts()
Kit.wrap_looks()
Kit.wrap_grid()
