-- vrfw: read_order = "SuperVictoryRoad", budget = 5000000, memory_kb = 32768
-- Super Victory Road's commands (Modes/SuperVictoryRoad/features.toml): the levels, the rivals' strength and the boss
-- team's roster. The strength reads the team roster table and the cards' own stats once (VRFW.character.stats, the
-- derived table character_own_stats): a wider budget, and the memory every own-stats reader takes (the default 8 MB runs
-- out while the table is read: every rival's strength came out 0, loader.log 2026-12-01).
-- Super Victory Road, script side (docs/plans/mods/victoryroaddeluxe-super-victory-road.md): the levels, their rivals,
-- the difficulties, the missions and the coming levels every active mod declares (type VictoryRoadDeluxe.SuperVictoryRoad),
-- the screen's layout ([config.super_victory_road.screen]), the rivals' strength, the boss team's roster and the
-- bosses' captains, all derived from the game data (the cards' own stats, VRFW.character.stats; the team rows). The
-- progress is not here: it is the menu side's (Modes/SuperVictoryRoad/Patches/all/100_super_victory_road.lua, per save slot).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.SuperVictoryRoad = VictoryRoadDeluxe.SuperVictoryRoad or {}
local P = VictoryRoadDeluxe.SuperVictoryRoad

local info, warn = VRFW.logger("VictoryRoadDeluxe.SuperVictoryRoad")
local Stats = VRFW.character.stats
local Slots = VRFW.teams.config

local TYPE = "VictoryRoadDeluxe.SuperVictoryRoad"
local ENTRY = {level = "SuperVictoryRoad", rival = "Rival", difficulty = "Difficulty", mission = "Mission",
  upcoming = "Upcoming"}
local CONFIG = {screen = "super_victory_road.screen", token_item = "super_victory_road.token_item",
  shop = "super_victory_road.shop"}

local DECLARED = nil   -- { levels, difficulties, upcoming }, each sorted by `order` then id, read once per session

local function records(schema, file, entry)
  return VRFW.declarations.records(schema, file, entry) or {}
end

local function where_of(file)
  return string.format("mods/%s/%s", tostring(file.mod), tostring(file.file))
end

local function by_order(a, b)
  if a.order ~= b.order then return a.order < b.order end
  return a.id < b.id
end

local function int(v)
  return math.floor(tonumber(v) or 0)
end

-- a level record, or nil (with a warning naming the file) when a required key is missing
local function level_of(file, r)
  if type(r.id) ~= "string" or type(r.chain) ~= "string" or type(r.boss_tile) ~= "string" then
    warn(where_of(file) .. ": a level needs id, chain and boss_tile: left out")
    return nil
  end
  return {id = r.id, order = int(r.order), title = tostring(r.title or ""), name = tostring(r.name or ""),
    subtitle = tostring(r.subtitle or ""), chain = r.chain, boss_tile = r.boss_tile, rivals = {}, missions = {}, where = where_of(file)}
end

local function difficulty_of(file, r)
  if type(r.id) ~= "string" or type(r.friendly) ~= "string" or type(r.title) ~= "string" then
    warn(where_of(file) .. ": a difficulty needs id, friendly and title: left out")
    return nil
  end
  return {id = r.id, order = int(r.order), rank = int(r.rank), title = r.title, friendly = r.friendly,
    hint = tostring(r.hint or ""), letter = tostring(r.letter or "")}
end

local function upcoming_of(file, r)
  if type(r.title) ~= "string" then
    warn(where_of(file) .. ": a coming level needs title: left out")
    return nil
  end
  return {id = r.title, order = int(r.order), title = r.title}
end

