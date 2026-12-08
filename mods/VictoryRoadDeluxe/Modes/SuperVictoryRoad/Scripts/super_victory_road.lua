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
  return VRFW.declarations.records(schema, file.data, entry) or {}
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
    chain = r.chain, boss_tile = r.boss_tile, rivals = {}, missions = {}, where = where_of(file)}
end

local function difficulty_of(file, r)
  if type(r.id) ~= "string" or type(r.friendly) ~= "string" or type(r.title) ~= "string" then
    warn(where_of(file) .. ": a difficulty needs id, friendly and title: left out")
    return nil
  end
  return {id = r.id, order = int(r.order), rank = int(r.rank), title = r.title, friendly = r.friendly,
    hint = tostring(r.hint or "")}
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

--- Advanced: CMND_VICTORYROADDELUXE_SVR_SCREEN: the levels (rivals, missions), the difficulties, the coming levels, the
--- screen's layout, the token item's key and the Challenge Shop's key.
function P.Screen()
  local d = load_declared()
  return {levels = d.levels, difficulties = d.difficulties, upcoming = d.upcoming,
    layout = VRFW.config(CONFIG.screen, {}), token_item = VRFW.config(CONFIG.token_item, ""),
    shop = VRFW.config(CONFIG.shop, "")}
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

-- a team's strength: the mean own stat total of its starters (slots under STARTER_COUNT) that have own stats; 0 none
local function strength(team)
  local sum, n = 0, 0
  for _, m in ipairs(players(team)) do
    local total = m.slot < Slots.STARTER_COUNT and card_total(m.card) or nil
    if total ~= nil then sum, n = sum + total, n + 1 end
  end
  if n == 0 then
    warn(string.format("team 0x%08X: no starter with own stats: strength 0", VRFW.ids.unsigned(team)))
    return 0
  end
  return sum / n
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_STRENGTH(team...): { strength of each team, in the order given }.
function P.Strength(...)
  local out = {}
  for i, team in ipairs({...}) do out[i] = strength(team) end
  return out
end

-- the element of a card (VRFW.character.card), 0 when unknown
local function element_of(card)
  local ok, c = pcall(VRFW.character.card, card)
  return ok and type(c) == "table" and int(c.element) or 0
end

-- a team's rival card: its starters' most common element (the lowest element on a tie; 0 none) and its `count` best
-- starters (highest own stat total first)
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
  return {element = element, keys = keys}
end

--- Advanced: CMND_VICTORYROADDELUXE_SVR_DOSSIER(count, team...): { { element, keys = { card... } } of each team, in the
--- order given }: the rival card of the screen's VS poster (its starters' most common element, its `count` best starters).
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
