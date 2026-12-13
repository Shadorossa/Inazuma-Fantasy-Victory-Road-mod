-- vrfw: memory_kb = 65536
-- BasicQOL's scripts of the technique preview (docs/mods/basicqol.md).
-- Technique preview: reads skill, chara_base and chara_model / chara_body at load; a query reads the active squad.

BasicQOL = BasicQOL or {}
BasicQOL.TechPreview = BasicQOL.TechPreview or {}
local TP = BasicQOL.TechPreview
local ActiveSquad = require "lib/active_squad"

local info, warn = VRFW.logger("tech_preview")

local Id = VRFW.ids
local u32, hex = Id.unsigned, Id.hex_text

-- Technique preview: the cut-in of a special move, played with a squad player from the ability list
-- (graft basicqol_tech_preview, Features/TechPreview/Patches/all/400_basicqol_tech_preview.lua). Every value is options.toml [config.tech_preview].
local cfg = VRFW.config("tech_preview")
local REQUIRED = { "lineup", "positions", "opponent_positions", "prefer_learners", "need_any_menu", "off_with_menus", "hide_menus", "bar_menus",
  "bar_layers", "list_layers", "carrier_menu", "carrier_layer", "backdrop", "fade_s", "bgm_fade_s",
  "cast_layer", "model_wait_seconds", "max_seconds", "back_skips" }
