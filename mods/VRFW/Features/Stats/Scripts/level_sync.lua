-- vrfw: order = 430
-- Level sync of the user's team, script side (docs/framework/level-sync.md).

LevelSync = LevelSync or {}

local D = VRFW.declarations
local Memory = VRFW.memory
local Difficulty = VRFW.match.difficulty

local function info(text) VRFW.log("level_sync: " .. text) end
local function warn(text) VRFW.warn("level_sync: " .. text) end

local TABLE_RAISE, TABLE_CAP = "VRFW.LevelSync.Raise", "VRFW.LevelSync.Cap"
-- The card level tables only hold the rules whose moves come from the synced level.
local TABLE_CARD_RAISE, TABLE_CARD_CAP = "VRFW.LevelSync.CardRaise", "VRFW.LevelSync.CardCap"
-- The level of the players without a saved owner, for the rules of both teams.
local TABLE_OTHERS = "VRFW.LevelSync.Others"
local STATE_KEY = "VRFW.level_sync.request"
local HOOKS = { "LevelSync.MatchRequest", "LevelSync.MatchCopyLevel", "LevelSync.StatusLevel" }
-- The game's own match level of every other player, used by the rules of both teams.
local OTHERS_HOOK = "LevelSync.MatchCharaLevel"
-- The game's reads of the level a screen shows for the saved cards, whose own level is not changed.
local SHOWN_HOOKS = { "LevelSync.ShownTeamLevel", "LevelSync.ShownCharaInfo", "LevelSync.ShownMainStatus",
  "LevelSync.ShownDetailStatus", "LevelSync.ShownUseChara", "LevelSync.ShownCharaCard", "LevelSync.MatchStoredLevel" }
-- The request's game and difficulty row (offsets of Match.StartRequest's request).
local REQUEST_GAME = VRFW.game.field("Match.StartRequestInfo") + VRFW.game.field("MatchInfo.Game")
local REQUEST_ROW = VRFW.game.field("Match.StartRequestInfo") + VRFW.game.field("MatchInfo.Difficulty")

local RULES = {}
-- The rules that hold only in some game modes: each one is written for the match requested while one of them runs.
local MODE_RULES = {}
-- The pairs a mode rule writes for the requested match: "game:row" -> rule, until the match ends.
local MODE_LIVE = {}
local BLOCK = nil
local LIVE = false
-- Next-match rules a mode asked for at run time (LevelSync.Next): game -> level, until the match ends.
local NEXT = {}
local MAX_LEVEL = VRFW.learn.max_level   -- the highest level the game draws (3 digits)

local hex = VRFW.ids.hex_text

local function pair_text(game, row)
  local g = game == 0 and "any game" or "game " .. hex(game)
  local r = row == 0 and "any difficulty" or "difficulty " .. row
  return g .. ", " .. r
end

-- The level of declaration `d`: its `level_config` value, else its `level`; nil and why when neither gives one.
local function rule_level(d)
  local v = d.v
  if v.level_config and v.level_config ~= "" then
    local n = tonumber(VRFW.config(v.level_config, nil, nil, nil, d.mod))
    if n and n == math.floor(n) and n >= 1 and n <= MAX_LEVEL then return n end
    warn(string.format("%s: config %s of %s is not a level 1-%d: level %s used", d.where, v.level_config, d.mod,
      MAX_LEVEL, tostring(v.level)))
  end
  if v.level then return v.level end
  return nil, "no level (neither level nor a level_config value)"
end

-- The rule of one game / row pair made from the fields of a declaration.
local function pair_rule(base, game, row)
  return { game = game, row = row, level = base.level, raise = base.raise, saved_moves = base.saved_moves,
    base_stats = base.base_stats, both = base.both, key = base.key }
end

