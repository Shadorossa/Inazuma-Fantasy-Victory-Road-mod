-- lua_patch.scope: lazy
if VRFW.chain == nil then
  local CH = {
    -- the team type's commands
    CMD = {
      COUNT = VRFW.commands.VRFW_TEAM_CHAIN_COUNT,     -- CMND_VRFW_TEAM_CHAIN_COUNT
      GET = VRFW.commands.VRFW_TEAM_CHAIN_GET,
      BOARD = VRFW.commands.VRFW_TEAM_CHAIN_BOARD,
      PAGE = VRFW.commands.VRFW_TEAM_CHAIN_PAGE,      -- CMND_VRFW_TEAM_CHAIN_PAGE (i, p, lang) -> title
      TILE = VRFW.commands.VRFW_TEAM_CHAIN_TILE,
      OF_PIECE = VRFW.commands.VRFW_TEAM_CHAIN_OF_PIECE,
    },
    SAVE_GET = VRFW.commands.VRFW_SAVE_GET,
    SAVE_SET = VRFW.commands.VRFW_SAVE_SET,
    SET_GLOBAL_FLAG = VRFW.commands.SET_GLOBAL_BIT_FLAG,
    RULE_SIGNAL = VRFW.commands.VRFW_RULE_SIGNAL,   -- CMND_VRFW_RULE_SIGNAL (name): fires the scripts' signal handlers
    WIN_SIGNAL = "VRFW.chain_win",                  -- sent after a match tile's win is saved (scripts: script:signal:VRFW.chain_win)
    OWNER = "VRFW",
    PENDING = "chain.pending",  -- save key, written at once (set and cleared): a friendly that returns to the title loads the slot from its file
    -- the rival level floor (chain-board.md §2e)
    TEAM_LEVEL = VRFW.commands.VRFW_TEAM_LEVEL,                          -- (team, game, difficulty, level) -> ok, why
    TEAM_LEVEL_RESTORE = VRFW.commands.VRFW_TEAM_LEVEL_RESTORE,          -- (team) -> ok, rows
    GAME_RIVAL = VRFW.commands.GAME_RIVAL_TEAM,   -- (game, difficulty) -> has, the match row's rival team
    LEVEL_CONFIG = "chain_rival_level",   -- the [config] table of a chain's mod that holds its rival level policy
    RAISED = "chain.raised",              -- save key: the rival team the floor re-levelled for the match under way (written at once)
    policies = {},                        -- mod id -> its rival level policy (read once per VM)
    MENU = VRFW.name_ids.vrfw_chain_board_menu,       -- crc32("vrfw_chain_board_menu"): the chain board screen
    P_CHAIN = VRFW.name_ids.vrfw_chain_board,
    P_PICK = VRFW.name_ids.vrfw_chain_pick,
    P_HUB = VRFW.name_ids.vrfw_chain_hub,       -- crc32("vrfw_chain_hub"): parameter, the hub node's save slot
    P_PICK_CHAIN = VRFW.name_ids.vrfw_chain_pick_chain,
    P_SUPPLIED = 2344781693,      -- crc32("vrfw_chain_supplied"): the picked tile plays its supplied line-up (match_challenge.supply_row)
    NODE = {COUNT = VRFW.commands.VRFW_TEAM_ROUTE_NODE_COUNT, GET = VRFW.commands.VRFW_TEAM_ROUTE_NODE_GET},   -- CMND_VRFW_TEAM_ROUTE_NODE_*
    DEBUG_SWITCH = VRFW.commands.VRFW_DEBUG_SWITCH,
    boards = {},             -- chain index -> board table (per VM)
    debug_all_cache = nil,         -- [debug] all_chains, read once per VM (CH.debug_all)
    bad_state = {},
  }
  --- Internal: Namespace: the chain menu helpers (rewards, nodes, items and hubs).
  VRFW.chain = CH

  local logger
  --- Internal: Logs through the chain logger.
  function CH.log(...)
    logger = logger or VRFW.logger.new("chain")
    logger(...)
  end

  local function requires(enc, names)
    local out, nm = {}, {}
    for x in string.gmatch((names or "") .. "|", "([^|]*)|") do
      nm[#nm + 1] = x
    end
    for part in string.gmatch(enc or "", "[^;]+") do
      local k, v = string.match(part, "^([%a_]+):(.+)$")
      if k == "previous_rank" then
        -- "<rank>@<0-based match tiles>": the tiles on the shortest roads from the start
        local rank, list = string.match(v, "^([%w_]+)@(.*)$")
        local tiles = {}
        for _, x in ipairs(VRFW.ids.list(list)) do
          tiles[#tiles + 1] = x + 1
        end
        out[#out + 1] = {kind = k, value = rank or v, tiles = tiles, name = nm[#out + 1] or ""}
      elseif k ~= nil then
        out[#out + 1] = {kind = k, value = tonumber(v) or v, name = nm[#out + 1] or ""}
      end
    end
    return out
  end

  --- Internal: The rank rewards decoded from `enc` with the names in `names`.
  function CH.parse_rank_rewards(enc, names)
    local out, nm = {}, {}
    for x in string.gmatch((names or "") .. "|", "([^|]*)|") do
      nm[#nm + 1] = x
    end
    for part in string.gmatch(enc or "", "[^,]+") do
      local r, id, n, k, tx = string.match(part, "^([%w_]+):(%d+):(%d+):(%a+):?(%d*)$")
      if r ~= nil then
        out[#out + 1] = {rank = r, id = tonumber(id), count = math.max(1, tonumber(n) or 1), kind = k, name = nm[#out + 1] or "",
                         text = tonumber(tx) or 0}
      end
    end
    return out
  end

  --- Internal: The chance drops of a match tile decoded from `enc` (`<item>:<count>:<chance>,…`, `drops` of a `VRFW.Chain` tile).
  function CH.parse_drops(enc)
    local out = {}
    for part in string.gmatch(enc or "", "[^,]+") do
      local id, n, chance = string.match(part, "^(%d+):(%d+):(%d+)$")
      if id ~= nil then
        out[#out + 1] = {id = tonumber(id), count = math.max(1, tonumber(n) or 1), chance = tonumber(chance) or 0}
      end
    end
    return out
  end

  --- Internal: Match tile t's chance drops for the card: each {id, count, chance, revealed, owned}; revealed once the
  --- tile was won (its own win counter), owned when the item is a one-copy item the player already holds.
  function CH.tile_drops(b, t)
    local tile = b.tiles[t]
    local out = {}
    if tile == nil or tile.kind ~= "match" then
      return out
    end
    local revealed = CH.wins_against(b, t) > 0
    for _, d in ipairs(tile.drops or {}) do
      out[#out + 1] = {id = d.id, count = d.count, chance = d.chance, revealed = revealed,
                       owned = revealed and CH.one_copy_owned(d.id)}
    end
    return out
  end

  --- Internal: Board i as a table, read once; nil when there is none.
  function CH.board(i)
    if type(i) ~= "number" or i < 0 then
      return nil
    end
    if CH.boards[i] ~= nil then
      return CH.boards[i] or nil
    end
    local cols, rows, pages, ntiles, start, matches, title, layout, direction_tolerance, image, node_size, lines, single_ranked, walk_node = VRFW.host.command(CH.CMD.BOARD, i)
    if type(cols) ~= "number" or cols <= 0 or type(ntiles) ~= "number" then
      CH.boards[i] = false
      return nil
    end
    local key, mod = VRFW.host.command(CH.CMD.GET, i)
    local b = {i = i, key = tostring(key or i), mod = type(mod) == "string" and mod or "", title = title or "", cols = cols, rows = rows, pages = {}, start = start + 1, tiles = {}, matches = matches or 0,
               layout = (layout == "hex" or layout == "map") and layout or "square", direction_tolerance_degrees = tonumber(direction_tolerance) or 90,
               image = image or "", node_size = tonumber(node_size) or 0, lines = lines ~= false,
               single_ranked = single_ranked == true, walk_node = tonumber(walk_node) or -1}
    for p = 0, pages - 1 do
      b.pages[p + 1] = VRFW.host.command(CH.CMD.PAGE, i, p) or ""
    end
    for t = 0, ntiles - 1 do
      local id, kind, page, col, row, links, game, team, level, diff, ttl, rival, emblem, reward, req, reqn, sreward, rrw, rrn, areward, win_flag, own_team, drops = VRFW.host.command(CH.CMD.TILE, i, t)
      local links1 = {}
      for _, x in ipairs(VRFW.ids.list(links)) do
        links1[#links1 + 1] = x + 1
      end
      b.tiles[t + 1] = {id = id or "", kind = kind or "", page = page or 0, col = col or 0, row = row or 0, links = links1,
                        game = game or 0, team = team or 0, level = level or 0, difficulty = diff or 0, title = ttl or "",
                        rival = rival or "", emblem = emblem or "", reward = reward or "",
                        sreward = type(sreward) == "string" and sreward or "",
                        areward = type(areward) == "string" and areward or "",
                        win_flag = tonumber(win_flag) or 0,
                        own_team = tonumber(own_team) or 0,   -- a story match: the fixed team the player fields (0 = own)
                        requires = requires(type(req) == "string" and req or "", type(reqn) == "string" and reqn or ""),
                        rank_rewards = CH.parse_rank_rewards(type(rrw) == "string" and rrw or "", type(rrn) == "string" and rrn or ""),
                        drops = CH.parse_drops(type(drops) == "string" and drops or "")}
    end
    CH.boards[i] = b
    CH.log("board", i, b.key, cols, rows, #b.pages, #b.tiles, "start", b.start)
    return b
  end

  --- Internal: The board and slot of a board piece; nil when the piece has none.
  function CH.of_piece(piece)
    local i, slot = VRFW.host.command(CH.CMD.OF_PIECE, piece)
    if type(i) ~= "number" or i < 0 then
      return nil
    end
    return CH.board(i), slot
  end

  -- A saved map of a board (its progress, `ranks`, `wins`): `<tile id>=<value>;…` (chain-board.md §2).
  local ITEM_SEPARATOR, VALUE_SEPARATOR, NOT_DONE = ";", "=", "0"

  --- Internal: The saved map text s as a table tile id -> value.
  function CH.read_map(s)
    local m = {}
    for id, v in string.gmatch(type(s) == "string" and s or "", "([^" .. ITEM_SEPARATOR .. VALUE_SEPARATOR .. "]+)" .. VALUE_SEPARATOR .. "([^" .. ITEM_SEPARATOR .. "]*)") do
      m[id] = v
    end
    return m
  end

  --- Internal: The saved text of map m (tile id -> value), sorted by tile id.
  function CH.write_map(m)
    local parts = {}
    for id, v in pairs(m) do
      parts[#parts + 1] = id .. VALUE_SEPARATOR .. v
    end
    table.sort(parts)
    return table.concat(parts, ITEM_SEPARATOR)
  end

  -- Board b's tile number by tile id (made once per board).
  local function tile_index(b)
    if b.index == nil then
      b.index = {}
      for t, tile in ipairs(b.tiles) do
        b.index[tile.id] = t
      end
    end
    return b.index
  end

  -- The saved map `suffix` of board b (`""` = its progress) by tile id; a saved tile the board no longer has is kept
  -- and logged once.
  local function saved_map(b, suffix)
    local key = "chain." .. b.key .. (suffix ~= "" and ("." .. suffix) or "")
    local s = VRFW.host.command(CH.SAVE_GET, CH.OWNER, key, "")
    if type(s) ~= "string" then
      if s ~= nil and not CH.bad_state[key] then
        CH.bad_state[key] = true
        CH.log("progress unreadable", key, "stored as", type(s), tostring(s), "-> not started")
      end
      return {}, key
    end
    local m = CH.read_map(s)
    for id in pairs(m) do
      if tile_index(b)[id] == nil and not CH.bad_state[key .. "|" .. id] then
        CH.bad_state[key .. "|" .. id] = true
        CH.log("saved tile not on the board: kept, not read", key, id)
      end
    end
    return m, key
  end

  --- Internal: The tile-state text of board b from the save: one character per tile in tile order.
  function CH.state(b)
    local m, marks = saved_map(b, ""), {}
    for t, tile in ipairs(b.tiles) do
      marks[t] = m[tile.id] or NOT_DONE
    end
    return table.concat(marks)
  end

  --- Internal: The tiles whose saved mark joins the start through marked tiles, for progress text s.
  function CH.live_marks(b, s)
    if b.live_for == s then
      return b.live
    end
    local live, todo = {[b.start] = true}, {b.start}
    while #todo > 0 do
      local i = table.remove(todo)
      for _, j in ipairs(b.tiles[i].links) do
        if not live[j] and string.sub(s, j, j) ~= "0" then
          live[j] = true
          todo[#todo + 1] = j
        end
      end
    end
    b.live_for, b.live = s, live
    return live
  end

  --- Internal: The state letter of tile t ("s" for the start tile); a mark cut off from the start reads "0".
  function CH.tile_state(b, t)
    if t == b.start then
      return "s"
    end
    local s = CH.state(b)
    local c = string.sub(s, t, t)
    if c == "0" or CH.debug_all() or CH.live_marks(b, s)[t] then
      return c
    end
    return "0"
  end

  -- Stores `value` for tile t in the saved map `suffix` of board b (`""` = its progress; a not-done mark is left out).
  local function put_tile_value(b, suffix, t, value)
    local m, key = saved_map(b, suffix)
    m[b.tiles[t].id] = (suffix == "" and value == NOT_DONE) and nil or value
    pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, key, CH.write_map(m), 1)
  end

  local function put(b, t, c)
    put_tile_value(b, "", t, c)
  end

  --- Internal: True when tile t is no longer closed.
  function CH.done(b, t)
    return CH.tile_state(b, t) ~= "0"
  end

  --- Internal: The tiles of the branch that leads to tile t.
  function CH.branch(b, t)
    local seen, todo, out = {[t] = true, [b.start] = true}, {t}, {}
    while #todo > 0 do
      local i = table.remove(todo)
      for _, j in ipairs(b.tiles[i].links) do
        if not seen[j] then
          seen[j] = true
          todo[#todo + 1] = j
          if b.tiles[j].kind == "match" then
            out[#out + 1] = j
          end
        end
      end
    end
    return out
  end

  local function tier_need(tier)
    local s = VRFW.match_rank ~= nil and VRFW.match_rank.order("S") or 3
    if s == 0 and VRFW.match_rank ~= nil and VRFW.match_rank.list()[1] ~= nil then
      s = VRFW.match_rank.list()[1].order
    end
    if tier ~= "A" then
      return s
    end
    local a = VRFW.match_rank ~= nil and VRFW.match_rank.order("A") or 2
    return a > 0 and a or s
  end

  -- every match of tile t's branch won with at least that rank Order
  local function branch_at_least(b, t, need)
    local ms = CH.branch(b, t)
    for _, j in ipairs(ms) do
      if CH.rank(b, j) < need then
        return false
      end
    end
    return #ms > 0
  end

  --- Internal: An S chest (IE3's "S" chest) is ready once every match of its branch is won with S.
  function CH.s_ready(b, t)
    return branch_at_least(b, t, tier_need("S"))
  end

  --- Internal: a double chest's A tier is ready once every match of its branch is won with A or better.
  function CH.a_ready(b, t)
    return branch_at_least(b, t, tier_need("A"))
  end

  --- Internal: The tiles of requirement r (a previous_rank) won with at least its rank on board b.
  local function ranked_before(b, r)
    local need = VRFW.match_rank ~= nil and VRFW.match_rank.order(r.value) or 0
    local n = 0
    for _, j in ipairs(r.tiles or {}) do
      if need > 0 and CH.rank(b, j) >= need then
        n = n + 1
      end
    end
    return n
  end

  --- Internal: What the player has towards one requirement of a blocked tile of board b.
  function CH.req_have(r, b)
    if r.kind == "previous_rank" then
      return b ~= nil and ranked_before(b, r) or 0
    elseif r.kind == "win" then
      return b ~= nil and CH.team_wins(b, r.value) or 0
    elseif r.kind == "chain" then
      local b = CH.by_key(r.value)
      return (b ~= nil and CH.complete(b)) and 1 or 0
    elseif r.kind == "team_level" then
      return VRFW.recruit ~= nil and VRFW.recruit.team_level() or 0
    elseif r.kind == "player" then
      return VRFW.recruit ~= nil and VRFW.recruit.owned_any(VRFW.ids.list(tostring(r.value))) or 0
    elseif r.kind == "item" then
      -- a pass: owned while the key item's own condition holds (CMND_GET_ITEM_NUM answers 1 then)
      local n = VRFW.host.command(CH.ITEM_NUM, tonumber(r.value) or 0, false)
      return (tonumber(n) or 0) > 0 and 1 or 0
    end
    return 0   -- a kind this build does not know is never met
  end

  --- Internal: What requirement r of board b needs (the count req_have reaches).
  function CH.req_need(r)
    if r.kind == "team_level" then
      return tonumber(r.value) or 1
    elseif r.kind == "previous_rank" then
      return #(r.tiles or {})
    end
    return 1
  end

  --- Internal: True when requirement r of board b is met.
  function CH.req_met(r, b)
    return CH.req_have(r, b) >= CH.req_need(r)
  end

  --- Internal: Every requirement of blocked tile t met.
  function CH.unblocked(b, t)
    local reqs = b.tiles[t].requires or {}
    for _, r in ipairs(reqs) do
      if not CH.req_met(r, b) then
        return false
      end
    end
    return #reqs > 0
  end

  -- a blocked tile reached by the path (a tile linked to it is done)
  local function reached(b, t)
    for _, j in ipairs(b.tiles[t].links) do
      if CH.tile_state(b, j) ~= "0" then
        return true
      end
    end
    return false
  end

  -- The tiles that open by themselves once reached: no win is due there.
  local OPENS_ALONE = {path = true, blocked = true, start = true, slot = true}

  --- Internal: The way from the start to tile t of board b (both ends included): the one with the fewest tiles still to be
  --- won, then the shortest; a blocked tile whose requirements are not met, or a tile with no rival yet, is taken only when
  --- no other way leads there. Answers the tiles in order ({} when no way leads there), the set of the done ones, how many
  --- are still to be won and whether such a closed tile stands in the way.
  function CH.way_to(b, t)
    local done = CH.live_marks(b, CH.state(b))
    local shut, due = {}, {}
    for i, tile in ipairs(b.tiles) do
      if not done[i] then
        shut[i] = tile.kind == "slot" or (tile.kind == "blocked" and not CH.unblocked(b, i))
        due[i] = not OPENS_ALONE[tile.kind]
      end
    end
    local per_win = #b.tiles + 1               -- a win weighs more than any number of steps, a shut tile more than any wins
    local per_shut = per_win * per_win
    local cost, from, settled = {[b.start] = 0}, {}, {}
    while not settled[t] do
      local near = nil
      for i, c in pairs(cost) do
        if not settled[i] and (near == nil or c < cost[near] or (c == cost[near] and i < near)) then
          near = i
        end
      end
      if near == nil then
        return {}, done, 0, false
      end
      settled[near] = true
      for _, j in ipairs(b.tiles[near].links) do
        local c = cost[near] + 1 + (due[j] and per_win or 0) + (shut[j] and per_shut or 0)
        if cost[j] == nil or c < cost[j] then
          cost[j], from[j] = c, near
        end
      end
    end
    local way, left, closed = {}, 0, false
    local i = t
    while i ~= nil do
      table.insert(way, 1, i)
      left = left + (due[i] and 1 or 0)
      closed = closed or shut[i] == true
      i = from[i]
    end
    return way, done, left, closed
  end

  --- Internal: Opens every blocked tile whose requirements are now met and every path tile, once reached; answers the
  --- tiles opened.
  function CH.sync(b)
    local opened = {}
    local again = true
    while again do
      again = false
      for t, tile in ipairs(b.tiles) do
        local passable = tile.kind == "path" or (tile.kind == "blocked" and CH.unblocked(b, t))
        if passable and CH.tile_state(b, t) == "0" and reached(b, t) then
          put(b, t, "o")
          opened[#opened + 1] = t
          again = true
          CH.log("unblocked", b.key, tile.id)
        end
      end
    end
    return opened
  end

  --- Internal: True when double chest t has no reward left.
  function CH.d_chest_empty(b, t)
    local tile = b.tiles[t]
    return tile ~= nil and tile.kind == "dchest" and tile.reward == "" and (tile.sreward or "") == "" and (tile.areward or "") == ""
  end

  --- Internal: True when the all_chains debug switch is on (read once).
  function CH.debug_all()
    if CH.debug_all_cache == nil then
      local v = VRFW.host.command(CH.DEBUG_SWITCH, "all_chains")
      CH.debug_all_cache = (v == true or v == 1)
      if CH.debug_all_cache then
        CH.log("debug all_chains: every match tile open")
      end
    end
    return CH.debug_all_cache
  end

  --- Internal: Opens tile t; answers true when it is open, false when it cannot be.
  function CH.open(b, t)
    if CH.done(b, t) then
      return true
    end
    if b.tiles[t].kind == "match" and CH.debug_all() then
      return true
    end
    if b.tiles[t].kind == "slot" or b.tiles[t].kind == "blocked" or b.tiles[t].kind == "path" or (b.tiles[t].kind == "schest" and not CH.s_ready(b, t))
        or CH.d_chest_empty(b, t) then
      return false
    end
    for _, j in ipairs(b.tiles[t].links) do
      if CH.done(b, j) then
        return true
      end
    end
    return false
  end

  -- Save key suffixes of the per-tile maps of a board: chain.<chain key>.<suffix> = <tile id>=<value>;...
  local RANKS, WINS = "ranks", "wins"

  -- The per-tile map `suffix` of board b from the save: tile number -> stored text.
  local function tile_map(b, suffix)
    local m = {}
    for id, v in pairs((saved_map(b, suffix))) do
      local t = tile_index(b)[id]
      if t ~= nil then
        m[t] = v
      end
    end
    return m
  end

  local function rank_map(b)
    return tile_map(b, RANKS)
  end

  local function put_rank(b, t, id)
    put_tile_value(b, RANKS, t, id)
  end

  --- Internal: The rank Id of a won match tile (nil = not won).
  function CH.rank_id(b, t)
    local c = CH.tile_state(b, t)
    if c == "r" then
      return rank_map(b)[t]
    end
    local n = tonumber(c)
    if n ~= nil and n > 0 then
      return VRFW.match_rank ~= nil and VRFW.match_rank.from_legacy(n) or ({"B", "A", "S"})[n]
    end
    return nil
  end

  --- Internal: The rank order of tile t; 0 when it was not won.
  function CH.rank(b, t)
    local id = CH.rank_id(b, t)
    if id == nil then
      return 0
    end
    local o = VRFW.match_rank ~= nil and VRFW.match_rank.order(id) or 0
    return o > 0 and o or 1
  end

  --- Internal: The wins of match tile t on board b: its own counter, at least 1 while its mark joins the start; 0 when not won.
  function CH.wins_against(b, t)
    local tile = b.tiles[t]
    if tile == nil or tile.kind ~= "match" or not CH.done(b, t) then
      return 0
    end
    return math.max(tonumber(tile_map(b, WINS)[t]) or 0, 1)
  end

  --- Internal: The wins against `team` on board b alone: the sum of the counters of its match tiles that play it.
  function CH.team_wins(b, team)
    local n = 0
    for t, tile in ipairs(b.tiles) do
      if tile.team == team then
        n = n + CH.wins_against(b, t)
      end
    end
    return n
  end

  --- Internal: Records the win of match tile t at `rank`; answers the previous rank Id.
  function CH.win(b, t, rank)
    local id = rank
    if type(rank) ~= "string" then
      id = ({"B", "A", "S"})[math.max(1, math.min(3, math.floor(tonumber(rank) or 1)))]
    end
    if b.tiles[t] ~= nil and b.tiles[t].kind == "match" then
      put_tile_value(b, WINS, t, tostring(CH.wins_against(b, t) + 1))
    end
    local old = CH.rank_id(b, t)
    local links = (b.tiles[t] or {}).links or {}
    local was_open = {}
    for _, j in ipairs(links) do
      was_open[j] = CH.open(b, j)
    end
    local better = old == nil or (VRFW.match_rank ~= nil and VRFW.match_rank.order(id) > VRFW.match_rank.order(old))
    if better then
      local legacy = ({B = "1", A = "2", S = "3"})[id]
      if legacy ~= nil then
        put(b, t, legacy)
      else
        put_rank(b, t, id)
        put(b, t, "r")
      end
      old = id
    end
    CH.log("win", b.key, b.tiles[t].id, "rank", id, "best", old)
    if b.tiles[t].win_flag ~= 0 then
      funcLuaCommand(CH.SET_GLOBAL_FLAG, b.tiles[t].win_flag, true)
    end
    if better then
      local opened = {}
      for _, j in ipairs(links) do
        if not was_open[j] and CH.open(b, j) then
          opened[#opened + 1] = b.tiles[j].id
        end
      end
      local stored = CH.tile_state(b, t)
      CH.log("unlock", b.key, b.tiles[t].id, "stored", stored, stored == "0" and "NOT SAVED" or "saved",
             "opens", #opened > 0 and table.concat(opened, ",") or "-", CH.debug_all() and "(debug all_chains)" or "")
    end
    if #((b.tiles[t] or {}).rank_rewards or {}) > 0 then
      CH.pay_rank(b, t)
    end
    local signalled, why = VRFW.host.try_command(CH.RULE_SIGNAL, CH.WIN_SIGNAL)
    if not signalled then
      CH.log("win signal not sent", b.key, b.tiles[t].id, tostring(why))
    end
    return old
  end

  local function dchest_left(tile, st)
    local base = tile.reward ~= "" and st == "0"
    local a = (tile.areward or "") ~= "" and st ~= "a" and st ~= "o"
    local s = (tile.sreward or "") ~= "" and st ~= "o"
    return base, a, s
  end

  --- Internal: Opens chest t; answers its state letter afterwards.
  function CH.open_chest(b, t)
    local tile = b.tiles[t]
    if tile.kind == "dchest" then
      local st = CH.tile_state(b, t)
      if CH.d_chest_empty(b, t) or st == "o" then
        return st
      end
      local base, a, s = dchest_left(tile, st)
      if CH.s_ready(b, t) then
        put(b, t, "o")
      elseif a and CH.a_ready(b, t) then
        put(b, t, s and "a" or "o")
      elseif base then
        put(b, t, (a or s) and "h" or "o")
      end
      CH.log("chest", b.key, tile.id, CH.tile_state(b, t))
      CH.sync(b)
      return CH.tile_state(b, t)
    end
    if not CH.done(b, t) then
      put(b, t, "o")
      CH.log("chest", b.key, tile.id)
      CH.sync(b)   -- the path / blocked tiles behind it
    end
    return CH.tile_state(b, t)
  end

  --- Internal: True when double chest t can be opened now; answers the reward tiers that are ready.
  function CH.d_chest_ready(b, t)
    if not CH.open(b, t) or CH.d_chest_empty(b, t) then
      return false
    end
    local st, tile = CH.tile_state(b, t), b.tiles[t]
    if st == "o" then
      return false
    end
    local base, a, s = dchest_left(tile, st)
    if CH.s_ready(b, t) then
      return base or a or s
    end
    if CH.a_ready(b, t) then
      return base or a
    end
    return base
  end

  --- Internal: Which tier double chest t waits for: "a" or "s".
  function CH.d_chest_waits(b, t)
    local tile = b.tiles[t]
    local _, a = dchest_left(tile, CH.tile_state(b, t))
    return a and "a" or "s"
  end

  --- Internal: command hash asking whether the bag has room for (item, n).
  CH.ITEM_FITS = 765340069     -- (item, n) -> the bag has room
  --- Internal: retail command counting how many of an item the player has.
  CH.ITEM_NUM = VRFW.commands.GET_ITEM_NUM     -- (item, false) -> how many the player has
  --- Internal: retail command adding an item (item, n) without a window.
  CH.ITEM_ADD = VRFW.commands.ADD_ITEM_ONLY     -- (item, n): no window (the screen shows the retail one)
  --- Internal: retail command that triggers the auto save.
  CH.AUTO_SAVE = VRFW.commands.SYSTEM_AUTO_SAVE

  --- Internal: The rewards of tile t, of `tier` for a double chest.
  function CH.rewards(b, t, tier)
    local out = {}
    local tile = b.tiles[t]
    local enc = ""
    if tile ~= nil then
      if tier == true or tier == "s" then
        enc = tile.sreward or ""
      elseif tier == "a" then
        enc = tile.areward or ""
      else
        enc = tile.reward
      end
    end
    for part in string.gmatch(enc, "[^,]+") do
      local card = string.match(part, "^player:(%d+)$")
      local id, n = string.match(part, "^(%d+):(%d+)$")
      if card ~= nil then
        out[#out + 1] = {kind = "player", id = tonumber(card), count = 1}
      elseif id ~= nil then
        out[#out + 1] = {kind = "item", id = tonumber(id), count = math.max(1, tonumber(n) or 1)}
      else
        CH.log("reward not understood", b.key, tile.id, part)
      end
    end
    return out
  end

  --- VRFW.chain.reward_name(r): the name the game shows for reward `r` of VRFW.chain.rewards (a player's name, an item's name), or nil when the game has none. Call only from OnInit, Step or another callback.
  function CH.reward_name(r)
    if type(r) ~= "table" then
      return nil
    end
    local name
    if r.kind == "player" then
      local chara = VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, r.id)
      name = type(chara) == "number" and VRFW.host.command(VRFW.commands.CHARA_NAME, chara) or nil
    elseif r.kind == "item" then
      name = VRFW.host.command(VRFW.commands.GET_ITEM_PARAM, r.id, 0)
    end
    return type(name) == "string" and name ~= "" and name or nil
  end

  -- The paid mark suffix of a rank reward skipped because the player already held its one copy.
  local HAD_SUFFIX = "#had"

  local function paid_set(b)
    local s = VRFW.host.command(CH.SAVE_GET, CH.OWNER, "chain." .. b.key .. ".paid", "")
    local m = {}
    if type(s) == "string" then
      for id in string.gmatch(s, "[^;]+") do
        m[id] = true
      end
    end
    return m
  end

  --- Internal: Chest t's rewards already given in this save.
  function CH.paid(b, t)
    return paid_set(b)[b.tiles[t].id] == true
  end

  local function mark(tile, tier)
    return tier and (tile.id .. "+" .. tier) or tile.id
  end

  local function due(b, t, m)
    local tile, st = b.tiles[t], CH.tile_state(b, t)
    local out = {}
    if tile.kind == "chest" or tile.kind == "schest" then
      if tile.reward ~= "" and st == "o" and not m[tile.id] then
        out[#out + 1] = false
      end
    elseif tile.kind == "dchest" then
      if tile.reward ~= "" and (st == "h" or st == "a" or st == "o") and not m[mark(tile, false)] then
        out[#out + 1] = false
      end
      if (tile.areward or "") ~= "" and (st == "a" or st == "o") and not m[mark(tile, "a")] then
        out[#out + 1] = "a"
      end
      if (tile.sreward or "") ~= "" and st == "o" and not m[mark(tile, "s")] then
        out[#out + 1] = "s"
      end
    end
    return out
  end

  --- Internal: The opened chests of board b whose rewards were never given.
  function CH.unpaid(b)
    local out, m = {}, nil
    for t, tile in ipairs(b.tiles) do
      if (tile.kind == "chest" or tile.kind == "schest" or tile.kind == "dchest") and CH.tile_state(b, t) ~= "0" then
        m = m or paid_set(b)
        if #due(b, t, m) > 0 then
          out[#out + 1] = t
        end
      end
    end
    return out
  end

  local function hex(v) return VRFW.ids.hex_text(v) end

  --- Internal: Whether the player holds one-copy item `id`: one held and no room for one more (a crest, a kit, a collectible).
  function CH.one_copy_owned(id)
    if VRFW.host.command(CH.ITEM_FITS, id, 1) ~= false then
      return false
    end
    return (tonumber((VRFW.host.command(CH.ITEM_NUM, id, false))) or 0) >= 1
  end

  -- Whether reward r can be given: "fits", "owned" (a one-copy item the player has: no later try can fit it) or "full".
  -- Every kind takes the same held check, so a crest or kit that is not held but does not fit waits instead of being skipped.
  local function room_for(r)
    local ok, fits = pcall(funcLuaCommand, CH.ITEM_FITS, r.id, r.count)
    if not ok or fits ~= false then
      return "fits"
    end
    return CH.one_copy_owned(r.id) and "owned" or "full"
  end

  -- Stages paid set m of board b in the VRFW store (written with the game's next save, as the grants); answers true
  -- when the store took it.
  local function write_paid(b, m)
    local ids = {}
    for id in pairs(m) do
      ids[#ids + 1] = id
    end
    table.sort(ids)
    local ok, stored = pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, "chain." .. b.key .. ".paid", table.concat(ids, ";"), 0)
    return ok and stored == true
  end

  -- m with the marks `extra` added, as a new set.
  local function with_marks(m, extra)
    local out = {}
    for id in pairs(m) do
      out[id] = true
    end
    for _, id in ipairs(extra) do
      out[id] = true
    end
    return out
  end

  -- How many of item `id` the player has.
  local function item_count(id)
    return tonumber((VRFW.host.command(CH.ITEM_NUM, id, false))) or 0
  end

  -- Gives item reward r; answers true, or false, why. The add answers the new stack's handle, 0 when refused (retail
  -- prog_common reads it so); a rise of the bag's count also counts as given, so a reward is never given twice.
  local function give_item(r)
    local before = item_count(r.id)
    local ok, answer = pcall(funcLuaCommand, CH.ITEM_ADD, r.id, r.count)
    if ok and answer ~= nil and answer ~= false and answer ~= 0 then
      return true
    end
    local after = item_count(r.id)
    if after > before then
      return true
    end
    return false, string.format("%s, count %d -> %d", ok and ("answered " .. tostring(answer)) or tostring(answer),
      before, after)
  end

  -- The paid mark of reward i of a chest part given on its own (the part's mark replaces it once the part is given).
  local function reward_mark(part_mark, i)
    return part_mark .. "/" .. i
  end

  --- Internal: Give opened chest t's rewards once; answers the rewards given (nil, why when it waits) and how many were already owned.
  --- Every reward is marked paid only once given; one the game refuses stays unpaid (CH.unpaid offers it again) while
  --- the others of its part stay paid. The marks are written before the grants and corrected after them, so a
  --- reward is never given twice.
  function CH.pay(b, t)
    local tile = b.tiles[t]
    if tile == nil or (tile.kind ~= "chest" and tile.kind ~= "schest" and tile.kind ~= "dchest") or CH.tile_state(b, t) == "0" then
      return nil, "closed"
    end
    local m = paid_set(b)
    local parts_due = due(b, t, m)
    if #parts_due == 0 then
      return {}
    end
    local rw, parts_of, marks = {}, {}, {}
    for _, tier in ipairs(parts_due) do
      local part = {mark = mark(tile, tier), rewards = {}}
      parts_of[#parts_of + 1] = part
      marks[#marks + 1] = part.mark
      for i, r in ipairs(CH.rewards(b, t, tier)) do
        r.mark = reward_mark(part.mark, i)
        part.rewards[#part.rewards + 1] = r.mark
        if not m[r.mark] then
          rw[#rw + 1] = r
        end
      end
    end
    local owned, skipped = {}, 0
    for _, r in ipairs(rw) do
      if r.kind == "item" then
        local room = room_for(r)
        if room == "full" then
          CH.log("chest reward waits: bag full", b.key, tile.id, hex(r.id), "x", r.count)
          return nil, "full"
        end
        owned[r] = room == "owned"
      end
    end
    -- a player who cannot join yet keeps the whole chest pending: unmarked, CH.unpaid delivers it later
    local joining = 0
    for _, r in ipairs(rw) do
      if r.kind == "player" then
        local ok, why = nil, "no recruit service"
        if VRFW.recruit ~= nil then
          ok, why = VRFW.recruit.can_sign(r.id)
        end
        if ok then
          joining = joining + 1
        elseif why ~= "owned" then
          CH.log("chest reward waits: player", b.key, tile.id, hex(r.id), tostring(why))
          return nil, why
        end
      end
    end
    if joining > 0 and (VRFW.recruit.bank_room() or joining) < joining then
      CH.log("chest reward waits: bank room", b.key, tile.id, "players", joining)
      return nil, "bank_full"
    end
    -- the rewards are marked before any is given: a store that refuses the marks gives nothing
    local reserved = {}
    for _, r in ipairs(rw) do
      reserved[#reserved + 1] = r.mark
    end
    if not write_paid(b, with_marks(m, reserved)) then
      CH.log("chest reward waits: the paid record was not stored", b.key, tile.id)
      return nil, "save"
    end
    local given, parts, failed = {}, {}, 0
    local function refused(r, why)
      failed = failed + 1
      CH.log("chest reward not given, stays unpaid", b.key, tile.id, r.kind, hex(r.id), "x", r.count, tostring(why))
    end
    for _, r in ipairs(rw) do  -- players first
      if r.kind == "player" then
        local hdl, why = VRFW.recruit.sign(r.id, 1)
        if hdl ~= nil then
          m[r.mark] = true
          given[#given + 1] = r
          parts[#parts + 1] = "player " .. hex(r.id)
        elseif why == "owned" then
          m[r.mark] = true
          parts[#parts + 1] = "player " .. hex(r.id) .. " already owned"
          skipped = skipped + 1
        else
          refused(r, why)
        end
      end
    end
    for _, r in ipairs(rw) do
      if r.kind == "item" and owned[r] then
        m[r.mark] = true
        parts[#parts + 1] = "item " .. hex(r.id) .. " already owned"
        skipped = skipped + 1
      elseif r.kind == "item" then
        local ok, why = give_item(r)
        if ok then
          m[r.mark] = true
          given[#given + 1] = r
          parts[#parts + 1] = "item " .. hex(r.id) .. " x" .. r.count
        else
          refused(r, why)
        end
      end
    end
    -- a part whose every reward is given gets its own mark in place of its rewards' marks
    for _, part in ipairs(parts_of) do
      local all = true
      for _, k in ipairs(part.rewards) do
        all = all and m[k] == true
      end
      if all then
        for _, k in ipairs(part.rewards) do
          m[k] = nil
        end
        m[part.mark] = true
      end
    end
    if not write_paid(b, m) then
      CH.log("chest paid record not corrected: its refused rewards stay marked paid", b.key, tile.id, "refused", failed)
    end
    pcall(funcLuaCommand, CH.AUTO_SAVE)
    CH.log("chest paid", b.key, table.concat(marks, "/"), table.concat(parts, ", "), "refused", failed)
    if failed > 0 and #given == 0 and skipped == 0 then
      return nil, "refused"
    end
    return given, failed > 0 and "refused" or nil, skipped
  end

  -- the Order of a rank Id (0 = not declared)
  local function order_of(id)
    return VRFW.match_rank ~= nil and VRFW.match_rank.order(id) or (({B = 1, A = 2, S = 3})[id] or 0)
  end

  --- Internal: The rank rewards of match tile t.
  function CH.rank_rewards(b, t)
    local tile = b.tiles[t]
    local out = {}
    if tile == nil or tile.kind ~= "match" then
      return out
    end
    local m = paid_set(b)
    local best = CH.rank(b, t)
    for _, r in ipairs(tile.rank_rewards or {}) do
      local o = order_of(r.rank)
      local mark = tile.id .. "@" .. r.rank
      out[#out + 1] = {rank = r.rank, id = r.id, count = r.count, kind = r.kind, name = r.name, text = r.text or 0,
                       paid = m[mark] == true, had = m[mark .. HAD_SUFFIX] == true, earned = o > 0 and best >= o}
    end
    return out
  end

  -- the rank rewards of tile t earned and not paid yet
  local function rank_due(b, t)
    local out = {}
    for _, r in ipairs(CH.rank_rewards(b, t)) do
      if r.earned and not r.paid then
        out[#out + 1] = r
      end
    end
    return out
  end

  --- Internal: The match tiles of board b with earned rank rewards never given (a full bag at the win).
  function CH.rank_unpaid(b)
    local out = {}
    for t, tile in ipairs(b.tiles) do
      if tile.kind == "match" and #(tile.rank_rewards or {}) > 0 and #rank_due(b, t) > 0 then
        out[#out + 1] = t
      end
    end
    return out
  end

  --- Internal: Give tile t's earned rank rewards once; answers the rewards given, or nil, why ("full", "save",
  --- "refused"). A reward the game refuses stays unpaid (CH.rank_unpaid offers it again); none is given twice.
  function CH.pay_rank(b, t, save)
    local tile = b.tiles[t]
    local due = rank_due(b, t)
    if #due == 0 then
      return {}
    end
    for _, r in ipairs(due) do
      local room = room_for(r)
      if room == "full" then
        CH.log("rank reward waits: bag full", b.key, tile.id, r.rank, hex(r.id), "x", r.count)
        return nil, "full"
      end
      r.already_owned = room == "owned"
    end
    -- the rewards are marked before any is given: a store that refuses the marks gives nothing
    local m = paid_set(b)
    local reserved = {}
    for _, r in ipairs(due) do
      reserved[#reserved + 1] = tile.id .. "@" .. r.rank
    end
    if not write_paid(b, with_marks(m, reserved)) then
      CH.log("rank reward waits: the paid record was not stored", b.key, tile.id)
      return nil, "save"
    end
    local parts, news, given, failed = {}, CH.news_text(b), {}, 0
    for _, r in ipairs(due) do
      local paid_mark = tile.id .. "@" .. r.rank
      if r.already_owned then
        m[paid_mark] = true
        m[paid_mark .. HAD_SUFFIX] = true   -- the card says the player already had it
        parts[#parts + 1] = r.rank .. " item " .. hex(r.id) .. " already owned"
      else
        local ok, why = give_item(r)
        if ok then
          m[paid_mark] = true
          parts[#parts + 1] = r.rank .. " item " .. hex(r.id) .. " x" .. r.count
          news = news .. (news ~= "" and "," or "") .. VRFW.ids.decimal_text(r.id) .. ":" .. VRFW.ids.decimal_text(r.count)
          given[#given + 1] = r
        else
          failed = failed + 1
          CH.log("rank reward not given, stays unpaid", b.key, tile.id, r.rank, hex(r.id), "x", r.count, tostring(why))
        end
      end
    end
    if not write_paid(b, m) then
      CH.log("rank paid record not corrected: its refused rewards stay marked paid", b.key, tile.id, "refused", failed)
    end
    pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, "chain." .. b.key .. ".news", news, 0)
    if save then
      pcall(funcLuaCommand, CH.AUTO_SAVE)
    end
    CH.log("rank reward paid", b.key, tile.id, table.concat(parts, ", "), "refused", failed)
    if failed > 0 and #given == 0 and #parts == 0 then
      return nil, "refused"
    end
    return given
  end

  --- Internal: The stored news text of board b; "" when there is none.
  function CH.news_text(b)
    local s = VRFW.host.command(CH.SAVE_GET, CH.OWNER, "chain." .. b.key .. ".news", "")
    return type(s) == "string" and s or ""
  end

  --- Internal: The news of board b as a list of {id, count}.
  function CH.news(b)
    local out = {}
    for id, n in string.gmatch(CH.news_text(b), "(%d+):(%d+)") do
      out[#out + 1] = {id = tonumber(id), count = tonumber(n)}
    end
    return out
  end

  --- Internal: Clears the news of board b.
  function CH.clear_news(b)
    pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, "chain." .. b.key .. ".news", "", 0)
  end

  --- Internal: Every match tile won.
  function CH.complete(b)
    for t, tile in ipairs(b.tiles) do
      if tile.kind == "match" and CH.rank(b, t) == 0 then
        return false
      end
    end
    return b.matches > 0
  end

  --- Internal: The average rank Id of a complete board (`rounding` as VRFW.match_rank.for_order); nil while it is not complete.
  function CH.average(b, rounding)
    if not CH.complete(b) then
      return nil
    end
    local sum, n = 0, 0
    for t, tile in ipairs(b.tiles) do
      if tile.kind == "match" then
        sum, n = sum + CH.rank(b, t), n + 1
      end
    end
    if n == 0 or VRFW.match_rank == nil then
      return nil
    end
    return VRFW.match_rank.for_order(sum / n, nil, rounding)
  end

  --- Internal: The number of won match tiles of a board.
  function CH.won(b)
    local n = 0
    for t, tile in ipairs(b.tiles) do
      if tile.kind == "match" and CH.rank(b, t) > 0 then
        n = n + 1
      end
    end
    return n
  end

  --- Internal: The boards of the chain hub whose node has save slot `slot`, in the hub's order (nil = not a hub).
  function CH.hub(slot)
    if type(slot) ~= "number" then
      return nil
    end
    --- Internal: cache of the hub node data per slot.
    CH.hubs = CH.hubs or {}
    if CH.hubs[slot] ~= nil then
      return CH.hubs[slot] or nil
    end
    CH.hubs[slot] = false
    local n = VRFW.host.command(CH.NODE.COUNT)
    for i = 0, (type(n) == "number" and n or 0) - 1 do
      local _, s, _, _, _, _, _, _, _, _, hub = VRFW.host.command(CH.NODE.GET, i)
      if s == slot and type(hub) == "string" and hub ~= "" then
        local list = {}
        for _, ci in ipairs(VRFW.ids.list(hub)) do
          local b = CH.board(ci)
          if b ~= nil then
            list[#list + 1] = b
          end
        end
        if #list > 0 then
          CH.hubs[slot] = list
          CH.log("hub", slot, #list)
        end
        break
      end
    end
    return CH.hubs[slot] or nil
  end

  --- Internal: Every chain of a hub complete.
  function CH.hub_complete(boards)
    for _, b in ipairs(boards) do
      if not CH.complete(b) then
        return false
      end
    end
    return #boards > 0
  end

  --- Internal: The average rank Id of a complete hub (`rounding` as VRFW.match_rank.for_order); nil while it is not complete.
  function CH.hub_average(boards, rounding)
    if not CH.hub_complete(boards) or VRFW.match_rank == nil then
      return nil
    end
    local sum = 0
    for _, b in ipairs(boards) do
      local id = CH.average(b, rounding)
      local o = id ~= nil and VRFW.match_rank.order(id) or 0
      sum = sum + (o > 0 and o or 1)
    end
    return VRFW.match_rank.for_order(sum / #boards, nil, rounding)
  end

  --- Internal: Stores the board tile (by its id) and slot of the match about to start, and shows the board on Discord.
  function CH.set_pending(b, t, slot)
    pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, CH.PENDING, b.key .. "|" .. b.tiles[t].id .. "|" .. tostring(slot or -1), 1)
    if b.matches > 0 and b.title ~= "" then
      -- Discord's Chronicle line: the board and the match played of its matches
      VRFW.discord.status("chronicle", "route", b.title, math.min(CH.won(b) + 1, b.matches), b.matches)
    end
  end

  --- Internal: Chain key, tile, opener's slot of the match started from a board (nil = none).
  function CH.pending()
    local s = VRFW.host.command(CH.SAVE_GET, CH.OWNER, CH.PENDING, "")
    if type(s) ~= "string" or s == "" then
      return nil
    end
    local k, id, slot = string.match(s, "^(.*)|([^|]+)|(%-?%d+)$")
    local b = k ~= nil and CH.by_key(k) or nil
    local t = b ~= nil and tile_index(b)[id] or nil
    if t == nil then
      return nil
    end
    return k, t, tonumber(slot)
  end

  --- Internal: Clears the stored pending match; a rival the level floor re-levelled for it gets its own levels back.
  function CH.clear_pending()
    pcall(funcLuaCommand, CH.SAVE_SET, CH.OWNER, CH.PENDING, "", 1)
    CH.restore_rival()
  end

  -- The rival level floor (chain-board.md §2e). The meanings of a policy's `player_level`: each answers the player's
  -- team level now (0 = not readable, so nothing is raised).
  CH.PLAYER_LEVELS = {
    -- the game's own level of the team in use (the team dock's «Nv.», CMND_GET_TEAM_SET_INFO(dock, 0, 1))
    team = function() return VRFW.recruit ~= nil and VRFW.recruit.team_level() or 0 end,
  }

  --- Internal: The rival level policy of mod `mod` ([config.chain_rival_level]): {raise, player}; read once per VM.
  local function level_policy(mod)
    local p = CH.policies[mod]
    if p ~= nil then
      return p
    end
    -- a board's mod without the section keeps its rivals' own levels
    local function get(k, kind)
      return mod ~= "" and VRFW.host.config_optional(mod, CH.LEVEL_CONFIG .. "." .. k, kind) or nil
    end
    local raise, player = get("raise_to_player", "boolean"), get("player_level", "string")
    p = {raise = raise == true, player = player or "team"}
    if p.raise and CH.PLAYER_LEVELS[p.player] == nil then
      CH.log("rival level policy of", mod, "player_level", p.player, "is not a known meaning: no floor")
      p.raise = false
    end
    CH.policies[mod] = p
    return p
  end

  --- Internal: The chain's level: the average Level of its match tiles, rounded half up (0 = none has one).
  function CH.chain_level(b)
    if b.chain_level == nil then
      local sum, n = 0, 0
      for _, tile in ipairs(b.tiles) do
        if tile.kind == "match" and tile.level > 0 then
          sum, n = sum + tile.level, n + 1
        end
      end
      b.chain_level = n > 0 and math.floor(sum / n + 0.5) or 0
    end
    return b.chain_level
  end

  --- Internal: The level tile `t`'s rival plays at, and whether the floor raised it: the tile's own Level (its minimum),
  --- or the player's team level when the chain's mod turns the floor on, that level is above the chain's level and
  --- above the tile's own. Never below the tile's Level.
  function CH.rival_level(b, t)
    local tile = b.tiles[t]
    local own = tile ~= nil and tile.level or 0
    if tile == nil or tile.kind ~= "match" or own <= 0 then
      return own, false
    end
    local p = level_policy(b.mod)
    if not p.raise then
      return own, false
    end
    local player = math.floor(tonumber(CH.PLAYER_LEVELS[p.player]()) or 0)
    if player > CH.chain_level(b) and player > own then
      return player, true
    end
    return own, false
  end

  --- Internal: Right before the match of tile `t` starts on difficulty row `difficulty`: when the floor raises the
  --- tile's rival, that row's rival team plays its next matches at the raised level (CMND_VRFW_TEAM_LEVEL) until
  --- CH.clear_pending / CH.restore_rival. Answers the level the rival plays at.
  function CH.raise_rival(b, t, difficulty)
    CH.restore_rival()
    local level, raised = CH.rival_level(b, t)
    local tile = b.tiles[t]
    if not raised then
      return level
    end
    local has, team = VRFW.host.command(CH.GAME_RIVAL, tile.game, difficulty)
    if has ~= true or type(team) ~= "number" or team == 0 then
      CH.log("rival level floor", b.key, tile.id, "no rival team of game", tile.game, "difficulty", difficulty, ": Lv", tile.level)
      return tile.level
    end
    local ok, why = VRFW.host.command(CH.TEAM_LEVEL, team, tile.game, difficulty, level)
    if ok ~= true then
      CH.log("rival level floor", b.key, tile.id, "team", team, "not re-levelled:", tostring(why), ": Lv", tile.level)
      return tile.level
    end
    VRFW.host.command(CH.SAVE_SET, CH.OWNER, CH.RAISED, tostring(VRFW.ids.unsigned(team)), 1)
    CH.log("rival level floor", b.key, tile.id, "team", team, "Lv", tile.level, "->", level, "(chain level", CH.chain_level(b) .. ")")
    return level
  end

  --- Internal: The rival team CH.raise_rival re-levelled gets its own levels back (nothing when none is).
  function CH.restore_rival()
    local team = tonumber((VRFW.host.command(CH.SAVE_GET, CH.OWNER, CH.RAISED, "")))
    if team == nil or team == 0 then
      return
    end
    VRFW.host.command(CH.TEAM_LEVEL_RESTORE, team)
    VRFW.host.command(CH.SAVE_SET, CH.OWNER, CH.RAISED, "", 1)
    CH.log("rival level floor: team", team, "back to its own levels")
  end

  --- Internal: The board table of chain key `key` (nil = none).
  function CH.by_key(key)
    local n = VRFW.host.command(CH.CMD.COUNT)
    if type(n) ~= "number" then
      return nil
    end
    for i = 0, n - 1 do
      local k = VRFW.host.command(CH.CMD.GET, i)
      if k == key then
        return CH.board(i)
      end
    end
    return nil
  end
end
