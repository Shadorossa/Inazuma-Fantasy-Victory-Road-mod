-- Advanced: VRFW hud:tactics
-- Pieces of the match HUD's command menu drawn on copies of the retail super-tactics widget (soccer08_14) and plate
-- (soccer08_12): a plate, the widget's place on the screen, and the retail widget out of the way while a mod's wheel is
-- open over it (docs/framework/tactics-hud.md). Engine calls only inside the functions (nothing at chunk load).
if VRFW.tactics_hud == nil then
  local Tactics = {}
  VRFW.tactics_hud = Tactics
  -- The widget's centre in its layout: the layer's origin is the bottom right corner of the 1920 x 1080 screen, y up.
  local CENTRE_X, CENTRE_Y = -130, 429
  local SCREEN_W, SCREEN_H = 1920, 1080
  -- The size of the hidden widget (0 has no inverse matrix).
  local HIDDEN_SCALE = 0.0001
  local yielding, hidden = {}, false

  --- Advanced: Puts the centre of widget copy `layer` at screen point (x, y), layout units from the top left corner, at `scale`.
  function Tactics.place(layer, x, y, scale)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, layer, scale, scale, 1, 0)
    VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_POS@, layer, x - SCREEN_W - CENTRE_X, SCREEN_H - y - CENTRE_Y, 0, 0)
  end

  --- Advanced: Draws instance `inst` of plate copy `layer` as the retail tactics plates: o.name, o.usable (false = greyed), o.appear (true = its opening animation), o.atlas and o.sprite (crc32; no sprite = no icon).
  function Tactics.plate(layer, inst, o)
    local menu, icon, name = VRFW.host.menu_command, @crc:_icon_tactics_dmy01@, @crc:_text_cmd01@
    if o.appear then
      menu(@crc:CMND_PLAY_ANIME_TYPE@, layer, inst, @crc:Open@, 0)
    end
    menu(@crc:CMND_SET_LAYER_VISIBLE@, layer, inst, true)
    menu(@crc:CMND_SET_MENU_TEXT_STRING@, layer, name, o.name, inst)
    menu(@crc:CMND_SET_MENU_TEXT_VISIBLE@, layer, name, o.name ~= "", inst)
    menu(VRFW.commands.COMMAND_BUTTON_ACTIVE, layer, inst, o.usable)
    -- the retail special tactic's marks
    menu(VRFW.commands.NODE_VISIBLE, layer, @crc:_pos_base03@, false, inst)
    menu(@crc:CMND_SET_MESH_VISIBLE@, layer, icon, o.sprite ~= nil, inst)
    if o.sprite ~= nil then
      menu(VRFW.commands.SET_SPRITE, layer, o.atlas, o.sprite, @crc:icon_tactics_dmy01@, 0, inst)
    end
    menu(@crc:CMND_SET_MESH_VISIBLE@, layer, @crc:_cmd_base_t_grayout01@, not o.usable, inst)
    menu(VRFW.commands.TEXT_SHADE, layer, inst, name, o.usable and 0 or 0.5)
    menu(@crc:CMND_PLAY_ANIME_TYPE@, layer, inst, VRFW.menu_keys.COMMAND_GREY_ANIME, o.usable and 2 or 0)
  end

  --- Advanced: Hides the retail super-tactics widget while any `owner` asks (on = true). The layer shrinks, which the game never does: its visibility and that of its empty slots stay the game's.
  function Tactics.yield(owner, on)
    yielding[owner] = on or nil
    local hide = next(yielding) ~= nil
    if hide ~= hidden then
      hidden = hide
      local scale = hide and HIDDEN_SCALE or 1
      VRFW.host.menu_command(@crc:CMND_SET_LAYER_LOCAL_SCALE@, @crc:soccer08_14_tactics_screen_guide@, scale, scale, 1, 0)
    end
  end

  --- Advanced: A new menu (OnInit): its widget starts shown and nobody asks it away.
  function Tactics.reset()
    yielding, hidden = {}, false
  end
end
