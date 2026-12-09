-- A piece of the Spirit page block (spirit_page.lua): the Spirit and Mix moves of a card and the level each still needs.
  local S = VictoryRoadDeluxe.spirit_page
  local Slots = {}
  S.slots = Slots

  local function KindSet(list)
    local set = {}
    for _, kind in ipairs(list) do
      set[kind] = true
    end
    return set
  end
  Slots.SPIRIT_KINDS = KindSet(S.LAYOUT.slot_kinds.spirit)
  Slots.MIX_KINDS = KindSet(S.LAYOUT.slot_kinds.mix)

  -- The slot kind and carrier code of move `move` (CMND_VICTORYROADDELUXE_SLOT_OF).
  function Slots.kind(move)
    local kind, _, carrier = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_SLOT_OF@, move)
    return kind, carrier
  end

  -- Whether `move` is the miximax carrier (the Mix slot's fusion entry).
  function Slots.is_fusion(move)
    local _, carrier = Slots.kind(move)
    return carrier == S.LAYOUT.slot_kinds.fusion_carrier
  end

  -- Whether card `card` is still below learn level `need` (0 or 1: learned from the start).
  local function Below(card, need)
    need = tonumber(need) or 0
    if need <= 1 then
      return false
    end
    local page = VictoryRoadDeluxe.page
    local level = tonumber((VRFW.host.command(page.CMD_CHARA, card, page.CHARA_LEVEL))) or 0
    return level < need
  end

  -- The first move of card `card`'s learn list of a slot kind in `kinds` whose level he has not reached, and that level.
  local function LockedEntry(card, kinds)
    local answered, moves, levels = VRFW.host.command(@crc:CMND_VRFW_CHARACTER_LEARNSET@, card)
    if answered ~= true or type(moves) ~= "table" or type(levels) ~= "table" then
      return 0, 0
    end
    for k = 1, #moves do
      local move = VRFW.ids.unsigned(moves[k] or 0)
      if move ~= 0 and kinds[Slots.kind(move)] and Below(card, levels[k]) then
        return move, tonumber(levels[k]) or 0
      end
    end
    return 0, 0
  end

  -- The level card `card` still needs for both halves (the extra slot rule learn_lock; 0 = open).
  local function RowNeed(card)
    local page = VictoryRoadDeluxe.page
    local param = VRFW.host.command(page.CMD_CHARA, card, page.CHARA_CARD)
    local need = tonumber((VRFW.host.command(@crc:CMND_VRFW_EXTRA_SLOT_LEARN_NEED@, card, tonumber(param) or 0))) or 0
    return need
  end

  -- An empty half shows the learn list move it gets at a level not reached; aura_need / mix_need = the level still needed.
  local function WithLocked(card, value)
    value.aura_need, value.mix_need = 0, 0
    if value.aura == 0 then
      value.aura, value.aura_need = LockedEntry(card, Slots.SPIRIT_KINDS)
    end
    if value.mix == 0 then
      value.mix, value.mix_need = LockedEntry(card, Slots.MIX_KINDS)
    end
    local need = RowNeed(card)
    if need > 0 then
      value.aura_need, value.mix_need = math.max(value.aura_need, need), math.max(value.mix_need, need)
    end
    return value
  end

  -- The halves of a match member: his first aura move of each slot kind.
  local function MatchMemberHalves(card)
    local page = VictoryRoadDeluxe.page
    local member = type(page) == "table" and type(page.match_member_set) == "function" and page.match_member_set(card) or nil
    if type(member) ~= "table" or type(member.auras) ~= "table" then
      return nil
    end
    local value = {aura = 0, mix = 0}
    for _, move in ipairs(member.auras) do
      local kind = Slots.kind(move)
      if value.mix == 0 and Slots.MIX_KINDS[kind] then
        value.mix = move
      elseif value.aura == 0 and Slots.SPIRIT_KINDS[kind] then
        value.aura = move
      end
    end
    return value
  end

  -- The halves of a saved player: the framework's skill set (its provider answers only the user's saved players).
  local function SavedHalves(card)
    local answered, aura, mix = VRFW.host.command(@crc:CMND_VRFW_SKILL_SET@, card)
    if answered ~= true then
      return nil
    end
    return {aura = VRFW.ids.unsigned(aura), mix = VRFW.ids.unsigned(mix)}
  end

  -- The halves of a player the user does not own (album, scout, a rival): the rows a recruit of him starts with.
  local function DefaultHalves(card)
    local answered, aura, mix = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_BOARD_ROW_DEFAULTS@, card)
    if answered ~= true then
      return nil
    end
    return {aura = VRFW.ids.unsigned(aura), mix = VRFW.ids.unsigned(mix)}
  end

  -- The halves of card `card` ({aura, mix, aura_need, mix_need}): the plate's member, a match member, a saved player or the rows he would start with.
  function Slots.of(card)
    if type(card) ~= "number" or card == 0 then
      return nil
    end
    local member = VRFW.plate_member
    if type(member) == "table" and type(member.skill_set) == "function" then
      local ok, set = pcall(member.skill_set, card)
      if ok and type(set) == "table" then
        return WithLocked(card, {aura = VRFW.ids.unsigned(set.aura), mix = VRFW.ids.unsigned(set.mix)})
      end
    end
    local value = MatchMemberHalves(card) or SavedHalves(card) or DefaultHalves(card)
    if value == nil then
      return nil
    end
    return WithLocked(card, value)
  end

  -- The learn level card `card` still needs for `move` shown in one of his halves (0 = learned).
  function Slots.need(card, move)
    local value = Slots.of(card)
    if value == nil or move == nil or move == 0 then
      return 0
    end
    if value.aura == move then
      return value.aura_need
    end
    if value.mix == move then
      return value.mix_need
    end
    return 0
  end

  -- The mode change partner of card `card` (partner param, chara, handle, inactive label, partner-in-team text), nil
  -- without one; the card pieces read it (spirit_card.lua mc_ask).
  function S.mode_change_partner(card)
    local exists, param, chara, handle, label, in_team = VRFW.host.command(@crc:CMND_VICTORYROADDELUXE_CHANGE_GET@, card)
    if exists ~= true or type(param) ~= "number" or param == 0 then
      return nil
    end
    return param, chara, handle, label, in_team
  end
