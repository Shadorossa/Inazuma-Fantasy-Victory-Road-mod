-- The Draft's pool: the team's parameters, names, formations, places, the eligible players and staff, and the static tables.
local Shared = require "lib/battle_bay/draft/context"
local TeamConfig = Shared.TeamConfig
local D = Shared.D
local floor = math.floor
local POS_ANY = Shared.POS_ANY
local POS_GK = Shared.POS_GK
local POS_DF = Shared.POS_DF
local STARTERS = Shared.STARTERS
local STAFF = Shared.STAFF
local fail = Shared.fail
local CFG = Shared.CFG
local DECL = Shared.DECL
local TEAM = Shared.TEAM
-- cards a pool walk looks at between two job steps (VRFW.job.step: in the pool job the frame may end there)
local STEP_CARDS = 256

function D.team()
  if TEAM == 0 or not VRFW.is_on("CMND_VICTORYROADDELUXE_BATTLE_BAY_DRAFT_INFO") then
    return 0
  end
  return TEAM
end

local function parse_params()
  local out, order = {}, {}
  for _, c in ipairs(VRFW.character.cards({ character = true })) do
    local id = VRFW.ids.unsigned(c.id)
    order[#order + 1] = id
    out[id] = {
      base = VRFW.ids.unsigned(c.base),
      element = VRFW.ids.unsigned(c.element) % 256,
      pos = VRFW.ids.unsigned(c.position) % 256,
      card = floor(c.rarity),
      coach = c.coach == true,
      manager = c.manager == true,
      gender = floor(c.gender or 0),
    }
  end
  if #order == 0 then
    fail("chara_param: no CHARA_PARAM_INFO row")
  end
  return out, order
end

local function position_class(id)
  if id == 1 then
    return 1
  elseif id == 2 or id == 3 then
    return 4
  elseif id >= 4 and id <= 7 then
    return 3
  end
  return 2
end

local FORMATION_LISTS = nil   -- { forms, places }
local function formation_lists()
  if FORMATION_LISTS == nil then
    local key = VRFW.table_files.file_name(VRFW.table_files.FORMATION_CONFIG)
    local forms = VRFW.table.raw(key, "m_SoccerFormationInfoList")
    local places = VRFW.table.raw(key, "m_SoccerFormPlacementInfoList")
    FORMATION_LISTS = { forms, places }
  end
  return FORMATION_LISTS[1], FORMATION_LISTS[2]
end

local function formation_places(id)
  local forms, places = formation_lists()
  local row
  for _, r in ipairs(forms) do
    if type(r.formId) == "number" and VRFW.ids.unsigned(r.formId) == id then
      row = r
      break
    end
  end
  if not row then
    fail("formation " .. VRFW.ids.hex_text(id) .. " not in formation_config")
  end
  local s = row.placementInfo
  if type(s) ~= "table" or type(s.start) ~= "number" or type(s.count) ~= "number" then
    fail("formation " .. VRFW.ids.hex_text(id) .. ": no placement slice")
  end
  local out = {}
  for k = s.start + 1, s.start + s.count do
    local p = places[k]
    if not p then
      break
    end
    if type(p.positionNo) ~= "number" then
      fail("placement without positionNo")
    end
    local class = position_class(type(p.positionId) == "number" and p.positionId or 0)
    local x, y = 0, 0
    if type(p.startPos) == "table" and type(p.startPos[1]) == "number" and type(p.startPos[2]) == "number" then
      x, y = VRFW.value.round(p.startPos[1] * 1000), VRFW.value.round(p.startPos[2] * 1000)
    end
    -- role: the place's positionId (formation_config), whose text [config.draft.roles] names (the pitch labels)
    out[floor(p.positionNo) % 256] = { pos = class, x = x, y = y,
      role = type(p.positionId) == "number" and floor(p.positionId) or -1 }
  end
  return out
end

local function slot_specs(decl, places)
  local members = {}
  for i, m in ipairs(decl.members) do
    members[i] = m
  end
  VRFW.lists.stable_sort(members, function(m)
    return m.slot
  end)
  local out = {}
  for _, m in ipairs(members) do
    if m.slot < STARTERS then
      local p = places[m.slot]
      if not p then
        fail("slot " .. m.slot .. ": no placement in the formation")
      end
      out[#out + 1] = { slot = m.slot, pos = p.pos, placeholder = m.card, x = p.x, y = p.y, role = p.role }
    else
      local pos = POS_ANY
      if m.slot == TeamConfig.COACH_SLOT then
        pos = STAFF.coach
      elseif TeamConfig.is_staff(m.slot) then
        pos = STAFF.manager
      end
      out[#out + 1] = { slot = m.slot, pos = pos, placeholder = m.card, x = 0, y = 0 }
    end
  end
  return out
end

-- one key per person (VRFW.persons: every version of one character), the card itself when it has no character
local function character_key(param, inf)
  if inf.base ~= 0 then
    return VRFW.persons.of_character(inf.base)
  end
  return param
end

local function eligible(squad, params, rule, st)
  local out = {}
  for k, m in ipairs(squad) do
    st.members = st.members + 1
    local slot, p = m[1], m[2]
    local inf = params[p]
    if TeamConfig.is_staff(slot) then
      st.staff = st.staff + 1
    elseif not inf then
      st.unknown = st.unknown + 1
    elseif rule.exclude[p] then
      st.excluded = st.excluded + 1
    elseif rule.left_out[p] then
      local why = rule.left_out[p]
      st.left_out[why] = (st.left_out[why] or 0) + 1
    elseif inf.card ~= nil and rule.special[inf.card] then
      st.special = st.special + 1
    elseif inf.pos < POS_GK or inf.pos > POS_DF then
      st.no_position = st.no_position + 1
    else
      out[#out + 1] = { p, k, m[3] }
    end
  end
  return out
end

-- the draftable cards in no Battle Bay squad (chara_param order, { param, k } as `eligible`), whatever mod adds them: every
-- card of a person (chara_gender male / female) with a position, no staff flag, no special card, no card `left_out`
-- gives nor [draft] exclude; a card of a person a squad lists is one more version of that person (one person per team:
-- picks.lua `candidates`)
local function unlisted(lists, params, order, rule)
  local listed = {}
  for _, list in ipairs(lists) do
    for _, e in ipairs(list) do
      listed[e[1]] = true
    end
  end
  local male, female = Shared.GENDER_MALE, Shared.GENDER_FEMALE
  local out = {}
  for k, p in ipairs(order) do
    if k % STEP_CARDS == 0 then VRFW.job.step() end
    local inf = params[p]
    if not listed[p] and (inf.gender == male or inf.gender == female) and not inf.coach
        and not inf.manager and not rule.exclude[p] and not rule.left_out[p] and not (inf.card ~= nil and rule.special[inf.card])
        and inf.pos >= POS_GK and inf.pos <= POS_DF then
      out[#out + 1] = { p, k, 0 }
    end
  end
  return out
end

local function by_position(a, b)
  if a.pos ~= b.pos then
    return a.pos < b.pos
  end
  return a.param < b.param
end

-- one entry per card of `lists` (its first squad gives the crest and the loadout row), every version of a person kept;
-- answers the entries and how many persons they hold
local function pool_from(lists, params, keys)
  local first, order = {}, {}
  for t, list in ipairs(lists) do
    for _, e in ipairs(list) do
      local p = e[1]
      if not first[p] then
        first[p] = { t, e[3] }
        order[#order + 1] = p
      end
    end
  end
  local out, persons, npersons = {}, {}, 0
  for k, p in ipairs(order) do
    if k % STEP_CARDS == 0 then VRFW.job.step() end
    local inf, f = params[p], first[p]
    local ch = keys[p] or p
    if not persons[ch] then
      persons[ch] = true
      npersons = npersons + 1
    end
    out[#out + 1] = { param = p, pos = inf.pos, chara = ch, element = inf.element, loadout = f[2], team = lists[f[1]].team }
  end
  table.sort(out, by_position)
  return out, npersons
end

-- how many persons of `list` ({ pos, chara } entries) each position has and how many in all, the persons of `skip`
-- (chara -> true) left out: a person with cards of two positions counts in both, once in all
local function persons_by_pos(list, skip)
  local seen, at_pos, by, total = {}, {}, {}, 0
  for _, p in ipairs(list) do
    if not (skip and skip[p.chara]) then
      local here = at_pos[p.pos]
      if not here then
        here = {}
        at_pos[p.pos] = here
      end
      if not here[p.chara] then
        here[p.chara] = true
        by[p.pos] = (by[p.pos] or 0) + 1
      end
      if not seen[p.chara] then
        seen[p.chara] = true
        total = total + 1
      end
    end
  end
  return by, total
end

-- every coach / manager card (chara_param order), no special card, no card `left_out` gives nor [draft] exclude
local function staff_from(params, keys, order, rule)
  local out = {}
  for _, p in ipairs(order) do
    local inf = params[p]
    local pos = (inf.coach and STAFF.coach) or (inf.manager and STAFF.manager) or nil
    if pos and not rule.exclude[p] and not rule.left_out[p] and not (inf.card ~= nil and rule.special[inf.card]) then
      out[#out + 1] = { param = p, pos = pos, chara = keys[p] or p, element = inf.element }
    end
  end
  table.sort(out, by_position)
  return out
end

local STATIC = nil
local function static_tables()
  if STATIC then
    return STATIC
  end
  STATIC = VRFW.derived("draft_pool_tables_5", nil, function()
    local places = formation_places(DECL.formation)
    local slots = slot_specs(DECL, places)
    VRFW.time.mark_step("draft pool: slots")
    local params, order = parse_params()
    VRFW.time.mark_step("draft pool: cards")
    local keys = {}
    for p, inf in pairs(params) do
      keys[p] = character_key(p, inf)
    end
    VRFW.time.mark_step("draft pool: persons")
    return { slots = slots, params = params, keys = keys, order = order }
  end)
  return STATIC
end

-- the cards the Draft never offers by their data, card -> why: "form" = the variant card of a served aura row of a
-- [draft] exclude_aura_types type (armour and miximax forms, aura_skill_config), else the reason VRFW.real_players
-- gives for a character that is no real player (no_face: the default face, no_player_body, no_profile); read once
local LEFT_OUT = nil
local function left_out(params, order)
  if LEFT_OUT then
    return LEFT_OUT
  end
  local out = {}
  if #CFG.exclude_aura_types > 0 then
    local ok, list = pcall(VRFW.character.select, { aura_variant = { aura_type = CFG.exclude_aura_types } })
    if not ok or type(list) ~= "table" then
      fail("[draft] exclude_aura_types: the aura variant cards are not readable (" .. tostring(list) .. ")")
    end
    for _, c in ipairs(list) do
      out[VRFW.ids.unsigned(c)] = "form"
    end
  end
  for k, p in ipairs(order) do
    if k % STEP_CARDS == 0 then VRFW.job.step() end
    local base = params[p].base
    if not out[p] and base ~= 0 then
      local real, why = VRFW.real_players.of_character(base)
      if real == false then
        out[p] = why
      end
    end
  end
  LEFT_OUT = out
  return out
end

local function index_players(pool)
  local by = {}
  for _, p in ipairs(pool.players) do
    by[p.param] = p
  end
  for _, p in ipairs(pool.staff or {}) do
    by[p.param] = by[p.param] or p
  end
  pool.by = by
end

-- The session's drafts take their players from `players` (a filtered or whole pool) from now on.
local function use_players(r, players)
  if r.pool.players ~= players then
    r.pool.players = players
    index_players(r.pool)
  end
end

-- the person of card `param` (VRFW.persons), the card itself when it has no character
local function person_of(param)
  return static_tables().keys[param] or param
end

-- The names the later parts of the Draft read.
Shared.position_class = position_class
Shared.formation_lists = formation_lists
Shared.formation_places = formation_places
Shared.slot_specs = slot_specs
Shared.eligible = eligible
Shared.pool_from = pool_from
Shared.unlisted = unlisted
Shared.persons_by_pos = persons_by_pos
Shared.person_of = person_of
Shared.staff_from = staff_from
Shared.static_tables = static_tables
Shared.left_out = left_out
Shared.index_players = index_players
Shared.use_players = use_players
