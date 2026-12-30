--- Advanced: Library: shop row locks ([[VRFW.Shop.RowLock]], docs/framework/shop-locks.md «Rows locked until earned», «A match rank»): rows a shop lists that stay locked until their item is earned in play (VRFW.earned), unless a condition lifts the lock (a cheat row). The items are the sold items of the shop merge categories that name the lock (`lock`).
local M = {}

local D = VRFW.declarations
local u32 = VRFW.ids.unsigned
local info, warn = VRFW.logger("shop_row_locks")

-- the game state that is 1 while a mode key is current (the current-mode service: the key, an entered context or a hold)
local MODE_IS_STATE = "VRFW.mode.is."
-- The unlock condition of the schema (shop_lock.toml) that also counts a won match that can give the item.
local UNLOCK_EARNED_OR_WON = "earned_or_won"

-- { { key, mod, shops = set | nil (every shop), items = set, lifted = conditions | nil, text = text id, unlock } }
local RULES = nil
-- item -> true: every item some rule locks
local LOCKABLE = nil
-- shop -> item -> { { game, rank } }: the rows whose `unlock` asks for a match rank
local RANKED = nil
-- the mode keys in which no row lock applies ([[VRFW.Shop.RowLockOffMode]]: the story, whose shops must never softlock)
local OFF_MODES = nil
-- { { key, mod, on = conditions } }: the switches that skip every requirement of every shop row ([[VRFW.Shop.UnlockAll]])
local UNLOCK_ALL = nil

--- Internal: The declared row locks (read once): { { key, mod, shops = set | nil, items = set, lifted, text, unlock } }. The rules, their items (the sold items of every shop category that names a lock: `lock`), the off modes and the switches are the prebuilt table `shop_row_locks`, built in Rust from the declarations (prebuilt/shop_locks.rs); its lines are logged here.
function M.rules()
  if RULES ~= nil then return RULES end
  local P = VRFW.prebuilt("shop_row_locks")
  RULES, LOCKABLE, OFF_MODES, UNLOCK_ALL, RANKED = P.rules, P.lockable, P.off_modes, P.unlock_all, P.ranked
  for _, line in ipairs(P.log) do
    if line[1] == "warn" then warn(line[2]) else info(line[2]) end
  end
  return RULES
end

--- Advanced: VRFW.shop_row_locks.lockable(): every item a row lock covers, earned or not (item id -> true).
function M.lockable()
  M.rules()
  return LOCKABLE
end

--- Internal: True when some row lock covers shop `shop`.
function M.covers(shop)
  for _, r in ipairs(M.rules()) do
    if r.shops == nil or r.shops[shop] then return true end
  end
  return RANKED[shop] ~= nil
end

--- Internal: Whether any shop row waits for something of the save: a declared row lock or a match rank.
function M.any()
  return #M.rules() > 0 or next(RANKED) ~= nil
end

-- item -> whether a win that can give it is in the save, until M.forget_wins()
local WON = {}
-- "game:rank" -> whether the save holds that rank or a better one, until M.forget_wins()
local RANK_HELD = {}
-- the won sources could not be read since the last M.forget_wins() (said once)
local SOURCES_WARNED = false

local function chain_progress()
  return require "lib/teams/chain_progress"
end

-- True when the save won a match that can give `item`: a Chronicle board match whose drop row at that difficulty
-- draws it, or a chain board match tile that plays such a game or lists it in its own drops (VRFW.earned.sources).
local function source_won(item)
  local games, tiles = VRFW.earned.sources(item)
  for _, g in ipairs(games) do
    if VRFW.call_script("Chronicle.GameCleared", g[1], g[2]) == true then return true end
  end
  for _, t in ipairs(tiles) do
    if chain_progress().tile_won(t[1], t[2]) then return true end
  end
  return false
end

-- A rule's unlock condition holds for `item` now.
local function unlocked(r, item)
  if VRFW.earned.has(item) then return true end
  if r.unlock ~= UNLOCK_EARNED_OR_WON then return false end
  if WON[item] == nil then
    local ok, won = pcall(source_won, item)
    if not ok then
      if not SOURCES_WARNED then
        SOURCES_WARNED = true
        warn(string.format("item 0x%08X: its winning sources are not readable (%s): such rows stay locked", item, tostring(won)))
      end
      won = false
    end
    WON[item] = won
  end
  return WON[item]
end

--- Internal: Forgets the answers of the won sources (a menu that opens may follow a won match; another slot).
function M.forget_wins()
  WON, RANK_HELD, SOURCES_WARNED = {}, {}, false
end

-- Whether the save holds rank `rank` or a better one in a Chronicle battle of match `game`.
local function rank_held(game, rank)
  local key = game .. ":" .. rank
  if RANK_HELD[key] == nil then
    local ok, held = pcall(VRFW.call_script, "Chronicle.GameRanked", game, rank)
    if not ok then warn(string.format("match 0x%08X: its ranks are not readable (%s): its rows stay locked", game, tostring(held))) end
    RANK_HELD[key] = ok and held == true
  end
  return RANK_HELD[key]
