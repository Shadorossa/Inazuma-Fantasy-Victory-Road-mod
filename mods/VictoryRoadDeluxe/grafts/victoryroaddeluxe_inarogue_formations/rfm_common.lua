  local RF = {
    SLOT = @crc:CMND_VICTORYROADDELUXE_INAROGUE_SLOT@,         -- () -> rogueSlot, active, returnSlot, rogueHasGame
    OWNED = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_FORM_OWNED@,     -- (formId) -> locked, owned, rarity, ownedCount, total
    FORM_INFO = @crc:CMND_GET_SOCCER_FORMATION_INFO@,
    LIST = 3873858080,                  -- win05_01_general_sub_list_formation (focus layer of the list)
    ITEM = 1027507646,                  -- win05_02_general_sub_list_item (one instance per visible row)
    LIST_IDX = 1335605971,              -- () -> focused data index
    T_ON = 808187266, T_OFF = 3180095505,
    GRAY_BASE = @crc:_list_base01_gray@,
    MESH = @crc:CMND_SET_MESH_VISIBLE@,                  -- CMND_SET_MESH_VISIBLE (layer, mesh, visible, inst)
    TEXT = @crc:CMND_SET_MENU_TEXT_STRING@,                  -- CMND_SET_MENU_TEXT_STRING (layer, node, text, inst)
    INFO = 2021684813, INFO_DESC = 3237700098, -- the formation panel and its description text
    SE = @crc:CMND_SND_PLAY_SE@, SE_NG = @crc:sy0003@,
    GET_VS = @crc:CMND_GET_VS_USE_TEAM_SET@,                -- CMND_GET_VS_USE_TEAM_SET
    GET_SET = @crc:CMND_GET_TEAM_SET_INFO@,               -- CMND_GET_TEAM_SET_INFO (set, team, 4) -> ok, formId
    SET_SET = @crc:CMND_SET_TEAM_SET_INFO@,               -- CMND_SET_TEAM_SET_INFO (set, team, 3, formId)
    DEFAULT = @crc:btl_fm000001@,               -- 4-4-2 Diamante (retail, always owned)
    LOCKED_DESC = @crc:VictoryRoadDeluxe.InaRogue.formation.locked@,   -- text row: rarity, owned, total
    TEXT_GET = @crc:CMND_TEXT_GET@,              -- CMND_TEXT_GET (text id) -> the text in the game's language
    on = nil, idx = {}, tint = {}, focus = nil, logs = 0,
  }

  -- Returns a text row in the game's language ("" when missing).
  function RF.text(id, ...)
    local s = VRFW.host.command(RF.TEXT_GET, id)
    local ok = s ~= nil
    if not ok or type(s) ~= "string" then
      return ""
    end
    return VRFW.text_fold.fill_template(s, ...)
  end

  function RF.log(...)
    if RF.logs < 40 then
      RF.logs = RF.logs + 1
      VRFW.logger.new("rogue formations")(...)
    end
  end

  function RF.check()
    if RF.on == nil then
      local rs, act = VRFW.host.command(RF.SLOT)
      local ok = rs ~= nil
      RF.on = ok and type(rs) == "number" and rs == act
      if RF.on then
        RF.log("INAROGUE mode: loot formations lock")
      end
    end
    return RF.on
  end

  function RF.locked(id)
    if type(id) ~= "number" then
      return false
    end
    local locked, _, rar, n, tot = VRFW.host.command(RF.OWNED, id)
    local ok = locked ~= nil
    if ok and locked == true then
      return true, rar, n, tot
    end
    return false
  end

  -- run fn(...) and return the first formId the retail code asked the name of (@crc:CMND_GET_SOCCER_FORMATION_INFO@ op 7), plus fn's results
  function RF.spy(fn, ...)
    local seen = nil
    local function note(nxt, cmd, op, id, ...)
      if seen == nil and op == 7 then
        seen = id
      end
      return nxt(cmd, op, id, ...)
    end
    local r = table.pack(true, VRFW.host.with_commands({[RF.FORM_INFO] = note}, fn, ...))
    return seen, r
  end

  -- grey / normal look of one row instance (instances are recycled while scrolling)
  function RF.paint(inst, id)
    if type(inst) ~= "number" then
      return
    end
    local lk = id ~= nil and RF.locked(id)
    if lk then
      VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, RF.ITEM, inst, RF.T_ON, 0.5)
      VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, RF.ITEM, inst, RF.T_OFF, 0.5)
      VRFW.host.menu_command(RF.MESH, RF.ITEM, RF.GRAY_BASE, true, inst)
      RF.tint[inst] = true
    elseif RF.tint[inst] then
      VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, RF.ITEM, inst, RF.T_ON, 0)
      VRFW.host.menu_command(VRFW.commands.TEXT_SHADE, RF.ITEM, inst, RF.T_OFF, 0)
      VRFW.host.menu_command(RF.MESH, RF.ITEM, RF.GRAY_BASE, false, inst)
      RF.tint[inst] = nil
    end
  end

  -- Wraps the list update.
  VRFW.host.wrap("UpdateListItem", function(orig)
    return function(a0, a1, ...)
      if not RF.check() then
        return orig(a0, a1, ...)
      end
      local id, r = RF.spy(orig, a0, a1, ...)
      RF.idx[a0] = id
      RF.paint(a1, id)
      return table.unpack(r, 2, r.n)
    end
  end)

  -- Moving the cursor previews the formation (retail).
  VRFW.host.wrap("OnMoveListItem", function(orig)
    return function(...)
      if not RF.check() then
        return orig(...)
      end
      local id, r = RF.spy(orig, ...)
      if id ~= nil then
        RF.focus = id
        local lk, rar, n, tot = RF.locked(id)
        if lk then
          local s = RF.text(RF.LOCKED_DESC, tonumber(rar) or 0, tonumber(n) or 0, tonumber(tot) or 0)
          VRFW.host.menu_command(RF.TEXT, RF.INFO, RF.INFO_DESC, s, 0)
        end
      end
      return table.unpack(r, 2, r.n)
    end
  end)

  -- Aceptar on a locked row
  VRFW.host.wrap("OnDecideFocusCommon", function(orig)
    return function(a0, a1, ...)
      if a0 == RF.LIST and RF.check() then
        local i = VRFW.host.menu_command(RF.LIST_IDX)
        local ok = i ~= nil
        local id = ok and RF.idx[i] or nil
        if id == nil then
          id = RF.focus
        end
        if id ~= nil and RF.locked(id) then
          VRFW.host.command(RF.SE, RF.SE_NG)
          RF.log("refused: formation", id, "is locked")
          return
        end
      end
      return orig(a0, a1, ...)
    end
  end)

  function RF.fix()
    local set = VRFW.host.command(RF.GET_VS)
    local okv = set ~= nil
    if not okv or type(set) ~= "number" then
      return
    end
    local got, fid = VRFW.host.command(RF.GET_SET, set, 0, 4)
    local ok = got ~= nil
    if ok and got == true and RF.locked(fid) then
      VRFW.host.command(RF.SET_SET, set, 0, 3, RF.DEFAULT)
      RF.log("team set", set, "used locked formation", fid, "-> 4-4-2 Diamante")
    end
  end
