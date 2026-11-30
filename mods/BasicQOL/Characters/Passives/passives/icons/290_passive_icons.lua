-- BasicQOL passive icons (player plate and team dock): the effect icon a mod declares for its passives, the icon block
-- of the editor's list rows, and the second archetype on the player header (docs/mods/basicqol.md, B13).
BasicQOL = BasicQOL or {}
if BasicQOL.passive_icons == nil then
  local crc32 = VRFW.crc32
  local C = VRFW.commands
  local I = {
    PLATE_ATLAS = crc32("#/menu/00_soccer/soccer11/soccer11_20/soccer11_20.g4tx"),
    -- The per-language atlas of the effect icons, and the retail passive row's icon slot.
    EFFECT_ATLAS = crc32("#/menu/200_icon/08_icon_teambuff/<LG>/icon_teambuff.g4tx"),
    EFFECT_SLOT = crc32("icon_teambuff_dmy01"),
    -- The icon block of an editor list row: its backing quad, that quad's texture slot and the masked icon it replaces.
    ROW_BACK_MESH = crc32("_icon_cmd_type_base01"),
    ROW_BACK_SLOT = crc32("icon_cmd_type_base01"),
    ROW_MASKED_MESH = crc32("_icon_cmd_type_dmy01"),
    -- The plate's passive tiles: a plain slot and a slot with a build badge.
    SLOT_TILE = crc32("teambuff_base01"),
    BUILD_TILE = crc32("teambuff_base02"),
    -- The player headers that show the second archetype (player plate and team dock, skill screen).
    HEADER_LAYERS = {
      [crc32("soccer11_04_formation_chara_status")] = true,
      [crc32("soccer11_04_chara_status")] = true,
    },
    -- The header kind that shows no player.
    HEADER_KIND_NONE = 6,
    -- The special slot's tile of the declared slot rules (0 = none); the plate sets it.
    special_tile = 0,
    effect_icons = {},
  }
  BasicQOL.passive_icons = I

  --- BasicQOL.passive_icons.effect_icon(effect): the sprite a mod declares for an effect, asked once, or nil for the game's icon.
  function I.effect_icon(effect)
    if type(effect) ~= "number" or effect == 0 then
      return nil
    end
    local sprite = I.effect_icons[effect]
    if sprite == nil then
      sprite = VRFW.host.command(C.VRFW_PASSIVE_CONFIG_EFFECT_ICON, effect)
      sprite = type(sprite) == "number" and sprite or 0
      I.effect_icons[effect] = sprite
    end
    return sprite ~= 0 and sprite or nil
  end

  --- BasicQOL.passive_icons.row_effect_icon(layer, instance, effect): draws a declared effect icon on a passive row; true when drawn.
  function I.row_effect_icon(layer, instance, effect)
    local sprite = I.effect_icon(effect)
    if sprite ~= nil then
      VRFW.host.menu_command(C.SET_SPRITE, layer, I.EFFECT_ATLAS, sprite, I.EFFECT_SLOT, 0, instance)
    end
    return sprite ~= nil
  end

  --- BasicQOL.passive_icons.row_backing(layer, instance, show, badge, special): the tile behind an editor list row's icon.
  function I.row_backing(layer, instance, show, badge, special)
    VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, I.ROW_MASKED_MESH, false, instance)
    VRFW.host.menu_command(C.SET_MESH_VISIBLE, layer, I.ROW_BACK_MESH, show == true, instance)
    if show then
      local tile = special and I.special_tile ~= 0 and I.special_tile or nil
      VRFW.host.menu_command(C.SET_SPRITE, layer, I.PLATE_ATLAS, tile or (badge and I.BUILD_TILE) or I.SLOT_TILE,
        I.ROW_BACK_SLOT, 0, instance)
    end
  end

  for _, stem in ipairs({ "personal_plate_menu", "team_dock_formation_menu" }) do
    -- The game's row icon, then the declared icon of the effect over it.
    VRFW.host.on(stem, "SwapPassiveSkillEffectIcon", { id = "BasicQOL.passive_icons_effect", phase = "around",
      fn = function(swap, layer, instance, effect, ...)
        local r = table.pack(swap(layer, instance, effect, ...))
        pcall(I.row_effect_icon, layer, instance, effect)
        return table.unpack(r, 1, r.n)
      end })
    -- The game's header, then the second archetype of a player with two.
    VRFW.host.on(stem, "UpdateCharaStatusPlateInfoByCharaStHdl", { id = "BasicQOL.passive_icons_header", phase = "around",
      fn = function(update, layer, instance, handle, a4, a5, kind, ...)
        local r = table.pack(update(layer, instance, handle, a4, a5, kind, ...))
        if I.HEADER_LAYERS[layer] and kind ~= I.HEADER_KIND_NONE and BasicQOL.archetype_header ~= nil then
          pcall(BasicQOL.archetype_header.draw_second, layer, instance, handle)
        end
        return table.unpack(r, 1, r.n)
      end })
  end
end
