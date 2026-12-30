-- vrfw: budget = 5000000, memory_kb = 65536, allow = ["save"]
-- BasicQOL's scripts of the team planner (docs/mods/basicqol.md).
-- Team planner: keeps team_planner.json.
-- Team planner: cards planned in the empty slots of a squad («ghosts»), drawn faded in the team dock and the lineup
-- screen, placed by themselves when an owned copy the rarity rule accepts exists, and lent to the matches of their squad
-- until then (docs/mods/basicqol.md, B5). The
-- menus reach it through the CMND_BASICQOL_TP_* commands (Features/TeamPlanner/team_planner.toml); the plans of a save slot are its
-- file team_planner.json (lib/team_plans.lua). The bank that plans a slot is the bank that lists the players the save does
-- not have (Features/MissingPlayers).
local Plans = require "lib/team_plans"
local Store = require "lib/template_store"
-- the Lua save migration of version 1 plan files
local PlansV1 = require "lib/plans_v1"
-- the rarity rule and the saved copies, shared with Features/MissingPlayers
local Cards = require "lib/missing_cards"

BasicQOL = BasicQOL or {}
BasicQOL.TeamPlanner = BasicQOL.TeamPlanner or {}
local TP = BasicQOL.TeamPlanner

local info, warn = VRFW.logger("team_planner")
local int, u32 = Plans.int, VRFW.ids.unsigned

local RULE = Cards.RULE
-- options.toml [config.team_planner]: the ghosts' alpha, read strictly (VRFW.settings: a missing or out-of-range value is
-- an error naming it, never a default written again here).
local GHOST_ALPHA = VRFW.settings.get("team_planner.ghost_alpha", 0.05, 1)

local STATE_COUNT_PLANNED = "BasicQOL.tp_count_planned"
local BUILD_HOOK = "BasicQOL.TpTeamBuild"

info("rule: " .. VRFW.rarity_rule.text(RULE))

-- ---------------------------------------------------------------- the plan file

-- the plans of a save slot, staged with the game's save of the slot
local DOC = VRFW.save.doc.new(Plans.BLOB, {
  decode = Plans.decode_doc,
  encode = Plans.encode_doc,
  default = Plans.new_file,
  pretty = true,
  stage = true,
  log = "team_planner",
  loaded = function(f, slot, state)
    if state ~= "bad" then info("slot " .. slot .. ": " .. Plans.count(f) .. " planned slot(s)") end
  end,
})

local store = nil

local function current_slot()
  local ok, s = pcall(VRFW.slots.active)
  return ok and s or 0
end

-- The plans of the active save slot; nil when there is none or the slot is reserved.
local function ensure_store()
  local slot = current_slot()
  if slot == 0 then return nil end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then return nil end
  store = DOC:get(slot)
  if PlansV1.due(store, Store.FIRST_DOCK) then PlansV1.rekey(store, info) end
  return store
end

local function commit(why)
  if not store or not store.dirty then return end
  local ok, where = DOC:put(store, store.slot)
  if ok then
    store.dirty = false
  else
    VRFW.error("team_planner: cannot write slot " .. store.slot .. ": " .. tostring(where) .. " (" .. why .. ")")
  end
end

-- The plan key of squad (set, ty): a dock's squad follows the team template it holds.
local function key_of(set, ty)
  local template = BasicQOL.TemplateOfDock(set)
  if template then return Plans.squad_key(template, 0, ty) end
  return Plans.squad_key(0, set, ty)
end

-- set_of(template, set) for Plans.pending_text: the dock holding the template, or the squad's own set.
local function docked_sets()
  local at = {}
  for set = Store.FIRST_DOCK, Store.LAST_DOCK do
    local template = BasicQOL.TemplateOfDock(set)
    if template then at[template] = set end
  end
  return function(template, set)
    if template == 0 then return set end
    return at[template]
  end
end

-- ---------------------------------------------------------------- commands

--- CMND_BASICQOL_TP_INFO () -> usable, ghost alpha, display rarity.
function TP.Info()
  return ensure_store() ~= nil, GHOST_ALPHA, RULE.display_rarity
end

--- CMND_BASICQOL_TP_LIST (set, type) -> "slot:param,..." of that squad ("" = none), display rarity.
function TP.List(set, ty)
  local f = ensure_store()
  set, ty = int(set), int(ty) or 0
  if not f or not set then return "", RULE.display_rarity end
  return Plans.list_text(f, key_of(set, ty)), RULE.display_rarity
end

--- CMND_BASICQOL_TP_TEMPLATE_LIST (template) -> "slot:param,..." planned in the 11-a-side squad of that team template
--- ("" = none); planned players do not play online, so "" while the game plays online.
function TP.TemplateList(template)
  local f = ensure_store()
  template = int(template)
  if not f or not template or template <= 0 or VRFW.online_play() then return "" end
  return Plans.list_text(f, Plans.squad_key(template, 0, 0))
end

--- CMND_BASICQOL_TP_SET (set, type, slot, param) -> ok; param 0 removes the plan.
function TP.Set(set, ty, slot, param)
  local f = ensure_store()
  set, ty, slot, param = int(set), int(ty) or 0, int(slot), u32(param or 0)
  if not f or not set or not Plans.valid_slot(slot) then return false end
  local key = key_of(set, ty)
  if Plans.set(f, key, slot, param) then
    info(string.format("squad %s slot %d: %s", key, slot, param == 0 and "plan removed" or string.format("planned 0x%08X", param)))
    commit("plan")
  end
  return true
