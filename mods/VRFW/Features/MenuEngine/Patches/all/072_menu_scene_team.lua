-- lua_patch.scope: lazy
-- menu_scene (VRFW): the people of a menu scene from the active team, and those of a face-off from any team.
if VRFW.menu_scene_team == nil then
  local T = {
    VS_SET = VRFW.commands.GET_VS_USE_TEAM_SET,       -- CMND_GET_VS_USE_TEAM_SET () -> the active team set
    MEMBER = VRFW.commands.TEAM_SET_MEMBER,
    STATUS = VRFW.commands.CHARA_STATUS,       -- character status (handle, 4) -> chara_param card
    SET_INFO = VRFW.commands.GET_TEAM_SET_INFO,
    CHARA_BASE = VRFW.commands.VRFW_CHARA_BASE,    -- CMND_VRFW_CHARA_BASE (card) -> chara_base
    MOTION_SET = VRFW.commands.VRFW_CHARA_MOTION_SET,
    MEMBER_SLOTS = 29,         -- the slots a team set holds
    FORMATION_FIELD = 4,       -- CMND_GET_TEAM_SET_INFO field: the set's formation
    UNIFORM_FIELD = 7,         -- CMND_GET_TEAM_SET_INFO field: the set's chosen kit (retail soccer_formation_menu: uniformId)
    GAME_TEAM = { FORMATION = 3, UNIFORM = 4, MEMBERS = 8 },   -- TEAM_INFO fields of a team of the game
    GAME_MEMBER = { CARD = 0, PLACE = 7, CAPTAIN = 9 },        -- TEAM_MEMBER fields of one of its members
    CAPTAIN_MARK = "captain",  -- the last field of the captain's member item (menu_scene.lua reads it)
  }

  --- Internal: The saved card of each character of the active team set, `{ [chara_base] = card handle }` (empty with no
  --- active team set): a scene actor built from the active team names only its character, and its look (VRFW.worn_look:
  --- the outfit he wears, else his card look, else the team kit) is the card's. Asked once per actor list, never per frame.
  function VRFW.menu_scene_team_cards()
    local out = {}
    local set = VRFW.host.command(T.VS_SET)
    if type(set) ~= "number" or set < 0 then return out end
    for k = 0, T.MEMBER_SLOTS - 1 do
      local has, hdl = VRFW.host.command(T.MEMBER, set, 0, k, 0)
      if has and type(hdl) == "number" and hdl ~= 0 then
        local card = VRFW.host.command(T.STATUS, hdl, 4)
        local base = type(card) == "number" and card ~= 0 and VRFW.host.command(T.CHARA_BASE, card) or nil
        if type(base) == "number" and base ~= 0 then
          local key = VRFW.ids.unsigned(base)
          if out[key] == nil then out[key] = hdl end
        end
      end
    end
    return out
  end

  -- A person of a menu scene face-off (CMND_VRFW_MENU_SCENE_DUEL): "<chara_base>:<motion set>:<uniform>:<field|keeper>
  -- [:captain]", and his chara_base; nil when the card has no body.
  local function person(card, uniform, keeper, captain)
    local base = VRFW.host.command(T.CHARA_BASE, card)
    local mset = type(base) == "number" and base ~= 0 and VRFW.host.command(T.MOTION_SET, base) or nil
    if type(base) ~= "number" or base == 0 or type(mset) ~= "string" then return nil end
    return string.format("%.0f:%s:%.0f:%s%s", VRFW.ids.unsigned(base), mset, uniform, keeper and "keeper" or "field",
      captain and (":" .. T.CAPTAIN_MARK) or ""), base
  end

  --- Internal: The people of a team of the game (`team`, a team_config id) for a face-off, at most `most`: its captain (on
  --- the bench too), the starter in the goalkeeper's place, then the other starters from the attack back; each character
  --- once, with the team's kit (the keeper's in his place). A list of the face-off's person texts, shorter when the team has fewer; {}
  --- and why when it has none. Asked at a change of team, never per frame.
  function VRFW.menu_scene_team_people(team, most)
    local info, field = T.GAME_TEAM, T.GAME_MEMBER
    local function of_team(number)
      local has, value = VRFW.host.command(VRFW.commands.TEAM_INFO, team, number)
      return has == true and type(value) == "number" and value or nil
    end
    local function of_member(i, number)
      local has, value = VRFW.host.command(VRFW.commands.TEAM_MEMBER, team, i, number)
      return has == true and value or nil
    end
    local formation, uniform = of_team(info.FORMATION), VRFW.ids.unsigned(of_team(info.UNIFORM) or 0)
    local slots = VRFW.team_slots()
    local captain, keeper, rest = nil, nil, {}
    for i = 0, (of_team(info.MEMBERS) or 0) - 1 do
      local card, place = of_member(i, field.CARD), of_member(i, field.PLACE)
      if type(card) == "number" and card ~= 0 and type(place) == "number" and place <= slots.LAST_BENCH_SLOT then
        local starter = place < slots.STARTER_COUNT
        local member = { card = card, place = place, keeper = starter and VRFW.formation_keeper_place(formation, place),
          captain = of_member(i, field.CAPTAIN) == true }
        if member.captain and captain == nil then captain = member
        elseif member.keeper and keeper == nil then keeper = member
        elseif starter then rest[#rest + 1] = member end   -- the rest of the bench is not shown
      end
    end
    table.sort(rest, function(a, b) return a.place > b.place end)
    if keeper ~= nil then table.insert(rest, 1, keeper) end
    if captain ~= nil then table.insert(rest, 1, captain) end
    local people, seen = {}, {}
    for _, member in ipairs(rest) do
      if #people >= most then break end
      local text, base = person(member.card, uniform, member.keeper, member.captain)
      if text ~= nil and not seen[base] then
        seen[base] = true
        people[#people + 1] = text
      end
    end
    return people, #people == 0 and string.format("team %s has no player with a body", tostring(team)) or nil
  end

  --- Internal: The captain of team set `set` (VRFW.team.captain: its captain, else number 10, else the first of the
  --- line-up) as a person of a menu scene face-off (CMND_VRFW_MENU_SCENE_DUEL): "<chara_base>:<motion set>:<uniform>:
  --- <field|keeper>[:captain]" (":captain" only for the team's real captain: his armband), and the set's kit; "", 0
  --- and why when the set has no player to show. Asked at a change of team, never per frame.
  function VRFW.menu_scene_team_captain(set)
    if type(set) ~= "number" or set < 0 then return "", 0, "no team set" end
    local card, hdl = VRFW.team.captain(0, set)
    if card == nil then return "", 0, string.format("team set %d has no player", set) end
    local hasu, uniform = VRFW.host.command(T.SET_INFO, set, 0, T.UNIFORM_FIELD)
    uniform = (hasu and type(uniform) == "number") and VRFW.ids.unsigned(uniform) or 0
    -- the keeper kit when he stands in the formation's goalkeeper place
    local keeper = false
    for k = 0, T.MEMBER_SLOTS - 1 do
      local has, h = VRFW.host.command(T.MEMBER, set, 0, k, 0)
      if has and h == hdl then
        local hasp, pos = VRFW.host.command(T.MEMBER, set, 0, k, 1)
        local hasf, formation = VRFW.host.command(T.SET_INFO, set, 0, T.FORMATION_FIELD)
        if hasp and type(pos) == "number" and pos < VRFW.team_slots().STARTER_COUNT
          and VRFW.formation_keeper_place(hasf and formation or nil, pos) then
          keeper = true
        end
        break
      end
    end
    local hask, is_captain = VRFW.host.command(T.SET_INFO, set, 0, 8, hdl)
    local text = person(card, uniform, keeper, hask and is_captain == true)
    if text == nil then return "", 0, string.format("team set %d: the captain's card %s has no body", set, tostring(card)) end
    return text, uniform
  end

  --- Internal: The team parts for the menu scene: text ("player|keeper|manager|coach:<chara_base>:<motion set>[:captain]",
  --- the captain first), uniform, or "", 0, why. The role is the team slot's: the starter in the formation's goalkeeper
  --- place is "keeper", a manager slot "manager", the coach slot "coach" (whoever sits there, a player too: the scene
  --- dresses him by that role); the set's captain (CMND_GET_TEAM_SET_INFO field 8) ends in ":captain".
  function VRFW.menu_scene_team()
    local set = VRFW.host.command(T.VS_SET)
    if type(set) ~= "number" or set < 0 then
      return "", 0, "no active team set"
    end
    local slots = VRFW.team_slots()   -- 0..15 players, then the managers, then the coach
    local byPos, captain = {}, nil
    for k = 0, T.MEMBER_SLOTS - 1 do
      local has, hdl = VRFW.host.command(T.MEMBER, set, 0, k, 0)
      if has and type(hdl) == "number" and hdl ~= 0 then
        local hasp, pos = VRFW.host.command(T.MEMBER, set, 0, k, 1)
        if hasp and type(pos) == "number" and pos >= 0 and pos <= slots.COACH_SLOT and byPos[pos] == nil then
          local card = VRFW.host.command(T.STATUS, hdl, 4)
          if type(card) == "number" and card ~= 0 then
            byPos[pos] = card
            local hask, cap = VRFW.host.command(T.SET_INFO, set, 0, 8, hdl)
            if hask and cap == true then captain = pos end
          end
        end
      end
    end
    local hasf, formation = VRFW.host.command(T.SET_INFO, set, 0, T.FORMATION_FIELD)
    if not hasf then formation = nil end
    local order = {}
    if captain ~= nil then order[1] = captain end
    for pos = 0, slots.COACH_SLOT do
      if byPos[pos] ~= nil and pos ~= captain then order[#order + 1] = pos end
    end
    local parts, skipped = {}, 0
    local counts = { players = 0, managers = 0, coaches = 0, keepers = 0 }
    for _, pos in ipairs(order) do
      local base = VRFW.host.command(T.CHARA_BASE, byPos[pos])
      local mset = type(base) == "number" and VRFW.host.command(T.MOTION_SET, base) or nil
      if type(base) == "number" and base ~= 0 and type(mset) == "string" then
        local role = pos <= slots.LAST_BENCH_SLOT and "player" or (pos <= slots.LAST_MANAGER_SLOT and "manager" or "coach")
        if role == "player" and pos < slots.STARTER_COUNT and VRFW.formation_keeper_place(formation, pos) then
          role = "keeper"
          counts.keepers = counts.keepers + 1
        end
        local staff = role == "manager" or role == "coach"
        local item = string.format("%s:%.0f:%s", role, VRFW.ids.unsigned(base), mset)
        -- the captain wears the armband (the scene actors' kit flags)
        if not staff and pos == captain then item = item .. ":" .. T.CAPTAIN_MARK end
        parts[#parts + 1] = item
        if role == "player" or role == "keeper" then counts.players = counts.players + 1
        elseif role == "manager" then counts.managers = counts.managers + 1
        else counts.coaches = counts.coaches + 1 end
      else
        skipped = skipped + 1
      end
    end
    local hasu, uniform = VRFW.host.command(T.SET_INFO, set, 0, T.UNIFORM_FIELD)
    uniform = (hasu and type(uniform) == "number") and VRFW.ids.unsigned(uniform) or 0
    return table.concat(parts, ","), uniform, string.format("team set %d: %d players (%d in the keeper kit), %d managers, %d coach, captain at %s, %d unreadable",
      set, counts.players, counts.keepers, counts.managers, counts.coaches, tostring(captain), skipped)
  end
end
