-- lua_patch.scope: lazy

-- VRFW.team_slots(): the roster slots of a team (starter count, last bench slot, first and last manager slot, coach
-- slot), read from the script VM's one source (VRFW.teams.config, CMND_VRFW_TEAM_SLOTS). Call: in a handler (not
-- while the menu loads); an error when the script VM does not answer (VRFW's scripts are not running).
if VRFW.team_slots == nil then
  local ORDER = { "STARTER_COUNT", "LAST_BENCH_SLOT", "FIRST_MANAGER_SLOT", "LAST_MANAGER_SLOT", "COACH_SLOT" }
  local slots = nil

  function VRFW.team_slots()
    if slots ~= nil then
      return slots
    end
    local answer = { VRFW.host.command(VRFW.commands.VRFW_TEAM_SLOTS) }
    local out = {}
    for i, name in ipairs(ORDER) do
      if type(answer[i]) ~= "number" then
        error("VRFW.team_slots: CMND_VRFW_TEAM_SLOTS gave no " .. name, 2)
      end
      out[name] = answer[i]
    end
    slots = out
    return slots
  end
end

-- VRFW.formation_place_bits(formation, place): the scPosType bits of formation place `place`
-- (CMND_GET_SOCCER_FORMATION_INFO kind 6: 16 GK, 32 DF, 64 MF, 128 FW, the bits the game's best equipment filler scores
-- by), nil when the game gives none. Call: in a handler.
if VRFW.formation_place_bits == nil then
  local PLACE_KIND = 6   -- CMND_GET_SOCCER_FORMATION_INFO kind: a formation place's scPosType bits

  function VRFW.formation_place_bits(formation, place)
    if type(formation) ~= "number" or type(place) ~= "number" then
      return nil
    end
    local ok, bits = VRFW.host.command(VRFW.commands.GET_SOCCER_FORMATION_INFO, PLACE_KIND, formation, place)
    if ok ~= true or type(bits) ~= "number" then
      return nil
    end
    return bits
  end
end

-- VRFW.formation_spot(formation, place): where formation place `place` stands on the pitch in the game's formation
-- data (CMND_GET_SOCCER_FORMATION_INFO kind 4, the base set the dock's lineup draws from): x across (the pitch's middle
-- 0, about -30 .. 30) and y along it (the middle 0, the own goal about -47, the rival's +47); nil when the game gives
-- none. Call: in a handler.
if VRFW.formation_spot == nil then
  local SPOT_KIND, BASE_SET = 4, 2  -- CMND_GET_SOCCER_FORMATION_INFO kind: a place's spot; its set the dock draws

  function VRFW.formation_spot(formation, place)
    if type(formation) ~= "number" or type(place) ~= "number" then
      return nil
    end
    local ok, x, _, y = VRFW.host.command(VRFW.commands.GET_SOCCER_FORMATION_INFO, SPOT_KIND, formation, place, BASE_SET)
    if ok ~= true or type(x) ~= "number" or type(y) ~= "number" then
      return nil
    end
    return x, y
  end
end

-- VRFW.keeper_bits(bits): true when scPosType bits (VRFW.formation_place_bits) hold the goalkeeper's bit.
-- VRFW.formation_keeper_place(formation, place): true when formation place `place` is the goalkeeper's, as retail
-- UpdateViewChara3DModel tests it.
if VRFW.keeper_bits == nil then
  local KEEPER_BIT = 16  -- scPosType bit of the goalkeeper's place

  function VRFW.keeper_bits(bits)
    return type(bits) == "number" and math.floor(bits / KEEPER_BIT) % 2 == 1
  end

  function VRFW.formation_keeper_place(formation, place)
    return VRFW.keeper_bits(VRFW.formation_place_bits(formation, place))
  end
end

-- VRFW.team_starter_bits(set, hdl): the scPosType bits (VRFW.formation_place_bits) of the formation place a player
-- starts in, in team set `set`; nil when he is no starter of that set (bench, staff, not a member). Call: in a handler.
if VRFW.team_starter_bits == nil then
  local FORMATION_FIELD = 4  -- CMND_GET_TEAM_SET_INFO field: the set's formation
  local PLACE_FIELD = 1      -- TEAM_SET_MEMBER field: the member's place (0..15 players, then the staff)

  function VRFW.team_starter_bits(set, hdl)
    if type(set) ~= "number" or set < 0 or type(hdl) ~= "number" or hdl == 0 then
      return nil
    end
    local has, index = VRFW.host.command(VRFW.commands.GET_TEAM_CHARA_INDEX, set, 0, hdl)
    if has ~= true or type(index) ~= "number" then
      return nil
    end
    local hasp, place = VRFW.host.command(VRFW.commands.TEAM_SET_MEMBER, set, 0, index, PLACE_FIELD)
    if hasp ~= true or type(place) ~= "number" or place < 0 or place >= VRFW.team_slots().STARTER_COUNT then
      return nil
    end
    local hasf, formation = VRFW.host.command(VRFW.commands.GET_TEAM_SET_INFO, set, 0, FORMATION_FIELD)
    if hasf ~= true then
      return nil
    end
    return VRFW.formation_place_bits(formation, place)
  end
end

-- VRFW.team_starter_keeper(set, hdl): the role a player holds in team set `set`: true when he starts in the
-- formation's goalkeeper place, false when he starts in another place, nil when he is no starter of that set (bench,
-- staff, not a member). Call: in a handler.
if VRFW.team_starter_keeper == nil then
  function VRFW.team_starter_keeper(set, hdl)
    local bits = VRFW.team_starter_bits(set, hdl)
    if bits == nil then
      return nil
    end
    return VRFW.keeper_bits(bits)
  end
end