end

--- Advanced: VRFW.shop_row_locks.off_mode(): the key of a current mode declared without row locks ([[VRFW.Shop.RowLockOffMode]], e.g. the story), else nil. Asked when a row is drawn: the mode service keeps the answer, nothing polls.
function M.off_mode()
  M.rules()
  for _, key in ipairs(OFF_MODES) do
    local ok, is = pcall(VRFW.state.get, MODE_IS_STATE .. key)
    if ok and tonumber(is) == 1 then return key end
  end
  return nil
end

--- Internal: True when some active mod declares a [[VRFW.Shop.UnlockAll]] (its rows must reach the condition hook).
function M.unlock_all_declared()
  M.rules()
  return #UNLOCK_ALL > 0
end

--- Advanced: VRFW.shop_row_locks.unlock_all(): the key of a [[VRFW.Shop.UnlockAll]] whose condition holds now (offline only), else nil. While it answers, every requirement of every shop row is skipped: the game's own row conditions, the progress locks and every row lock. Read at each call: no restart.
function M.unlock_all()
  M.rules()
  if #UNLOCK_ALL == 0 then return nil end
  local ok, online = pcall(VRFW.online_play)
  if ok and online then return nil end
  for _, u in ipairs(UNLOCK_ALL) do
    if D.holds(u.mod, u.on) then return u.key end
  end
  return nil
end

-- True while no row lock applies: online, a mode declared without them, an unlock-all switch.
local function lifted()
  local ok, online = pcall(VRFW.online_play)
  return (ok and online) or M.off_mode() ~= nil or M.unlock_all() ~= nil
end

--- Advanced: VRFW.shop_row_locks.missing_rank(shop, item): the match (its game id) and the rank Id a row of shop `shop` selling `item` still waits for (its `unlock` with `rank`), nil when it waits for none now; without a shop (nil), the first such row of any shop. Read at each call, like M.locked.
function M.missing_rank(shop, item)
  M.rules()
  local asked
  if shop ~= nil then
    asked = (RANKED[u32(shop)] or {})[u32(item)]
  else
    for _, items in pairs(RANKED) do asked = asked or items[u32(item)] end
  end
  if asked == nil or lifted() then return nil end
  for _, a in ipairs(asked) do
    if not rank_held(a.game, a.rank) then return a.game, a.rank end
  end
  return nil
end

--- Advanced: VRFW.shop_row_locks.locked(shop, item): the text id of the lock text while a row of shop `shop` selling `item` is locked now (its item not earned, no lifting condition holding, no unlock-all switch on, not online, no off mode current), else nil. Read at each call: a cheat row or an item earned applies at the next drawn row.
function M.locked(shop, item)
  item = u32(item)
  if item == 0 or not M.lockable()[item] then return nil end
  if lifted() then return nil end
  shop = u32(shop)
  for _, r in ipairs(RULES) do
    if (r.shops == nil or r.shops[shop]) and r.items[item] and not (r.lifted and D.holds(r.mod, r.lifted)) and not unlocked(r, item) then
      return r.text
    end
  end
  return nil
end

-- Every lockable item the save holds and every lockable move of a saved player's match list; answers them and how many
-- of them are held items.
local function owned_lockable()
  local lockable, owned = M.lockable(), {}
  local ids = {}
  for id in pairs(lockable) do
    ids[#ids + 1] = id
    if (tonumber(VRFW.item.held(id)) or 0) > 0 then owned[#owned + 1] = id end
  end
  local held = #owned
  for _, m in ipairs(VRFW.card_moves.listed(ids)) do owned[#owned + 1] = u32(m) end
  return owned, held
end

--- Internal: The first load of a slot without an earned record (save slot `slot`, nil = the one being played): every lockable item the save holds and every lockable move of a saved player's match list counts as earned (VRFW.earned.seed); answers how many were new.
function M.seed_owned(slot)
  if not VRFW.earned.seeding(slot) then return 0 end
  local owned, held = owned_lockable()
  local new = VRFW.earned.seed(owned)
  info(string.format("first earned record of this slot: %d lockable item(s) held, %d lockable move(s) in the players' lists: %d new", held, #owned - held, new))
  return new
end

--- Internal: The save check («Revisar errores», docs/framework/save-check.md): every lockable item the save holds and every lockable move of a saved player's match list that the earned record lacks counts as earned (owned = earned, as the first load's seed); answers how many were new.
function M.mark_owned()
  local owned, held = owned_lockable()
  local new = VRFW.earned.mark(owned)
  info(string.format("save check: %d lockable item(s) held, %d lockable move(s) in the players' lists: %d new in the earned record", held, #owned - held, new))
  return new
end

return M
