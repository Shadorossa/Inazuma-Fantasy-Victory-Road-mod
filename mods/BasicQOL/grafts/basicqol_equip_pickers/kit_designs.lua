-- BasicQOL kit designs in the kit picker (docs/mods/basicqol.md, B3; docs/framework/kit-colours.md): the tile after the
-- «C», four kits in the player's own colours. Accept opens the screen basicqol_kit_designs_menu over the picker: the
-- saved designs, or without one the same four steps as the «C» and then the colours of the four kits picked. The screen
-- tells its page and its kits by a menu event, VRFW the kits whose textures it made by a feed, and the four models
-- behind the screen show them. The rest of the picker is kit_picker.lua.
BasicQOL = BasicQOL or {}
BasicQOL.kit_picker = BasicQOL.kit_picker or {}
local Kit = BasicQOL.kit_picker

-- ([team set]) -> the slot's designs and the id of the one the team set wears; (team set, four pairs of kit and colours)
-- -> their textures are made and nothing is saved.
Kit.DESIGNS = @crc:CMND_VRFW_KIT_DESIGNS@
Kit.DESIGN_PREVIEW = @crc:CMND_VRFW_KIT_DESIGN_PREVIEW@
Kit.DESIGNS_MENU = @crc:basicqol_kit_designs_menu@
-- What the screen reads when it opens: the team set, and the four kits just picked (0 = the saved designs).
Kit.DESIGNS_SET_PARAM, Kit.DESIGNS_KIT_PARAM = "BasicQOL.KitDesigns.Set", "BasicQOL.KitDesigns.Kit"
-- What the screen tells (page, whether another four kits are to be picked, its four kits), and VRFW's made textures (a
-- count, then the kit each look wears; the count alone when nothing is coloured).
Kit.DESIGNS_EVENT, Kit.DRESSED_FEED = "BasicQOL.kit_designs", "VRFW.kit_colours"
Kit.DESIGNS_START = @crc:BasicQOL.kit_designs_open@
Kit.DESIGNS_SPRITE = @crc:basicqol_picker_designs@

-- The tile's handle (0 = no tile), the screen's page (0 = closed), whether the steps that run are a design's, how many
-- designs the slot has and the one the team set wears ({ id, kits, colours }, nil = none; read at the screen's start and
-- after each change, never per frame), and the design the models show: its kits, and the same ones in the player's
-- colours once their textures are made.
Kit.designs, Kit.designs_page, Kit.designing = 0, 0, false
Kit.design_count, Kit.design_worn, Kit.design_shown = 0, nil, nil
-- The footer hidden while the screen shows its own (VRFW.bottom_bars).
Kit.hidden_bars = nil

function Kit.on_designs()
  return Kit.designs ~= 0 and Kit.focused == Kit.designs
end

-- The slot's designs and the one the team set wears.
function Kit.read_designs()
  Kit.design_count, Kit.design_worn = 0, nil
  if Kit.designs == 0 then
    return
  end
  local list, worn = VRFW.host.command(Kit.DESIGNS, n4)
  for _, design in ipairs(type(list) == "table" and list or {}) do
    Kit.design_count = Kit.design_count + 1
    if design.id == worn then
      Kit.design_worn = design
    end
  end
end

-- The models show no design: no texture is made for them.
function Kit.hide_design()
  if Kit.design_shown ~= nil then
    Kit.design_shown = nil
    VRFW.host.command(Kit.COMBINATION_PREVIEW, n4, false)
  end
end

-- The design the models show for the preview of row `handle`: with the screen closed, the team's on its tile.
function Kit.follow_design(handle)
  if Kit.designs_page ~= 0 then
    return
  end
  local design = Kit.step == 0 and Kit.designs ~= 0 and handle == Kit.designs and Kit.design_worn or nil
  if design == nil then
    Kit.hide_design()
  elseif Kit.design_shown == nil or Kit.design_shown.id ~= design.id then
    Kit.design_shown = { id = design.id, kits = design.kits }
    local pairs_of = {}
    for look = 1, 4 do
      pairs_of[2 * look - 1], pairs_of[2 * look] = design.kits[look], design.colours[look]
    end
    VRFW.host.command(Kit.DESIGN_PREVIEW, n4, table.unpack(pairs_of, 1, 8))
  end
