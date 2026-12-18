-- lua_patch.scope: wraps SetupSkillItemPowerPrim SetupPersonalPlateSkillDetailInfo
-- VictoryRoadDeluxe › move power (docs/framework/static-move-power.md): every move row and move detail card of a player
-- shows his own power of the move as every match starts it, not the move's table power: the game's answer (the move at
-- his level) through VRFW's static move power (CMND_VRFW_RULE_STATIC_MOVE_POWER: the Talents' move power rules, the
-- squad's included, and the stat part of the move's battle on his final stats, VictoryRoadDeluxe.page.match_stats).
-- A move with a chosen technique power (the skill board's L2, CMND_VICTORYROADDELUXE_HISSATSU_POWER) counts with that
-- power, grown by his level and the last grade, instead of the game's, and the move detail card shows the number itself
-- as the tension cost, as the match plays it; without one, the card shows the tension cost of the grade he has it at.
-- His kick + control there also count for the barrier damage of his shots (VRFW.technique_look_hooks.set_shooter_stats).
-- Asked once per row fill, never per frame. Wrappers only; no engine call at load.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.move_power == nil then
  local C = VRFW.commands
  local MP = {
    SKILL_INFO = C.GET_SOCCER_SKILL_INFO,
    POWER_FIELD = 6,                       -- CMND_GET_SOCCER_SKILL_INFO (move, 6[, chara, grade]) -> known, power
    COST_FIELD = 11,                       -- the move's tension cost
    CHOSEN = C.VICTORYROADDELUXE_HISSATSU_POWER,  -- (chara, move) -> 0 = ok, the chosen power (0 = none), at its last grade, …, 6th: grown
    VALUES = C.VICTORYROADDELUXE_MOVE_VALUES,     -- (move, chara) -> recast, tension cost at his grade with the power he chose
    CATEGORY_FIELD = 9,
    BLOCK_CATEGORY = 3,                    -- the skill table category of block moves
    SHOT_BLOCK_BIT = 16,                   -- skillEffectBitFlag: a block move that blocks shots (VRFW.move_badges.game_badge)
    ELEMENT_FIELD = 7,
    STATIC_POWER = C.VRFW_RULE_STATIC_MOVE_POWER,
    squad = { key = nil, moves = {} },     -- the playing team's members (their handles as the key) and the moves they carry
    LOG_LINES = 5,
    logged = 0,
  }
  VictoryRoadDeluxe.move_power = MP

  local function note(what, err)
    if MP.logged < MP.LOG_LINES then
      MP.logged = MP.logged + 1
      VRFW.host.command(C.VRFW_LOG, "VictoryRoadDeluxe move power", what, tostring(err))
    end
  end

  -- The moves the playing team's members carry, read again only when its members change.
  function MP.squad_moves()
    local loadout = VRFW.team_loadout
    local set = loadout.active_set()
    local members = set ~= nil and loadout.members(set) or nil
    if members == nil then
      MP.squad = { key = nil, moves = {} }
      return MP.squad.moves
    end
    local key = tostring(set) .. ":" .. table.concat(members, ",")
    if MP.squad.key ~= key then
      local moves = {}
      for _, hdl in ipairs(members) do
        for _, move in ipairs(VictoryRoadDeluxe.page.carried_moves(hdl)) do
          if move ~= 0 then
            moves[#moves + 1] = move
          end
        end
      end
      MP.squad = { key = key, moves = moves }
    end
    return MP.squad.moves
  end

  --- The number player `chara` chose for `move`, its tension cost, and the technique power it plays with; nil when none plays.
  function MP.chosen(move, chara)
    if type(chara) ~= "number" or chara == 0 then
      return nil
    end
    local answered, number, last, _, _, grown = VRFW.host.command(MP.CHOSEN, chara, move)
    if answered ~= 0 or last ~= true or type(number) ~= "number" or number <= 0 then
      return nil
    end
    return number, tonumber(grown)
  end

  -- The power of `move` (the game's `power`, at his level) of status handle `chara` as every match starts it.
  function MP.of(move, chara, power)
    local page = VictoryRoadDeluxe.page
    local carried = page.carried_moves(chara)
    local stats = page.match_stats(chara, carried)
    local _, category = VRFW.host.command(MP.SKILL_INFO, move, MP.CATEGORY_FIELD)
    local _, element = VRFW.host.command(MP.SKILL_INFO, move, MP.ELEMENT_FIELD)
    category = tonumber(category) or 0
    local shot_block = category == MP.BLOCK_CATEGORY and VRFW.move_badges.flag(move, MP.SHOT_BLOCK_BIT)
    local args = { move, category, shot_block and 1 or 0, tonumber(element) or 0, power }
    for si = 1, 7 do
      args[#args + 1] = stats[si] or 0
    end
    args[#args + 1] = #carried
    for _, m in ipairs(carried) do
      args[#args + 1] = m
    end
    for _, m in ipairs(MP.squad_moves()) do
      args[#args + 1] = m
    end
    local final = VRFW.host.command(MP.STATIC_POWER, table.unpack(args))
    return type(final) == "number" and final or power
  end

  -- The game's power answer for a player's move, his own power instead (a move without a battle power, a call without
  -- a player or a failed reading keeps the game's).
  local function answer(continue, c, move, field, chara, ...)
    if field ~= MP.POWER_FIELD or type(chara) ~= "number" or chara == 0 or not VRFW.technique_looks.tagged(move) then
      return continue(c, move, field, chara, ...)
    end
    local known, power = continue(c, move, field, chara, ...)
    if known ~= true or type(power) ~= "number" then
      return known, power
    end
    local _, chosen = MP.chosen(move, chara)
    local ok, own = pcall(MP.of, move, chara, chosen or power)
    if not ok then
      note(move, own)
      return known, power
    end
    return known, own
  end

  -- Runs a game fill with the power answer swapped.
  local function with_own_power(fill)
    return function(...)
      return VRFW.host.with_commands({ [MP.SKILL_INFO] = answer }, fill, ...)
    end
  end

  -- The tension cost of `move` for `chara`: the one he chose, else the one of the grade he has it at; nil when unknown.
  local function cost_of(move, chara)
    if type(move) ~= "number" or type(chara) ~= "number" or chara == 0 then
      return nil
    end
    return tonumber((select(2, VRFW.host.command(MP.VALUES, move, chara))))
  end

  -- The move detail card (move, chara, ...) with his own power and tension cost.
  local function card_with_own_numbers(fill)
    local with_power = with_own_power(fill)
    return function(move, chara, ...)
      local cost = cost_of(move, chara)
      if cost == nil then
        return with_power(move, chara, ...)
      end
      return VRFW.host.with_commands({ [MP.SKILL_INFO] = function(continue, c, asked, field, ...)
        if field == MP.COST_FIELD and asked == move then
          return true, cost
        end
        return continue(c, asked, field, ...)
      end }, with_power, move, chara, ...)
    end
  end

  -- his kick + control as every match starts them (the first two stats); nil when they are not read
  VRFW.technique_look_hooks.set_shooter_stats(function(chara)
    local page = VictoryRoadDeluxe.page
    local ok, stats = pcall(function() return page.match_stats(chara, page.carried_moves(chara)) end)
    if not ok then
      note("shooter stats", stats)
      return nil
    end
    return (stats[1] or 0) + (stats[2] or 0)
  end)

  -- the move row's power number (personal_plate_inc SetupSkillItemPowerPrim: every move list, the skill board, the
  -- VRFW move plates) and the move detail card (SetupPersonalPlateSkillDetailInfo)
  VRFW.host.wrap("SetupSkillItemPowerPrim", with_own_power, { id = "VictoryRoadDeluxe.move_power.row" })
  VRFW.host.wrap("SetupPersonalPlateSkillDetailInfo", card_with_own_numbers, { id = "VictoryRoadDeluxe.move_power.card" })
end
