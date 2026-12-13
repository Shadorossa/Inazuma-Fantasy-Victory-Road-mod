-- The Draft's «Random moves and talents» ([config.draft.random_moves]): the moves and Talents a normal player can use,
-- each drafted player's seeded set (weighted per his position, or in «Chaos mode» by [config.draft.chaos] whatever his
-- position) and the loadout rows that play it.
local Shared = require "lib/battle_bay/draft/context"
local Moves = VRFW.teams.member_moves
local u32 = VRFW.ids.unsigned
local floor = math.floor
local POS_GK = Shared.POS_GK
local info = Shared.info
local warn = Shared.warn

-- The Talent weights of [config.draft.random_moves.talents]: { [position] = { [move id] = weight } }; a reference that
-- is no move is left out with a warning.
local function read_talent_weights()
  local positions = {}
  for _, entry in ipairs(VRFW.config("draft.random_moves.talents.position", {})) do
    local position = type(entry) == "table" and tonumber(entry.position)
    if position then
      local weights = {}
      for ref, weight in pairs(type(entry.weights) == "table" and entry.weights or {}) do
        local id = u32(VRFW.ids.technique(ref) or 0)
        if id ~= 0 then
          weights[id] = tonumber(weight) or 0
        else
          warn("random moves: talent weight " .. tostring(ref) .. " is no move: left out")
        end
      end
      positions[floor(position)] = weights
    end
  end
  return positions
end

-- The option rows [config.talents.needs_option] names: { [move id] = option row of this mod }.
local function talent_option_rows()
  local out = {}
  for ref, row in pairs(VRFW.config("talents.needs_option", {})) do
    local id = u32(VRFW.ids.technique(ref) or 0)
    if id ~= 0 and type(row) == "string" then
      out[id] = row
    else
      warn("random moves: talents.needs_option " .. tostring(ref) .. " is no move with an option row: left out")
    end
  end
  return out
end