end

--- CMND_BASICQOL_TP_MOVE (from set, type, slot, to set, type, slot) -> ok.
function TP.Move(fs, ft, from, ts, tt, to)
  local f = ensure_store()
  fs, ft, from, ts, tt, to = int(fs), int(ft) or 0, int(from), int(ts), int(tt) or 0, int(to)
  if not f or not fs or not ts or not Plans.valid_slot(from) or not Plans.valid_slot(to) then return false end
  if not Plans.move(f, key_of(fs, ft), from, key_of(ts, tt), to) then return false end
  info(string.format("squad %d:%d slot %d -> squad %d:%d slot %d: plan moved", fs, ft, from, ts, tt, to))
  commit("move")
  return true
end

--- CMND_BASICQOL_TP_CANDIDATES (param) -> "h,h,..." the owned copies the rule accepts, best first.
function TP.Candidates(param)
  param = u32(param or 0)
  if param == 0 then return "" end
  local parts = {}
  for _, c in ipairs(VRFW.rarity_rule.candidates(RULE, Cards.owned()[param])) do parts[#parts + 1] = tostring(c.h) end
  return table.concat(parts, ",")
end

--- CMND_BASICQOL_TP_ASSIGNED (set, type, slot, handle) -> ok: a real copy took the ghost's slot.
function TP.Assigned(set, ty, slot, h)
  local f = ensure_store()
  set, ty, slot = int(set), int(ty) or 0, int(slot)
  if not f or not set or not Plans.valid_slot(slot) then return false end
  local key = key_of(set, ty)
  local squad = f.plans[key]
  local param = squad and squad[slot] or 0
  Plans.set(f, key, slot, 0)
  info(string.format("squad %s slot %d: 0x%08X assigned (handle 0x%X)", key, slot, param, int(h) or 0))
  Cards.forget()
  commit("assigned")
  return true
end

--- CMND_BASICQOL_TP_PENDING () -> "set:type,..." of the squads in a team set that hold plans.
function TP.Pending()
  local f = ensure_store()
  if not f then return "" end
  return Plans.pending_text(f, docked_sets())
end

-- ---------------------------------------------------------------- the matches of a squad with planned players

-- The places of squad (set, ty) that hold a player: { [place] = true }; nil when the squad is not readable.
local function taken_places(set, ty)
  local squad = VRFW.squads.squad(set, VRFW.squads.party())
  if squad == nil then return nil end
  local taken = {}
  for _, member in ipairs(VRFW.squads.members(squad, ty)) do
    if member.position then taken[member.position] = true end
  end
  return taken
end

--- CMND_BASICQOL_TP_FILLS (set, type) -> true when that squad has empty starter places and each one is planned.
function TP.Fills(set, ty)
  set, ty = int(set), int(ty) or 0
  local f = set and ensure_store()
  if not f or VRFW.online_play() then return false end
  local taken = taken_places(set, ty)
  return taken ~= nil and Plans.fills_starters(f, key_of(set, ty), taken, VRFW.teams.config.starters_of(ty))
end

--- CMND_BASICQOL_TP_COUNT_PLANNED (on): while on, the game's team check takes an empty starter place for filled.
function TP.CountPlanned(on)
  local ok, e = pcall(VRFW.state.set, STATE_COUNT_PLANNED, on == true and 1 or 0)
  if not ok then warn("state " .. STATE_COUNT_PLANNED .. " not published: " .. tostring(e)) end
  return ok
end

-- The mean level of the saved characters rounded up: the level of a squad where every player is planned.
local function mean_saved_level()
  local sum, n = 0, 0
  for _, copies in pairs(Cards.owned()) do
    for _, copy in ipairs(copies) do
      sum, n = sum + copy.level, n + 1
    end
  end
  return n > 0 and math.ceil(sum / n) or 1
end

-- Puts the planned players of the squad `setup` builds in its empty places: how many joined.
local function lend_planned(side, setup)
  local squad = not VRFW.online_play() and VRFW.match.guests.squad_of(setup) or nil
  local f = squad and ensure_store()
  local cards = f and f.plans[key_of(squad.set, squad.kind)]
  if not cards then return 0 end
  local joined, refused = VRFW.match.guests.add(side, setup, cards, mean_saved_level())
  if joined == nil then
    warn("planned players not lent to the match: " .. tostring(refused))
    return 0
  end
  for _, r in ipairs(refused) do
    warn(string.format("squad %d:%d place %d: planned 0x%08X not in the match (%s)", squad.set, squad.kind, r.place, r.card, r.why))
  end
  if joined > 0 then
    info(string.format("squad %d:%d: %d planned player(s) play this match", squad.set, squad.kind, joined))
  end
  return joined
end

-- A match the player plays with a planned player gives no rank above the lowest one: each build of his side sets the mark.
VRFW.on("hook:" .. BUILD_HOOK .. ":post", function(ev)
  local ok, joined = pcall(lend_planned, ev.args[1], ev.args[2])
  if not ok then warn("planned players not lent to the match: " .. tostring(joined)) end
  if VRFW.match.guests.is_user_side(ev.args[2]) and not VRFW.match.unranked.set(ok and joined > 0) then warn("the match's unranked mark was not written") end
  return nil
end)
