-- vrfw: order = 835
-- vrfw: memory_kb = 8192
-- Where an item comes from (docs/framework/how-to-get.md): the matches, shops, achievements and online tournaments that
-- give it, and what other mods add, for the window «How to get it» (Features/HowToGet/Menus/how_to_get). Everything is read from the served
-- tables, so what a mod adds or changes counts by itself.

--- Internal: The origins of the items, answered by CMND_VRFW_HOW_TO_GET and CMND_VRFW_HOW_TO_GET_SHOWN.
HowToGet = HowToGet or {}

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned

local info, warn = VRFW.logger("how_to_get")

-- The kinds of a row.
local CHRONICLE, CHAIN, SHOP, ACHIEVEMENT, TOURNAMENT, MOD = "chronicle", "chain", "shop", "achievement", "tournament", "mod"
-- The event of a Chronicle board piece that is a match or a gate match.
local MATCH_EVENTS = { [0] = true, [5] = true }
-- The table [defaults.<name>] with the function of a mod that adds its own origins.
local PROVIDERS = "item_origins"

-- A (start, count) cell of a table; nil when it is none.
local function slice(v)
  if type(v) ~= "table" then return nil end
  local start, count = tonumber(v.start or v[1]), tonumber(v.count or v[2])
  if start == nil or count == nil then return nil end
  return start, count
end

-- The map each kind of Chronicle board is drawn on: { [routeMapType] = { name, tile, columns, rows, a, b, cx, cy } }, from
-- [defaults.team.route_map] and [defaults.team.route_map_boards.<type>].
local function board_maps()
  local found = D.defaults("team", "VRFW")[1]
  local team = found ~= nil and found.data or {}
  local base, maps = team.route_map, {}
  if type(base) ~= "table" then return maps end
  local function map(own)
    local function value(key) return own[key] or base[key] end
    local columns = value("tiles")
    return { name = own.tile_name or base.tile_name or "route_map", tile = value("tile"), columns = columns, rows = own.rows or columns,
      a = value("map_a"), b = value("map_b"), cx = value("map_cx"), cy = value("map_cy") }
  end
  maps[0] = map(base)
  for kind, own in pairs(team.route_map_boards or {}) do maps[tonumber(kind) or -1] = map(own) end
  return maps
end

