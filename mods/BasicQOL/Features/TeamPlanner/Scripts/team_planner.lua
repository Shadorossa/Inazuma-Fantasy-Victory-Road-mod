-- Team planner: cards planned in the empty slots of a squad («ghosts»), drawn faded in the team dock and the lineup
-- screen and placed by themselves when an owned copy the rarity rule accepts exists (docs/mods/basicqol.md, B5). The
-- menus reach it through the CMND_BASICQOL_TP_* commands (Features/TeamPlanner/team_planner.toml); the plans of a save slot are its
-- file team_planner.json (lib/team_plans.lua).
local Plans = require "lib/team_plans"
local Store = require "lib/template_store"

BasicQOL = BasicQOL or {}
BasicQOL.TeamPlanner = BasicQOL.TeamPlanner or {}
local TP = BasicQOL.TeamPlanner

local info, warn = VRFW.logger("team_planner")
local int, u32 = Plans.int, VRFW.ids.unsigned
local Memory = VRFW.memory
local read = Memory.read

-- options.toml [config.team_planner]: the rarity rule, the ghosts' alpha, how long the owned copies are kept, and how
-- many rows the plan bank writes at once.
local CONFIG = VRFW.config("team_planner", {})
-- Another mod sets values of the rule over the config with a BasicQOL.TeamPlanner declaration (a file or an embed).
local RULE_KIND = "BasicQOL.TeamPlanner"
local RULE, NOTES = VRFW.rarity_rule.from(VRFW.rarity_rule.with_declared(CONFIG, RULE_KIND), "options.toml [config.team_planner] and the " .. RULE_KIND .. " files")
for _, note in ipairs(NOTES) do warn(note) end
local GHOST_ALPHA = VRFW.config("team_planner.ghost_alpha", 0.45, 0.05, 1)
local OWNED_TTL_MS = VRFW.config("team_planner.owned_ttl_ms", 2000, 0, 60000)
local BANK_CHUNK = math.floor(VRFW.config("team_planner.bank_chunk", 2048, 1))

-- The character bank's list (Profiles structs.toml [struct.CardBankList]) and its capacity; nil when the profile lacks one.
local LIST, LIST_MISSING = VRFW.game.fields({ count = "CardBankList.Count", rows = "CardBankList.Rows", store = "CardBankList.Store",
  filter = "CardBankList.FilterState", capacity = "Card.BankListCapacity" })
-- A list row's size (its pointer, and its store entry: the handle, then the card param when the handle is 0).
local ROW_SIZE = 8
local PARAM_IN_ROW = 4
local STATE_BANK_PLAN = "BasicQOL.tp_bank_plan"
local SORT_HOOK, FILTER_FUNCTION = "BasicQOL.TpBankSort", "BasicQOL.TpBankFilter"

info("rule: " .. VRFW.rarity_rule.text(RULE))

-- ---------------------------------------------------------------- owned copies and the characters not owned

local owned_cache, owned_at = nil, nil

-- param -> { { h, rarity, level } ... } of the saved characters (kept OWNED_TTL_MS).
local function owned_index()
  local now = VRFW.now_ms()
  if owned_cache and owned_at and now - owned_at < OWNED_TTL_MS then return owned_cache end
  local index = {}
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle", "param", "level" })
  if ok and type(columns) == "table" then
    for n, handle in ipairs(columns.handle) do
      local h, p = int(handle), u32(columns.param[n])
      if h and h ~= 0 and p ~= 0 then
        local okr, record = pcall(VRFW.character.record, h)
        local rarity = (okr and type(record) == "table" and int(record.rarity)) or 0
        index[p] = index[p] or {}
        table.insert(index[p], { h = h, rarity = rarity, level = int(columns.level[n]) or 0 })
      end
    end
  else
    warn("saved characters not read (" .. tostring(columns) .. ")")
  end
  owned_cache, owned_at = index, now
  return index
end