do
  local missing = {}
  for _, k in ipairs(REQUIRED) do
    if type(cfg) ~= "table" or cfg[k] == nil then
      missing[#missing + 1] = k
    end
  end
  if #missing > 0 then
    warn("options.toml [config.tech_preview] lacks " .. table.concat(missing, ", ") .. ": no preview")
    cfg = nil
  end
end

-- the rows of a served table with only the `columns` this script reads, or nil and the error
local function table_rows(path, columns)
  local ok, rows = pcall(VRFW.table.rows, path, columns)
  if ok and type(rows) == "table" then return rows end
  return nil, rows
end

-- The move kind (a word of [move_kinds], VRFW.move_kinds) of the moves that are carried and never performed (Talents):
-- a row copied from a match move keeps its event_id_name, but no cut-in ever plays for it, so it has no preview.
local CARRIED_KIND = "passive"

local MOVES = nil     -- skill id -> { event, category, players }: the moves that can be previewed (the one rule)
local function moves()
  if MOVES then return MOVES end
  MOVES = {}
  local rows, err = table_rows("skill/skill", { "skill_id", "event_id_name", "category", "partner_type" })
  if not rows then
    warn("skill/skill not readable: " .. tostring(err) .. " (no preview)")
    return MOVES
  end
  local carried = VRFW.move_kinds.moves_of_kind(CARRIED_KIND)
  local n, skipped = 0, 0
  for _, r in ipairs(rows) do
    local ev, id = r.event_id_name, u32(r.skill_id)
    if carried[id] then
      skipped = skipped + 1
    elseif type(ev) == "string" and ev ~= "" then
      MOVES[id] = { event = ev, category = tonumber(r.category) or 0, players = tonumber(r.partner_type) or 0 }
      n = n + 1
    end
  end
  info(n .. " moves with a cut-in (skill/skill event_id_name), " .. skipped .. " carried move(s) (kind "
    .. CARRIED_KIND .. ") left out")
  return MOVES
end

-- does card `param` learn move `skill`?
local function learns(param, skill)
  return ActiveSquad.learn_level(param, skill) ~= nil
end

local MODEL_BODY = nil   -- chara_model id -> rig 1-4
local MODEL_IDS = nil    -- chara_model id (crc32 "mdl_" .. model name) -> true (every row: the ball and keshins too)
local function rig_of_path(p)
  local d = tostring(p or ""):match("c000(%d)01")
  local n = tonumber(d)
  if n and n >= 1 and n <= 4 then return n end
  return nil
end
local function model_bodies()
  if MODEL_BODY and MODEL_IDS then return MODEL_BODY end
  MODEL_BODY, MODEL_IDS = {}, {}
  local by_body = {}
  for _, b in ipairs(table_rows("character/chara_body", { "id", "skeleton_path" }) or {}) do by_body[u32(b.id)] = rig_of_path(b.skeleton_path) end
  local models, err = table_rows("character/chara_model", { "id", "body", "skeleton_path" })
  if models then
    for _, m in ipairs(models) do
      MODEL_BODY[u32(m.id)] = by_body[u32(m.body)] or rig_of_path(m.skeleton_path)
      MODEL_IDS[u32(m.id)] = true
    end
  else
    warn("character/chara_model not readable: " .. tostring(err) .. " (body rig 1 for everyone)")
  end
  return MODEL_BODY
end

local BASE_MODEL = nil   -- chara_base id -> chara_model id
local function base_model(base)
  if not BASE_MODEL then
    BASE_MODEL = {}
    for _, r in ipairs(table_rows(VRFW.catalogue.CHARA_TABLE, { "id", "model" }) or {}) do
      local id = u32(r.id)
      if id ~= 0 and BASE_MODEL[id] == nil then BASE_MODEL[id] = u32(r.model) end
    end
  end
  return BASE_MODEL[u32(base)]
end

-- Position 1 (GK) of chara_param: the keeper's role, who wears the keeper version of the kit.
local KEEPER = 1

-- A field player of the squad: never a coach or manager (owner 2026-12-07: the preview casts only field players),
-- with a character and a field position (1 GK .. 4 DF).
local function field(m)
  return not m.staff and m.base ~= nil and m.position >= 1 and m.position <= 4
end

-- the squad's field players, squad order
local function field_members(members)
  local out = {}
  for _, m in ipairs(members or {}) do
    if field(m) then out[#out + 1] = m end
  end
  return out
end

local function starter(m)
  return m.slot < math.max(1, cfg.lineup)
end

-- A learner test of move `skill` (always false without prefer_learners), each card asked once.
local function learner_test(skill)
  local known = {}
  return function(m)
    if not cfg.prefer_learners then return false end
    if known[m.param] == nil then known[m.param] = learns(m.param, skill) == true end
    return known[m.param]
  end
end

-- The first field player for a seat of position `want` that `ok` accepts, by passes: starters at the position who learn
-- the move, starters who learn it, starters at the position, bench at the position (learners first), any starter, any
-- field player. Answers the member and the pass, or nil.
local function pick(members, want, knows, ok)
  local passes = {
    { "starter, position + learns it", function(m) return starter(m) and m.position == want and knows(m) end },
    { "starter, learns it", function(m) return starter(m) and knows(m) end },
    { "starter at the position", function(m) return starter(m) and m.position == want end },
    { "bench, position + learns it", function(m) return m.position == want and knows(m) end },
    { "bench at the position", function(m) return m.position == want end },
    { "a starter", function(m) return starter(m) end },
    { "a field player", function() return true end },
  }
  for _, p in ipairs(passes) do
    for _, m in ipairs(members) do
      if (ok == nil or ok(m)) and p[2](m) then return m, p[1] end
    end
  end
  return nil, "no field player in the active squad"
end

local last_logged = nil

-- CMND_BASICQOL_TECH_PREVIEW(skill) -> ok (0 / 1), event, performer handle, chara name, body (1-4), category, why
function TP.Plan(skill)
  skill = u32(skill)
  local function no(why)
    if last_logged ~= skill then
      last_logged = skill
      VRFW.debug("tech_preview: move " .. hex(skill) .. ": no preview (" .. why .. ")")
    end
    return 0, "", 0, "", 0, 0, why
  end
  if cfg == nil then return no("options.toml [config.tech_preview] incomplete") end
  if skill == 0 then return no("no move") end
  local mv = moves()[skill]
  if not mv then return no("not a special move with a cut-in") end
  local want = tonumber(cfg.positions[tostring(mv.category)]) or 0
  local members, why = ActiveSquad.members()
  if not members then return no(why) end
  local m, how = pick(field_members(members), want, learner_test(skill))
  if not m then return no(how) end
  local okc, ch = pcall(VRFW.character.character, m.base)
  local name = okc and type(ch) == "table" and ch.name or nil
  if type(name) ~= "string" or name == "" then return no("the performer's character has no name") end
  local body = model_bodies()[base_model(m.base) or 0] or 1
  if last_logged ~= skill then
    last_logged = skill
    VRFW.debug("tech_preview: " .. string.format("move %s: %s (category %d, %d player(s)) by %s (card %s, slot %d, position %d: %s), body %d",
      hex(skill), mv.event, mv.category, math.max(1, mv.players), name, hex(m.param), m.slot, m.position, how, body))
  end
  return 1, mv.event, m.hdl, name, body, mv.category, how
end

-- a squad member as a cast member in a seat of position `want`: its handle, model name (the event's model argument),
-- body rig and whether it wears the keeper version of the kit (the seat is the keeper's), or nil
local function member(m, want)
  local okc, ch = pcall(VRFW.character.character, m.base)
  local name = okc and type(ch) == "table" and ch.name or nil
  if type(name) ~= "string" or name == "" then return nil end
  return { hdl = m.hdl, name = name, body = model_bodies()[base_model(m.base) or 0] or 1, keeper = want == KEEPER }
end

-- the position of opponent seat `i` (1-based) for a move of `category`: options.toml [config.tech_preview]
-- opponent_positions, the list's last entry for the seats past it (0 = none wanted)
local function opponent_position(category, i)
  local list = cfg.opponent_positions[tostring(category)]
  if type(list) ~= "table" or #list == 0 then return 0 end
  return tonumber(list[math.min(i, #list)]) or 0
end

-- CMND_BASICQOL_TECH_PREVIEW_CAST(skill, performer handle, player seats, opponent seats, by-name models "a,b") ->
-- { set, keeper, partners = { member… }, opponents = { member… }, named = { model name… } }: field players of the
-- active squad only (never a coach or manager). `set` = the squad's logical team set (its kit), `keeper` = the
-- performer wears the keeper kit. Partners: the performer's chosen combo partners first (BasicQOL.ComboGet), then
-- players at the performer's position (learners of the move first); opponents: per seat, players at the seat's position
-- (opponent_positions: a keeper for the keeper's seat, a defender for a blocker); the models the event loads by name
-- that are character models (the ball, keshins), which a menu can hold.
function TP.Cast(skill, performer, players, opponents, named)
  skill, performer = u32(skill), u32(performer)
  local all = ActiveSquad.members()
  local out = { set = -1, keeper = false, partners = {}, opponents = {}, named = {} }
  local mv = moves()[skill]
  if cfg == nil or not all or not mv then return out end
  out.set = ActiveSquad.set() or -1
  local want = tonumber(cfg.positions[tostring(mv.category)]) or 0
  out.keeper = want == KEEPER
  local members = field_members(all)
  local used = { [performer] = true }
  local by_hdl = {}
  for _, m in ipairs(members) do by_hdl[u32(m.hdl)] = m end
  local function free(m) return not used[u32(m.hdl)] end
  -- seats member `m` (asked once: one with no name is not asked again)
  local function take(list, m, seat)
    if not m or not free(m) then return end
    used[u32(m.hdl)] = true
    list[#list + 1] = member(m, seat)
  end
  local want_partners = math.max(0, (tonumber(players) or 0) - 1)
  if want_partners > 0 and type(BasicQOL.ComboGet) == "function" then
    local res = table.pack(pcall(BasicQOL.ComboGet, performer, skill))
    if res[1] and res[2] == true then
      for i = 3, res.n do
        if #out.partners < want_partners then take(out.partners, by_hdl[u32(res[i] or 0)], want) end
      end
    end
  end
  local knows = learner_test(skill)
  while #out.partners < want_partners do
    local m = pick(members, want, knows, free)
    if not m then break end
    take(out.partners, m, want)
  end
  local none = function() return false end
  local seats = tonumber(opponents) or 0
  while #out.opponents < seats do
    local seat = opponent_position(mv.category, #out.opponents + 1)
    local m = pick(members, seat, none, free)
    if not m then break end
    take(out.opponents, m, seat)
  end
  model_bodies()
  for name in tostring(named or ""):gmatch("[^,]+") do
    -- a chara_model row id is crc32 of "mdl_" .. the model name (b000001 -> 0xFD30941C), not of the name itself (until
    -- 2026-12-06 the ball was looked up by crc32 "b000001" and never kept: owner test train31)
    if MODEL_IDS[u32(VRFW.crc32("mdl_" .. name))] then out.named[#out.named + 1] = name end
  end
  return out
end

local function crcs(list)
  local out = {}
  for i, s in ipairs(list or {}) do out[i] = VRFW.crc32(s) end
  return out
end

-- CMND_BASICQOL_TECH_PREVIEW_CFG() -> the menu side's tunables
function TP.Config()
  if cfg == nil then
    return nil
  end
  return {
    need_any = crcs(cfg.need_any_menu), off_with = crcs(cfg.off_with_menus), hide = crcs(cfg.hide_menus),
    bar_menus = crcs(cfg.bar_menus), bar_layers = crcs(cfg.bar_layers), list_layers = crcs(cfg.list_layers),
    carrier = VRFW.crc32(cfg.carrier_menu), carrier_layer = VRFW.crc32(cfg.carrier_layer),
    cast_layer = VRFW.crc32(cfg.cast_layer),
    backdrop = cfg.backdrop ~= "" and VRFW.crc32(cfg.backdrop) or 0,
    fade_s = cfg.fade_s, bgm_fade_s = cfg.bgm_fade_s,
    model_wait_s = cfg.model_wait_seconds, max_s = cfg.max_seconds,
    back_skips = cfg.back_skips and 1 or 0,
  }
end

do
  local ok, e = pcall(function()
    local t = VRFW.derived("tech_preview_tables", nil, function()
      moves(); model_bodies(); base_model(0)
      return { moves = MOVES, model_body = MODEL_BODY, model_ids = MODEL_IDS, base_model = BASE_MODEL }
    end)
    MOVES, MODEL_BODY, MODEL_IDS, BASE_MODEL = t.moves, t.model_body, t.model_ids, t.base_model
  end)
  if not ok then
    warn("tables not read at load (" .. tostring(e) .. "): read when a card asks")
    MOVES, MODEL_BODY, MODEL_IDS, BASE_MODEL = nil, nil, nil, nil
  end
end
info("ready")