-- The matches of the Chronicle board: { routes = { { piece, … } }, pieces = { [piece] = { route, at, event, place } },
-- games = { [game] = piece } }; `at` = its number among the matches of its route, `place` = where it is on its map.
local function read_board()
  local routes, pieces = VRFW.table.rows("vsroute/vs_route"), VRFW.table.rows("vsroute/vs_route_piece")
  local events, maps = VRFW.table.rows("vsroute/vs_route_piece_event"), board_maps()
  local board = { routes = {}, pieces = {}, games = {} }
  for _, route in ipairs(routes) do
    local start, count = slice(route.pieceInfo)
    local map, list = maps[tonumber(route.routeMapType) or -1], {}
    for i = 1, count or 0 do
      local p = pieces[start + i]
      if type(p) == "table" and MATCH_EVENTS[tonumber(p.eventType) or -1] and u32(p.pieceId) ~= 0 then
        list[#list + 1] = { p = p, order = tonumber(p.routeProgressIndex) or 0, i = i }
      end
    end
    table.sort(list, function(x, y) return x.order < y.order or (x.order == y.order and x.i < y.i) end)
    local ids = {}
    board.routes[#board.routes + 1] = ids
    for at, entry in ipairs(list) do
      local p = entry.p
      local id, pos = u32(p.pieceId), p.piecePos
      ids[at] = id
      if board.pieces[id] == nil then
        local x = type(pos) == "table" and tonumber(pos.x or pos[1]) or nil
        local y = type(pos) == "table" and tonumber(pos.y or pos[2]) or nil
        local place = map ~= nil and x ~= nil and y ~= nil and { name = map.name, tile = map.tile, columns = map.columns,
          rows = map.rows, x = map.cx + map.a * x, y = map.cy - map.b * y } or nil
        board.pieces[id] = { route = #board.routes, at = at, event = tonumber(p.eventType), place = place }
      end
      local first, games = slice(p.eventInfoRef)
      for k = 1, games or 0 do
        local e = events[first + k]
        local game = type(e) == "table" and u32(e.paramCrc1 or 0) or 0
        if game ~= 0 and board.games[game] == nil then board.games[game] = id end
      end
    end
  end
  return board
end

-- The shop rows by item: { shops = { [shop] = { text, banner } }, items = { [item] = { { shop, costs = { { item, count } }, condition } } } }.
local SHOP_LISTS = { "SHOP_INFO", "SHOP_INFO_ITEM", "SHOP_TOKEN_GROUP", "SHOP_TOKEN_GROUP_TOKEN" }
-- The columns read of them (1-based): of a shop its name, token group and banner; of a row its item, its first price
-- (one per token of the group) and its condition.
local SHOP_NAME, SHOP_TOKENS, SHOP_BANNER = 2, 18, 19
local ROW_ITEM, ROW_PRICE, ROW_PRICES, ROW_CONDITION = 3, 8, 9, 23
local function read_shops()
  local out, tokens, shop, group = { shops = {}, items = {} }, {}, nil, nil
  local rows = {}
  for _, e in ipairs(VRFW.table.entries(VRFW.table.source("shop/shop"), SHOP_LISTS, true)) do
    if e.name == "SHOP_INFO" then
      shop = u32(e[1] or 0)
      out.shops[shop] = { text = u32(e[SHOP_NAME] or 0), tokens = u32(e[SHOP_TOKENS] or 0),
        banner = type(e[SHOP_BANNER]) == "string" and e[SHOP_BANNER] or "" }
    elseif e.name == "SHOP_INFO_ITEM" and shop ~= nil then
      rows[#rows + 1] = { shop = shop, e = e }
    elseif e.name == "SHOP_TOKEN_GROUP" then
      group = {}
      tokens[u32(e[1] or 0)] = group
    elseif e.name == "SHOP_TOKEN_GROUP_TOKEN" and group ~= nil then
      group[#group + 1] = u32(e[1] or 0)
    end
  end
  for _, row in ipairs(rows) do
    local item, costs = u32(row.e[ROW_ITEM] or 0), {}
    local coins = tokens[out.shops[row.shop].tokens] or {}
    for k = 1, ROW_PRICES do
      local amount = tonumber(row.e[ROW_PRICE + k - 1]) or 0
      if amount > 0 and coins[k] ~= nil then costs[#costs + 1] = { coins[k], amount } end
    end
    local condition = row.e[ROW_CONDITION]
    local list = out.items[item] or {}
    out.items[item] = list
    list[#list + 1] = { shop = row.shop, costs = costs, condition = type(condition) == "string" and condition or "" }
  end
  return out
end

-- What the indexes below hold once they are built.
local BOARD, SHOPS, TOURNAMENTS = { routes = {}, pieces = {}, games = {} }, { shops = {}, items = {} }, {}

-- The difficulties whose Chronicle matches drop the spirits of the rival's players: the game's own drop tables give none at
-- the others (docs/framework/drops.md §1b).
local SPIRIT_DIFFICULTIES = { 2, 4, 10, 11 }
-- The Chronicle matches of the board whose rival fields each character: { [chara_base] = { { game, difficulty }, … } }, one
-- per match, at the first difficulty that drops his spirit.
local function read_rivals()
  local out = {}
  for game in pairs(BOARD.games) do
    local seen = {}
    for _, difficulty in ipairs(SPIRIT_DIFFICULTIES) do
      local team, from = VRFW.table_files.team(game, difficulty)
      for _, member in ipairs(from == "row" and VRFW.catalogue.members(team) or {}) do
        local base = VRFW.character.base_of(member.card)
        base = base ~= nil and u32(base) or 0
        if base ~= 0 and not seen[base] then
          seen[base] = true
          out[base] = out[base] or {}
          table.insert(out[base], { game, difficulty })
        end
      end
    end
  end
  return out
end

-- The first phase of an online tournament, and the share its prize for passing it says; its other prizes with a share are by a
-- mark the tables do not explain, so they are left out.
local QUALIFIERS, PASSED = 3, 100
-- The prizes of the online tournaments by item: { [item] = { { text = the tournament's name, phase, from, to, percent } } }: the
-- places `from` to `to` (0 = to the last) of its phase, or the best `percent` of it. The prizes of one phase that follow each other are one row.
local function read_tournaments()
  local function rows(name) return VRFW.table.rows("soccer/soccer_tournament_" .. name) end
  local tournaments, data, groups = rows("tournament_info"), rows("tournament_data"), {}
  local members, items, prizes = rows("reward_group_item_data"), rows("reward_item_data"), {}
  for _, group in ipairs(rows("tournament_reward_group")) do groups[u32(group.rewardGroupId)] = group end
  for _, prize in ipairs(rows("tournament_reward")) do prizes[u32(prize.rewardId)] = prize end
  local out = {}
  local function add(item, text, prize)
    local list, percent = out[item] or {}, tonumber(prize.maxRankPercentage) or 0
    if prize.rewardPhase == QUALIFIERS and percent ~= 0 and percent ~= PASSED then return end
    out[item] = list
    for _, known in ipairs(list) do
      if known.text == text and known.phase == prize.rewardPhase then
        if known.percent > 0 and percent > 0 then
          known.percent = math.max(known.percent, percent)
          return
        elseif percent == 0 and known.to + 1 == prize.minRank then
          known.to = prize.maxRank
          return
        end
      end
    end
    list[#list + 1] = { text = text, phase = prize.rewardPhase, from = prize.minRank, to = prize.maxRank, percent = percent }
  end
  for _, tournament in ipairs(tournaments) do
    -- its rows are one per region, with the same name and prizes
    local first = slice(tournament.data)
    local region = first ~= nil and data[first + 1] or nil
    local start, count = slice(region ~= nil and (groups[u32(region.rewardGroupId)] or {}).rewardGroupItems or nil)
    for i = 1, count or 0 do
      local prize = prizes[u32(members[start + i].rewardIdCrc)]
      local from, amount = slice(prize ~= nil and prize.rewardItems or nil)
      for k = 1, amount or 0 do
        add(u32(items[from + k].itemIdCrc), u32(region.tournamentNameTextId), prize)
      end
    end
  end
  return out
end

-- The indexes are made at the script's load, off the game thread, and kept between starts.
local function index(name, build, empty)
  local ok, built = pcall(VRFW.derived, "how_to_get_" .. name, nil, build)
  if ok and type(built) == "table" then return built end
  warn(name .. ": not readable (" .. tostring(built) .. "): no origin comes from there")
  return empty
end
BOARD, SHOPS = index("board", read_board, BOARD), index("shops", read_shops, SHOPS)
local RIVALS = index("rivals", read_rivals, {})
TOURNAMENTS = index("tournaments", read_tournaments, TOURNAMENTS)
VRFW.name_plates.load()

-- ---- the Chronicle and the Taisen Routes ----

-- The matches of the route round board piece `id`, at most [config.how_to_get] `steps_most`: { list = { { n, state, goal } },
-- before, after }; state = "won", "open" or "closed".
local function steps_of(id)
  local piece = BOARD.pieces[id]
  local ids = BOARD.routes[piece.route]
  local most = math.max(1, math.floor(tonumber(VRFW.config("how_to_get.steps_most", 7)) or 7))
  local first = math.max(1, math.min(piece.at - math.floor(most / 2), #ids - most + 1))
  local last = math.min(#ids, first + most - 1)
  local list = {}
  for n = first, last do
    local state = VRFW.call_script("Chronicle.PieceState", ids[n], BOARD.pieces[ids[n]].event)
    list[#list + 1] = { n = n, state = state, goal = n == piece.at }
  end
  return { list = list, before = first > 1, after = last < #ids }
end

-- What a row of Chronicle match `game` shows besides its state: names, crest, level, its number in the route, its place on
-- the map and the matches round it.
local function match_row(game, difficulty, code)
  local names = VRFW.call_script("ShopRows.Match", game, difficulty, code)
  local row = { kind = CHRONICLE, name = names.team ~= "" and names.team or names.title, title = names.title, saga = names.saga,
    crest = names.crest, level = VRFW.table_files.level(game, difficulty), locked = true }
  local id = BOARD.games[game]
  if id ~= nil then
    local piece = BOARD.pieces[id]
    row.at, row.total, row.place, row.steps = piece.at, #BOARD.routes[piece.route], piece.place, steps_of(id)
  end
  return row
end

-- The Chronicle matches of `games` ({ { game, difficulty }, … } of VRFW.earned.sources) the board offers, one row each.
local function chronicle_rows(games, code)
  local rows, by_game = {}, {}
  for _, source in ipairs(games) do
    local game, difficulty = u32(source[1]), source[2]
    local open = VRFW.call_script("Chronicle.GameOpen", game, difficulty)
    if open ~= nil then
      local row = by_game[game]
      if row == nil then
        row = match_row(game, difficulty, code)
        by_game[game], rows[#rows + 1] = row, row
      end
      if open and row.locked then
        row.locked, row.level = false, VRFW.table_files.level(game, difficulty)
      end
    end
  end
  return rows
end

-- The one row of a shop row that waits for rank `rank` in match `game`.
local function ranked_rows(game, rank, code)
  local battles = VRFW.call_script("Chronicle.RankedBattles", game)
  if #battles == 0 then return {} end
  local row = match_row(game, battles[1].difficulty, code)
  row.rank = rank
  for _, battle in ipairs(battles) do row.locked = row.locked and not battle.open end
  return { row }
end

-- The chain board tiles of `tiles` (won matches) and `rewards` (chests and rank rewards) of VRFW.earned.sources, one row
-- each; the window reads the rest from the board itself (VRFW.chain). `how` = what gives the item (empty: a win).
local function chain_rows(tiles, rewards)
  local rows, seen, chains = {}, {}, {}
  local function add(key, tile, how)
    local id = key .. "/" .. tile
    if seen[id] then return end
    seen[id] = true
    local chain = chains[key]
    if chain == nil then
      local door = VRFW.call_script("Chronicle.ChainPiece", key)
      local piece = door ~= nil and BOARD.pieces[door] or nil
      chain = { open = VRFW.call_script("Chronicle.ChainOpen", key), place = piece ~= nil and piece.place or nil }
      chains[key] = chain
      if chain.open == nil then info("no board node opens the chain " .. key .. ": shown as open") end
    end
    rows[#rows + 1] = { kind = CHAIN, chain = key, tile = tile, how = how, locked = chain.open == false, place = chain.place }
  end
  for _, t in ipairs(tiles) do add(t[1], t[2], "") end
  for _, r in ipairs(rewards) do add(r[1], r[2], r[3]) end
  return rows
end

local function match_rows(item, code, shop)
  if shop ~= 0 then
    local game, rank = VRFW.call_script("ShopRows.MissingRank", shop, item)
    if game ~= nil then return ranked_rows(game, rank, code) end
  end
  local games, tiles, rewards = VRFW.earned.sources(item)
  local rows = chronicle_rows(games, code)
  for _, row in ipairs(chain_rows(tiles, rewards)) do rows[#rows + 1] = row end
  return rows
end

-- The Chronicle matches whose rival fields the player of card `card`: a win may give his spirit.
local function rival_rows(card, code)
  local base = VRFW.character.base_of(card)
  local games = base ~= nil and RIVALS[u32(base)] or {}
  local rows = chronicle_rows(games, code)
  table.sort(rows, function(a, b)
    if a.level ~= b.level then return (a.level or 0) < (b.level or 0) end
    return tostring(a.name) < tostring(b.name)
  end)
  return rows
end

-- ---- the shops ----

-- The shops that sell `item`, one row each; the shop the window opens from, one with no name (the game's internal ones), one
-- a mod sends to another shop and a row the framework hides are left out. `needs` = { kind, a, b }: what the row asks for (VRFW.shop_lock_text.phrase).
local function shop_rows(item, code, from)
  local rows, seen = {}, { [from] = true }
  for _, sold in ipairs(SHOPS.items[item] or {}) do
    if not seen[sold.shop] then
      local shop = SHOPS.shops[sold.shop]
      local name = VRFW.call_script("ShopRows.Text", "shop_text", shop.text, code)
      local state = name ~= "" and not VRFW.call_script("ShopRedirects.Away", sold.shop) and VRFW.call_script("ShopRows.RowState", sold.shop, item, sold.condition) or nil
      if state ~= nil then
        seen[sold.shop] = true
        local costs = {}
        for i, cost in ipairs(sold.costs) do costs[i] = { item = cost[1], count = VRFW.price(cost[2]) } end
        rows[#rows + 1] = { kind = SHOP, shop = sold.shop, name = name, banner = shop.banner, costs = costs, needs = state.needs, locked = state.locked }
      end
    end
  end
  return rows
end

-- ---- the achievements, the online tournaments and the other mods ----

local function achievement_rows(item)
  local rows = VRFW.call_script("VRFW.achievements.giving", item)
  for _, row in ipairs(rows) do row.kind, row.locked = ACHIEVEMENT, false end
  return rows
end

-- The online tournaments with `item` among their prizes, one row each. The tables do not say whether one is being held, so
-- none counts as open.
local function tournament_rows(item, code)
  local rows = {}
  for _, prize in ipairs(TOURNAMENTS[item] or {}) do
    rows[#rows + 1] = { kind = TOURNAMENT, name = VRFW.call_script("ShopRows.Text", "menu_text", prize.text, code), phase = prize.phase,
      from = prize.from, to = prize.to, percent = prize.percent, locked = true }
  end
  return rows
end

-- The rows the other mods add ([defaults.item_origins] `function`, one of their [exports]).
local function mod_rows(item, code, _, key)
  local rows = {}
  for _, provider in ipairs(D.defaults(PROVIDERS)) do
    local ok, own = pcall(VRFW.call_export, provider.mod, tostring(provider.data["function"]), item, code, key)
    if not ok then
      warn(string.format("%s: its item origins failed: %s", provider.mod, tostring(own)))
    end
    for _, row in ipairs(ok and type(own) == "table" and own or {}) do
      if type(row) == "table" and type(row.name) == "string" then
        row.kind, row.locked = MOD, row.locked == true
        rows[#rows + 1] = row
      else
        warn(provider.mod .. ": an item origin with no `name` is left out")
      end
    end
  end
  return rows
end

-- ---- the answer ----

-- The flag of VRFW.kits.of for the keeper shirt.
local KEEPER_SHIRT = 2

-- The name of the player of card `card`, and what his face wears: the kit of his own team.
local function player_look(card)
  local uniform, flags = VRFW.kits.of(card)
  return VRFW.names.shown_card_name(card), { card = card, uniform = uniform, keeper = bit32.band(flags, KEEPER_SHIRT) ~= 0 }
end

local SOURCES = { { "matches", match_rows }, { "shops", shop_rows }, { "achievements", achievement_rows },
  { "tournaments", tournament_rows }, { "mods", mod_rows } }
-- a player's, where a match gives the spirits of its rivals
local PLAYER_SOURCES = { { "rivals", rival_rows }, table.unpack(SOURCES) }

-- The pictures of an item the game's item icon command does not draw, back to front: a synergy's (its category's plate and its
-- own symbol, a sprite whose id is the item's), a nameplate's or a medal's. Nil for any other item.
local function layers_of(item)
  local category = VRFW.synergy_categories.of(item)
  if category == nil then return VRFW.name_plates.layers(item) end
  return { { atlas = category.sheet_path, sprite = category.plate }, { atlas = category.sheet_path, sprite = item } }
end

local shown = nil   -- the last answer, read by the window

--- CMND_VRFW_HOW_TO_GET(item, language code, shop, key, name, atlas, sprite, hexagon, player, spirits) -> how many ways are known to get `item`, the
--- ones open now first. `shop` = the shop that asks (0 = none); `key`, `name`, `atlas` and `sprite` ("" = none) name and
--- draw a thing that is no item of the bag, `hexagon` = its picture is cut to a hexagon. `player` = `item` is a player's
--- card (the key is then `player:<card>`), `spirits` = a match may give his spirit in this save. A source that fails is
--- logged and the others still answer.
function HowToGet.Find(item, code, shop, key, name, atlas, sprite, hexagon, player, spirits)
  item, shop, key = u32(item or 0), u32(shop or 0), tostring(key or "")
  local found, sources, face = {}, SOURCES, nil
  if player == true then
    key = "player:" .. string.format("%d", item)
    local ok, own_name, own_face = pcall(player_look, item)
    if ok then
      name, face = own_name, own_face
    else
      warn(string.format("player 0x%08X: no name and face: %s", item, tostring(own_name)))
    end
    if spirits == true then sources = PLAYER_SOURCES end
  end
  for _, source in ipairs(sources) do
    local ok, rows = pcall(source[2], item, code, shop, key)
    if ok then
      for _, row in ipairs(rows) do found[#found + 1] = row end
    else
      warn(string.format("item 0x%08X: the %s could not be asked: %s", item, source[1], tostring(rows)))
    end
  end
  local rows = {}
  for _, locked in ipairs({ false, true }) do
    for _, row in ipairs(found) do
      if (row.locked == true) == locked then rows[#rows + 1] = row end
    end
  end
  info(string.format("item 0x%08X %s: %d way(s) known", item, key, #rows))
  shown = { item = item, name = tostring(name or ""), atlas = tostring(atlas or ""), sprite = tostring(sprite or ""),
    hexagon = hexagon == true, player = face, layers = player ~= true and layers_of(item) or nil, rows = rows }
  return #rows
end

--- CMND_VRFW_HOW_TO_GET_SHOWN() -> { item, name, atlas, sprite, hexagon, player, layers, rows }: the last answer of CMND_VRFW_HOW_TO_GET, or 0. `player` = { card, uniform, keeper }, the face of a player and the kit he wears; `layers` = the pictures of a synergy, a nameplate or a medal, back to front. Every row has
--- `kind` and `locked`; the rest is what its kind shows (docs/framework/how-to-get.md).
function HowToGet.Shown()
  return shown or 0
end
