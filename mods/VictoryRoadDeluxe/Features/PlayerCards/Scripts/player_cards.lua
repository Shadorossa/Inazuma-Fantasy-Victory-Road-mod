-- vrfw: allow = ["save"]
-- Player cards («Ficha de jugador», docs/mods/victoryroaddeluxe-player-cards.md): the scout armed at each kick-off,
-- the cards a won match drops, kept in the slot store, and the cards whose player joined the club another way.
-- Memory: VRFW.character.owned_of_character (the club's players of a character), granted by the mod's own `memory`
-- permission in mod.toml (`allow` names only effects, save, flags).
-- Player cards («Ficha de jugador», owner 2026-12-06, docs/mods/victoryroaddeluxe-player-cards.md).
-- At each kick-off this script picks one scout of the rival team's season (the scout_pachangas builder's scouts,
-- PlayerCardScouts.toml) that the club does not hold and whose card the slot does not keep, and arms the
-- [[VRFW.SpiritDropRule]] `player_card` with him (player_cards.toml); a won match rolls the rule's chance inside the
-- game's end of match and shows the card on the reward page. The dropped cards come here (VRFW.spirit_drop.received)
-- and are kept in this slot's store; a card whose player joins the club another way leaves it and pays a share of its
-- price ([config.player_cards]), paid by «Plantilla de equipo» (Patches/soccer_team_dock_menu/950_player_cards.lua).
-- This script is the only writer of the store keys below; the menus read them through the commands.
-- The keys are written with the game save of the slot, never before it: a card taken for a signing, or kept from a
-- won match, reaches the disk together with the game progress it goes with.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.PlayerCards = VictoryRoadDeluxe.PlayerCards or {}
local PC = VictoryRoadDeluxe.PlayerCards

local info, warn = VRFW.logger("player_cards")
local u32 = VRFW.ids.unsigned

local RULE = "VictoryRoadDeluxe.player_card"
local SCOUT_TYPE = "VictoryRoadDeluxe.PlayerCardScout"
local CONFIG = "player_cards"
-- slot store keys: the kept cards (a list, oldest first), the converted cards ({ { n, card, points } }, oldest first)
-- and the number of the last one
local HELD_KEY, CONVERTED_KEY, CONVERTED_SEQ_KEY = "player_cards.held", "player_cards.converted", "player_cards.converted_seq"
-- converted entries kept after the menu paid them (the menu's mark is its own key)
local CONVERTED_KEEP = 200

local SCOUTS = nil   -- series -> { card, ... }, read at the first kick-off
local BANK_TABS = nil   -- series type -> the declared series of a bank tab (its belong team, series id, team series)
local CONFIG_T = nil
local check_club = false   -- a player joined the club since the last check

local function config()
  if CONFIG_T == nil then
    local ok, cfg = pcall(VRFW.config, CONFIG)
    CONFIG_T = ok and type(cfg) == "table" and cfg or {}
  end
  return CONFIG_T
end

--- The price of card `card` in the config's currency (its rarity's row, else `other`).
function PC.price(card)
  local cfg = config()
  local c = VRFW.character.card(card)
  local rarity = c ~= nil and math.floor(tonumber(c.rarity) or 0) or 0
  local cost = type(cfg.cost) == "table" and tonumber(cfg.cost[tostring(rarity)]) or nil
  return math.max(0, math.floor(cost or tonumber(cfg.other) or 0))
end

-- The season of card `card`: his character's first series membership in the series registry (the lowest chara_base
-- in_<series> flag set, docs/framework/chara-index.md §1: the game's series type, the numbering of the spirit list's
-- series tabs); nil when he belongs to none. The rival's season, the pool and the list's tabs all read it.
local function series_of(card)
  local base = VRFW.character.base_of(card)
  local ch = base and VRFW.character.character(base) or nil
  local first = nil
  for k, on in pairs(ch and type(ch.appears) == "table" and ch.appears or {}) do
    local n = tonumber(k)
    if on and n ~= nil and n > 0 and (first == nil or n < first) then first = n end
  end
  return first
end

-- Whether the loaded slot is a club slot: a player slot, not the locked vanilla slot nor a mode's own (reserved) slot,
-- whose roster is the mode's (owner 2026-12-06: only the club counts). Cards drop, are kept and convert only there.
local function club_slot()
  local ok, slot = pcall(VRFW.slots.usable)
  return ok and slot ~= nil
end

-- Every active mod's scout cards by series.
local function scouts()
  if SCOUTS ~= nil then return SCOUTS end
  SCOUTS = {}
  local files, notes = VRFW.declarations.tables(SCOUT_TYPE, "PlayerCardScouts")
  for _, line in ipairs(notes) do warn(line) end
  local n, unknown = 0, 0
  for _, file in ipairs(files) do
    local own = file.value
    for _, c in ipairs(type(own.cards) == "table" and own.cards or {}) do
      local card = u32(tonumber(c) or 0)
      local s = card ~= 0 and series_of(card) or nil
      if s == nil then
        unknown = unknown + 1
      else
        SCOUTS[s] = SCOUTS[s] or {}
        table.insert(SCOUTS[s], card)
        n = n + 1
      end
    end
  end
  info(string.format("%d scout card(s) by season, %d without a known season", n, unknown))
  return SCOUTS