local function load_rules()
  local schema, why = D.schema("VRFW.Framework.LevelSync")
  if not schema then
    warn(why .. ": no level sync")
    return 0
  end
  local decls, skipped = D.load(schema, warn)
  local count = 0
  for _, d in ipairs(decls) do
    local v = d.v
    local level, level_why = rule_level(d)
    local games = (v.games and #v.games > 0) and v.games or { 0 }
    local rows = (v.difficulties and #v.difficulties > 0) and v.difficulties or { 0 }
    if v.difficulty_level then
      rows = {}
      for _, row in ipairs(v.difficulties or {}) do rows[#rows + 1] = row end
      for _, row in ipairs(Difficulty.rows_at_level(v.difficulty_level)) do rows[#rows + 1] = row end
      info(string.format("%s: difficulty rows at Nv. %d: %s", d.key or d.where, v.difficulty_level,
        #rows > 0 and table.concat(rows, ", ") or "none"))
    end
    local modes = v.modes or {}
    local both = v.teams == "both"
    if not level then
      warn(d.where .. ": " .. level_why .. ": left out")
    elseif both and v.raise == false then
      warn(d.where .. ": teams = \"both\" needs raise = true (the game makes the other players' cards at the level): left out")
    elseif v.difficulty_level and #rows == 0 then
      warn(d.where .. ": no difficulty row is declared at Nv. " .. v.difficulty_level .. ": left out")
    elseif games[1] == 0 and rows[1] == 0 and #modes == 0 then
      warn(d.where .. ": neither games, difficulties nor modes: left out (a rule names the matches it syncs)")
    else
      local base = { level = level, raise = v.raise ~= false, saved_moves = v.moves == "saved",
        base_stats = v.stats == "base", both = both, key = d.key }
      if #modes > 0 then
        base.modes, base.games, base.rows = modes, games, rows
        MODE_RULES[#MODE_RULES + 1] = base
        count = count + 1
      else
        for _, game in ipairs(games) do
          for _, row in ipairs(rows) do
            local k = game .. ":" .. row
            local had = RULES[k]
            if had then
              warn(string.format("%s: %s already synced by %s: left out for it", d.where, pair_text(game, row), had.key))
            else
              RULES[k] = pair_rule(base, game, row)
              count = count + 1
            end
          end
        end
      end
    end
  end
  if count == 0 then
    info(string.format("off: no declaration (%d left out by `when`): every match at the players' own levels", skipped or 0))
  end
  return count
end

-- the players a rule syncs and how, for the logs
local function rule_text(r)
  return string.format("%s, %s%s%s, %s", r.raise and "every player" or "players above it",
    r.saved_moves and "saved moves" or "moves of the level", r.base_stats and ", base stats" or "",
    r.both and ", both teams" or "", r.key)
end

local function describe()
  local parts = {}
  for _, r in pairs(RULES) do
    parts[#parts + 1] = string.format("%s = Nv. %d (%s)", pair_text(r.game, r.row), r.level, rule_text(r))
  end
  for _, r in ipairs(MODE_RULES) do
    parts[#parts + 1] = string.format("mode %s = Nv. %d (%s)", table.concat(r.modes, " / "), r.level, rule_text(r))
  end
  table.sort(parts)
  return table.concat(parts, "; ")
end

-- the rule of a request (most specific first), as the native answers pick it
local function rule_of(game, row)
  for _, k in ipairs({ game .. ":" .. row, game .. ":0", "0:" .. row }) do
    local r = RULES[k] or MODE_LIVE[k]
    if r then return r end
  end
  return nil
end

-- the native answer tables of rule `r`
local function rule_tables(r)
  local names = { r.raise and TABLE_RAISE or TABLE_CAP }
  if not r.saved_moves then names[#names + 1] = r.raise and TABLE_CARD_RAISE or TABLE_CARD_CAP end
  if r.both then names[#names + 1] = TABLE_OTHERS end
  return names
end

local function request()
  if not BLOCK then return nil end
  local row, game = Memory.read("u8", BLOCK), Memory.read("u32", BLOCK + 4)
  if row == nil or game == nil then return nil end
  return row, game
end

-- forget the last request (no match is synced until the next request)
local function clear(why)
  local row, game = request()
  if row == nil or (row == 0 and game == 0) then return end
  VRFW.memory.write("u8", BLOCK, 0)
  VRFW.memory.write("u32", BLOCK + 4, 0)
  if rule_of(game, row) then info(string.format("%s: sync off (%s)", pair_text(game, row), why)) end
end

VRFW.on("match:start", function()
  if not LIVE then return end
  local row, game = request()
  local r = row ~= nil and rule_of(game, row)
  if r then
    info(string.format("this match (%s): the user's players play with the %s of Nv. %d%s (%s); moves and board of %s%s",
      pair_text(game, row), r.base_stats and "base stats (nothing of the save)" or "stats", r.level,
      r.raise and "" or " (only the players above it)", r.key, r.saved_moves and "their saved cards" or "that level",
      r.both and "; every other player is a card of that level" or ""))
  elseif row ~= nil then
    info(string.format("this match (request game %s, difficulty %d): no rule: the user's players play at their own levels",
      hex(game), row))
  else
    warn("this match: the request block is not readable: no level sync")
  end
end)

-- the next-match rules end with their match: their table entries are removed
local function forget_next(why)
  for game in pairs(NEXT) do
    for _, name in ipairs({ TABLE_RAISE, TABLE_CARD_RAISE }) do
      pcall(VRFW.native.table_clear, name, game)
    end
    RULES[game .. ":0"] = nil
    info(string.format("game %s: next-match sync off (%s)", hex(game), why))
  end
  NEXT = {}
end

-- the mode rules end with their match: their pairs are removed from the native answer tables
local function forget_modes(why)
  for k, r in pairs(MODE_LIVE) do
    for _, name in ipairs(rule_tables(r)) do
      pcall(VRFW.native.table_set, name, { r.game, r.row }, nil)
    end
    MODE_LIVE[k] = nil
    info(string.format("%s: mode sync off (%s, %s)", pair_text(r.game, r.row), r.key, why))
  end
end

-- whether the copies of the user's players built for the next match have only base stats (a rule of base stats)
local function set_base_stats(on)
  local ok, err = pcall(VRFW.native.match_base_copies, on)
  if not ok then warn("base copies not asked (" .. tostring(err) .. "): the players keep their saved stats") end
end

VRFW.on("match:end", function()
  clear("match end") forget_next("match end") forget_modes("match end") set_base_stats(false)
end)
VRFW.on("game:reset", function()
  clear("title return") forget_next("title return") forget_modes("title return") set_base_stats(false)
end)

-- writes rule `r` into the native answer tables; true, or false and why
local function write_rule(r)
  for _, name in ipairs(rule_tables(r)) do
    local ok, err = pcall(VRFW.native.table_set, name, { r.game, r.row }, r.level)
    if not ok then
      return false, string.format("table %s: %s not written (%s)", name, pair_text(r.game, r.row), tostring(err))
    end
  end
  return true
end

-- the request block and the detours: true once level sync is live, else false and why
local function go_live()
  if LIVE then return true end
  local block = VRFW.memory.buffer("level_sync_request", 16)
  local okb = block ~= nil
  if not okb or type(block) ~= "number" or not pcall(VRFW.state.set, STATE_KEY, block) then
    return false, "the request block is not set up"
  end
  BLOCK = block
  for _, name in ipairs(HOOKS) do
    local ok, done, e = pcall(VRFW.hook.apply, name)
    if not (ok and done == true) then
      return false, string.format("detour %s not installed (%s)", name, tostring(ok and e or done))
    end
  end
  for _, name in ipairs(SHOWN_HOOKS) do
    local ok, done, e = pcall(VRFW.hook.apply, name)
    if not (ok and done == true) then
      warn(string.format("detour %s not installed (%s): that level still shows the real number", name, tostring(ok and e or done)))
    end
  end
  LIVE = true
  return true
end

-- whether a rule has field `field` set (both teams, base stats)
local function any_rule(field)
  for _, r in pairs(RULES) do if r[field] then return true end end
  for _, r in ipairs(MODE_RULES) do if r[field] then return true end end
  return false
end

-- the detour of the other players' match level: true, or false and why
local function apply_others()
  local ok, done, e = pcall(VRFW.hook.apply, OTHERS_HOOK)
  if ok and done == true then return true end
  return false, string.format("detour %s not installed (%s)", OTHERS_HOOK, tostring(ok and e or done))
end

-- whether one of the modes of rule `r` runs
local function mode_holds(r)
  for _, key in ipairs(r.modes) do
    local ok, on = pcall(VRFW.mode_is, key)
    if ok and on == true then return true end
  end
  return false
end

-- A match request: the mode rules whose mode runs are written for this match (never in a network session).
local function write_mode_rules(game, row)
  local held = {}
  for _, r in ipairs(MODE_RULES) do
    if mode_holds(r) then held[#held + 1] = r end
  end
  if #held == 0 then return end
  local network = VRFW.network.session_up()
  if network ~= false then
    info(string.format("match request (game %s): %s: the mode rules stay off", hex(game),
      network == nil and "the network state is unknown" or "a network session is up"))
    return
  end
  for _, base in ipairs(held) do
    local games = base.games[1] == 0 and base.rows[1] == 0 and { game } or base.games
    for _, g in ipairs(games) do
      for _, rw in ipairs(base.rows) do
        local k = g .. ":" .. rw
        if not RULES[k] and not MODE_LIVE[k] then
          local r = pair_rule(base, g, rw)
          local done, why = write_rule(r)
          if done then
            MODE_LIVE[k] = r
            info(string.format("match request (game %s, difficulty %d): %s = Nv. %d (%s)", hex(game), row,
              pair_text(g, rw), r.level, rule_text(r)))
          else
            warn(why .. ": that pair plays at the players' own levels")
          end
        end
      end
    end
  end
end

-- A match request: the mode rules of this match, then whether its rule asks for base stats.
local function on_request(request)
  forget_modes("next request")
  set_base_stats(false)
  local game = type(request) == "number" and Memory.read("u32", request + REQUEST_GAME)
  local row = type(request) == "number" and Memory.read("u8", request + REQUEST_ROW)
  if not game or not row then
    warn("match request: its game is not readable: no mode rule, the players keep their saved stats")
    return
  end
  write_mode_rules(game, row)
  local r = rule_of(game, row)
  if r and r.base_stats then set_base_stats(true) end
end

local function start()
  if load_rules() == 0 then return end
  for _, r in pairs(RULES) do
    local ok, why = write_rule(r)
    if not ok then
      warn(why .. ": no level sync")
      return
    end
  end
  local ok, why = go_live()
  if not ok then
    warn(why .. ": no level sync (" .. describe() .. ")")
    return
  end
  if any_rule("both") then
    local done, e = apply_others()
    if not done then warn(e .. ": the other players of a rule of both teams play at their own levels") end
  end
  if #MODE_RULES > 0 or any_rule("base_stats") then
    VRFW.on("hook:LevelSync.MatchRequest", function(ev)
      local done, e = pcall(on_request, ev.args and ev.args[2])
      if not done then warn("match request: " .. tostring(e) .. ": no mode rule") end
    end)
  end
  info("on: " .. describe())
end

--- Advanced: CMND_VRFW_LEVEL_SYNC_NEXT(game, level): the user's players play the next match of game `game` (any
--- difficulty row) at Nv. `level`, every player, with the moves and board of that level, as the rival plays its own
--- level; the rule ends with that match (or a title return). A mode asks it right before it starts the match (the
--- story sequences' `level_sync` match steps). Answers true, or false and why (a declared rule of that game wins).
function LevelSync.Next(game, level)
  game, level = VRFW.ids.unsigned(game or 0), math.floor(tonumber(level) or 0)
  if game == 0 then return false, "no game" end
  if level < 1 or level > MAX_LEVEL then return false, "level " .. tostring(level) .. " is not 1-" .. MAX_LEVEL end
  local key = game .. ":0"
  if RULES[key] and not NEXT[game] then
    return false, string.format("game %s is synced by %s", hex(game), RULES[key].key)
  end
  local r = { game = game, row = 0, level = level, raise = true, saved_moves = false, key = "next match" }
  local ok, why = write_rule(r)
  if ok then ok, why = go_live() end
  if not ok then
    warn(string.format("next match of game %s at Nv. %d: %s: the players' own levels", hex(game), level, why))
    return false, why
  end
  RULES[key], NEXT[game] = r, level
  info(string.format("next match of game %s: the user's players play at Nv. %d", hex(game), level))
  return true
end

pcall(start)