-- The normal card of every character that has a series, in the catalogue's order: { { base, param } }.
local function plannable()
  return VRFW.derived("basicqol_team_planner_cards", VRFW.rarity_rule.text(RULE), function()
    local cards, n = VRFW.rarity_rule.normal_cards(RULE)
    local Catalogue = VRFW.catalogue
    local out = {}
    for base, param in pairs(cards) do
      local rank = Catalogue.character_rank(base)
      if rank < Catalogue.NO_RANK then out[#out + 1] = { base, param, rank } end
    end
    table.sort(out, function(a, b)
      if a[3] ~= b[3] then return a[3] < b[3] end
      return a[1] < b[1]
    end)
    info(string.format("plannable: %d character(s) of a series (of %d with a normal card)", #out, n))
    return out
  end)
end

local base_of = nil   -- chara_param id -> chara_base (game data, read once)
local function param_bases()
  if base_of then return base_of end
  base_of = {}
  for _, row in ipairs(VRFW.table.rows("character/chara_param")) do
    if type(row[1]) == "number" and type(row[2]) == "number" then base_of[u32(row[1])] = u32(row[2]) end
  end
  return base_of
end

-- The normal card of every plannable character the save has no copy of (any card of him), in the catalogue's order.
local function not_owned_params()
  local bases = param_bases()
  local have = {}
  for p in pairs(owned_index()) do
    local b = bases[p]
    if b then have[b] = true end
  end
  local out = {}
  for _, entry in ipairs(plannable()) do
    if not have[entry[1]] then out[#out + 1] = entry[2] end
  end
  return out
end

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

-- Version 1 keyed a dock squad by bank page and team set: page 0 goes to the template its dock holds now, the squads of
-- other pages are dropped (their banks are gone).
local function rekey_old(f)
  local plans, moved, dropped = {}, 0, 0
  for k, squad in pairs(f.plans) do
    local page, set, ty = Plans.parse_squad_key(k)
    local template = page == 0 and BasicQOL.TemplateOfDock(set) or nil
    if template then
      plans[Plans.squad_key(template, 0, ty)] = squad
      moved = moved + 1
    elseif page == 0 then
      plans[k] = squad
    else
      dropped = dropped + 1
    end
  end
  f.plans, f.version, f.dirty = plans, Plans.FILE_VERSION, true
  info(string.format("slot %d: plans keyed by team template (%d dock squad(s), %d of old bank pages dropped)", f.slot, moved, dropped))
end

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
  if store and store.version == Plans.OLD_VERSION and BasicQOL.TemplateOfDock(Store.FIRST_DOCK) then rekey_old(store) end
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
  for _, c in ipairs(VRFW.rarity_rule.candidates(RULE, owned_index()[param])) do parts[#parts + 1] = tostring(c.h) end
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
  owned_cache = nil
  commit("assigned")
  return true
end

--- CMND_BASICQOL_TP_PENDING () -> "set:type,..." of the squads in a team set that hold plans.
function TP.Pending()
  local f = ensure_store()
  if not f then return "" end
  return Plans.pending_text(f, docked_sets())
end

-- ---------------------------------------------------------------- the plan bank

local plan = { on = false, list = nil, owned = 0, total = 0, params = nil, logged = nil }

local function row_ptr(list, i)
  return Memory.read_pointer(list + LIST.rows + i * ROW_SIZE)
end

local function row_handle(list, i)
  local row = row_ptr(list, i)
  return row and read("u32", row) or nil
end

-- Before the bank sorts its list again: the rows of characters not owned leave it (they are added after the sort).
VRFW.on("hook:" .. SORT_HOOK, function(ev)
  local list = ev.args[1]
  if not plan.on or plan.list ~= list or plan.total <= plan.owned then return nil end
  if read("u32", list + LIST.count) == plan.total and row_handle(list, plan.owned) == 0 then
    Memory.write("u32", list + LIST.count, plan.owned)
  end
  plan.total = 0
  return nil
end)

-- Writes `rows` (store words) and `ptrs` (row pointers) ending at row `n`: true when written.
local function write_rows(list, n, rows, ptrs)
  if #ptrs == 0 then return true end
  local first = n - #ptrs
  local ok = Memory.write_array("u32", list + LIST.store + first * ROW_SIZE, rows)
    and Memory.write_array("u64", list + LIST.rows + first * ROW_SIZE, ptrs)
  if not ok then warn("plan bank: rows not written: the list keeps its owned cards") end
  return ok
end

-- After the bank sorted its list: every character not owned the bank's filter lets through is added after the owned cards.
VRFW.on("hook:" .. SORT_HOOK .. ":post", function(ev)
  local list = ev.args[1]
  if not plan.on or not plan.params then return nil end
  if plan.list == nil then
    plan.list = list   -- the first list the open bank sorts is its list
  elseif plan.list ~= list then
    return nil
  end
  local n = read("u32", list + LIST.count)
  local buf = Memory.buffer("basicqol_tp_bank_param", ROW_SIZE)
  if not n or n >= LIST.capacity or buf == nil then return nil end
  local owned, filter = n, list + LIST.filter
  local rows, ptrs = {}, {}
  for _, p in ipairs(plan.params) do
    if n >= LIST.capacity then break end
    Memory.write("u32", buf, p)
    local okc, pass = pcall(VRFW.call, FILTER_FUNCTION, list, 0, buf, filter)
    if okc and (pass == true or pass == 1) then
      rows[#rows + 1] = 0
      rows[#rows + 1] = p
      ptrs[#ptrs + 1] = list + LIST.store + n * ROW_SIZE
      n = n + 1
      if #ptrs >= BANK_CHUNK then
        if not write_rows(list, n, rows, ptrs) then return nil end
        rows, ptrs = {}, {}
      end
    end
  end
  if not write_rows(list, n, rows, ptrs) then return nil end
  Memory.write("u32", list + LIST.count, n)
  plan.owned, plan.total = owned, n
  local counts = owned .. ":" .. (n - owned)
  if plan.logged ~= counts then
    plan.logged = counts
    info(string.format("plan bank: %d owned card(s) + %d character(s) not owned listed (of %d)%s", owned, n - owned,
      #plan.params, n >= LIST.capacity and ", the list is full" or ""))
  end
  return nil
end)

--- CMND_BASICQOL_TP_BANK_PLAN (on) -> on: the number of characters not owned the bank lists; off: 0.
function TP.BankPlan(on)
  if on ~= true then
    if plan.on then
      plan.on = false
      pcall(VRFW.state.set, STATE_BANK_PLAN, 0)
      info("plan bank: off")
    end
    plan.list, plan.owned, plan.total, plan.params, plan.logged = nil, 0, 0, nil, nil
    return 0
  end
  if LIST == nil then
    warn("plan bank: the game profile has no " .. tostring(LIST_MISSING) .. ": the bank lists only owned cards")
    return false
  end
  owned_cache = nil
  plan.params = not_owned_params()
  plan.list, plan.owned, plan.total, plan.logged = nil, 0, 0, nil
  plan.on = true
  pcall(VRFW.state.set, STATE_BANK_PLAN, 1)
  if not VRFW.is_on(SORT_HOOK) or not VRFW.is_on(FILTER_FUNCTION) then
    warn("plan bank: hook " .. SORT_HOOK .. " / function " .. FILTER_FUNCTION .. " off: the bank lists only owned cards")
  end
  info(string.format("plan bank: on, %d character(s) not owned", #plan.params))
  return #plan.params
end

--- CMND_BASICQOL_TP_BANK_ENTRY (row) -> the card param of that row of the plan list when not owned, else 0.
function TP.BankEntry(i)
  i = int(i)
  local list = plan.list
  if not plan.on or not list or not i or i < plan.owned or i >= plan.total then return 0 end
  local row = row_ptr(list, i)
  if not row or read("u32", row) ~= 0 then return 0 end
  return read("u32", row + PARAM_IN_ROW) or 0
end
