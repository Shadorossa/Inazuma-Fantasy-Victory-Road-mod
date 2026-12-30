--- Advanced: Library: equipment of the running match; matches a match info to its rules.

local Id = VRFW.ids
local Memory = VRFW.memory
local _, warn = VRFW.logger("match_equipment")

local M = {}

-- the type of the match equipment rules: a [Match] record, its [[Game]] records and the sets of items they name
-- ([sets.<name>]) per file
local TYPE = "VRFW.Match.Equipment"

local RULES = nil
local LAST = nil       -- { key, answer }

local function crc(text)
  return Id.unsigned(VRFW.crc32(text))
end

local function item_id(v)
  return Id.parse(v, { hash_names = true }) or 0
end

-- [MatchDifficulty.<Id>] Difficulty numbers, every active mod's [defaults.match_difficulty] merged by Id
local function difficulty_numbers()
  local out = {}
  for key, row in pairs(VRFW.match.difficulty.rows()) do
    if tonumber(row.Difficulty) then out[key] = tonumber(row.Difficulty) end
  end
  return out
end

-- the players of game record `g` of file `f`, each with the 4 items he wears: those of the set of the file he names (`set`),
-- else his own (`items`). `sets`: the sets of the file by name; `told`: the names already told as missing
local function players_of(f, sets, told, g)
  local out = {}
  for _, p in ipairs(g.players) do
    local items = p.items
    if p.set ~= nil then
      local set = sets[p.set]
      items = type(set) == "table" and set.items or nil
      if not items and not told[p.set] then
        told[p.set] = true
        warn(string.format("mods/%s/%s: no items in [sets.%s]: the players who name it wear nothing", tostring(f.mod), tostring(f.file), tostring(p.set)))
      end
    end
    out[#out + 1] = { card = p.card, items = items }
  end
  return out
end

-- the rules of every active mod's match equipment files, read by their type (mod files only)
local function read_rules()
  local rules = {}
  local schema = VRFW.declarations.schema(TYPE)
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not schema or not ok or type(files) ~= "table" or #files == 0 then return rules end
  local numbers = difficulty_numbers()
  for _, f in ipairs(files) do
    local m = (VRFW.declarations.records(schema, f, "Match") or {})[1]
    if type(m) == "table" then
      local diff = tonumber(m.difficulty) or numbers[tostring(m.difficulty)]
      local rule = { live = tostring(f.live or f.mod), play_mode = tonumber(m.play_mode), difficulties = { diff }, side = m.side, games = {} }
      for _, v in ipairs(type(m.extra_difficulties) == "table" and m.extra_difficulties or {}) do
        local n = tonumber(v) or numbers[tostring(v)]
        if n then
          rule.difficulties[#rule.difficulties + 1] = n
        else
          warn(tostring(f.mod) .. ": unknown extra difficulty " .. tostring(v) .. " (left out)")
        end
      end
      local sets, told = type(f.data.sets) == "table" and f.data.sets or {}, {}
      for _, g in ipairs(VRFW.declarations.records(schema, f, "Game") or {}) do
        if type(g.players) == "table" and (type(g.game) == "string" or type(g.game) == "number") then
          rule.games[type(g.game) == "number" and Id.unsigned(g.game) or crc(g.game)] = players_of(f, sets, told, g)
        end
      end
      if diff then
        rules[#rules + 1] = rule
      else
        warn(tostring(f.mod) .. ": unknown difficulty " .. tostring(m.difficulty) .. " (rule off)")
      end
    end
  end
  return rules
end

-- the rules, built once per VM and kept between starts, so a match request does not convert the declarations
local function load()
  if RULES then return RULES end
  local ok, t = pcall(VRFW.derived, "match_equipment_rules", nil, read_rules)
  if ok and type(t) == "table" then
    RULES = t
  else
    RULES = {}
    warn(TYPE .. " not read (" .. tostring(t) .. ")")
  end
  return RULES
end

--- Advanced: Builds (or reads from the start cache) the rules; a script calls it at load so a match call stays short.
M.prepare = load

local function field(name)
  local ok, v = pcall(VRFW.game.field, name)
  return (ok and type(v) == "number") and v or nil
end

local read = Memory.read

-- the block [[g_gameRoot]+`member`] (a profile offset). A library runs in the VM of the mod that reads it, so it reads
-- through the built-in game root, which resolves in every VM (a VRFW [[VRFW.Global]] answers nil in another mod's VM)
local function root_block(member)
  local root, off = VRFW.game.global("game_root"), field(member)
  return (root and off) and Memory.read_pointer(root + off) or nil
end

local function play_mode()
  local pd, off = root_block("Game.RootPlayData"), field("Game.PlayMode")
  return (pd and off) and read("u8", pd + off) or nil
end

local NUMBERS = nil

--- Internal: Difficulty `v` (a number or a name) as its number.
function M.difficulty(v)
  if tonumber(v) then return tonumber(v) end
  NUMBERS = NUMBERS or difficulty_numbers()
  return NUMBERS[tostring(v)]
end

--- Advanced: The game, difficulty and play mode of match info `info`; nil when not an address.
function M.match_of(info)
  if not info or info < 0x10000 then return nil end
  local og, od = field("MatchInfo.Game"), field("MatchInfo.Difficulty")
  if not og or not od then return nil end
  local game, diff = read("u32", info + og), read("u8", info + od)
  if not game or not diff then return nil end
  return Id.unsigned(game), diff, play_mode()
end

-- the players `rule` dresses in game `game`; when the rival team asks for the rule in a game it does not name, those of
-- every game it names, in the order of their ids: the first one that dresses a card wins.
local function dressed(rule, game)
  if rule.games[game] then return rule.games[game] end
  local ids, out, seen = {}, {}, {}
  for id in pairs(rule.games) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, p in ipairs(rule.games[id]) do
      if not seen[p.card] then out[#out + 1], seen[p.card] = p, true end
    end
  end
  return out
end

--- Advanced: The equipment rule answer for match info `info`; nil when none.
function M.for_match_info(info)
  local rules = load()
  if #rules == 0 then return nil end
  local game, diff, mode = M.match_of(info)
  if not game then return nil end
  local key = string.format("%d:%d:%s", game, diff, tostring(mode))
  if LAST and LAST.key == key then return LAST.answer end
  local answer = nil
  local team = VRFW.table_files.team(game, diff)
  for _, i in ipairs((VRFW.match_rules(rules, game, diff, mode, "rival_equipment", Id.unsigned(team or 0)))) do
    local r = rules[i]
    if r.side == "rival" then
      answer = answer or {}
      for _, p in ipairs(dressed(r, game)) do
        local card = Id.unsigned(p.card)
        local slots = { 0, 0, 0, 0 }
        for k = 1, 4 do
          local it = (p.items or {})[k]
          if it ~= nil and it ~= "" then slots[k] = item_id(it) end
        end
        if card ~= 0 then answer[card] = slots end
      end
    end
  end
  LAST = { key = key, answer = answer }
  return answer
end

--- Advanced: The match info block of the running match ([[g_gameRoot]+Game.RootMatch]); nil when not readable.
function M.running_info()
  return root_block("Game.RootMatch")
end

--- Internal: The equipment rule answer for the running match.
function M.running()
  return M.for_match_info(M.running_info())
end

return M
