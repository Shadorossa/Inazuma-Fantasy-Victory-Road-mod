-- vrfw: read_order = "Chronicle", allow = ["save"], after = "free_match_shuffle.lua"
-- the pachangas of the free match list: the armed game and the won ones, kept in the save slot
-- Victory Road Deluxe, Chronicle part: the pachangas of the free match list, script side. The list arms a pachanga against a free match
-- game at a class (CMND_VICTORYROADDELUXE_FREE_MATCH_PACHANGA_ARM) and asks for the five-a-side team of a free match team
-- (CMND_VICTORYROADDELUXE_FREE_MATCH_PACHANGA_FIVE, the [[VRFW.FormationFitTeams]] rule of a VRFW.Team file); a won match with this pachanga's tag marks that game
-- and class won in this mod's per-save data, which the list reads for its orbs (assets\lua\soccer_vs_cpu_list_menu\
-- 300_free_match_pachanga.lua).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local info, warn = VRFW.logger("VictoryRoadDeluxe.FreeMatchPachanga")

local TYPE = "VictoryRoadDeluxe.FreeMatchPachanga"
local TEAM_TYPE = VRFW.teams.ids.TEAM_TYPE
local RULE_KEY = "VRFW.FormationFitTeams"
local FLAT_SUFFIX = VRFW.teams.ids.FLAT_TEAM_SUFFIX   -- the key suffix of the framework's free-match copy of a team (team engine fm_flat_team)
local PENDING_KEY, PENDING_CLASS_KEY = "free_match_pachanga.pending", "free_match_pachanga.pending_class"
local WON_KEY = "free_match_pachanga.won."

local PLAN = nil
local FIVES = nil
-- the job that reads the rival fives once the game runs
local FIVES_JOB = "free match pachanga fives"

-- the declared pachanga (the last mod's declaration wins)
local function plan()
  if PLAN ~= nil then
    return PLAN
  end
  PLAN = false
  local files, notes = VRFW.declarations.tables(TYPE, "FreeMatchPachanga")
  for _, line in ipairs(notes) do warn(line) end
  for _, file in ipairs(files) do
    local root = file.value
    if type(root.friendly) == "string" and type(root.game) == "string" and type(root.tag) == "string" then
      PLAN = root
    else
      warn(string.format("mods/%s/%s: [VictoryRoadDeluxe.FreeMatchPachanga] needs friendly, game and tag", tostring(file.mod), tostring(file.file)))
    end
  end
  return PLAN
end

-- free match team id -> the id of its five-a-side team: the teams of the plan's [[VRFW.FormationFitTeams]] rule, each one
-- keyed `<KeyPrefix><source key>`, also for the framework's free-match copy `<source key>_flat` of a source team
local function read_fives()
  local out = {}
  local p = plan()
  if not p or type(p.rivals) ~= "string" then
    return out
  end
  local prefix = nil
  for _, file in ipairs(VRFW.files.declarations(TEAM_TYPE, RULE_KEY)) do
    local data = type(file.data) == "table" and file.data or {}
    local rules = type(data.VRFW) == "table" and data.VRFW.FormationFitTeams or nil
    for _, rule in ipairs(type(rules) == "table" and rules or {}) do
      if tostring(file.mod) .. "." .. tostring(rule.Id) == p.rivals and type(rule.KeyPrefix) == "string" then
        prefix = rule.KeyPrefix
      end
    end
  end
  if prefix == nil then
    warn("rival fives: no [[VRFW.FormationFitTeams]] rule " .. p.rivals .. ": a pachanga has no rival")
    return out
  end
  local rows, why = VRFW.catalogue.pool({ key_prefix = prefix, columns = { "id", "key" } })
  if not rows then
    warn("rival fives: team_config not readable (" .. tostring(why) .. ")")
    return out
  end
  for _, r in ipairs(rows) do
    local key, id = r.key or r[2], r.id or r[1]
    if type(key) == "string" and type(id) == "number" then
      local source = key:sub(#prefix + 1)
      out[VRFW.crc32(source)] = VRFW.ids.unsigned(id)
      out[VRFW.crc32(source .. FLAT_SUFFIX)] = VRFW.ids.unsigned(id)
    end
  end
  info(string.format("rival fives of %s: %d", p.rivals, #rows))
  return out
end

-- the rival fives; the rest of the job runs now when it has not ended yet
local function fives()
  if FIVES == nil and VRFW.job.running(FIVES_JOB) then VRFW.job.finish(FIVES_JOB) end
  if FIVES == nil then FIVES = read_fives() end
  return FIVES
end

-- the declared pachanga read here at load, not in the free match list's first frame (issues.log 2026-11-26: the first
-- CMND_VICTORYROADDELUXE_FREE_MATCH_PACHANGA_FIVE spent 43.7 ms reading the declarations); the rival fives need the
-- game's team_config, read by a job (owner log 2026-12-28: 951 ms in the list's first frame, 925 of them the team files,
-- which the next start walks ahead on its background threads)
plan()
VRFW.job.start(FIVES_JOB, function()
  local read = read_fives()
  FIVES = FIVES or read
end)

-- (free match team id) -> the id of the five-a-side team a pachanga against it plays, or nil when it has none
function VictoryRoadDeluxe.FreeMatchPachangaFive(team)
  if type(team) ~= "number" then
    return nil
  end
  return fives()[VRFW.ids.unsigned(team)]
end

-- -> the game and the difficulty of the match a pachanga plays, nil without a declaration
function VictoryRoadDeluxe.FreeMatchPachangaRow()
  local p = plan()
  if not p then
    return nil
  end
  return VRFW.crc32(p.game), tonumber(p.difficulty) or 1
end

local function key_of(game, class)
  return WON_KEY .. string.format("%.0f", game) .. "." .. string.format("%.0f", class)
end

-- (free match game, class) -> the declared pachanga; the game and class are kept as the pending ones until its result
function VictoryRoadDeluxe.FreeMatchPachangaArm(game, class)
  local p = plan()
  if not p or type(game) ~= "number" or type(class) ~= "number" then
    return nil
  end
  VRFW.save.set(PENDING_KEY, game)
  VRFW.save.set(PENDING_CLASS_KEY, class)
  return { friendly = p.friendly, friendly_active_team = p.friendly_active_team or "", game = p.game,
    difficulty = tonumber(p.difficulty) or 1 }
end

VRFW.on("script:signal:VRFW.match_result", function()
  local p = plan()
  if not p or VRFW.match.has_tag(p.tag) ~= true then
    return
  end
  local game, class = VRFW.save.get(PENDING_KEY, nil), VRFW.save.get(PENDING_CLASS_KEY, nil)
  VRFW.save.set(PENDING_KEY, nil)
  VRFW.save.set(PENDING_CLASS_KEY, nil)
  local last = VRFW.match.results.last()
  if type(game) ~= "number" or type(class) ~= "number" or type(last) ~= "table" then
    return
  end
  info(string.format("pachanga against game %.0f class %.0f: %s %s-%s", game, class, tostring(last.outcome),
    tostring(last.score_for), tostring(last.score_against)))
  if last.won == true then
    VRFW.save.set(key_of(game, class), true)
  end
  VRFW.save.commit(PENDING_KEY, PENDING_CLASS_KEY, key_of(game, class))
end)