end

-- VRFW made the textures of the shown design (`kits`, one per look), or it has no colours (none): the models follow.
function Kit.on_dressed(_, ...)
  if Kit.design_shown == nil then
    return
  end
  local kits = { ... }
  Kit.design_shown.dressed = #kits == 4 and kits or nil
  Kit.refresh_preview()
end

-- The screen is up, or on its way.
function Kit.designs_up()
  return Kit.designs ~= 0 and (VRFW.host.menu_command(VRFW.commands.IS_EXIST_MENU_OBJECT, Kit.DESIGNS_MENU) == true
    or VRFW.host.command(VRFW.commands.IS_OPENING_MENU_OBJECT, Kit.DESIGNS_MENU) == true)
end

-- Opens the screen over the picker: on the colours of `kits` (the four just picked), or on the saved designs (nil).
function Kit.open_designs(kits)
  VRFW.param.replace(Kit.DESIGNS_SET_PARAM, n4)
  for look = 1, 4 do
    VRFW.param.set_u32(Kit.DESIGNS_KIT_PARAM .. look, kits ~= nil and kits[look] or 0)
  end
  Kit.log("set", n4, "opens the kit designs", kits ~= nil and "with four kits" or "saved")
  VRFW.host.command(VRFW.commands.OPEN_MENU_OBJECT, Kit.DESIGNS_MENU)
end

-- The screen's page changed: open, the models show its kits and the picker's footer and crest go; closed, the picker is
-- as it was, with what was saved, or starts the steps of another four kits (`again`).
function Kit.on_designs_page(page, again, ...)
  local was = Kit.designs_page
  Kit.designs_page = page
  if page ~= 0 then
    Kit.hidden_bars = Kit.hidden_bars or VRFW.bottom_bars.hide(VRFW.bottom_bars.guides())
    Kit.design_shown = { kits = { ... } }
    Kit.show_crest(Kit.focused)
    Kit.refresh_preview()
    return
  end
  if Kit.hidden_bars ~= nil then
    VRFW.bottom_bars.show(Kit.hidden_bars)
    Kit.hidden_bars = nil
  end
  if was ~= 0 then
    Kit.hide_design()
  end
  Kit.read_combination()
  Kit.show_crest(Kit.focused)
  if again == true then
    Kit.start_steps(true)
  else
    Kit.set_step(0)
  end
end

-- Accept on the tile: the saved designs, or the steps when there is none yet.
function Kit.enter_designs()
  Kit.play(Kit.SOUND_DECIDE)
  if Kit.design_count > 0 then
    Kit.open_designs(nil)
  else
    Kit.start_steps(true)
  end
end

-- Step 4 of a design picked: the steps end, nothing is worn yet and the screen opens on the colours of the four kits.
function Kit.finish_design()
  local kits = { table.unpack(Kit.picks, 1, 4) }
  Kit.play(Kit.SOUND_DECIDE)
  Kit.set_step(0)
  Kit.open_designs(kits)
end

-- The events of the screen and of VRFW's textures, for as long as the picker is open.
function Kit.listen_designs()
  Kit.designs_page, Kit.designing, Kit.design_shown, Kit.hidden_bars = 0, false, nil, nil
  if Kit.designs == 0 then
    return
  end
  VRFW.menu_event.on(Kit.DESIGNS_EVENT, Kit.RULES.menu, Kit.OWNER .. ".designs", Kit.on_designs_page)
  VRFW.menu_event.listen(Kit.DRESSED_FEED, Kit.OWNER .. ".dressed", Kit.on_dressed)
end
