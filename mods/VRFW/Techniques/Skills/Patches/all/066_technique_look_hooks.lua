-- lua_patch.scope: every (wraps the game's move row icon and move detail card fills in every menu that has them)
-- VRFW › technique looks, hooks (docs/framework/technique-look.md): after the game's own fill, a move whose kind has a
-- look (VRFW.TechniqueLook) is drawn by VRFW.technique_looks (066_technique_looks.lua, loaded on the first such fill).
--   * SetupCommandActionSkillInfoCategoryIcon (soccer_common): the last step of every move row fill (move lists, the
--     VRFW move plates, the skill board rows and panel), after the plate, the name, the tag and the power.
--   * SetupPersonalPlateSkillDetailInfo (personal_plate_inc): the move detail card (team menu, Special Moves shop,
--     skill board); its layer and instance are the ones of its band's sprite call.
-- Wrappers only (the game's call first, its results returned); no engine call at load.
if VRFW.technique_look_hooks == nil then
  local BAND_SLOT = VRFW.name_ids.sp_base01      -- the detail card's band slot: its sprite call names the card
  local SET_SPRITE = VRFW.commands.SET_SPRITE
  local logged = 0

  --- Advanced: Hooks of the technique looks (installed once per VM).
  VRFW.technique_look_hooks = { LOG_LINES = 5 }

  local function note(what, err)
    if logged < VRFW.technique_look_hooks.LOG_LINES then
      logged = logged + 1
      VRFW.host.command(VRFW.commands.VRFW_LOG, "VRFW technique look", what, tostring(err))
    end
  end

  VRFW.host.wrap("SetupCommandActionSkillInfoCategoryIcon", function(game_icon)
    return function(layer, inst, move, icon_slot, ...)
      local r = table.pack(game_icon(layer, inst, move, icon_slot, ...))
      local ok, err = pcall(function() VRFW.technique_looks.dress_row(layer, inst or 0, move, icon_slot) end)
      if not ok then
        note("row", err)
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.technique_looks.row" })

  VRFW.host.wrap("SetupPersonalPlateSkillDetailInfo", function(game_card)
    return function(move, ...)
      local card = nil
      local function watch(continue, c, layer, atlas, name, slot, z, inst, ...)
        if slot == BAND_SLOT then
          card = { layer, inst }
        end
        return continue(c, layer, atlas, name, slot, z, inst, ...)
      end
      local r = table.pack(VRFW.host.with_commands({ menu = { [SET_SPRITE] = watch } }, game_card, move, ...))
      if card ~= nil then
        local ok, err = pcall(function() VRFW.technique_looks.dress_card(card[1], card[2], move) end)
        if not ok then
          note("card", err)
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.technique_looks.card" })
end
