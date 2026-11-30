-- lua_patch.scope: lazy
-- The team planner's menu side shared by the screens that show squads: "team_dock_formation_menu",
-- "soccer_team_dock_menu" and "chara_bank_menu" (their own files are Teams/Planner/team_planner/<screen>). It draws planned
-- cards («ghosts») faded in empty slots, places owned copies by itself and keeps the plan commands of
-- Teams/Planner/Scripts/team_planner.lua in one place.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.team_planner == nil then
  local Crc = VRFW.crc32
  local Cmd = VRFW.commands
  local TP = {}
  --- The team planner of the menus (docs/mods/basicqol.md, B5).
  BasicQOL.team_planner = TP

  TP.C = {
    INFO = Crc("CMND_BASICQOL_TP_INFO"),
    LIST = Crc("CMND_BASICQOL_TP_LIST"),
    SET = Crc("CMND_BASICQOL_TP_SET"),
    CANDIDATES = Crc("CMND_BASICQOL_TP_CANDIDATES"),
    ASSIGNED = Crc("CMND_BASICQOL_TP_ASSIGNED"),
    MOVE = Crc("CMND_BASICQOL_TP_MOVE"),
    PENDING = Crc("CMND_BASICQOL_TP_PENDING"),
    BANK_PLAN = Crc("CMND_BASICQOL_TP_BANK_PLAN"),
    BANK_ENTRY = Crc("CMND_BASICQOL_TP_BANK_ENTRY"),
    LAYER_VISIBLE = Cmd.SET_LAYER_VISIBLE,       -- (layer, instance, on)
    MESH_VISIBLE = Cmd.SET_MESH_VISIBLE,         -- (layer, mesh, on, instance)
    MODEL_ALPHA = Cmd.SET_LAYER_MODEL_ALPHA,     -- (layer, instance, 0, alpha)
    TEXT_ALPHA = Cmd.SET_MENU_TEXT_ALPHA,        -- (layer, instance, text node, alpha)
    PRIM_ALPHA = Cmd.SET_PRIM_ALPHA,             -- (layer, instance, prim, alpha)
    FORMATION_INFO = Cmd.GET_SOCCER_FORMATION_INFO, -- (6, formation, slot) -> ok, position type
    VS_TEAM = Cmd.GET_VS_USE_TEAM_SET,           -- the active squad's team set
    HAS_FOCUS = Cmd.IS_CTRL_FOCUS_ACTIVE,        -- (layer[, instance]) -> true when it holds the focus
    PLACE_CHECK = Cmd.TEAM_PLACE_CHECK,          -- (handle, set, slot, from set, type) -> accepted, code
    PLACE = Cmd.TEAM_PLACE,                      -- (set, slot, from set, handle, type): the game's placement
    PLACE_PREP = 2379170951,                     -- (handle): readies a bank card for the placement
  }
  TP.FORMATION_INFO_KIND = 6                     -- FORMATION_INFO's first argument: a slot's position type
  TP.CARD = Crc("team00_01_chara_card_for_soccer")
  TP.LEADER = Crc("team00_01_chara_card_for_leader")
  TP.BLANK = Crc("team00_01_p1_chara_card_blank")
  TP.BLANK_LEADER = Crc("team00_01_p1_chara_card_blank_for_leader")
  TP.PRIMS = { Crc("num_chr_l01"), Crc("num_chr_s01") }
  TP.MESH_LOCK_BIG, TP.MESH_LOCK_SMALL = Crc("_icon_lock01"), Crc("_icon_lock02")
  TP.MESH_BOOKING_BIG, TP.MESH_BOOKING_SMALL = Crc("_icon_card01"), Crc("_icon_card02")
  TP.MESH_BLANK_BIG, TP.MESH_BLANK_SMALL = Crc("_chr_blank01"), Crc("_chr_blank_s01")
  TP.MESH_SOURCE_BIG, TP.MESH_SOURCE_SMALL = Crc("_chr_change_blank01"), Crc("_chr_change_blank_s01")
  TP.NEXT_DOCK = VRFW.menu_keys.NEXT_DOCK        -- OnFunction: L1 / R1, the next squad
  TP.FROM_BANK = 16                              -- PLACE's «from set» of a card taken from the bank
  TP.SY_OK, TP.SY_ERROR = Crc("sy0000"), Crc("sy0003")
  -- Menu parameters between the screens: a bank request (team set, and the slot when it plans one), the plan bank's
  -- squad, and the dock's X handed to the lineup screen.
  TP.KEY_BANK = Crc("basicqol_tp_bank_req")
  TP.KEY_BANK_SLOT = Crc("basicqol_tp_bank_slot")
  TP.KEY_PLAN = Crc("basicqol_tp_bank_plan")
  TP.KEY_AUTO_MOVE = Crc("basicqol_tp_auto_move")
  -- A plan code packs the squad and slot of the plan bank into one parameter: set * 256 + type * 32 + slot.
  TP.CODE_SET, TP.CODE_TYPE = 256, 32
  -- The retail locals of the squad on each screen (VRFW.host.hosts[stem].L).
  TP.VIEWED = {
    soccer_team_dock_menu = { set = "n5", ty = "n10" },
    team_dock_formation_menu = { set = "n", ty = "n10" },
    chara_bank_menu = { set = "n5" },
  }
  TP.ghost = {}      -- slot -> param drawn as a ghost on this screen
  TP.hold = nil      -- the ghost the player carries on the lineup screen: { set, ty, slot, param }
  TP.keep_plans = false

  --- The plan code of squad (set, ty) slot `slot`.
  function TP.plan_code(set, ty, slot)
    return set * TP.CODE_SET + (ty or 0) * TP.CODE_TYPE + slot
  end

  --- The squad and slot of a plan code: set, type, slot; nil when it is none.
  function TP.plan_decode(code)
    if type(code) ~= "number" or code < 0 then return nil end
    return math.floor(code / TP.CODE_SET), math.floor((code % TP.CODE_SET) / TP.CODE_TYPE), code % TP.CODE_TYPE
  end

  function TP.log(...)
    TP.logger = TP.logger or VRFW.logger.new("BasicQOL team planner")
    TP.logger(...)
  end

  function TP.snd(id)
    VRFW.host.command(Cmd.SND_PLAY_SE, id)
  end

  --- Shows text row `key` (basicqol_tp_<key>) in the game's general window, %d / %s filled from the values.
  function TP.msg(key, ...)
    local text = VRFW.host.command(Cmd.TEXT_GET, Crc("basicqol_tp_" .. key))
    if type(text) ~= "string" or text == "" then
      TP.log("text basicqol_tp_" .. key .. " missing")
      return
    end
    if select("#", ...) > 0 then
      local ok, filled = pcall(string.format, text, ...)
      text = ok and filled or text
    end
    VRFW.host.command(VRFW.question.OPEN, text, 0, 0, 0, 0, 0, false)
  end

  --- usable, ghost alpha, display rarity.
  function TP.info()
    local usable, alpha, rarity = VRFW.host.command(TP.C.INFO)
    if usable ~= true then return false, 1, 0 end
    return true, alpha, rarity
  end

  --- slot -> param of squad (set, ty).
  function TP.plans(set, ty)
    local out = {}
    local text = VRFW.host.command(TP.C.LIST, set, ty or 0)
    if type(text) == "string" then
      for slot, param in text:gmatch("(%d+):(%d+)") do out[tonumber(slot)] = tonumber(param) end
    end
    return out
  end

  function TP.set_plan(set, ty, slot, param)
    return VRFW.host.command(TP.C.SET, set, ty or 0, slot, param or 0) == true
  end

  -- The global function `name` of this screen, or nil.
  local function retail(name)
    local fn = rawget(_ENV, name)
    return type(fn) == "function" and fn or nil
  end
  TP.retail = retail

  -- The first result of retail function `name` called with the arguments; nil when it is missing or fails.
  local function ask(name, ...)
    local fn = retail(name)
    if fn == nil then return nil end
    local ok, value = pcall(fn, ...)
    if not ok then return nil end
    return value
  end
  TP.ask = ask

  --- The character in squad slot `slot` (0 = empty).
  function TP.occupant(set, ty, slot)
    local h = ask("SearchTeamSetCharaStHdlByScPosNo", slot, set, ty or 0)
    if type(h) ~= "number" or h == 0 or ask("IsInvalidSoccerCharaHdl", h) == true then return 0 end
    return h
  end

  --- The slots of squad (set, ty) that hold a ghost (planned and still empty), and their count. A plan whose slot the
  --- player filled by hand is dropped (unless TP.keep_plans).
  function TP.ghost_slots(set, ty)
    local out, n = {}, 0
    for slot, param in pairs(TP.plans(set, ty)) do
      if TP.occupant(set, ty, slot) ~= 0 then
        if not TP.keep_plans then
          TP.set_plan(set, ty, slot, 0)
          TP.log("squad", set, ty, "slot", slot, "filled by hand: plan dropped")
        end
      else
        out[slot] = param
        n = n + 1
      end
    end
    return out, n
  end

  function TP.has_ghosts(set, ty)
    if type(set) ~= "number" or not TP.info() then return false end
    local _, n = TP.ghost_slots(set, ty or 0)
    return n > 0
  end

  local function in_team(h, set)
    return ask("IsCharaInTeam", h, set) == true
  end
  TP.in_team = in_team

  --- Places owned character `h` into a squad slot with the game's own check and bank placement: true when it stuck.
  function TP.place(set, ty, slot, h)
    local accept, code = VRFW.host.command(TP.C.PLACE_CHECK, h, set, slot, TP.FROM_BANK, ty)
    if not accept then
      TP.log("squad", set, ty, "slot", slot, "copy", h, "refused by the game's check, code", tostring(code))
      return false
    end
    VRFW.host.menu_command(TP.C.PLACE_PREP, h)
    VRFW.host.command(TP.C.PLACE, set, slot, TP.FROM_BANK, h, ty)
    if TP.occupant(set, ty, slot) == h then return true end
    TP.log("squad", set, ty, "slot", slot, "placement of", h, "did not stick")
    return false
  end

  --- Places the best owned copy of a ghost's card: its handle, or nil.
  function TP.assign_slot(set, ty, slot, param)
    local list = VRFW.host.command(TP.C.CANDIDATES, param)
    if type(list) ~= "string" then return nil end
    for text in list:gmatch("%d+") do
      local h = tonumber(text)
      if not in_team(h, set) and TP.place(set, ty, slot, h) then
        VRFW.host.command(TP.C.ASSIGNED, set, ty, slot, h)
        return h
      end
    end
    return nil
  end

  --- Places an owned copy into every ghost of every squad that has one: how many were placed.
  function TP.assign_all()
    if not TP.info() then return 0 end
    local squads = VRFW.host.command(TP.C.PENDING)
    if type(squads) ~= "string" then return 0 end
    local n = 0
    for s, t in squads:gmatch("(%d+):(%d+)") do
      local set, ty = tonumber(s), tonumber(t)
      for slot, param in pairs(TP.ghost_slots(set, ty)) do
        if TP.assign_slot(set, ty, slot, param) then n = n + 1 end
      end
    end
    if n > 0 then TP.log("assigned", n, "planned player(s)") end
    return n
  end

  --- Sets the alpha of a card: its model, name and level number.
  function TP.alpha(layer, inst, a)
    VRFW.host.menu_command(TP.C.MODEL_ALPHA, layer, inst, 0, a)
    VRFW.host.menu_command(TP.C.TEXT_ALPHA, layer, inst, VRFW.player_card.NAME, a)
    for _, prim in ipairs(TP.PRIMS) do VRFW.host.menu_command(TP.C.PRIM_ALPHA, layer, inst, prim, a) end
  end

  -- The formation of the squad on screen.
  local function formation_id()
    for _, name in ipairs({ "GetTeamDockFormationId", "GetApplyFormationId" }) do
      local id = ask(name)
      if type(id) == "number" and id ~= 0 then return id end
    end
    return 0
  end

  --- The position type a card of `param` shows when it plays nowhere fixed.
  function TP.best_position(param)
    local p = ask("GetSoccerCharaCalcParamBestPositionTypeByCharaParamID", param, 0)
    local sp = p ~= nil and ask("ConvertPosTypeToScPosType", p) or nil
    return type(sp) == "number" and sp or 0
  end

  --- The face type the cards of this screen show.
  function TP.face()
    local f = ask("GetCharaFaceType")
    return type(f) == "number" and f or 0
  end

  --- Fills card (layer, inst) with the card of `param`: true when drawn. big / leader / main / manager: the card's kind.
  function TP.fill(layer, inst, param, kind, rarity)
    local drawn = VRFW.host.menu_command(VRFW.player_card.FILL, layer, inst, param, kind.big, kind.leader, kind.pos, TP.face(),
      1, false, false, rarity, 0, false, kind.main, 0, false, false, kind.manager)
    return drawn ~= false
  end

  --- Draws the ghost of `param` as the card of slot `slot` on a layer instance: true when drawn.
  function TP.draw_card(layer, inst, slot, param, rarity, alpha)
    local leader = slot == VRFW.team_slots().COACH_SLOT
    local main = not leader and ask("IsMainMember", slot) == true
    local big = leader or ask("IsCharaCardBigtype", slot, TP.CARD) == true
    local pos = 0
    if main then
      local got, p = VRFW.host.command(TP.C.FORMATION_INFO, TP.FORMATION_INFO_KIND, formation_id(), slot)
      pos = (got and type(p) == "number") and p or 0
    elseif not leader then
      pos = TP.best_position(param)
    end
    local kind = { big = big, leader = leader, pos = pos, main = main, manager = not leader and ask("IsManager", slot) == true }
    if not TP.fill(layer, inst, param, kind, rarity) then
      TP.log("ghost", slot, param, "not drawn")
      return false
    end
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, layer, inst, true)
    -- the lock icon marks a ghost
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, layer, TP.MESH_LOCK_BIG, big, inst)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, layer, TP.MESH_LOCK_SMALL, not big, inst)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, layer, TP.MESH_BOOKING_BIG, false, inst)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, layer, TP.MESH_BOOKING_SMALL, false, inst)
    TP.alpha(layer, inst, alpha)
    return true
  end

  -- The card layer and instance of slot `slot`.
  local function card_of(slot)
    if slot == VRFW.team_slots().COACH_SLOT then return TP.LEADER, 0, TP.BLANK_LEADER end
    return TP.CARD, slot, TP.BLANK
  end
  TP.card_of = card_of

  --- Draws the ghost of `param` on slot `slot`: true when drawn.
  function TP.draw(slot, param, rarity, alpha)
    local layer, inst, blank = card_of(slot)
    if not TP.draw_card(layer, inst, slot, param, rarity, alpha) then return false end
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, blank, inst, false)
    TP.ghost[slot] = param
    return true
  end

  --- The card of slot `slot` is no ghost any more.
  function TP.unghost(slot)
    if TP.ghost[slot] == nil then return end
    TP.ghost[slot] = nil
    local layer, inst = card_of(slot)
    TP.alpha(layer, inst, 1)
  end

  --- Draws the ghosts of squad (set, ty) (only slot `only` when given) and clears the ghosts that left.
  function TP.ghosts(set, ty, only)
    if type(set) ~= "number" then return end
    local usable, alpha, rarity = TP.info()
    if not usable then return end
    ty = ty or 0
    local ghosts = TP.ghost_slots(set, ty)
    local held = TP.hold
    if held ~= nil and held.set == set and held.ty == ty then ghosts[held.slot] = nil end
    for slot in pairs(TP.ghost) do
      if (only == nil or only == slot) and ghosts[slot] == nil then
        TP.unghost(slot)
        if TP.occupant(set, ty, slot) == 0 then
          local layer, inst = card_of(slot)
          VRFW.host.menu_command(TP.C.LAYER_VISIBLE, layer, inst, false)
          local leader = slot == VRFW.team_slots().COACH_SLOT
          ask("UpdateMemberCharaBlankSlot", inst, true, leader or nil)
        end
      end
    end
    for slot, param in pairs(ghosts) do
      if only == nil or only == slot then TP.draw(slot, param, rarity, alpha) end
    end
  end

  --- Marks the slot a held ghost left.
  function TP.mark_held_slot(slot)
    local big = ask("IsCharaCardBigtype", slot) == true
    VRFW.host.menu_command(TP.C.LAYER_VISIBLE, TP.BLANK, slot, true)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, TP.BLANK, TP.MESH_BLANK_BIG, false, slot)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, TP.BLANK, TP.MESH_BLANK_SMALL, false, slot)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, TP.BLANK, TP.MESH_SOURCE_BIG, big, slot)
    VRFW.host.menu_command(TP.C.MESH_VISIBLE, TP.BLANK, TP.MESH_SOURCE_SMALL, not big, slot)
  end

  --- Wraps global `name` of screen `stem`: make(previous) answers the new function.
  function TP.wrap(stem, name, make)
    local ok, why = VRFW.host.wrap(name, make, { stem = stem, id = "BasicQOL.team_planner." .. stem .. "." .. name })
    if not ok then TP.log(stem, name, "not wrapped:", tostring(why)) end
  end

  --- Keeps the ghosts through the card refreshes of the formation part a screen shares; squad() answers set, type.
  function TP.wrap_card_refresh(stem, squad)
    TP.wrap(stem, "UpdateMemberCharaIconInfoByChrStHdl", function(orig)
      return function(...)
        local r = table.pack(orig(...))
        local a = table.pack(...)
        local slot = a[2] or 0
        local set, ty = squad()
        if (a[7] or TP.CARD) == TP.CARD and (a[8] or slot) == slot and type(set) == "number" then
          if r[1] then
            TP.unghost(slot)
          elseif (a[1] or 0) == 0 then
            pcall(TP.ghosts, set, ty, slot)
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end)

    TP.wrap(stem, "UpdateLeaderChara_CommonPostProcess", function(orig)
      return function(layer, a2, a3, handle, ...)
        local r = table.pack(orig(layer, a2, a3, handle, ...))
        local set, ty = squad()
        if layer == TP.LEADER and type(set) == "number" then
          if (handle or 0) == 0 then
            pcall(TP.ghosts, set, ty, VRFW.team_slots().COACH_SLOT)
          else
            TP.unghost(VRFW.team_slots().COACH_SLOT)
          end
        end
        return table.unpack(r, 1, r.n)
      end
    end)

    TP.wrap(stem, "UpdateMemberCharaBlankSlot", function(orig)
      return function(index, shown, leader, ...)
        local r = table.pack(orig(index, shown, leader, ...))
        local slot = leader and VRFW.team_slots().COACH_SLOT or (index or 0)
        if TP.ghost[slot] ~= nil then
          local _, inst, blank = card_of(slot)
          VRFW.host.menu_command(TP.C.LAYER_VISIBLE, blank, inst, false)
        end
        local held = TP.hold
        if held ~= nil and not leader and shown == true and held.slot == slot and squad() == held.set then
          TP.mark_held_slot(slot)
        end
        return table.unpack(r, 1, r.n)
      end
    end)
  end

  --- Retail local `k` of screen `stem`; nil when it cannot be read.
  function TP.local_value(stem, k)
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[stem] or nil
    local L = host ~= nil and host.L or nil
    if L == nil then return nil end
    local ok, v = pcall(function() return L[k] end)
    return ok and v or nil
  end

  --- Sets retail local `k` of screen `stem`: true when set.
  function TP.set_local(stem, k, v)
    local host = VRFW.host.hosts ~= nil and VRFW.host.hosts[stem] or nil
    local L = host ~= nil and host.L or nil
    if L == nil then return false end
    return (pcall(function() L[k] = v end))
  end

  --- The squad the player looks at on `stem`: team set, type.
  function TP.viewed_squad(stem)
    local v = TP.VIEWED[stem]
    if v == nil then return nil, 0 end
    return TP.local_value(stem, v.set), (v.ty ~= nil and TP.local_value(stem, v.ty)) or 0
  end
end
