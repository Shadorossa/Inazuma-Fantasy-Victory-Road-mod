-- vrfw: budget = 200000, memory_kb = 8192, allow = ["effects", "save", "flags"]
-- BasicQOL's scripts of the match rules of play (docs/mods/basicqol.md).
-- The tie-break of a level match (Features/Gameplay/advantage_judgement.toml); the defaults of a script folder.
local Memory = VRFW.memory
-- The tie-break of a level match: the row «tie_break» (0 = the game's own Advantage Judgement, 1 = penalties), read when
-- the rule engine asks for its penalty shoot-out (period 5). With the Judgement the shoot-out is replaced by it, or the
-- match stays a draw in a ruleset of [config.tie_break] draw_rulesets; with penalties the shoot-out is played.
local MatchResults = VRFW.match.results
local info, warn = VRFW.logger("advantage_judgement")
local int = function(v) return VRFW.value.integer(v, 0) end

local SHOOTOUT_HALF, MATCH_OVER = 5, 6
local JUDGEMENT_BIT = 4
local JUDGEMENT_MENU = VRFW.crc32("soccer_advance_judge_menu")
local TIE_BREAK_OPTION = "tie_break"
local TIE_BREAK_PENALTIES = 1

-- crc32 of each ruleset id whose level match stays a draw when the row says Advantage Judgement
local DRAW_RULESETS = {}
for _, id in ipairs(VRFW.config("tie_break", {}).draw_rulesets or {}) do
  DRAW_RULESETS[VRFW.crc32(id)] = id
end

local armed = false        -- this match skipped its shoot-out
local menu_seen = false
local decided = false      -- this match's tie-break was logged

-- Turn the game's own Advantage Judgement of the match on (`on`) or off in its rule bits; false when they cannot be written.
local function set_judgement_bit(on)
  local match = VRFW.game.global("basicqol_match_info")
  if match == nil then return false end
  local ok, done = pcall(function()
    local rules = VRFW.memory.struct("MatchInfo", match)
    local bits = int(rules.Flags)
    local set = math.floor(bits / JUDGEMENT_BIT) % 2 == 1
    if on and not set then rules.Flags = bits + JUDGEMENT_BIT end
    if not on and set then rules.Flags = bits - JUDGEMENT_BIT end
    return true
  end)
  return ok and done == true
end

-- The ruleset id of the running match when it is one of DRAW_RULESETS, else nil.
local function draw_ruleset()
  local ok, hash = pcall(VRFW.state.get, VRFW.match.RULESET_STATE)
  if not ok or type(hash) ~= "number" or hash == 0 then return nil end
  return DRAW_RULESETS[VRFW.ids.unsigned(hash)]
end

local function log_once(line)
  if not decided then
    decided = true
    info(line)
  end
end

VRFW.on("match:start", function()
  armed, menu_seen, decided = false, false, false
  return nil
end)

VRFW.on("match:half_end:post", function(ev)
  if type(ev.ret) ~= "number" or ev.ret % 256 ~= SHOOTOUT_HALF then return nil end
  local half = int(ev.args and ev.args[1])
  if int(VRFW.option(TIE_BREAK_OPTION)) == TIE_BREAK_PENALTIES then
    -- a match row with the game's own Judgement would judge the match after the shoot-out
    if not set_judgement_bit(false) then warn("the match's rule bits cannot be written: the game's own Judgement may follow the shoot-out") end
    log_once(string.format("level at the end of half %d: the penalty shoot-out is played (row %s)", half, TIE_BREAK_OPTION))
    return nil
  end
  local draw = draw_ruleset()
  if draw ~= nil then
    log_once(string.format("level at the end of half %d: the match stays a draw (ruleset %s, Advantage Judgement chosen)", half, draw))
    return { ret = MATCH_OVER }
  end
  if not set_judgement_bit(true) then
    warn("the match's rule bits cannot be written: the penalty shoot-out stays")
    return nil
  end
  if not armed then
    armed = true
    log_once(string.format("level at the end of half %d: Advantage Judgement instead of the penalty shoot-out", half))
  end
  return { ret = MATCH_OVER }
end)

VRFW.on("menu:open:post", function(ev)
  if not armed or menu_seen then return nil end
  local hash = Memory.read("u32", ev.args and ev.args[2])
  if hash == JUDGEMENT_MENU then
    menu_seen = true
    info("soccer_advance_judge_menu opened")
  end
  return nil
end)

VRFW.on("script:signal:VRFW.match_result", function()
  if not armed then return nil end
  armed = false
  local r = MatchResults.last()
  if type(r) ~= "table" then return nil end
  local line = string.format("judged result: %s for the player at %d-%d", tostring(r.outcome), int(r.score_for), int(r.score_against))
  if r.outcome == "draw" then
    warn(line .. ": exact tie in points, the mode decides what a draw means")
  else
    info(line)
  end
  return nil
end)
