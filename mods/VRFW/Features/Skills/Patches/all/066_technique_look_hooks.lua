-- lua_patch.scope: wraps SetupCommandActionSkillInfoCategoryIcon SetupPersonalPlateSkillDetailInfo
-- VRFW › technique looks, hooks (docs/framework/technique-look.md): after the game's own fill, a move whose kind has a
-- look (VRFW.TechniqueLook) is drawn by VRFW.technique_looks (066_technique_looks.lua, loaded on the first such fill).
--   * SetupCommandActionSkillInfoCategoryIcon (soccer_common): the last step of every move row fill (move lists, the
--     VRFW move plates, the skill board rows and panel), after the plate, the name, the tag and the power.
--   * SetupPersonalPlateSkillDetailInfo (personal_plate_inc): the move detail card (team menu, Special Moves shop,
--     skill board); its layer and instance are the ones of its band's sprite call, the move's grade the one the card
--     asks its power at.
-- Wrappers only (the game's call first, its results returned); no engine call at load.
if VRFW.technique_look_hooks == nil then
  local BAND_SLOT = VRFW.name_ids.sp_base01      -- the detail card's band slot: its sprite call names the card
  local SET_SPRITE = VRFW.commands.SET_SPRITE
  local MOVE_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO
  local POWER_FIELD = 6                          -- CMND_GET_SOCCER_SKILL_INFO (move, 6, chara, grade) -> known, power
  local logged = 0

  --- Advanced: Hooks of the technique looks (installed once per VM).
  VRFW.technique_look_hooks = { LOG_LINES = 5 }
  local shooter_stats = nil                      -- the function set_shooter_stats took

  --- Advanced: The mod that knows a player's match stats gives `answer(chara)`: his kick + control, nil when unknown, for the
  --- barrier damage of his shots. The last one given is used. Call: anywhere.
  function VRFW.technique_look_hooks.set_shooter_stats(answer)
    shooter_stats = answer
  end

  --- Advanced: The kick + control of player `chara` (a status handle); nil without set_shooter_stats or when unknown.
  --- Call only from a callback.
  function VRFW.technique_look_hooks.shooter_stats(chara)
    return shooter_stats ~= nil and tonumber(shooter_stats(chara)) or nil
  end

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
    return function(move, owner, ...)
      local card, grade = nil, 0
      local function watch(continue, c, layer, atlas, name, slot, z, inst, ...)
        if slot == BAND_SLOT then
          card = { layer, inst }
        end
        return continue(c, layer, atlas, name, slot, z, inst, ...)
      end
      local function watch_grade(continue, c, asked, field, chara, at, ...)
        if field == POWER_FIELD and asked == move then
          grade = tonumber(at) or 0
        end
        return continue(c, asked, field, chara, at, ...)
      end
      local r = table.pack(VRFW.host.with_commands({ [MOVE_INFO] = watch_grade, menu = { [SET_SPRITE] = watch } }, game_card, move, owner, ...))
      if card ~= nil then
        local ok, err = pcall(function() VRFW.technique_looks.dress_card(card[1], card[2], move, grade, owner) end)
        if not ok then
          note("card", err)
        end
      end
      return table.unpack(r, 1, r.n)
    end
  end, { id = "VRFW.technique_looks.card" })
end
