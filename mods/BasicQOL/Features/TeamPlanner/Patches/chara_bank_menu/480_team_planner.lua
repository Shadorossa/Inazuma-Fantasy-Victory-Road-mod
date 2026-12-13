-- Character bank opened to plan a slot («Plan team»): the list also shows every character not owned, faded; A on an owned
-- card places it in the slot, A on a faded one plans it there.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if VRFW.host ~= nil and BasicQOL.team_planner ~= nil and BasicQOL.team_planner.B == nil then
  local TP = BasicQOL.team_planner
  local Crc = VRFW.crc32
  local B = {
    screen = "chara_bank_menu",
    LIST = Crc("team14_01_chara_bank_list"),
    CHECK_MARK = Crc("team00_01_p4_check_mark"),
    HIDDEN_MESHES = { TP.MESH_LOCK_BIG, TP.MESH_LOCK_SMALL, TP.MESH_BOOKING_BIG, TP.MESH_BOOKING_SMALL },
    BACK = Crc("back"),                          -- OnFunction: back (the bank closes)
    LIST_MODE = "n18",                           -- the bank's retail local: 0 while the list takes A
  }
  TP.B = B

  local function reset()
    B.on, B.set, B.ty, B.slot, B.focus, B.ghosts = false, nil, 0, nil, nil, {}
  end
  reset()

  -- The card param of list row `i` when it is a character not owned, else 0.
  local function entry(i)
    local p = VRFW.host.command(TP.C.BANK_ENTRY, i)
    return type(p) == "number" and p or 0
  end

  -- Draws the card of a character not owned on (layer, inst), faded.
  local function draw(layer, inst, param)
    local usable, alpha, rarity = TP.info()
    if not usable then return end
    local kind = { big = false, leader = false, pos = TP.best_position(param), main = true, manager = false }
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, layer, inst, TP.fill(layer, inst, param, kind, rarity))
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, B.CHECK_MARK, inst, false)
    for _, mesh in ipairs(B.HIDDEN_MESHES) do VRFW.host.menu_command(TP.C.MESH_VISIBLE, layer, mesh, false, inst) end
    TP.alpha(layer, inst, alpha)
    B.ghosts[inst] = true
  end

  local function close()
    if TP.retail("OnFunction") ~= nil then OnFunction(B.BACK) end
  end

  -- A on the focused card of the list.
  local function pick()
    local h = TP.ask("GetSelectedCharaStHdlInList") or 0
    local viewed = TP.viewed_squad(B.screen)
    local set, ty, slot = type(viewed) == "number" and viewed or B.set, B.ty, B.slot
    if TP.occupant(set, ty, slot) ~= 0 then
      TP.log("plan bank: squad", set, ty, "slot", slot, "is no longer empty")
      TP.snd(TP.SY_ERROR)
      return
    end
    if h ~= 0 then
      if TP.in_team(h, set) or not TP.place(set, ty, slot, h) then
        TP.snd(TP.SY_ERROR)
        return
      end
      TP.set_plan(set, ty, slot, 0)
      TP.log("plan bank: squad", set, ty, "slot", slot, "owned card", h, "placed")
    else
      local param = B.focus ~= nil and entry(B.focus) or 0
      if param == 0 or not TP.set_plan(set, ty, slot, param) then
        TP.snd(TP.SY_ERROR)
        return
      end
      TP.log("plan bank: squad", set, ty, "slot", slot, "planned", param)
    end
    TP.snd(TP.SY_OK)
    close()
  end

  TP.wrap(B.screen, "OnInit", function(orig)
    return function(...)
      reset()
      if VRFW.param.has(TP.KEY_PLAN) then
        local set, ty, slot = TP.plan_decode(VRFW.param.get(TP.KEY_PLAN))
        VRFW.param.clear(TP.KEY_PLAN)
        if set ~= nil and TP.info() then
          local n = VRFW.host.command(TP.C.BANK_PLAN, true)
          if type(n) == "number" then
            B.on, B.set, B.ty, B.slot = true, set, ty, slot
            TP.log("plan bank: squad", set, ty, "slot", slot, "characters not owned", n)
          end
        end
      end
      return orig(...)
    end
  end)

  VRFW.host.on(B.screen, "FinalizeMenu", { id = "BasicQOL.team_planner.bank_close", phase = "before", create = true, fn = function()
    if B.on then
      B.on = false
      VRFW.host.command(TP.C.BANK_PLAN, false)
    end
  end })

  -- A list row: a character not owned gets the game's row without its card, then his faded card.
  TP.wrap(B.screen, "UpdateItem", function(orig)
    return function(layer, inst, row, handle, focused, card, ...)
      if not B.on then return orig(layer, inst, row, handle, focused, card, ...) end
      if focused then B.focus = row end
      local param = (handle == 0 and type(row) == "number") and entry(row) or 0
      if param == 0 then
        local r = table.pack(orig(layer, inst, row, handle, focused, card, ...))
        if card and B.ghosts[inst] then
          B.ghosts[inst] = nil
          TP.alpha(layer, inst, 1)
        end
        return table.unpack(r, 1, r.n)
      end
      local r = table.pack(orig(layer, inst, row, handle, focused, false, ...))
      if card then draw(layer, inst, param) end
      return table.unpack(r, 1, r.n)
    end
  end)

  TP.wrap(B.screen, "OnEnter", function(orig)
    return function(layer, a2, ...)
      local mode = VRFW.host.local_value(B.screen, B.LIST_MODE)
      if B.on and layer == B.LIST and (mode == nil or mode == 0) then
        pick()
        return
      end
      return orig(layer, a2, ...)
    end
  end)
end
