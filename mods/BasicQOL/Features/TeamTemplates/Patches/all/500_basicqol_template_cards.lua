-- lua_patch.scope: lazy
-- A team template read the way the game reads a team, without a dock swap: the fields the team lists show.
BasicQOL = type(BasicQOL) == "table" and BasicQOL or {}
if BasicQOL.template_cards == nil then
  local C = {
    CARD = VRFW.crc32("CMND_BASICQOL_TEMPLATE_CARD"),
    TEAM_SET_INFO = VRFW.commands.GET_TEAM_SET_INFO,   -- (set, team, field, ...) -> ok, value
    CHARA_INFO = VRFW.commands.CHARA_STATUS,           -- (handle, field) -> a value of the player's status
    CHARA_LEVEL = 0,                                   -- CHARA_INFO field: the level
    FIELD = { LEVEL = 1, FORMATION = 4, EMBLEM = 5, NAME = 6, UNIFORM = 7, IS_CAPTAIN = 8 },   -- TEAM_SET_INFO fields
    TEAM = 0,                                          -- the 11-a-side team of a team set
  }
  --- The template card reader shared by the team lists of BasicQOL.
  BasicQOL.template_cards = C

  --- The card of `template`: its dock when it is in one, else its stored fields and members; nil when it is empty.
  function C.read(template)
    local captain_card, lineup, set, emblem, uniform, name, formation, tactic1, tactic2, tactic3, members, captain, tactic4 =
      VRFW.host.command(C.CARD, template)
    if type(members) ~= "string" then
      return nil
    end
    local card = { template = template, set = type(set) == "number" and set >= 0 and set or nil, emblem = emblem,
      uniform = uniform, name = name, formation = formation, captain = captain, members = {}, starters = 0, levels = {},
      captain_card = captain_card, lineup = {}, tactics = { tactic1 or 0, tactic2 or 0, tactic3 or 0, tactic4 or 0 } }
    for position, card_id in tostring(lineup or ""):gmatch("(%d+):(%d+)") do
      card.lineup[tonumber(position)] = tonumber(card_id)
    end
    local starter_count = VRFW.team_slots().STARTER_COUNT
    for position, handle in members:gmatch("(%d+):(-?%d+)") do
      position = tonumber(position)
      card.members[#card.members + 1] = { handle = tonumber(handle), position = position }
      if position < starter_count then
        card.starters = card.starters + 1
      end
    end
    return card
  end

  --- The game's team level of a stored card under level cap `level_cap`: the mean member level rounded up, 1 without members.
  function C.stored_level(card, level_cap)
    local level = card.levels[level_cap]
    if level == nil then
      local sum, counted = 0, 0
      local slots = VRFW.team_slots()   -- the managers and the coach do not count for the team level
      for _, member in ipairs(card.members) do
        if member.position < slots.FIRST_MANAGER_SLOT or member.position > slots.COACH_SLOT then
          local member_level = VRFW.host.real_command(C.CHARA_INFO, member.handle, C.CHARA_LEVEL)
          if type(member_level) == "number" then
            if type(level_cap) == "number" and level_cap > 0 then
              member_level = math.min(member_level, level_cap)
            end
            sum, counted = sum + member_level, counted + 1
          end
        end
      end
      level = counted == 0 and 1 or math.ceil(sum / counted)
      card.levels[level_cap] = level
    end
    return level
  end

  --- CMND_GET_TEAM_SET_INFO of a stored card: true and the value; false for a field the team lists do not show.
  function C.stored_info(card, field, extra, level_cap)
    if field == C.FIELD.LEVEL then
      return true, C.stored_level(card, level_cap or 0)
    elseif field == C.FIELD.FORMATION then
      return true, card.formation
    elseif field == C.FIELD.EMBLEM then
      return true, card.emblem
    elseif field == C.FIELD.NAME then
      return true, card.name
    elseif field == C.FIELD.UNIFORM then
      return true, card.uniform
    elseif field == C.FIELD.IS_CAPTAIN then
      return true, extra == card.captain
    end
    return false
  end

  --- A team field of a card for its list row, from its dock or its stored fields; `missing` when it is not read.
  function C.field(card, missing, field, extra, level_cap)
    local ok, value
    if card.set == nil then
      ok, value = C.stored_info(card, field, extra, level_cap)
    elseif extra == nil then
      ok, value = VRFW.host.command(C.TEAM_SET_INFO, card.set, C.TEAM, field)
    else
      ok, value = VRFW.host.command(C.TEAM_SET_INFO, card.set, C.TEAM, field, extra)
    end
    if ok and value ~= nil then
      return value
    end
    return missing
  end
end