-- The rule of [config.draft.random_moves]: { positions = { [position] = { { kind, weight } } }, ... }.
local function read_rule()
  local keeper_only = {}
  for _, kind in ipairs(VRFW.config("draft.random_moves.keeper_only", {})) do
    keeper_only[tostring(kind)] = true
  end
  local positions = {}
  for _, entry in ipairs(VRFW.config("draft.random_moves.position", {})) do
    local position = type(entry) == "table" and tonumber(entry.position)
    local list = {}
    for kind, weight in pairs(position and type(entry.weights) == "table" and entry.weights or {}) do
      weight = tonumber(weight) or 0
      if keeper_only[kind] and position ~= POS_GK then
        warn(string.format("random moves: position %d weighs %s, a goalkeeper kind: left out", position, kind))
      elseif weight > 0 then
        list[#list + 1] = { kind = tostring(kind), weight = weight }
      end
    end
    -- the kinds in name order: one seed always draws the same set
    table.sort(list, function(a, b) return a.kind < b.kind end)
    if position then
      positions[floor(position)] = list
    end
  end
  -- «Chaos mode» ([config.draft.chaos]): one weight list for every player, keeper kinds included
  local chaos = {}
  for kind, weight in pairs(VRFW.config("draft.chaos.weights", {})) do
    weight = tonumber(weight) or 0
    if weight > 0 then
      chaos[#chaos + 1] = { kind = tostring(kind), weight = weight }
    end
  end
  table.sort(chaos, function(a, b) return a.kind < b.kind end)
  return {
    positions = positions,
    chaos = chaos,
    chaos_talent_slot_weight = VRFW.config("draft.chaos.talent_slot_weight", 0, 0),
    obtainable_from = VRFW.config("draft.random_moves.obtainable_from", ""),
    max_performers = VRFW.config("draft.random_moves.max_performers", 1, 1, 4),
    learn_level = VRFW.config("draft.random_moves.learn_level", 1, 0, 255),
    shop_rows = VRFW.config("draft.random_moves.shop_rows", {}),
    loadout = VRFW.config("draft.random_moves.loadout", ""),
    random_name = VRFW.config("draft.random_moves.random_name", ""),
    talent_kind = VRFW.config("draft.random_moves.talents.kind", ""),
    talent_slot_weight = VRFW.config("draft.random_moves.talents.slot_weight", 0, 0),
    talent_default_weight = VRFW.config("draft.random_moves.talents.default_weight", 10, 0),
    talent_weights = read_talent_weights(),
    talent_options = talent_option_rows(),
    talent_limit = VRFW.config("draft.random_moves.talents.max_per_player", Moves.SLOTS, 0, Moves.SLOTS),
  }
end

local RULE = read_rule()

-- True when option `id` is on (an id without a dot is an option of this mod, as VRFW.option reads it).
local function option_on(id)
  local v = VRFW.option(id)
  return v == true or (tonumber(v) or 0) ~= 0
end

-- The moves some shop sells: { [move id] = the option its shop file needs (`if_option`, "<mod>.<row>"), or false }.
local function sold_moves()
  local out = {}
  local ok, files = pcall(VRFW.files.declarations, "VRFW.Shop")
  if not ok then
    warn("random moves: the shop files are not readable (" .. tostring(files) .. "): no Talent is drawn")
  end
  for _, f in ipairs(ok and type(files) == "table" and files or {}) do
    local data = type(f.data) == "table" and f.data or {}
    local gate = false
    if type(data.if_option) == "string" then
      gate = data.if_option:find(".", 1, true) and data.if_option or (tostring(f.mod) .. "." .. data.if_option)
    end
    for _, verb in ipairs({ "add", "edit" }) do
      for _, shop in ipairs(type(data[verb]) == "table" and data[verb] or {}) do
        for _, group in ipairs(type(shop) == "table" and type(shop.sell) == "table" and shop.sell or {}) do
          -- moves and other things in one list: the id of a thing that is no move is asked for by nobody
          for _, ref in ipairs(type(group.items) == "table" and group.items or {}) do
            local id = u32(VRFW.ids.technique(ref) or 0)
            -- a move one shop sells with no option needs none
            if id ~= 0 and out[id] ~= false then
              out[id] = gate
            end
          end
        end
      end
    end
  end
  return out
end

-- Adds the ids of columns `columns` (0-based) of list `list` of table `file` to `into`; true, or false, why.
local function add_table_values(source, into)
  if type(source) ~= "table" or type(source.file) ~= "string" or type(source.columns) ~= "table" then
    return false, "not a { file, list, columns } source"
  end
  local key, why = VRFW.table_files.common_key(source.file)
  if not key then
    return false, why
  end
  local columns = {}
  for i, c in ipairs(source.columns) do
    columns[i] = floor(c) + 1
  end
  local ok, rows = pcall(VRFW.table.raw, key, source.list, columns)
  if not ok or type(rows) ~= "table" then
    return false, tostring(rows)
  end
  for _, r in ipairs(rows) do
    for _, c in ipairs(columns) do
      local v = r[c]
      if type(v) == "number" and v ~= 0 then
        into[u32(v)] = true
      end
    end
  end
  return true
end

-- The moves a player can obtain: every id the `obtained` sources of the learnable rule of [obtainable_from] name, and
-- every item the served shops' rows sell ([shop_rows]: a move sold only in a shop); nil, why when no active mod
-- declares that rule.
local function obtainable_moves()
  local entries, why = VRFW.declarations.entries(RULE.obtainable_from)
  local set, rules = {}, 0
  for _, e in ipairs(entries) do
    local learnable = type(e.record.learnable) == "table" and e.record.learnable or nil
    if learnable then
      rules = rules + 1
      for _, source in ipairs(type(learnable.obtained) == "table" and learnable.obtained or {}) do
        local ok, serr = add_table_values(source, set)
        if not ok then
          warn(string.format("random moves: source %s / %s of %s not read: %s", tostring(source.file),
            tostring(source.list), tostring(e.file), tostring(serr)))
        end
      end
    end
  end
  if rules == 0 then
    return nil, why or (RULE.obtainable_from .. ": no [add.learnable] declared")
  end
  local ok, serr = add_table_values(RULE.shop_rows, set)
  if not ok then
    warn("random moves: the shop rows are not read (" .. tostring(serr) .. "): moves sold only in a shop are left out")
  end
  return set
end

-- The move of every aura command (keshin, armour, soul, miximax): never a normal player's move.
local function aura_command_moves()
  local set = {}
  if VRFW.auras.load() then
    for _, id in ipairs(VRFW.auras.ids()) do
      local row = VRFW.auras.row(id)
      if row and row.move ~= 0 then
        set[row.move] = true
      end
    end
  end
  return set
end

-- Why skill table row `r` is no normal player's move ("locked", "combo", "aura", "unobtainable"); nil when it is one.
local function left_out(r, at, auras, obtainable)
  local id = u32(r[at.skill_id])
  if (tonumber(r[at.is_disable_playable_until_next_patch]) or 0) ~= 0 then
    return "locked"
  elseif math.max(1, tonumber(r[at.partner_type]) or 0) > RULE.max_performers then
    return "combo"
  elseif auras[id] then
    return "aura"
  elseif obtainable and not obtainable[id] then
    return "unobtainable"
  end
  return nil
end

local POOL = nil   -- { by_kind = { [kind] = { move ids, table order } }, all = { [move] = true } }
-- the job that reads the pool ahead, a slice per frame, started by a new draft with random moves (the first pick
-- read it inside its own call: 746 ms on the game thread, owner log 2026-12-09 00:56:46)
local POOL_JOB = "battle bay draft moves pool"
local STEP_ROWS = 256   -- skill table rows the pool walk reads between two job steps

-- The technique pool, read once: the served skill table's moves (the game's and the installed mods') that are not
-- locked, need no more than max_performers players, are no aura command's move and some source lets a player obtain.
-- In the pool job the frame may end between its pieces (VRFW.job.step); POOL is set only once the pool is whole.
local function build_pool()
  local t0 = VRFW.now_ms()
  local kinds = {}
  for _, list in pairs(RULE.positions) do
    for _, k in ipairs(list) do
      kinds[k.kind] = kinds[k.kind] or VRFW.move_kinds.moves_of_kind(k.kind)
    end
  end
  for _, k in ipairs(RULE.chaos) do
    kinds[k.kind] = kinds[k.kind] or VRFW.move_kinds.moves_of_kind(k.kind)
  end
  VRFW.job.step()
  local obtainable, owhy = obtainable_moves()
  VRFW.job.step()
  if not obtainable then
    warn("random moves: " .. tostring(owhy) .. ": every move of the skill table that passes the other rules is drawn")
  end
  local auras = aura_command_moves()
  local talents = RULE.talent_kind ~= "" and VRFW.move_kinds.moves_of_kind(RULE.talent_kind) or {}
  local sold = sold_moves()
  VRFW.job.step()
  local rows, at = VRFW.move_kinds.rows({ "skill_id", "partner_type", "is_disable_playable_until_next_patch" })
  local out = { by_kind = {}, all = {}, talents = {}, talent_gate = {} }
  for kind in pairs(kinds) do
    out.by_kind[kind] = {}
  end
  local left = { locked = 0, combo = 0, aura = 0, unobtainable = 0 }
  for k, r in ipairs(rows or {}) do
    if k % STEP_ROWS == 0 then VRFW.job.step() end
    local id = u32(r[at.skill_id] or 0)
    local why = id ~= 0 and not talents[id] and left_out(r, at, auras, obtainable) or nil
    if talents[id] then
      -- a Talent: sold by some shop and not locked (a player's own passive is sold by none)
      if sold[id] ~= nil and (tonumber(r[at.is_disable_playable_until_next_patch]) or 0) == 0 then
        out.talents[#out.talents + 1] = id
        out.talent_gate[id] = sold[id]
        out.all[id] = true
      end
    elseif why then
      left[why] = left[why] + 1
    elseif id ~= 0 then
      for kind, set in pairs(kinds) do
        if set[id] then
          local list = out.by_kind[kind]
          list[#list + 1] = id
          out.all[id] = true
        end
      end
    end
  end
  local sizes = {}
  for kind, list in pairs(out.by_kind) do
    sizes[#sizes + 1] = kind .. " " .. #list
  end
  sizes[#sizes + 1] = "talents " .. #out.talents
  table.sort(sizes)
  info(string.format("random moves pool: %s (left out: locked %d, combo %d, aura command %d, no source %d) in %d ms",
    table.concat(sizes, ", "), left.locked, left.combo, left.aura, left.unobtainable, VRFW.now_ms() - t0))
  return out
end

-- The technique pool: the job's when it ran, else read now (a running job ends in this call first).
local function pool()
  if POOL == nil and VRFW.job.running(POOL_JOB) then
    VRFW.job.finish(POOL_JOB)
  end
  if POOL == nil then
    POOL = build_pool()
  end
  return POOL
end

-- Starts reading the pool over the next frames, when it is not read and not being read already.
local function prepare_pool()
  if POOL ~= nil or VRFW.job.running(POOL_JOB) then
    return
  end
  VRFW.job.start(POOL_JOB, function()
    local p = build_pool()
    if POOL == nil then
      POOL = p
    end
  end)
end

-- True when Talent `id` may be drawn now: the option its shop file needs and the one [config.talents.needs_option]
-- names for it are on.
local function talent_usable(id)
  local gate = pool().talent_gate[id]
  if gate and not option_on(gate) then
    return false
  end
  local row = RULE.talent_options[id]
  return row == nil or option_on(row)
end

-- The first entry of `list` from a seeded start that `taken` does not hold; nil when every one is taken.
local function first_free(rng, list, taken)
  local start = floor(rng:below(#list))
  for step = 0, #list - 1 do
    local id = list[(start + step) % #list + 1]
    if not taken[id] then
      return id
    end
  end
  return nil
end

-- The Talents player `position` may draw now and their weights (default_weight unless a position entry names one;
-- position nil: chaos, every Talent default_weight).
local function talent_choices(position)
  local weights = position and RULE.talent_weights[position] or {}
  local list, open = {}, {}
  for _, id in ipairs(pool().talents) do
    if talent_usable(id) then
      list[#list + 1] = id
      open[#open + 1] = weights[id] or RULE.talent_default_weight
    end
  end
  return list, open
end

-- The six slots of player `card` of position `position`, drawn from seed `seed`: each slot a weighted pick between the
-- position's move kinds and a Talent (slot_weight), then a move of that kind or a Talent, none twice; past the Talent
-- limit (max_per_player) the Talent drops out and the slot draws a move. Nil when his position has no weights.
-- `chaos`: the kinds and the Talent weight of [config.draft.chaos], the same for every position.
local function draw(seed, card, position, chaos)
  local weights = chaos and RULE.chaos or RULE.positions[position]
  if not weights or #weights == 0 then
    return nil
  end
  local p = pool()
  local rng = VRFW.random(RULE.random_name, { seed, card })
  local talents, talent_open = talent_choices(not chaos and position or nil)
  local open = {}
  for i, k in ipairs(weights) do
    open[i] = #(p.by_kind[k.kind] or {}) > 0 and k.weight or 0
  end
  local talent_at = #weights + 1
  open[talent_at] = (#talents > 0 and RULE.talent_limit > 0)
    and (chaos and RULE.chaos_talent_slot_weight or RULE.talent_slot_weight) or 0
  local set, taken, carried = {}, {}, 0
  while #set < Moves.SLOTS do
    local i = rng:weighted(open)
    if not i then
      break
    end
    if i == talent_at then
      local t = rng:weighted(talent_open)
      if t then
        set[#set + 1] = talents[t]
        talent_open[t] = 0
        carried = carried + 1
      end
      if not t or carried >= RULE.talent_limit then
        open[talent_at] = 0
      end
    else
      local found = first_free(rng, p.by_kind[weights[i].kind], taken)
      if found then
        taken[found] = true
        set[#set + 1] = found
      else
        open[i] = 0
      end
    end
  end
  return set
end

-- The loadout row id of roster slot `slot`.
local function loadout_of(slot)
  return VRFW.crc32((RULE.loadout:gsub("{slot}", tostring(slot))))
end

-- A draft's random moves from seed `seed`: { seed, chaos, sets = { [card] = { move ids } } } (a draft without them has
-- nil; chaos true: «Chaos mode», drawn by [config.draft.chaos]).
local function moves_of_seed(seed, chaos)
  return { seed = u32(seed), chaos = chaos == true or nil, sets = {} }
end

-- The random moves of a new draft whose own draw is seeded by `words`.
local function new_moves(words, chaos)
  prepare_pool()
  return moves_of_seed(VRFW.random(RULE.random_name, words):u32(), chaos)
end

-- The set of drafted player `p` (drawn once, then kept by the draft).
local function set_of(m, p)
  local set = m.sets[p.param]
  if set == nil then
    set = draw(m.seed, p.param, p.pos, m.chaos) or false
    m.sets[p.param] = set
    if not set then
      warn(string.format("random moves: position %d has no weights: %08X keeps his own moves", p.pos, p.param))
    end
  end
  return set or nil
end

-- Every slot of the team that plays a drawn set gets its own set back (before its rows are written again).
local function release(r)
  for slot in pairs(r.moves_given or {}) do
    local ok, why = Moves.release(r.pool.team, slot)
    if not ok then
      warn("random moves: slot " .. slot .. " not given its own set back: " .. tostring(why))
    end
  end
  r.moves_given = {}
end

-- The drafted players of `want` (slot -> card) play their drawn sets; answers how many slots got one.
local function give(r, want)
  local m = r.draft and r.draft.moves
  if not m then
    return 0
  end
  local levels = {}
  for i = 1, Moves.SLOTS do
    levels[i] = RULE.learn_level
  end
  local n = 0
  for _, s in ipairs(r.pool.slots) do
    -- a coach / manager place holds staff: no moves and no loadout row of its own (in «Chaos mode» the draw is the
    -- same for every position, so staff picks drew sets that no row could play: owner log 2026-12-09, slots 16-19)
    local p = s.pos <= Shared.POS_DF and want[s.slot] and r.pool.by[want[s.slot]]
    local set = p and set_of(m, p)
    if set then
      local ok, why = Moves.set(r.pool.team, s.slot, loadout_of(s.slot), set, levels)
      if ok then
        r.moves_given[s.slot] = true
        n = n + 1
      else
        warn(string.format("random moves: slot %d (%08X) keeps his own moves: %s", s.slot, p.param, tostring(why)))
      end
    end
  end
  return n
end

-- The draft's sets as the roster document keeps them: { seed, sets = { { card, move... } } } (card order).
local function moves_doc(m)
  if not m then
    return nil
  end
  local sets = {}
  for card, set in pairs(m.sets) do
    if set then
      local e = { card }
      for _, move in ipairs(set) do
        e[#e + 1] = move
      end
      sets[#sets + 1] = e
    end
  end
  table.sort(sets, function(a, b) return a[1] < b[1] end)
  return { seed = m.seed, chaos = m.chaos, sets = sets }
end

-- The random moves of a stored roster document; a stored set with a move the pool no longer has, or with a Talent whose
-- option is off now, is drawn again.
local function moves_from_doc(doc)
  if type(doc) ~= "table" or type(doc.seed) ~= "number" then
    return nil
  end
  local m = moves_of_seed(doc.seed, doc.chaos == true)
  local all = pool().all
  for _, e in ipairs(type(doc.sets) == "table" and doc.sets or {}) do
    if type(e) == "table" and type(e[1]) == "number" then
      local set, whole = {}, true
      for i = 2, #e do
        local move = type(e[i]) == "number" and u32(e[i]) or 0
        whole = whole and all[move] == true and (pool().talent_gate[move] == nil or talent_usable(move))
        set[#set + 1] = move
      end
      if whole then
        m.sets[u32(e[1])] = set
      end
    end
  end
  return m
end

-- The names the later parts of the Draft read.
Shared.new_moves = new_moves
Shared.release_moves = release
Shared.give_moves = give
Shared.moves_doc = moves_doc
Shared.moves_from_doc = moves_from_doc

-- «Chaos mode» beyond the moves: the element, position, passives and spirit of each drafted player in his matches
require "lib/battle_bay/draft/chaos"
