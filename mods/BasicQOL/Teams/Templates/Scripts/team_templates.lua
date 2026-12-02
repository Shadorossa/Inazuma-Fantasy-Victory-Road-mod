-- Team templates: one list 1..count per save slot; the game's 11 docks hold 11 of them, the others are stored with the
-- slot (team_templates.bin, staged with the game's save). The menus reach it through the CMND_BASICQOL_TEMPLATE_* commands
-- (Teams/Templates/team_templates.toml) and VRFW.team_templates (docs/mods/basicqol.md, B4).
local B = VRFW.bytes
local S = require "lib/template_store"

BasicQOL = BasicQOL or {}
BasicQOL.TeamTemplates = BasicQOL.TeamTemplates or {}
local TT = BasicQOL.TeamTemplates

local band = bit32.band
local C = S.code
local int = VRFW.value.integer

local BLOB, BEST = "team_templates.bin", "team_templates.best.bin"
-- The words of the team set a one-match rival replaced, kept until the set is put back.
local RIVAL_DOC = "team_templates.rival"
local RIVAL_SET = S.LAST_DOCK + 1
-- The states this script answers, and the framework party service's count of every Party.Load.
local STATE_COUNT, STATE_ACTIVE, STATE_LOADS = "BasicQOL.team_templates.count", "BasicQOL.team_templates.active",
  VRFW.party.LOADS_KEY
local LOADOUT_KEY_PREFIX = "BasicQOL.template:"
-- Slot events read back after a start, so a switch made while the script loaded is not missed.
local EVENT_LOOKBACK = 64

local info, warn, err = VRFW.logger("team_templates")
-- The TeamInfo fields a template card reads (Profiles structs.toml).
local CARD_FIELDS = VRFW.game.fields({ formation = "TeamInfo.Formation", uniform = "TeamInfo.Uniform", emblem = "TeamInfo.Emblem",
  captain = "TeamInfo.CaptainHandle", tactics = "TeamInfo.Tactics", position = "TeamSetMember.Position" })
-- The last member position of the lineup a card lists (the coach and managers after it are left out).
local LAST_LINEUP_POSITION = 18
local read_memory, game_global = VRFW.memory.read, VRFW.game.global

-- options.toml [config.team_templates]: how many templates, and the modes that keep the game's docks only.
local COUNT = S.clamp_count(VRFW.config("team_templates.count", S.MAX_COUNT, S.MIN_COUNT, S.MAX_COUNT), S.MAX_COUNT)
local BLOCKED_MODES = {}
for _, mode in ipairs(VRFW.config("team_templates.blocked_modes", {})) do
  if type(mode) == "string" then BLOCKED_MODES[#BLOCKED_MODES + 1] = mode end
end

-- The stable id of each template per slot: { version, next, ids = { [template number] = id } }. A new team gets a new id,
-- so what is kept for a team (VRFW.team_loadout) never passes to the team that replaces it.
local IDS = VRFW.save.doc.new("template_ids.json", {
  version = 1,
  stage = true,
  log = "team_templates",
  default = function() return { version = 1, next = 1, ids = {} } end,
  decode = function(d)
    d.ids = type(d.ids) == "table" and d.ids or {}
    d.next = int(d.next, 1)
    d.version = 1
    return d
  end,
})

local function keep_ids(doc, slot)
  local ok, why = IDS:put(doc, slot)
  if not ok then warn("slot " .. slot .. ": template ids not kept (" .. tostring(why) .. ")") end
end

-- The id of template `n` in `slot` (`fresh` gives it a new one) and whether it is new; nil when the slot has no
-- document. `later` leaves the write to the caller (keep_ids).
local function template_id(slot, n, fresh, later)
  local doc = IDS:get(slot)
  if type(doc) ~= "table" then return nil end
  local k = tostring(n)
  local id = int(doc.ids[k], nil)
  if id ~= nil and not fresh then return id, false end
  id = math.max(int(doc.next, 1), 1)
  doc.next, doc.ids[k] = id + 1, id
  if not later then keep_ids(doc, slot) end
  return id, true
end

-- The logical -> physical team set table, read once the game answers for every set.
local remap
local function set_table()
  if remap then return remap end
  local t, seen = {}, {}
  for l = 0, S.SET_COUNT - 1 do
    local p = VRFW.squads.physical_index(l)
    if p == nil or seen[p] then return nil end
    seen[p] = true
    t[l] = p
  end
  remap = t
  return t
end

local function party_ptr()
  if not set_table() then return nil end
  return game_global("BasicQOL.TemplateParty")
end

local function active_slot()
  local ok, s = pcall(VRFW.slots.active)
  if ok and type(s) == "number" then return s end
  return 1
end

-- True in a blocked mode, false outside them, nil while no mode answers.
local function blocked_mode()
  local known = false
  for _, m in ipairs(BLOCKED_MODES) do
    local ok, v = pcall(VRFW.state, "mode.is." .. m)
    if ok and type(v) == "number" then
      if v == 1 then return true end
      known = true
    end
  end
  if known or #BLOCKED_MODES == 0 then return false end
  return nil
end

local function usable(slot)
  return slot >= 2 and blocked_mode() == false
end

-- True while the game writes a save, nil when it does not answer.
local function job_pending()
  local backup = game_global("BasicQOL.TemplateGameDataBackup")
  if not backup then return nil end
  local ok, r = pcall(VRFW.call, "BasicQOL.TemplateJobPending", backup)
  if not ok or type(r) ~= "number" then return nil end
  return band(r, 0xFF) ~= 0
end

local function set_base(party)
  local t = set_table()
  local data = party and read_memory("ptr", party + S.PARTY_SET_DATA)
  if not t or not data then return nil end
  return data, t
end

-- The words of one logical team set; nil when not readable.
local function read_set(data, t, logical)
  local a = VRFW.memory.read_array("u32", data + t[logical] * S.SET_SIZE, S.WPD)
  return type(a) == "table" and a or nil
end

-- The 11 live docks as one word list; nil when not readable.
local function live_docks(party)
  local data, t = set_base(party)
  if not data then return nil end
  local w, n = {}, 0
  for d = 0, S.DOCKS - 1 do
    local a = read_set(data, t, S.FIRST_DOCK + d)
    if not a then return nil end
    for i = 1, S.WPD do
      n = n + 1
      w[n] = a[i]
    end
  end
  return w
end

-- The param and get order of a live character handle; nil when it has no record.
local function ident(h)
  local ok, r = pcall(VRFW.character.record, h)
  if ok and type(r) == "table" then return r.param or 0, r.get_order or 0 end
  return nil
end

-- A stored template may hold a shadow record (a card's second appearance in a team, docs/framework/shadow-records.md):
-- shadows live in memory only, so after a load its handle names no one. Each such member of set 0 of `w` gets a shadow
-- of the card `idents` recorded for its place again (VRFW.shadows.again), its handle replaced in the member list and in
-- the team fields (captain, aura places); a card no longer in the bank leaves the place for validate to empty, so the
-- team stays whole or loses that appearance cleanly. Answers how many came back.
local function shadows_again(w, idents)
  local Shadows = VRFW.shadows
  if Shadows == nil then return 0 end
  local back = 0
  for t = 0, S.TEAMS - 1 do
    for k = 0, S.MEMBERS - 1 do
      local h = S.member_handle(w, 0, t, k)
      if h ~= 0 and Shadows.is_shadow(h) then
        local off = (t * S.MEMBERS + k) * 8
        local par, ord = B.read_word(idents, off) or 0, B.read_word(idents, off + 4) or 0
        local shadow, why = nil, "the template names no card for the place"
        if par ~= 0 and ord ~= 0 then shadow, why = Shadows.again(h, par, ord) end
        if shadow == nil then
          warn(string.format("template team %d place %d: the shadow record %08X does not come back (%s): the place is emptied", t, k, h, tostring(why)))
        elseif shadow ~= h then
          w[S.wi(0, S.member_off(t, k))] = shadow
          S.replace_team_field(w, 0, t, h, shadow)
          back = back + 1
        else
          back = back + 1
        end
      end
    end
  end
  return back
end

-- The docks (0-based) the vs, esports and tournament active team sets point at.
local function active_docks(party)
  local out = {}
  for i = 0, 2 do
    local v = read_memory("u8", party + S.ACTIVE_OFF + i)
    if v == nil then return nil end
    if v >= S.FIRST_DOCK and v <= S.LAST_DOCK then out[v - S.FIRST_DOCK] = true end
  end
  return out
end

-- Sets or clears the dock bit of the members of the flagged teams of logical set `l`; nil, or why it failed.
local function organized_bits(set, l, on)
  for tm = 0, S.FLAG_TEAMS - 1 do
    for k = 0, S.MEMBERS - 1 do
      local ok, e = VRFW.squads.set_organized(set + S.member_off(tm, k), l, on)
      if not ok then return string.format("SetOrganizedFlagBit set %d team %d: %s", l, tm, tostring(e)) end
    end
  end
  return nil
end

-- Writes logical set `l` from the words of `w` after `base`, the way the game swaps a team set.
local function write_set(data, t, l, w, base)
  local set = data + t[l] * S.SET_SIZE
  local e = organized_bits(set, l, false)
  if e then return false, e end
  local ok, e2 = pcall(function()
    local cur = VRFW.memory.read_array("u32", set, S.TEAM_WORDS)
    if type(cur) ~= "table" then error("TeamInfo not readable") end
    for i = 0, S.TEAM_WORDS - 1 do
      local v = w[base + i + 1]
      if cur[i + 1] ~= v then VRFW.memory.write("u32", set + i * 4, v) end
    end
  end)
  if not ok then return false, string.format("TeamInfo copy set %d: %s", l, tostring(e2)) end
  e = organized_bits(set, l, true)
  if e then return false, e end
  for tm = 0, S.TEAMS - 1 do
    local ok3, e3 = VRFW.squads.recount(set + tm * S.TEAM_SIZE)
    if not ok3 then return false, string.format("RecountTeamInfo set %d team %d: %s", l, tm, tostring(e3)) end
  end
  return true
end

-- The 20-byte key of this build, false when the build has none (files are then read whatever build wrote them).
local store_key_bytes
local function store_key()
  if store_key_bytes ~= nil then return store_key_bytes or nil end
  local ok, hex = pcall(VRFW.build.store_key)
  store_key_bytes = (ok and type(hex) == "string" and #hex == 40) and B.from_hex_text(hex) or false
  if not store_key_bytes then warn("the build's store key is not available: template files are read whatever build wrote them") end
  return store_key_bytes or nil
end

local SS = {
  state = nil,           -- the template state of the running game (lib/template_store)
  gen = 0,
  dirty = false,         -- `state` differs from the file on disk
  restage = false,
  new_game = {},         -- [slot] = a new game not handled yet
  cleared = {},          -- [slot] = a new game cleared every stored template (the next stage may drop them)
  ev_seen = 0,           -- slot events read
  loads_seen = nil,
  came_back = false,
  committed = nil,
  best = {},             -- [slot] = stored templates of team_templates.best.bin (-1 = none)
  staged = nil,          -- { slot, bytes, st, cleared, gen, best }
  pins = {},             -- [owner] = the template a screen or mode keeps in its dock
  rival_pending = false, -- a rival is in its team set and its match has not started
  rival_playing = false, -- the match of a rival is running
  rival_checked = nil,   -- the slot whose rival record was checked after a load
}

do
  local ok, seq = pcall(VRFW.slots.event_seq)
  if ok and type(seq) == "number" then SS.ev_seen = math.max(0, seq - EVENT_LOOKBACK) end
end

local loads_warned = false
local function loads_now()
  local ok, v = pcall(VRFW.state, STATE_LOADS)
  if ok and type(v) == "number" then return v end
  if not loads_warned then
    loads_warned = true
    warn("game_state " .. STATE_LOADS .. " is not answered: a switch back into a slot is taken as a load")
  end
  return nil
end

local reset_loads = nil
VRFW.on("game:reset", function()
  reset_loads = loads_now()
  return nil
end)

-- True while the docks are the ones a reset left, until the next Party.Load.
local function docks_from_reset()
  if reset_loads == nil then return false end
  if loads_now() ~= reset_loads then
    reset_loads = nil
    return false
  end
  return true
end

local function changed()
  SS.gen = SS.gen + 1
  SS.dirty = true
end

local function forget_slot(slot)
  if SS.state and SS.state.slot == slot then
    SS.state, SS.dirty, SS.restage = nil, false, false
  end
  if SS.committed and SS.committed.slot == slot then SS.committed = nil end
  if SS.staged and SS.staged.slot == slot then SS.staged = nil end
  SS.best[slot] = nil
end

local function on_saved(slot)
  local s = SS.staged
  if not s or s.slot ~= slot then return end
  SS.committed = { slot = slot, bytes = s.bytes, st = s.st, strict = true }
  if s.best then SS.best[slot] = s.best end
  if s.cleared then SS.cleared[slot] = nil end
  if SS.state and SS.state.slot == slot and SS.gen == s.gen then SS.dirty = false end
  SS.staged = nil
  info(string.format("templates of slot %d committed with the game's save (%d bytes, stored %d)", slot, #s.bytes, S.stored_count(s.st)))
end

-- Reads the slot events not seen yet.
local function poll()
  local okq, seq = pcall(VRFW.slots.event_seq)
  if not okq or type(seq) ~= "number" then return end
  while SS.ev_seen < seq do
    SS.ev_seen = SS.ev_seen + 1
    local ok, kind, a, b = pcall(VRFW.slots.event, SS.ev_seen)
    if not ok or not kind then
      warn("slot event #" .. SS.ev_seen .. " is gone (ring full): ignored, templates kept")
    elseif kind == "new_game" then
      info("a new game in slot " .. a .. ": its next use starts with the 11 docks only")
      forget_slot(a)
      SS.new_game[a] = true
    elseif kind == "saved" then
      on_saved(a)
    elseif kind == "switched" then
      if SS.staged and SS.staged.slot == b then
        SS.staged = nil
        if SS.state and SS.state.slot == b and SS.dirty then SS.restage = true end
      end
      if SS.state and SS.state.slot == a then SS.came_back = true end
    elseif kind == "deleted" or kind == "reset" then
      forget_slot(a)
    elseif kind == "copied" then
      forget_slot(b)
    end
  end
end

local no_file_logged = {}
-- The template state stored for `slot`; a fresh one when there is none or it is rejected (the file is left as it is).
local function read_file(slot, party, unloaded)
  SS.best[slot] = nil
  if slot < 2 then return S.fresh(slot, COUNT) end
  local best = VRFW.save.doc.read_text(BEST, slot)
  local bst = type(best) == "string" and S.decode(best) or nil
  SS.best[slot] = bst and S.stored_count(bst) or -1
  local bytes, why = VRFW.save.doc.read_text(BLOB, slot)
  if bytes == nil then
    SS.committed = nil
    if why then
      err("cannot read the templates of slot " .. slot .. " (" .. tostring(why) .. "): starting with the 11 docks only")
    elseif not no_file_logged[slot] then
      no_file_logged[slot] = true
      info(string.format("slot %d has no stored templates yet: templates 1-11 are the save's docks", slot))
    end
    return S.fresh(slot, COUNT)
  end
  local st, bad = S.decode(bytes, slot, store_key())
  SS.committed = { slot = slot, bytes = bytes, st = st or S.decode(bytes), strict = st ~= nil }
  if not st then
    err("the templates of slot " .. slot .. " were rejected: " .. tostring(bad) .. ": starting with the 11 docks only (the file stays until a template change replaces it)")
    return S.fresh(slot, COUNT)
  end
  local before = #st.templates
  local now = S.resize(st, COUNT)
  if now ~= before then
    info(string.format("slot %d: %d templates, options %d: now %d (used templates are never dropped)", slot, before, COUNT, now))
  end
  local w = party and live_docks(party)
  if w and S.fingerprint(w) ~= st.fingerprint and not unloaded then
    warn(string.format("templates of slot %d were written with other docks (an older or restored save): the stored templates are used, the docks keep what the save holds", slot))
  end
  info(string.format("slot %d: %d templates, stored %d", slot, #st.templates, S.stored_count(st)))
  return st
end

local function sha1_for(st)
  local k = store_key()
  if k then return k end
  if st.sha1 then return st.sha1 end
  local c = SS.committed
  if c and c.st and c.st.sha1 then return c.st.sha1 end
  return S.ZERO_SHA1
end

-- Stages the state of the running game for the game's next save of its slot; false when it must not be written.
local function stage(why)
  local st = SS.state
  if not st or st.slot < 2 then return false end
  local slot = st.slot
  local party = party_ptr()
  local w = party and live_docks(party)
  if not w then
    err("cannot read the party docks: templates not staged (" .. why .. ")")
    return false
  end
  local fp = S.fingerprint(w)
  local old = SS.committed
  if old and old.slot ~= slot then old = nil end
  if old and old.st and old.strict and not SS.cleared[slot] then
    local back = S.heal(st, old.st)
    if #back > 0 then
      changed()
      warn("slot " .. slot .. ": the running state had lost template(s) " .. S.numbers_text(back) .. " that the file on disk still stores: put back")
    end
  end
  local bytes = S.encode(st, sha1_for(st), fp)
  local best
  if old and old.st then
    local lost = S.lost(old.st, st)
    if #lost > 0 and not SS.cleared[slot] then
      err(string.format("templates of slot %d NOT staged: they would lose stored template(s) %s; the file on disk keeps them", slot, S.numbers_text(lost)))
      return false
    end
    local bc = SS.best[slot]
    local oc = S.stored_count(old.st)
    if (bc == nil or oc >= bc) and old.bytes ~= bytes then best = oc end
  elseif old and old.bytes and not old.asided then
    local ok, where = VRFW.save.doc.set_aside(BLOB, slot)
    warn("slot " .. slot .. ": unreadable template file " .. (ok and tostring(where) or "not set aside"))
    old.asided = true
  end
  local ok, okst, where = pcall(VRFW.save.blob_stage, BLOB, bytes, slot)
  if not ok or not okst then
    err("templates of slot " .. slot .. " not staged: " .. tostring(ok and where or okst))
    return false
  end
  if best then
    local okb, okbs, whereb = pcall(VRFW.save.blob_stage, BEST, old.bytes, slot)
    if not okb or not okbs then
      warn("best copy of slot " .. slot .. " not staged: " .. tostring(okb and whereb or okbs))
      best = nil
    end
  end
  st.fingerprint = fp
  SS.staged = { slot = slot, bytes = bytes, st = S.copy(st), cleared = SS.cleared[slot], gen = SS.gen, best = best }
  SS.restage = false
  info(string.format("templates of slot %d staged (%s): %d bytes, stored %d; written with the game's next save", slot, why, #bytes, S.stored_count(st)))
  return true
end

-- The template state of the running game for `slot`.
local function resolve(slot, party)
  poll()
  local loads = loads_now()
  if SS.new_game[slot] then
    SS.new_game[slot] = nil
    SS.state = S.fresh(slot, COUNT)
    SS.pins, SS.cleared[slot] = {}, true
    SS.came_back, SS.loads_seen = false, loads
    changed()
    info("slot " .. slot .. ": new game: templates 1-11 only")
    return SS.state
  end
  local reread = SS.state == nil or SS.state.slot ~= slot
  if not reread then
    if loads ~= nil then
      reread = SS.loads_seen ~= nil and loads ~= SS.loads_seen
    else
      reread = SS.came_back
    end
  end
  SS.came_back = false
  SS.loads_seen = loads
  if reread then
    local stale = SS.staged ~= nil and SS.staged.slot == slot
    SS.staged = nil
    SS.state = read_file(slot, party, loads == 0 or docks_from_reset())
    SS.pins, SS.cleared[slot] = {}, nil
    SS.gen, SS.dirty, SS.restage = SS.gen + 1, false, false
    if stale and slot >= 2 then stage("the loaded save's templates back on the stage") end
  elseif SS.restage and SS.dirty and slot >= 2 then
    stage("restage after an aborted switch")
  end
  return SS.state
end

local function publish()
  local function set(k, v) pcall(VRFW.state.set, k, v) end
  if not party_ptr() then
    set(STATE_COUNT, 0)
    set(STATE_ACTIVE, 0)
    return
  end
  set(STATE_COUNT, COUNT)
  set(STATE_ACTIVE, usable(active_slot()) and 1 or 0)
end

local function rival_kept(slot)
  local text = VRFW.save.doc.read_text(RIVAL_DOC, slot)
  return type(text) == "string" and #text > 0 and text or nil
end

-- Puts back the team set a rival replaced; false when it could not.
local function rival_end(slot, party)
  local kept = rival_kept(slot)
  SS.rival_pending, SS.rival_playing = false, false
  if not kept then return true end
  local data, t = set_base(party)
  if not data then return false end
  local ok, e = write_set(data, t, RIVAL_SET, B.read_words(kept, 0, S.WPD), 0)
  if not ok then
    err("team set of the rival not put back: " .. tostring(e))
    return false
  end
  local aside, where = VRFW.save.doc.set_aside(RIVAL_DOC, slot)
  if not aside then warn("the kept team set of slot " .. slot .. " stays on record after it was put back: " .. tostring(where)) end
  info("slot " .. slot .. ": team set " .. RIVAL_SET .. " put back after the rival's match")
  return true
end

-- A game closed during a rival's match left its record: the set goes back once the save is loaded.
local function rival_after_load(slot)
  if SS.rival_checked == slot or slot < 2 or SS.rival_pending or SS.rival_playing then return end
  if loads_now() == 0 or docks_from_reset() then return end
  SS.rival_checked = slot
  rival_end(slot, party_ptr())
end

local function touch(why)
  if not party_ptr() then return end
  local slot = active_slot()
  rival_after_load(slot)
  if SS.state == nil or SS.state.slot == slot then
    resolve(slot, party_ptr())
    if SS.dirty and slot >= 2 and (SS.restage or not SS.staged) then stage(why) end
  else
    poll()
  end
  publish()
end

local function before_save()
  local party = party_ptr()
  if not party then return end
  local slot = active_slot()
  local st = SS.state
  if slot < 2 or not st or st.slot ~= slot then return end
  if SS.dirty and (SS.restage or not SS.staged) then
    stage("before save")
  elseif (st.fingerprint or 0) ~= 0 and loads_now() ~= 0 and not docks_from_reset() then
    local w = live_docks(party)
    local fp = w and S.fingerprint(w)
    if fp and fp ~= st.fingerprint then stage("before save, docks edited") end
  end
end

-- The words and set of an unused team set (a dock or a stored template) for a new template; nil when there is none.
local function unused_source(st, cur)
  local d = S.find_unused_set(cur, S.DOCKS)
  if d then return cur, d end
  for _, t in ipairs(st.templates) do
    if t.content == "stored" then
      local w = B.read_words(t.set, 0, S.WPD)
      if S.unused_set(w, 0) then return w, 0 end
    end
  end
  return nil
end

-- The dock a template goes into: not an active team, not kept by a screen; a dock holding a template above 11 first.
local function free_dock(st, party)
  local busy = active_docks(party)
  if not busy then return nil end
  for _, n in pairs(SS.pins) do
    local d = S.dock_of(st, n)
    if d then busy[d] = true end
  end
  local pick
  for d = S.DOCKS - 1, 0, -1 do
    if not busy[d] then
      if st.docks[d] ~= d + 1 then return d end
      pick = pick or d
    end
  end
  return pick
end

-- Puts template `n` into a dock (when it is not in one): the dock (0-based), or nil and the refusal code.
local function dock_template(n, online)
  local slot = active_slot()
  local refused = S.check_fence({ slot = slot, blocked_mode = blocked_mode(), job_pending = job_pending(), online = online })
  if refused then return nil, refused end
  local party = party_ptr()
  if not party then return nil, C.NOT_READY end
  local st = resolve(slot, party)
  if n < 1 or n > #st.templates then return nil, C.BAD_ARGS end
  local at = S.dock_of(st, n)
  if at then return at end
  local d = free_dock(st, party)
  if not d then return nil, C.NO_FREE_DOCK end
  local data, t = set_base(party)
  local cur = data and read_set(data, t, S.FIRST_DOCK + d)
  local docks = live_docks(party)
  if not cur or not docks then return nil, C.NOT_READY end
  local cur_idents, unresolved = S.idents_of(cur, ident, 1)
  local out = st.docks[d]
  if unresolved > 0 then
    warn(string.format("%d member(s) of template %d have no live record now (they are emptied when it is used again)", unresolved, out))
  end
  local tpl = st.templates[n]
  local new_w, dropped
  if tpl.content == "stored" then
    new_w = B.read_words(tpl.set, 0, S.WPD)
    shadows_again(new_w, tpl.idents)
    dropped = S.validate(new_w, tpl.idents, ident, 1)
  else
    new_w = S.new_template(cur, unused_source(st, docks))
    dropped = {}
  end
  local ok, e = write_set(data, t, S.FIRST_DOCK + d, new_w, 0)
  if not ok then
    err("template " .. n .. " not put into dock " .. (d + 1) .. ": " .. tostring(e) .. "; restoring template " .. out)
    local ok2, e2 = write_set(data, t, S.FIRST_DOCK + d, cur, 0)
    if not ok2 then err("the restore failed too: " .. tostring(e2) .. " (do not save; restart the game)") end
    return nil, C.EXCEPTION
  end
  st.templates[out] = { content = "stored", set = B.text_of_words(cur), idents = cur_idents }
  st.templates[n] = { content = "docked" }
  st.docks[d] = n
  if tpl.content ~= "stored" then template_id(slot, n, true) end
  changed()
  info(string.format("slot %d: template %d in dock %d (%s), template %d stored; %d player slot(s) emptied", slot, n, d + 1,
    tpl.content == "stored" and "stored" or "new", out, #dropped))
  -- the next game save stages this state (before_save)
  SS.staged = nil
  return d
end

-- A template's words with the members that are no longer their characters emptied (a copy); nil when it is empty.
local function template_words(st, n, party)
  local tpl = st.templates[n]
  if tpl == nil or tpl.content == "empty" then return nil end
  if tpl.content == "docked" then
    local data, t = set_base(party)
    return data and read_set(data, t, S.FIRST_DOCK + S.dock_of(st, n)) or nil
  end
  local w = B.read_words(tpl.set, 0, S.WPD)
  -- a read for a listing or a rival copy: a gone shadow is not made again here (only a template put into a dock is)
  S.validate(w, tpl.idents, ident, 1)
  return w
end

--- CMND_BASICQOL_TEMPLATE_INFO: usable, template count, slot; false when not ready.
function TT.Info()
  local party = party_ptr()
  if not party then
    publish()
    return false
  end
  local slot = active_slot()
  local st = resolve(slot, party)
  publish()
  return usable(slot), #st.templates, slot
end

--- CMND_BASICQOL_TEMPLATE_OF_DOCK (team set): the template number that dock holds; nil when it is no dock.
function TT.OfDock(set)
  set = int(set, -1)
  local party = party_ptr()
  if not party or set < S.FIRST_DOCK or set > S.LAST_DOCK then return nil end
  local slot = active_slot()
  if slot < 2 then return set - S.FIRST_DOCK + 1 end
  return resolve(slot, party).docks[set - S.FIRST_DOCK]
end

--- The template number team set `set` holds, for BasicQOL's other scripts (mod.toml [exports] functions).
BasicQOL.TemplateOfDock = TT.OfDock

-- The card ids of the members of template `tpl` (number `n`): a stored one by the identities it recorded, a docked one
-- by the players its live team set holds.
local function template_card_ids(st, n, tpl, party, out)
  if tpl.content == "stored" then
    for _, pair in ipairs(S.ident_pairs(tpl.idents)) do
      out[#out + 1] = VRFW.character.card_id_text(pair[1], pair[2])
    end
    return
  end
  local w = template_words(st, n, party)
  for t = 0, (w and S.TEAMS or 0) - 1 do
    for k = 0, S.MEMBERS - 1 do
      local h = S.member_handle(w, 0, t, k)
      local id = h ~= 0 and VRFW.save.card_keys.of(h) or nil
      if id then out[#out + 1] = id end
    end
  end
end

--- The [exports] function TemplateCards() ([[VRFW.CardHolder]] of Teams/Templates/card_holders.toml): the card ids of
--- every member of every team of every template of the active slot; nil and why while the templates are not readable.
function BasicQOL.TemplateCards()
  local party = party_ptr()
  if not party then return nil, "the template party is not readable" end
  local st = resolve(active_slot(), party)
  local out = {}
  for n = 1, #st.templates do
    local tpl = st.templates[n]
    if tpl ~= nil and tpl.content ~= "empty" then template_card_ids(st, n, tpl, party, out) end
  end
  return out
end

--- CMND_BASICQOL_TEMPLATE_LIST: the numbers of the templates that are not empty ("1,2,...") and their count.
function TT.List()
  local party = party_ptr()
  if not party then return nil end
  local st = resolve(active_slot(), party)
  local numbers = {}
  for n, tpl in ipairs(st.templates) do
    if tpl.content ~= "empty" then numbers[#numbers + 1] = n end
  end
  return table.concat(numbers, ","), #numbers
end

--- CMND_BASICQOL_TEMPLATE_CARD (template): captain chara_param, lineup "position:chara_param,...", team set (-1 = stored),
--- emblem, uniform, name, formation, tactic 1..3 of the 11-a-side team, every member "position:handle,...", the captain's
--- handle; nil when the template is empty. The same values the game's team set commands give for a dock.
function TT.Card(n)
  n = int(n, -1)
  local party = party_ptr()
  if not party then return nil end
  local st = resolve(active_slot(), party)
  local w = template_words(st, n, party)
  if not w then return nil end
  local f = CARD_FIELDS
  local function word(off) return w[S.wi(0, off)] end
  local captain_handle, captain, parts, members = word(f.captain), 0, {}, {}
  local position_word = f.position - f.position % 4
  for k = 0, S.MEMBERS - 1 do
    local h = S.member_handle(w, 0, 0, k)
    if h ~= 0 then
      local pos = B.byte_of_word(w[S.wi(0, S.member_off(0, k) + position_word)], f.position % 4)
      members[#members + 1] = string.format("%d:%.0f", pos, h)
      local param = ident(h)
      if param and param ~= 0 and pos <= LAST_LINEUP_POSITION then
        parts[#parts + 1] = string.format("%d:%.0f", pos, param)
        if h == captain_handle then captain = param end
      end
    end
  end
  local d = S.dock_of(st, n)
  local name = B.before_zero(B.text_of_words(w, S.wi(0, S.NAME_OFFSET), S.wi(0, S.NAME_OFFSET) + S.NAME_LEN / 4 - 1))
  return captain, table.concat(parts, ","), d and (S.FIRST_DOCK + d) or -1, word(f.emblem), word(f.uniform), name,
    word(f.formation), word(f.tactics), word(f.tactics + 4), word(f.tactics + 8), table.concat(members, ","), captain_handle
end

--- CMND_BASICQOL_TEMPLATE_USE (template, owner, 1 = an online squad is shown): the team set holding it, kept in its dock
--- for `owner` until it lets go; nil and the refusal code when refused.
function TT.Use(n, owner, online)
  n = int(n, -1)
  if type(owner) ~= "string" or owner == "" then return nil, C.BAD_ARGS end
  local prev = SS.pins[owner]
  SS.pins[owner] = nil
  local d, code = dock_template(n, int(online, 0) ~= 0)
  if d == nil then
    SS.pins[owner] = prev
    publish()
    return nil, code
  end
  SS.pins[owner] = n
  publish()
  return S.FIRST_DOCK + d
end

--- CMND_BASICQOL_TEMPLATE_LET_GO (owner): the template `owner` kept may leave its dock again.
function TT.LetGo(owner)
  if type(owner) ~= "string" then return false end
  SS.pins[owner] = nil
  return true
end

--- CMND_BASICQOL_TEMPLATE_RIVAL_FREE: true when a menu that plays against templates may use the rival team set.
function TT.RivalFree()
  local party = party_ptr()
  if not party or SS.rival_playing then return false end
  local slot = active_slot()
  if not usable(slot) or not rival_end(slot, party) then return false end
  local data, t = set_base(party)
  local w = data and read_set(data, t, RIVAL_SET)
  if not w or #S.flag_members(w, 0) > 0 then
    info("team set " .. RIVAL_SET .. " is in use: rivals of stored templates are off")
    return false
  end
  return true
end

--- CMND_BASICQOL_TEMPLATE_RIVAL (template): the team set holding its copy for one match; nil when refused.
function TT.Rival(n)
  n = int(n, -1)
  local party = party_ptr()
  if not party then return nil end
  local slot = active_slot()
  local st = resolve(slot, party)
  local data, t = set_base(party)
  local spare = data and read_set(data, t, RIVAL_SET)
  local source = template_words(st, n, party)
  if not spare or not source or #S.flag_members(spare, 0) > 0 then return nil end
  local stored, where = VRFW.save.doc.write_text(RIVAL_DOC, B.text_of_words(spare), slot)
  if not stored then
    warn("rival not copied, its record was not written: " .. tostring(where))
    return nil
  end
  local ok, e = write_set(data, t, RIVAL_SET, source, 0)
  if not ok then
    err("rival not copied: " .. tostring(e))
    rival_end(slot, party)
    return nil
  end
  SS.rival_pending = true
  info(string.format("slot %d: template %d copied to team set %d for one match", slot, n, RIVAL_SET))
  return RIVAL_SET
end

--- CMND_BASICQOL_TEMPLATE_MENU (1 = the team dock opened, 0 = it closed): true when the feature is ready.
function TT.Menu(open)
  local ready = party_ptr() ~= nil
  if ready and int(open, 0) == 0 then
    SS.pins.team_dock = nil
    local ok, e = pcall(touch, "team dock closed")
    if not ok then warn("menu close: " .. tostring(e)) end
  end
  return ready
end

--- The words of dock team set `set` (the team file); nil when it is no dock or cannot be read.
function TT.DockWords(set)
  set = int(set, -1)
  local party = party_ptr()
  if not party or set < S.FIRST_DOCK or set > S.LAST_DOCK then return nil end
  local data, t = set_base(party)
  return data and read_set(data, t, set) or nil
end

--- Writes `words` into dock team set `set` (the team file import): true; false and why (the dock keeps its team).
function TT.WriteDock(set, words)
  set = int(set, -1)
  local slot = active_slot()
  local refused = S.check_fence({ slot = slot, blocked_mode = blocked_mode(), job_pending = job_pending(), online = false })
  if refused then return false, "refused, code " .. tostring(refused) end
  local data, t = set_base(party_ptr())
  local cur = data and set >= S.FIRST_DOCK and set <= S.LAST_DOCK and read_set(data, t, set) or nil
  if not cur or type(words) ~= "table" or #words ~= S.WPD then return false, "the dock cannot be read" end
  local ok, why = write_set(data, t, set, words, 0)
  if not ok then
    err("team file not put into team set " .. set .. ": " .. tostring(why) .. "; restoring the dock")
    local restored, restore_why = write_set(data, t, set, cur, 0)
    if not restored then err("the restore failed too: " .. tostring(restore_why) .. " (do not save; restart the game)") end
    return false, tostring(why)
  end
  local n = TT.OfDock(set)
  if n then template_id(slot, n, true) end
  info(string.format("slot %d: team set %d rewritten from a team file; saved with the next game save", slot, set))
  return true
end

--- CMND_BASICQOL_TEMPLATE_LOADOUT_KEY (team set): the stable key of the template that set holds; nil when it is no dock.
function TT.LoadoutKey(set)
  local n = TT.OfDock(set)
  local id = n and template_id(active_slot(), n, false)
  return id and (LOADOUT_KEY_PREFIX .. id) or nil
end

--- CMND_BASICQOL_TEMPLATE_LOADOUT_TEAMS: every template that has players, one per line as "number<TAB>key<TAB>h,h,..."
--- (its playing team; the key holds a colon, so the fields are tab separated).
function TT.LoadoutTeams()
  local party = party_ptr()
  if not party then return nil end
  local slot = active_slot()
  local st = resolve(slot, party)
  local parts, added = {}, false
  for n = 1, #st.templates do
    local w = template_words(st, n, party)
    if w then
      local handles = {}
      for k = 0, S.MEMBERS - 1 do
        local h = S.member_handle(w, 0, 0, k)
        if h ~= 0 then handles[#handles + 1] = string.format("%08X", band(h, 0xFFFFFFFF)) end
      end
      local id, new = nil, false
      if #handles > 0 then id, new = template_id(slot, n, false, true) end
      added = added or new == true
      if id then parts[#parts + 1] = n .. "\t" .. LOADOUT_KEY_PREFIX .. id .. "\t" .. table.concat(handles, ",") end
    end
  end
  if added then keep_ids(IDS:get(slot), slot) end
  return table.concat(parts, "\n")
end

--- CMND_BASICQOL_TEMPLATE_LOADOUT_PREFIX: the text every template's stable key starts with (VRFW.team_loadout).
function TT.LoadoutPrefix()
  return LOADOUT_KEY_PREFIX
end

VRFW.on("match:start", function()
  if SS.rival_pending then
    SS.rival_pending, SS.rival_playing = false, true
  end
end)

VRFW.on("match:end", function()
  if SS.rival_playing then
    local ok, e = pcall(rival_end, active_slot(), party_ptr())
    if not ok then warn("match end: " .. tostring(e)) end
  end
end)

VRFW.on("save:before", function()
  local ok, e = pcall(before_save)
  if not ok then warn("save:before: " .. tostring(e)) end
end)

-- Boot and title rebuild the party (also on the reload that skips GameReset): its docks are the save's only after the next load.
local function party_was_rebuilt()
  return VRFW.state("mode.is.boot") == 1 or VRFW.state("mode.is.title") == 1
end

for _, trigger in ipairs({ "mode:enter", "mode:leave" }) do
  VRFW.on(trigger, function()
    if trigger == "mode:enter" and party_was_rebuilt() then reset_loads = loads_now() end
    local ok, e = pcall(touch, trigger)
    if not ok then warn(trigger .. ": " .. tostring(e)) end
  end)
end

pcall(VRFW.state.set, STATE_COUNT, COUNT)
pcall(VRFW.state.set, STATE_ACTIVE, 0)
info(string.format("%d templates (docks = team sets %d..%d), blocked modes {%s}", COUNT, S.FIRST_DOCK, S.LAST_DOCK, table.concat(BLOCKED_MODES, ", ")))

-- The team file commands run in this script: they read and write the docks through the functions above.
require "lib/team_file"
