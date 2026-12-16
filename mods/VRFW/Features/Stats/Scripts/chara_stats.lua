-- vrfw: order = 110
-- VRFW's scripts of Characters Stats: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
CharaStats = CharaStats or {}

local Entries = VRFW.entries
local Stats = VRFW.character.stats

local info, warn = VRFW.logger("chara_stats")

local ENTRIES = { "Chara.GetParamStatus", "Chara.GetSpecialtyType", "Technique.MatchSkillInstall" }
local ORDER = {}         -- entry -> { "<mod>.<hook>" … } in run order

-- the native tables and states Features/Stats/Code/chara_stats.toml reads
local TABLE_CARD, TABLE_VALUE, TABLE_FACTOR, TABLE_PLAIN, TABLE_CURVE =
  Stats.TABLES.card, Stats.TABLES.value, Stats.TABLES.factor, Stats.TABLES.plain, Stats.TABLES.curve
local SPEED_GLOBAL = "chara_stats_move_speed_base"

local function set_state(key, value)
  local ok, e = pcall(VRFW.state.set, key, value)
  if not ok then warn("state " .. key .. ": " .. tostring(e)) end
end

local function report_providers()
  local lines = {}
  for _, name in ipairs(ENTRIES) do
    local subs = Entries.declarers(name)
    local chain = Entries.run_order(subs)
    local list = {}
    for _, s in ipairs(chain) do list[#list + 1] = Entries.label(s) end
    ORDER[name] = list
    lines[#lines + 1] = Entries.describe(name, subs)
    for _, s in ipairs(subs) do
      if s.kind == "hook" and type(s.decl) == "table" and s.decl.game == nil then
        warn(string.format("%s: %s names %s with an inline signature (P4: game = %q)", name, Entries.label(s), name, name))
      end
    end
  end
  set_state("VRFW.chara_stats.providers", #(ORDER["Chara.GetParamStatus"] or {}))
  info("providers (run order; the framework's native item transformations run where the loader chained them): " .. table.concat(lines, " | "))
end

local function replace(name, entries)
  local ok, e = pcall(VRFW.native.table_replace, name, nil, entries)
  if not ok then warn(name .. ": " .. tostring(e)) end
end

-- the cards' rows and values (the game's stats and luck, which VRFW.character.stats.published_at reads): answers the
-- number of cards
local function publish_cards()
  local ranks = Stats.agility_ranks()
  local rows, values, count = {}, {}, 0
  for key, p in pairs(Stats.cards()) do
    rows[#rows + 1] = { key, { growth = p.growth, agility_rank = ranks[key] or 0.5 } }
    for i = 0, Stats.INDEX.luck do values[#values + 1] = { { key, i }, p.values[i] or 0 } end
    count = count + 1
  end
  replace(TABLE_VALUE, values)
  replace(TABLE_CARD, rows)
  return count
end

-- the factors at `level`: one field per growth type name
local function factors_at(curve, level)
  local row = {}
  for growth, g in pairs(curve.growth) do row[g.name] = Stats.level_factor(level, growth) end
  return row
end

-- the level factors of every growth type and of the cards without own stats, levels 0 to the top (the curve row holds the top's)
local function publish_curve(curve)
  local factors, plain = {}, {}
  for level = 0, curve.top do
    factors[#factors + 1] = { level, factors_at(curve, level) }
    plain[#plain + 1] = { level, Stats.plain_factor(level) }
  end
  local top = factors_at(curve, curve.top)
  top.top, top.highest, top.run_speed_band, top.plain = curve.top, curve.highest, curve.run_speed_band, Stats.plain_factor(curve.top)
  replace(TABLE_FACTOR, factors)
  replace(TABLE_PLAIN, plain)
  replace(TABLE_CURVE, { { 1, top } })
end

-- the run speed from the agility rank: on when the curve has a band and the game's base speed is found
local function publish_run_speed(curve)
  local on = curve.run_speed_band > 0
  local base = on and VRFW.memory.global_addr(SPEED_GLOBAL) or nil
  if on and (not base or base == 0) then
    warn("Chara.MoveSpeedBase is not found: the agility rank does not change the run speed")
    on = false
  end
  if on then set_state("VRFW.chara_stats.speed_base", base) end
  set_state("VRFW.chara_stats.run_speed", on and 1 or 0)
  set_state("VRFW.chara_stats.run_speed_npc", (on and curve.run_speed_npc) and 1 or 0)
  return on
end

local function publish()
  local t0 = VRFW.now_ms()
  local curve = Stats.curve()
  if not curve then
    set_state("VRFW.chara_stats.ready", 0)
    set_state("VRFW.chara_stats.past_cap", 0)
    info("no stat curve is declared: every card keeps the game's stats")
    return
  end
  local count = publish_cards()
  publish_curve(curve)
  local speed = publish_run_speed(curve)
  set_state("VRFW.chara_stats.past_cap", curve.cap > curve.retail and 1 or 0)
  set_state("VRFW.chara_stats.ready", 1)
  info(string.format("stat curve: %d cards with own stats published in %d ms; level cap %d (game %d, reference %d); run speed %s",
    count, VRFW.now_ms() - t0, curve.cap, curve.retail, curve.reference,
    speed and string.format("+-%d %%", math.floor(curve.run_speed_band * 100 + 0.5)) or "off"))
  if count == 0 then warn("no card has own stats: every player keeps the game's stats") end
end

-- CMND_VRFW_CHARA_STATS_PROVIDERS(entry) -> n, provider…
function CharaStats.Providers(entry)
  local l = ORDER[tostring(entry or "")]
  if not l then return nil end
  return #l, table.unpack(l)
end

local ok, e = pcall(report_providers)
if not ok then warn("providers not reported: " .. tostring(e)) end
ok, e = pcall(publish)
if not ok then warn("own stats not published: " .. tostring(e)) end