-- the rival and mission records of a file added to their levels (one of an unknown level is left out)
local function add_children(file, schema, by_id)
  for _, r in ipairs(records(schema, file, ENTRY.rival)) do
    local level = by_id[tostring(r.level)]
    if level == nil or type(r.id) ~= "string" or type(r.tiles) ~= "table" or #r.tiles == 0 then
      warn(where_of(file) .. ": rival " .. tostring(r.id) .. " (unknown level, or no tiles): left out")
    else
      level.rivals[#level.rivals + 1] = {id = r.id, name = tostring(r.name or ""), tiles = r.tiles}
    end
  end
  for _, r in ipairs(records(schema, file, ENTRY.mission)) do
    local level = by_id[tostring(r.level)]
    if level == nil or type(r.id) ~= "string" or type(r.kind) ~= "string" or type(r.text) ~= "string" then
      warn(where_of(file) .. ": mission " .. tostring(r.id) .. " (unknown level, or no kind / text): left out")
    else
      level.missions[#level.missions + 1] = {id = r.id, order = int(r.order), kind = r.kind, text = r.text,
        tokens = int(r.tokens), difficulty = tostring(r.difficulty or ""), value = int(r.value)}
    end
  end
end

-- every active mod's levels, difficulties and coming levels (read once)
local function load_declared()
  if DECLARED ~= nil then return DECLARED end
  DECLARED = {levels = {}, difficulties = {}, upcoming = {}}
  local schema, why = VRFW.declarations.schema(TYPE)
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not schema or not ok or type(files) ~= "table" then
    warn("the levels could not be read (" .. tostring(schema and files or why) .. "): none")
    return DECLARED
  end
  local by_id = {}
  for _, file in ipairs(files) do
    for _, r in ipairs(records(schema, file, ENTRY.level)) do
      local level = level_of(file, r)
      if level ~= nil and by_id[level.id] == nil then
        by_id[level.id] = level
        DECLARED.levels[#DECLARED.levels + 1] = level
      elseif level ~= nil then
        warn(level.where .. ": level " .. level.id .. " is declared twice: the first one is kept")
      end
    end
    for _, r in ipairs(records(schema, file, ENTRY.difficulty)) do
      DECLARED.difficulties[#DECLARED.difficulties + 1] = difficulty_of(file, r)
    end
    for _, r in ipairs(records(schema, file, ENTRY.upcoming)) do
      DECLARED.upcoming[#DECLARED.upcoming + 1] = upcoming_of(file, r)
    end
  end
  for _, file in ipairs(files) do add_children(file, schema, by_id) end
  for _, list in pairs(DECLARED) do table.sort(list, by_order) end
  for _, level in ipairs(DECLARED.levels) do table.sort(level.missions, by_order) end
  info(string.format("%d level(s), %d difficulty(ies), %d coming", #DECLARED.levels, #DECLARED.difficulties,
    #DECLARED.upcoming))
  return DECLARED
end

-- The id of an item reference of a shop: a mod item `<mod>.<name>` is the number its declaration got; an item
-- key (a game item, or a mod item with key_id) is its crc32. nil when a `<mod>.<name>` has no number.
local function item_id(ref)
  if type(ref) ~= "string" or ref == "" then return nil end
  if ref:find(".", 1, true) then return (VRFW.ids.resolve("item", ref)) end
  return VRFW.ids.unsigned(VRFW.crc32(ref))
end

-- What shop `key` (`<mod>.<shop id>`, a VRFW.Shop of any active mod) sells, in its file's order: { { item, price } }
-- (an item with no id is left out with a warning; each costs one currency). Read once.
local SHOP_ENTRIES = nil
local function shop_entries(key)
  if SHOP_ENTRIES ~= nil then return SHOP_ENTRIES end
  SHOP_ENTRIES = {}
  local ok, files = pcall(VRFW.files.declarations, "VRFW.Shop")
  if not ok or type(files) ~= "table" then
    warn("the shop files could not be read (" .. tostring(files) .. "): the result page lists no shop entry")
    return SHOP_ENTRIES
  end
  for _, file in ipairs(files) do
    for _, shop in ipairs(type(file.data) == "table" and type(file.data.add) == "table" and file.data.add or {}) do
      if type(shop) == "table" and tostring(file.mod) .. "." .. tostring(shop.id) == key then
        for _, group in ipairs(type(shop.sell) == "table" and shop.sell or {}) do
          local _, amount = next(type(group.price) == "table" and group.price or {})
          for _, name in ipairs(type(group.items) == "table" and group.items or {}) do
            local item = item_id(name)
            if item ~= nil then
              SHOP_ENTRIES[#SHOP_ENTRIES + 1] = {item = item, price = int(amount)}
            else
              warn(where_of(file) .. ": shop " .. key .. ": " .. tostring(name) .. " has no item id: not listed")
            end
          end
        end
      end
    end
  end
  return SHOP_ENTRIES
end

-- The team id of a squad reference of a squad rule (as the rule's build reads it): a number, a mod team `<mod>.<name>`
-- (the number its declaration got) or a game team key (its crc32). nil when a `<mod>.<name>` has no number.
local function team_id(ref)
  if type(ref) == "number" then return VRFW.ids.unsigned(ref) end
  if type(ref) ~= "string" or ref == "" then return nil end
  if tonumber(ref) ~= nil then return VRFW.ids.unsigned(tonumber(ref)) end
  if ref:find(".", 1, true) then return (VRFW.ids.resolve("team", ref)) end
  return VRFW.ids.unsigned(VRFW.crc32(ref))
end

-- every `Squads` reference an `Every` condition of require list `list` names, nested AnyOf / AllOf groups too
local function squads_of(list, out)
  for _, r in ipairs(type(list) == "table" and list or {}) do
    local squads = type(r.Every) == "table" and r.Every.Squads or nil
    for _, s in ipairs(type(squads) == "table" and squads or {squads}) do
      out[#out + 1] = s
    end
    squads_of(r.AnyOf, out)
    squads_of(r.AllOf, out)
  end
  return out
end

-- The crests (emblem keys, once each, in the rule's order) of the teams whose players the squad rule of chain `chain`
-- (`<mod>.<name>`) lets the player field: its challenge's `Every = { Squads }` teams. Read from the team files that
-- declare the chain and its challenge ([[VRFW.Chain]] Challenge, [[VRFW.MatchChallenge]] Require).
local function allowed_crests(chain)
  local ok, files = pcall(VRFW.files.declarations, "VRFW.Team")
  if not ok or type(files) ~= "table" then
    warn("the team files could not be read (" .. tostring(files) .. "): no crest of who may play")
    return {}
  end
  local function declared(file, kind)
    local vrfw = type(file.data) == "table" and file.data.VRFW or nil
    return type(vrfw) == "table" and type(vrfw[kind]) == "table" and vrfw[kind] or {}
  end
  local challenge = nil
  for _, file in ipairs(files) do
    for _, c in ipairs(declared(file, "Chain")) do
      if tostring(file.mod) .. "." .. tostring(c.Name) == chain then challenge = c.Challenge end
    end
  end
  local refs = {}
  for _, file in ipairs(challenge ~= nil and files or {}) do
    for _, c in ipairs(declared(file, "MatchChallenge")) do
      if c.Name == challenge then squads_of(c.Require, refs) end
    end
  end
  local out, seen = {}, {}
  for _, ref in ipairs(refs) do
    local id = team_id(ref)
    local key = id ~= nil and VRFW.catalogue.emblem_key(VRFW.catalogue.match_team_crest(id)) or nil
    if key ~= nil and key ~= "" and not seen[key] then
      seen[key] = true
      out[#out + 1] = key
    elseif key == nil then
      warn("chain " .. chain .. ": squad team " .. tostring(ref) .. " has no crest: not shown")
    end
  end
  return out
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_SCREEN: the levels (rivals, missions, `allowed`: the crests of the teams whose
--- players the level's squad rule lets the player field), the difficulties, the coming levels, the screen's layout,
--- the token item's key, the Challenge Shop's key and its entries ({ item, price }).
function P.Screen()
  local d = load_declared()
  for _, level in ipairs(d.levels) do
    level.allowed = level.allowed or allowed_crests(level.chain)
  end
  local shop = VRFW.config(CONFIG.shop, "")
  return {levels = d.levels, difficulties = d.difficulties, upcoming = d.upcoming,
    layout = VRFW.config(CONFIG.screen, {}), token_item = VRFW.config(CONFIG.token_item, ""), shop = shop,
    shop_entries = shop_entries(shop)}
end

-- a card's own stat total at the reference level (speed left out, as the training budget counts it); nil without
-- own stats
local function card_total(card)
  local own = Stats.card(card)
  if own == nil then return nil end
  local total = 0
  for i, v in pairs(own.values) do
    if i ~= Stats.INDEX.speed then total = total + v end
  end
  return total, own.position
end

-- the player rows of team `team`: { card, slot } without staff and empty rows, in slot order
local function players(team)
  local out = {}
  for _, m in ipairs(VRFW.catalogue.members(VRFW.ids.unsigned(team)) or {}) do
    if m.card ~= 0 and not Slots.is_staff(m.slot) then out[#out + 1] = m end
  end
  table.sort(out, function(a, b) return a.slot < b.slot end)
  return out
end

-- the mean own stat total of `cards` that have own stats; nil when none has
local function mean_total(cards)
  local sum, n = 0, 0
  for _, card in ipairs(cards) do
    local total = card_total(card)
    if total ~= nil then sum, n = sum + total, n + 1 end
  end
  return n > 0 and sum / n or nil
end

-- a team's strength: the mean own stat total of its starters (slots under STARTER_COUNT) that have own stats; 0 none
local function strength(team)
  local cards = {}
  for _, m in ipairs(players(team)) do
    if m.slot < Slots.STARTER_COUNT then cards[#cards + 1] = m.card end
  end
  local s = mean_total(cards)
  if s == nil then
    warn(string.format("team 0x%08X: no starter with own stats: strength 0", VRFW.ids.unsigned(team)))
    return 0
  end
  return s
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_STRENGTH(team...): { strength of each team, in the order given }.
function P.Strength(...)
  local out = {}
  for i, team in ipairs({...}) do out[i] = strength(team) end
  return out
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_CARD_STRENGTH(card...): the strength of the given cards as a team's is measured
--- (the mean own stat total of those with own stats; 0 none): the player's own team on «Preparar equipo».
function P.CardStrength(...)
  return mean_total({...}) or 0
end

-- the element of a card (VRFW.character.card), 0 when unknown
local function element_of(card)
  local ok, c = pcall(VRFW.character.card, card)
  return ok and type(c) == "table" and int(c.element) or 0
end

-- a team's rival card: its starters' most common element (the lowest element on a tie; 0 none), its formation (the
-- team table's, 0 none) and its `count` best starters (highest own stat total first)
local function dossier(team, count)
  local counts, best = {}, {}
  for _, m in ipairs(players(team)) do
    if m.slot < Slots.STARTER_COUNT then
      local e = element_of(m.card)
      if e > 0 then counts[e] = (counts[e] or 0) + 1 end
      local total = card_total(m.card)
      if total ~= nil then best[#best + 1] = {card = m.card, total = total} end
    end
  end
  local element, most = 0, 0
  for e, n in pairs(counts) do
    if n > most or (n == most and e < element) then element, most = e, n end
  end
  table.sort(best, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.card < b.card
  end)
  local keys = {}
  for i = 1, math.min(count, #best) do keys[i] = best[i].card end
  return {element = element, formation = VRFW.catalogue.match_team_formation(team), keys = keys}
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_DOSSIER(count, team...): { { element, formation, keys = { card... } } of each
--- team, in the order given }: the route panel's rival chips (its starters' most common element, its formation, its
--- `count` best starters).
function P.Dossier(count, ...)
  local out = {}
  for i, team in ipairs({...}) do out[i] = dossier(team, math.max(0, int(count))) end
  return out
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_CAPTAINS(team...): { the captain card of each team, in the order given }: the
--- player row its game data marks as captain (0, with a warning, when no row is marked).
function P.Captains(...)
  local out = {}
  for i, team in ipairs({...}) do
    out[i] = 0
    for _, m in ipairs(VRFW.catalogue.members(VRFW.ids.unsigned(team)) or {}) do
      if m.captain and m.card ~= 0 then
        out[i] = m.card
        break
      end
    end
    if out[i] == 0 then
      warn(string.format("team 0x%08X: no member row is its captain: no captain shown", VRFW.ids.unsigned(team)))
    end
  end
  return out
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_BOSS(boss team, source team...): { the boss team's roster as slot, card pairs }: each
--- player row of the boss team takes the best card (highest own stat total) of the source teams' player rows whose
--- main position is the position of the row's own card, each card once; a row with no such card left keeps its card.
function P.Boss(boss, ...)
  local pool, seen = {}, {}
  for _, team in ipairs({...}) do
    for _, m in ipairs(players(team)) do
      local total, position = card_total(m.card)
      if total ~= nil and not seen[m.card] then
        seen[m.card] = true
        pool[#pool + 1] = {card = m.card, total = total, position = position}
      end
    end
  end
  table.sort(pool, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.card < b.card
  end)
  local used, out = {}, {}
  for _, row in ipairs(players(boss)) do
    local _, wanted = card_total(row.card)
    for k, c in ipairs(pool) do
      if not used[k] and (wanted == nil or c.position == wanted) then
        used[k] = true
        out[#out + 1] = row.slot
        out[#out + 1] = c.card
        break
      end
    end
  end
  info(string.format("boss team 0x%08X: %d row(s) from a pool of %d card(s)", VRFW.ids.unsigned(boss), #out / 2,
    #pool))
  return out
end

-- the own stats of every card, read here at load (VRFW.character.stats: one kept table per start for every mod) so that
-- the strength and boss commands do not read them inside a frame (a first Strength call took 209 ms, loader.log 2026-12-02)
if Stats.ready() then Stats.cards() end
