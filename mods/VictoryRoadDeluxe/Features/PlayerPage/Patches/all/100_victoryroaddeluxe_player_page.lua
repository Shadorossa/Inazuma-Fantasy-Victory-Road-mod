-- lua_patch.scope: lazy

-- The player page's readings of a player: its stats through the page's provider hosts and a match member's moves.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.page == nil then
  local Page = {}
  VictoryRoadDeluxe.page = Page
  -- The provider hosts of Features/PlayerPage/Menus/extension_points.toml.
  Page.HOST_STAT = "VictoryRoadDeluxe.page_stat"
  Page.HOST_LUCK_BONUS = "VictoryRoadDeluxe.page_luck_bonus"
  Page.HOST_STAT_BONUS = "VictoryRoadDeluxe.page_stat_bonus"
  Page.STAT_BONUS_COUNT = 8                  -- the stat points a page_stat_bonus answer holds (the engine's stat order)
  Page.HOST_STAT_MAX = "VictoryRoadDeluxe.page_stat_max"
  Page.HOST_STAT_BOOST = "VictoryRoadDeluxe.page_stat_boost"
  Page.HOST_STAT_GAIN = "VictoryRoadDeluxe.page_stat_gain"
  Page.boostFunctions = nil                  -- the functions of HOST_STAT_BOOST's entries (read once per script VM)
  Page.CMD_CHARA = VRFW.commands.CHARA_STATUS   -- (charaStHdl, field) -> the status field: 0 the level, 4 the card
  Page.CHARA_LEVEL, Page.CHARA_CARD = 0, 4
  Page.CHARA_STAT_FIRST = 14                 -- the status field of kick; the other six stats follow in engine order
  Page.CMD_LUCK = VRFW.commands.VICTORYROADDELUXE_PAGE_LUCK
  Page.CMD_MATCH_MEMBER = VRFW.commands.VRFW_MATCH_MEMBER
  Page.CMD_MEMBER_MOVES = VRFW.commands.VRFW_TEAM_MEMBER_MOVES
  Page.CMD_SKILL_INFO = VRFW.commands.GET_SOCCER_SKILL_INFO
  Page.SKILL_INFO_CATEGORY = 9               -- the category field of CMND_GET_SOCCER_SKILL_INFO
  Page.AURA_CATEGORY = 8                     -- the category of a keshin, totem, armour or Mix-Max entry
  Page.MOVE_COUNT = nil                      -- the card loadout's move slots (Page.MoveCount, asked once)

  -- The move slots of a card: the card loadout the active mods declare (VRFW.CardLoadout, VictoryRoadDeluxe
  -- Features/PlayerSets/card_loadout.toml), asked from the script host at the first use.
  function Page.MoveCount()
    if Page.MOVE_COUNT == nil then
      local has, moves = VRFW.host.command(VRFW.commands.VRFW_CARD_LOADOUT)
      if has ~= true then error("VictoryRoadDeluxe player page: no active mod declares a VRFW.CardLoadout") end
      Page.MOVE_COUNT = moves
    end
    return Page.MOVE_COUNT
  end
  Page.CMD_EQUIPPED_MOVE = VRFW.commands.CHARA_EQUIPPED_SKILL   -- (charaStHdl, move slot) -> the move equipped there
  Page.CMD_STATIC_STAT = VRFW.commands.VRFW_RULE_STATIC_STAT      -- (stat, value, move...) -> the stat after the static rules
  Page.providerCache = {}                    -- host -> the command ids of its entries, last declared first

  local function EngineReady()
    return type(rawget(_ENV, "funcLuaCommand")) == "function"
  end

  -- The command ids declared on a host, last declared first (read once per script VM, at the first run-time use).
  function Page.providers(host)
    local cached = Page.providerCache[host]
    if cached ~= nil then
      return cached
    end
    local list = {}
    if not EngineReady() then
      return list
    end
    local menu = rawget(VRFW, "menu")
    if type(menu) == "table" and type(menu.entries) == "function" then
      local ok, entries = pcall(menu.entries, host)
      if ok and type(entries) == "table" then
        for i = #entries, 1, -1 do
          local entry = entries[i]
          local id = entry.value_id
          if type(id) ~= "number" and type(entry.value) == "string" then
            id = VRFW.crc32(entry.value)
          end
          if entry.kind == "command" and type(id) == "number" and id ~= 0 then
            list[#list + 1] = id
          end
        end
      end
    end
    Page.providerCache[host] = list
    return list
  end

  -- The stat `idx` of status handle `hdl` a provider answers, nil when none does (the page shows the game's).
  function Page.stat(hdl, idx)
    if not EngineReady() then
      return nil
    end
    for _, id in ipairs(Page.providers(Page.HOST_STAT)) do
      local value = VRFW.host.command(id, hdl, idx)
      if type(value) == "number" and value >= 0 then
        return value
      end
    end
    return nil
  end

  -- The Luck of status handle `hdl` whose seven shown stats are `values` (kick to agility): his card's, plus the bonuses.
  function Page.luck(hdl, values)
    if not EngineReady() then
      return 0
    end
    local card = VRFW.host.command(Page.CMD_CHARA, hdl, Page.CHARA_CARD)
    local level = VRFW.host.command(Page.CMD_CHARA, hdl, Page.CHARA_LEVEL)
    local luck = VRFW.host.command(Page.CMD_LUCK, card or 0, level or 0, table.unpack(values, 1, 7))
    return (type(luck) == "number" and luck or 0) + Page.luck_bonus(hdl)
  end

  -- The sum of the Luck bonus answers for status handle `hdl` (0 = none).
  function Page.luck_bonus(hdl)
    local sum = 0
    if not EngineReady() then
      return sum
    end
    for _, id in ipairs(Page.providers(Page.HOST_LUCK_BONUS)) do
      local bonus = VRFW.host.command(id, hdl)
      if type(bonus) == "number" then
        sum = sum + bonus
      end
    end
    return sum
  end

  -- The stat points (the engine's stat order) the page_stat_bonus answers add to status handle `hdl`, with `item`
  -- tried on in equip slot `slot` when given; every answer is summed (all 0 when none answers).
  function Page.stat_bonus(hdl, item, slot)
    local sum = {}
    for k = 1, Page.STAT_BONUS_COUNT do
      sum[k] = 0
    end
    if not EngineReady() then
      return sum
    end
    for _, id in ipairs(Page.providers(Page.HOST_STAT_BONUS)) do
      local answer = {VRFW.host.command(id, hdl, item or 0, slot or 0)}
      for k = 1, Page.STAT_BONUS_COUNT do
        if type(answer[k]) == "number" then
          sum[k] = sum[k] + answer[k]
        end
      end
    end
    return sum
  end

  -- The moves in the move slots of status handle `hdl` (0 = an empty slot).
  function Page.carried_moves(hdl)
    local moves = {}
    if not EngineReady() then
      return moves
    end
    for slot = 0, Page.MoveCount() - 1 do
      local move = VRFW.host.command(Page.CMD_EQUIPPED_MOVE, hdl, slot)
      moves[#moves + 1] = type(move) == "number" and move or 0
    end
    return moves
  end

  -- Stat `idx` (the engine's stat order) at `value` of a player carrying `moves`, after the rules that change it in
  -- every match (VRFW static stats, docs/framework/static-stats.md: the unconditional Talents); `value` when none does.
  function Page.static_stat(idx, value, moves)
    if not EngineReady() or type(value) ~= "number" then
      return value
    end
    local final = VRFW.host.command(Page.CMD_STATIC_STAT, idx, value, table.unpack(moves))
    return type(final) == "number" and final or value
  end

  -- A stat point count the game answers as an unsigned 32-bit number, signed.
  local function Signed(v)
    v = tonumber(v) or 0
    return v > 0x7FFFFFFF and v - 0x100000000 or v
  end

  -- The seven match stats (engine order, kick to agility, [1..7]) status handle `hdl`, carrying `moves`, takes into
  -- every match: a provider's stat, else the game's (his equipment's own points in it), plus the page_stat_bonus points
  -- (the equipment's affinity and sets) and the unconditional Talents of `moves`. The boost host is left out: its
  -- points are dated (a birthday), not his.
  function Page.match_stats(hdl, moves)
    local stats = {}
    if not EngineReady() then
      return stats
    end
    local bonus = Page.stat_bonus(hdl)
    for si = 0, 6 do
      local value = Page.stat(hdl, si)
      if value == nil then
        local x = VRFW.host.command(Page.CMD_CHARA, hdl, Page.CHARA_STAT_FIRST + si, true)
        value = type(x) == "number" and x or 0
      end
      stats[si + 1] = Page.static_stat(si, math.max(0, value + Signed(bonus[si + 1])), moves)
    end
    return stats
  end

  -- The end of the ATRIBUTOS gauge of stat `idx` of status handle `hdl` (a provider's base + max) and the committed
  -- trained points of that stat (the bar's trained segment; 0 when the provider gives none), nil when none answers.
  function Page.stat_top(hdl, idx)
    if not EngineReady() then
      return nil
    end
    for _, id in ipairs(Page.providers(Page.HOST_STAT_MAX)) do
      local answered, _, base, _, _, committed, _, max = VRFW.host.command(id, hdl, idx)
      if answered == true and type(base) == "number" and type(max) == "number" and base + max > 0 then
        return base + max, type(committed) == "number" and committed or 0
      end
    end
    return nil
  end

  -- The unclamped sum of stat `idx` of status handle `hdl` (a provider's base + bonus + delta), nil when none answers:
  -- the item card's rows read it for a stat the game shows at its minimum 1.
  function Page.stat_sum(hdl, idx)
    if not EngineReady() then
      return nil
    end
    for _, id in ipairs(Page.providers(Page.HOST_STAT_MAX)) do
      local answered, _, base, bonus, delta = VRFW.host.command(id, hdl, idx)
      if answered == true and type(base) == "number" and type(bonus) == "number" and type(delta) == "number" then
        return base + bonus + delta
      end
    end
    return nil
  end

  -- The form gains of status handle `hdl`: {true, ok, favouredMask, g0 .. g8} from the first gain provider that
  -- answers, {false} when none does.
  function Page.gains_raw(hdl)
    if not EngineReady() then
      return {false}
    end
    for _, id in ipairs(Page.providers(Page.HOST_STAT_GAIN)) do
      local result = {true, VRFW.host.command(id, hdl)}
      if result[2] == true and type(result[4]) == "number" then
        return result
      end
    end
    return {false}
  end

  -- The functions declared on the boost host, in its order (read once per script VM, at the first run-time use).
  function Page.boost_functions()
    if Page.boostFunctions ~= nil then
      return Page.boostFunctions
    end
    local list = {}
    local menu = rawget(VRFW, "menu")
    if EngineReady() and type(menu) == "table" and type(menu.entries) == "function" then
      local ok, entries = pcall(menu.entries, Page.HOST_STAT_BOOST)
      for _, entry in ipairs(ok and type(entries) == "table" and entries or {}) do
        local f = entry.kind == "lua" and type(entry.value) == "string" and menu.lua_function(entry.value) or nil
        if f ~= nil then
          list[#list + 1] = f
        end
      end
      Page.boostFunctions = list
    end
    return list
  end

  -- The points the boost host's entries add to `value`, stat `idx` of status handle `hdl` (0 when none answers).
  function Page.stat_boost(hdl, idx, value)
    local sum = 0
    for _, f in ipairs(Page.boost_functions()) do
      local ok, points = pcall(f, hdl, idx, value)
      if ok and type(points) == "number" and points > 0 then
        sum = sum + points
      end
    end
    return sum
  end

  -- The Spirit and Mix halves of card `card` ({aura, mix, aura_need, mix_need}): the Spirit page's reading (graft
  -- victoryroaddeluxe_spirit_page), nil without it.
  function Page.projection(card)
    local spirit = VictoryRoadDeluxe.spirit_page
    if type(spirit) ~= "table" or type(spirit.slots) ~= "table" then
      return nil
    end
    return spirit.slots.of(card)
  end

  -- The moves card `card` plays as a match member ({techniques, rows, auras}: his special moves and their list positions,
  -- his aura moves in list order), nil when he is none.
  function Page.match_member_set(card)
    local found, team, slot = VRFW.host.command(Page.CMD_MATCH_MEMBER, card)
    if not (found == true and type(team) == "number" and type(slot) == "number") then
      return nil
    end
    local moves = {VRFW.host.command(Page.CMD_MEMBER_MOVES, team, slot)}
    if moves[1] ~= true then
      return nil
    end
    local value = {techniques = {}, rows = {}, auras = {}}
    for i = 1, Page.MoveCount() do
      local move = VRFW.ids.unsigned(moves[1 + i])
      local known, category = VRFW.host.command(Page.CMD_SKILL_INFO, move, Page.SKILL_INFO_CATEGORY)
      if move ~= 0 and known and category == Page.AURA_CATEGORY then
        value.auras[#value.auras + 1] = move
      elseif move ~= 0 then
        value.techniques[#value.techniques + 1] = move
        value.rows[#value.rows + 1] = i - 1
      end
    end
    return value
  end
end