end

local function held()
  local list = VRFW.save.get(HELD_KEY, nil)
  return type(list) == "table" and list or {}
end

local function holds(list, card)
  for _, c in ipairs(list) do
    if u32(c) == card then return true end
  end
  return false
end

-- Whether the club holds a player of card `card`'s character (call it on a club slot only).
local function owned(card)
  local ok, n = pcall(VRFW.character.owned_of_character, card)
  return ok and type(n) == "number" and n > 0
end

-- The season of team `team`: the series most of its members' characters belong to (nil when none is known).
local function season_of(team)
  local count, best, best_n = {}, nil, 0
  for _, m in ipairs(VRFW.catalogue.members(team)) do
    local s = series_of(u32(m.card or 0))
    if s ~= nil then
      count[s] = (count[s] or 0) + 1
      if count[s] > best_n then best, best_n = s, count[s] end
    end
  end
  return best
end

-- Each kick-off: the scout the match may drop, armed; none (the rule disarmed) when the rival's season has no scout
-- left (owner 2026-12-06: never one of another season).
VRFW.on("script:signal:VRFW.match_kickoff", function()
  if VRFW.match.watched.on() then
    pcall(VRFW.spirit_drop.disarm)
    info("kick-off of a match the player only watches: no card")
    return nil
  end
  if not club_slot() then
    pcall(VRFW.spirit_drop.disarm)
    info("kick-off outside a club slot (the locked slot or a mode's own slot): no card")
    return nil
  end
  local teams = VRFW.match.results.kickoff()
  local rival = teams and u32(teams.rival_team or 0) or 0
  local season = rival ~= 0 and season_of(rival) or nil
  local pool = {}
  if season ~= nil then
    local kept = held()
    for _, card in ipairs(scouts()[season] or {}) do
      if not holds(kept, card) and not owned(card) then pool[#pool + 1] = card end
    end
  end
  if #pool == 0 then
    pcall(VRFW.spirit_drop.disarm)
    info(string.format("kick-off against team 0x%08X (season %s): no free scout, no card", rival, tostring(season)))
    return nil
  end
  local card = pool[VRFW.random.below(#pool) + 1]
  local ok, e = pcall(VRFW.spirit_drop.arm, RULE, card)
  if ok then
    info(string.format("kick-off against team 0x%08X (season %d): card 0x%08X armed (%d free scout(s))", rival, season, card, #pool))
  else
    warn("card not armed: " .. tostring(e))
  end
  return nil
end)

-- The match result: the cards its drop gave, kept.
VRFW.on("script:signal:VRFW.match_result", function()
  local ok, got = pcall(VRFW.spirit_drop.received)
  if not ok or type(got) ~= "table" then return nil end
  local list, added = held(), 0
  for _, e in ipairs(got) do
    local card = u32(e.card or 0)
    if e.rule == RULE and card ~= 0 and not holds(list, card) then
      list[#list + 1] = card
      added = added + 1
      info(string.format("card 0x%08X kept (%d held)", card, #list))
    end
  end
  if added > 0 then
    VRFW.save.set(HELD_KEY, list)
  end
  return nil
end)

-- Every kept card whose player the club holds now leaves the store and pays its share (owner 2026-12-06: half its
-- price); the «Plantilla de equipo» notice pays it.
local function convert_owned(when)
  if not club_slot() then return end
  local list = held()
  if #list == 0 then return end
  local share = tonumber(config().duplicate_share) or 0
  local keep, converted = {}, VRFW.save.get(CONVERTED_KEY, nil)
  converted = type(converted) == "table" and converted or {}
  local seq = math.floor(tonumber(VRFW.save.get(CONVERTED_SEQ_KEY, 0)) or 0)
  local n = 0
  for _, c in ipairs(list) do
    local card = u32(c)
    if owned(card) then
      seq = seq + 1
      converted[#converted + 1] = { n = seq, card = card, points = math.floor(PC.price(card) * share) }
      n = n + 1
      info(string.format("card 0x%08X: the club holds the player (%s): converted, entry %d", card, when, seq))
    else
      keep[#keep + 1] = card
    end
  end
  if n == 0 then return end
  while #converted > CONVERTED_KEEP do table.remove(converted, 1) end
  VRFW.save.set(HELD_KEY, keep)
  VRFW.save.set(CONVERTED_KEY, converted)
  VRFW.save.set(CONVERTED_SEQ_KEY, seq)
end

-- a player joined the club (Party.AddChara on a club slot; a mode's own slot holds the mode's roster): the next save
-- checks the kept cards (the club list is read fresh there)
VRFW.on("chara:joined:post", function()
  check_club = check_club or club_slot()
  return nil
end)

VRFW.on("save:before", function()
  if check_club then
    check_club = false
    local ok, e = pcall(convert_owned, "a signing")
    if not ok then warn("kept cards not checked: " .. tostring(e)) end
  end
  return nil
end)

VRFW.on("save:slot_load", function()
  check_club = false
  local ok, e = pcall(convert_owned, "the slot load")
  if not ok then warn("kept cards not checked: " .. tostring(e)) end
  return nil
end)

-- The declared series with a bank tab (a belong team or teams, and `[tabs] bank`, docs/framework/series.md §3) by series type: the tabs
-- the spirit list adds after the game's (VRFW.bank_tabs), each with its belong team (0 = none), its chara_series id
-- and whether it is a team series (its tab lists its teams' cards, as the bank's card filter decides).
local function bank_tabs()
  if BANK_TABS ~= nil then return BANK_TABS end
  BANK_TABS = {}
  local ok, list = pcall(VRFW.character.declared_series)
  for _, d in ipairs(ok and type(list) == "table" and list or {}) do
    local team = u32(tonumber(d.team) or 0)
    local teams = type(d.teams) == "table" and #d.teams > 0
    if d.tabs.bank and (team ~= 0 or teams) and tonumber(d.type) ~= nil then
      BANK_TABS[math.floor(d.type)] = { team = team, series = u32(tonumber(d.series) or 0), teams = teams }
    end
  end
  return BANK_TABS
end

-- Whether the character of card `card` belongs to team `team` (the bank's team filter of a belong team's tab).
local function in_team(card, team)
  local base = VRFW.character.base_of(card)
  local ch = base and VRFW.character.character(base) or nil
  for _, t in ipairs(ch and type(ch.teams) == "table" and ch.teams or {}) do
    if u32(t) == team then return true end
  end
  return false
end

-- Whether the series tab of series type `series` lists card `card`, as the bank lists it: the bank's card filter
-- decides its own rules (an exclusive series' card out of a game series' tab, a team series' tab its cards only:
-- VRFW.character.bank_tab_lists), then the game's own test: the card's season for a game series, the belong team
-- for a declared series' tab.
local function in_tab(card, series)
  if series == 0 then return true end
  local tab = bank_tabs()[series]
  if not VRFW.character.bank_tab_lists(card, series, tab and tab.series or 0) then return false end
  if tab == nil then return series_of(card) == series end
  return tab.teams or in_team(card, tab.team)
end

--- CMND_VICTORYROADDELUXE_PLAYER_CARDS ([series]) -> the kept cards, oldest first; with a series type (not 0) only
--- the cards the bank lists under that series' tab (in_tab: the spirit list's series tab).
function PC.List(series)
  series = math.floor(tonumber(series) or 0)
  local out = {}
  for _, c in ipairs(held()) do
    local card = u32(c)
    if in_tab(card, series) then out[#out + 1] = card end
  end
  return out
end

--- CMND_VICTORYROADDELUXE_PLAYER_CARD_TAKE (card) -> its price and the currency, the card out of the store (a
--- redemption takes it before it signs, so the join never converts it); nil and why when the slot keeps no such card.
function PC.Take(card)
  card = u32(tonumber(card) or 0)
  local list, keep, found = held(), {}, false
  for _, c in ipairs(list) do
    if not found and u32(c) == card then found = true else keep[#keep + 1] = c end
  end
  if not found then return nil, "not held" end
  VRFW.save.set(HELD_KEY, keep)
  info(string.format("card 0x%08X taken for a redemption", card))
  return PC.price(card), tostring(config().currency or "")
end

--- CMND_VICTORYROADDELUXE_PLAYER_CARD_PUT (card) -> true: a card a redemption took and could not use, kept again.
function PC.Put(card)
  card = u32(tonumber(card) or 0)
  local list = held()
  if card == 0 or holds(list, card) then return true end
  list[#list + 1] = card
  VRFW.save.set(HELD_KEY, list)
  info(string.format("card 0x%08X kept again (redemption not done)", card))
  return true
end

--- CMND_VICTORYROADDELUXE_PLAYER_CARDS_CONVERTED (after) -> what the converted cards numbered after `after` pay:
--- { through, count, points, currency }.
function PC.Converted(after)
  after = math.floor(tonumber(after) or 0)
  local out = { through = after, count = 0, points = 0, currency = tostring(config().currency or "") }
  local converted = VRFW.save.get(CONVERTED_KEY, nil)
  for _, e in ipairs(type(converted) == "table" and converted or {}) do
    local n = math.floor(tonumber(e.n) or 0)
    if n > after then
      out.count = out.count + 1
      out.points = out.points + math.floor(tonumber(e.points) or 0)
      if n > out.through then out.through = n end
    end
  end
  return out
end
