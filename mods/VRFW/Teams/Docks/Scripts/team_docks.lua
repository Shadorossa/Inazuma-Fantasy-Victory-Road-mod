-- Team docks: the player's docks of each save slot, up to [config.limits] team_docks, with the game's user docks as
-- their transport (docs/framework/team-docks.md, plan docs/plans/vrfw-team-docks-999.md). The store's rules live in
-- Rust (VRFW.dock_store); this script reads and writes the game's sets and answers the CMND_VRFW_TEAM_DOCK_* commands.
-- The store is staged only on save:before, so its blob always matches the game save it was written with; every party
-- load drops the store kept in memory (a load without a save in between brings back the docks of that save).

VRFW.team_docks = VRFW.team_docks or {}

local info, warn = VRFW.logger("team_docks")
local Store = VRFW.dock_store
local Squads = VRFW.squads
local Memory = VRFW.memory
local read_word = VRFW.bytes.read_word

local PARTY, PLAY_DATA, SAVE_MANAGER = "vrfw_team_docks_party", "vrfw_team_docks_play_data", "vrfw_team_docks_save_manager"
local IS_JOB_PENDING = "Save.IsJobPending"
local LIMIT_KEY = "limits.team_docks"

--- Advanced: Why a dock could not move (the menus show the matching notice); a reason's text is its key in lower case.
VRFW.team_docks.REFUSED = {}
for _, reason in ipairs({
  "OFF",        -- no save slot, the vanilla slot, a slot a mode reserved, or the profile lacks a field
  "MATCH",      -- a match runs (online or not): the engine reads the docks now
  "BUSY",       -- a save or load job runs, or a save session is open
  "STORY",      -- the story play mode: the game shows only its story sets
  "UNREADABLE", -- a team set or the store could not be read
  "REFUSED",    -- the store refused (the log says why)
}) do
  VRFW.team_docks.REFUSED[reason] = reason:lower()
end
local REFUSED = VRFW.team_docks.REFUSED

-- ------------------------------------------------------------------------------------------------ game layout

local GEOMETRY = nil

-- The team set layout and the user docks from the game profile; nil when a field is missing (logged once).
local function geometry()
  if GEOMETRY ~= nil then return GEOMETRY or nil end
  local f, missing = VRFW.game.fields({
    set_size = "TeamSet", team_size = "TeamInfo", members_at = "TeamInfo.Members", name_bytes = "TeamInfo.NameBytes",
    member_count = "Party.TeamSetMemberCount", member_size = "TeamSetMember", handle_at = "TeamSetMember.Handle",
    first = "Party.FirstUserTeamSet", count = "Party.UserTeamSets", active = "Party.ActiveTeamSet",
    active_count = "Party.ActiveTeamSets", organized = "Party.OrganizedTeams", play_mode = "Game.PlayMode",
    story = "Game.PlayModeStory",
  })
  if f == nil then
    warn("off: the game profile has no " .. tostring(missing))
    GEOMETRY = false
    return nil
  end
  f.teams = math.floor(f.set_size / f.team_size)
  f.layout = {
    set_size = f.set_size, team_size = f.team_size, teams = f.teams, name_bytes = f.name_bytes,
    members_at = f.members_at, member_count = f.member_count, member_size = f.member_size, handle_at = f.handle_at,
  }
  GEOMETRY = f
  return f
end

-- Offset of the member record at `place` of a set.
local function member_offset(g, place)
  local team, index = math.floor(place / g.member_count), place % g.member_count
  return team * g.team_size + g.members_at + index * g.member_size
end

-- ------------------------------------------------------------------------------------------------ the store

local function limit(g)
  local n = VRFW.value.integer(VRFW.config(LIMIT_KEY, g.count), g.count)
  return math.max(n, g.count)
end

local DOC = VRFW.save.doc.new(Store.blob, {
  text = true,
  stage = true,
  log = "team_docks",
  default = function()
    local g = geometry()
    return g and Store.new(g.set_size, g.count, limit(g)) or nil
  end,
  decode = function(text)
    local g = geometry()
    if g == nil then return nil, "no team set layout" end
    local store, why = Store.decode(text, g.set_size)
    if store ~= nil then store:set_limit(limit(g)) end
    return store, why
  end,
  encode = function(store) return store:encode() end,
})

-- The save slot when the docks are on there; nil, refusal otherwise.
local function usable_slot()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return nil, REFUSED.OFF end
  local okl, locked = pcall(VRFW.slots.locked)
  if okl and locked == slot then return nil, REFUSED.OFF end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then return nil, REFUSED.OFF end
  return slot
end

-- True while a save session is open: the user docks may hold another team's temporary players.
local function session_open()
  local ok, state = pcall(VRFW.session.state)
  return ok and type(state) == "table" and state.open == true
end

-- True while the game's sets must not be written: a save session is open, or a save or load job runs.
local function busy()
  if session_open() then return true end
  local manager = VRFW.game.global(SAVE_MANAGER)
  if manager == nil then return true end
  local ok, pending = pcall(VRFW.call, IS_JOB_PENDING, manager)
  return not ok or type(pending) ~= "number" or bit32.band(pending, 0xFF) ~= 0
end

local function story_mode(g)
  local data = VRFW.game.global(PLAY_DATA)
  local mode = data and Memory.read("u8", data + g.play_mode)
  return mode == nil or mode == g.story
end

local function record(handle)
  local ok, r = pcall(VRFW.character.record, handle)
  return ok and type(r) == "table" and r or nil
end

-- The user dock at transport slot `slot` as the store reads it: { set, members, side }, its address; nil when unreadable.
local function read_live(g, party, slot)
  local address = Squads.squad(g.first + slot, party)
  local set = address and Memory.read_bytes(address, g.set_size)
  if set == nil then return nil end
  local members = {}
  for place = 0, g.teams * g.member_count - 1 do
    local handle = read_word(set, member_offset(g, place) + g.handle_at) or 0
    if handle ~= 0 then
      local r = record(handle)
      members[#members + 1] = { place = place, handle = handle, card = r and r.param or 0, order = r and r.get_order or 0 }
    end
  end
  return { set = set, members = members, side = {} }, address
end

-- The store of the active slot, the game's docks imported the first time; nil, refusal.
local loads_seen = nil

-- Drops the store kept in memory when the game loaded its party since it was read.
local function forget_after_load()
  local ok, loads = pcall(VRFW.state, VRFW.party.LOADS_KEY)
  if not ok or type(loads) ~= "number" then return end
  if loads_seen ~= nil and loads ~= loads_seen then DOC:forget() end
  loads_seen = loads
end

local function slot_store(g)
  local slot, refusal = usable_slot()
  if slot == nil then return nil, refusal end
  forget_after_load()
  local store = DOC:get(slot)
  if store == nil then return nil, REFUSED.UNREADABLE end
  if store:imported() then return store, slot end
  if session_open() then return nil, REFUSED.BUSY end
  local party = VRFW.game.global(PARTY)
  local natives = {}
  for s = 0, g.count - 1 do
    natives[s + 1] = party and read_live(g, party, s)
    if natives[s + 1] == nil then return nil, REFUSED.UNREADABLE end
  end
  local count, why = store:import(natives)
  if count == nil then
    warn(string.format("slot %d: the game's docks were not imported: %s", slot, tostring(why)))
    return nil, REFUSED.REFUSED
  end
  info(string.format("slot %d: the game's %d docks are VRFW docks 1..%d (kept with the next game save)", slot, count, count))
  return store, slot
end

-- ------------------------------------------------------------------------------------------------ transport

-- Sets (on = true) or clears the organized bit of logical set `logical` on every member record of its organized teams.
local function organized_bits(g, address, logical, on)
  for team = 0, g.organized - 1 do
    for index = 0, g.member_count - 1 do
      local ok, why = Squads.set_organized(address + team * g.team_size + g.members_at + index * g.member_size, logical, on)
      if not ok then return false, string.format("organized bit of set %d team %d: %s", logical, team, tostring(why)) end
    end
  end
  return true
end

-- Writes the teams of `set` over the set at `address` and makes the game count them again.
local function put_set(g, address, logical, set)
  local done, why = organized_bits(g, address, logical, false)
  if not done then return false, why end
  local written, werr = Memory.write_bytes(address, set:sub(1, g.teams * g.team_size))
  if not written then return false, "team set write: " .. tostring(werr) end
  done, why = organized_bits(g, address, logical, true)
  if not done then return false, why end
  for team = 0, g.teams - 1 do
    local ok, rerr = Squads.recount(address + team * g.team_size)
    if not ok then return false, string.format("recount of set %d team %d: %s", logical, team, tostring(rerr)) end
  end
  -- a roster write: the passive configuration and the other listeners read the rosters again (Teams/Docks/Scripts/team_roster.lua)
  local sent, serr = pcall(VRFW.signal, "VRFW.team_roster")
  if not sent then warn("signal VRFW.team_roster not sent: " .. tostring(serr)) end
  return true
end

-- A stored shadow record's handle whose shadow is gone (docs/framework/shadow-records.md: shadows live in memory only)
-- gets a shadow of its card again, under that handle when its place is free: the new handle, nil when it cannot.
local function shadow_again(m)
  local Shadows = VRFW.shadows
  if Shadows == nil or not Shadows.is_shadow(m.handle) then return nil end
  local shadow, why = Shadows.again(m.handle, m.card, m.order)
  if shadow == nil then warn(string.format("place %d: no shadow record of card %s again: %s", m.place, VRFW.ids.hex_text(m.card), tostring(why))) end
  return shadow
end

-- The places of `members` whose handle no longer names the same player, and the shadow records made again for stored
-- shadows ({ { place, handle } }).
local function gone_places(members)
  local places, names, again = {}, {}, {}
  for _, m in ipairs(members) do
    local r = record(m.handle)
    if r == nil or r.param ~= m.card or r.get_order ~= m.order then
      local shadow = r == nil and shadow_again(m) or nil
      if shadow ~= nil then
        again[#again + 1] = { place = m.place, handle = shadow }
      else
        places[#places + 1] = m.place
        names[#names + 1] = VRFW.ids.hex_text(m.card)
      end
    end
  end
  return places, names, again
end

-- Use order of the transport slots: the slot used longest ago is the one a mount without a target takes.
local used_at, use_count = {}, 0

local function touch(slot)
  use_count = use_count + 1
  used_at[slot] = use_count
end

-- The transport slots the modes play now (vs, esports, tournament): their docks never leave.
local function pinned(g, party)
  local out = {}
  for k = 0, g.active_count - 1 do
    local logical = Memory.read("u8", party + g.active + k)
    if logical ~= nil and logical >= g.first and logical < g.first + g.count then out[logical - g.first] = true end
  end
  return out
end

-- The slot a mount without a target takes: not pinned, used longest ago; nil when every slot is pinned.
local function free_slot(g, party)
  local pins, best = pinned(g, party), nil
  for slot = 0, g.count - 1 do
    if not pins[slot] and (best == nil or (used_at[slot] or 0) < (used_at[best] or 0)) then best = slot end
  end
  return best
end

-- True while a match runs (its actor table exists).
local function match_running()
  local ok, base = pcall(VRFW.players.base)
  return not ok or base ~= nil
end

-- CMND_VRFW_TEAM_DOCK_MOUNT (dock, team set or -1) -> the team set holding the dock, players emptied; nil, refusal.
-- With -1 the dock goes to the user dock used longest ago that no mode plays. Online lobbies may mount (outside a match).
function VRFW.team_docks.mount(dock, team_set)
  local g = geometry()
  if g == nil then return nil, REFUSED.OFF end
  if match_running() then return nil, REFUSED.MATCH end
  if story_mode(g) then return nil, REFUSED.STORY end
  local store, slot = slot_store(g)
  if store == nil then return nil, slot end
  local number = VRFW.value.integer(dock, nil)
  local held = number and store:slot_of(number)
  if held ~= nil then
    touch(held)
    return g.first + held, 0
  end
  if busy() then return nil, REFUSED.BUSY end
  local party = VRFW.game.global(PARTY)
  if number == nil or party == nil then return nil, number and REFUSED.UNREADABLE or REFUSED.REFUSED end
  local wanted = VRFW.value.integer(team_set, -1)
  local target = wanted == -1 and free_slot(g, party) or (wanted - g.first)
  if target == nil or target < 0 or target >= g.count then return nil, REFUSED.REFUSED end
  local live, address = read_live(g, party, target)
  if live == nil then return nil, REFUSED.UNREADABLE end
  local before = store:snapshot()
  local mount, why = store:mount(target, number, live, g.layout)
  if mount == nil then
    warn(string.format("dock %d -> set %d refused: %s", number, g.first + target, tostring(why)))
    return nil, REFUSED.REFUSED
  end
  local places, names, again = gone_places(mount.members)
  local set = mount.set
  for _, a in ipairs(again) do
    local at = member_offset(g, a.place) + g.handle_at
    set = set:sub(1, at) .. VRFW.bytes.word_text(a.handle) .. set:sub(at + 5)
  end
  if #places > 0 then
    set = Store.empty_places(set, places, g.layout) or set
    warn(string.format("dock %d: %d player(s) left the club, their places are empty: cards %s", number, #places, table.concat(names, ", ")))
  end
  local done, perr = put_set(g, address, g.first + target, set)
  if not done then
    local restored, rerr = put_set(g, address, g.first + target, live.set)
    store:restore(before)
    warn(string.format("dock %d -> set %d failed (%s); set restored: %s", number, g.first + target, tostring(perr), restored and "yes" or tostring(rerr)))
    return nil, REFUSED.UNREADABLE
  end
  touch(target)
  info(string.format("dock %d -> set %d (dock %d stored%s)", number, g.first + target, mount.leaving, mount.blank and ", new empty dock" or ""))
  return g.first + target, #places
end

-- Every user dock written back into its store record: how many changed, the store and its slot (nil when off).
local function sync()
  local g = geometry()
  if g == nil or session_open() then return 0 end
  local store, slot = slot_store(g)
  local party = VRFW.game.global(PARTY)
  if store == nil or party == nil then return 0 end
  local changed = 0
  for s = 0, g.count - 1 do
    local live = read_live(g, party, s)
    if live ~= nil and store:resident(s) ~= nil then
      local did, why = store:write_back(s, live)
      if did == nil then warn(string.format("set %d not written back: %s", g.first + s, tostring(why))) end
      if did then changed = changed + 1 end
    end
  end
  return changed, store, slot
end

-- CMND_VRFW_TEAM_DOCK_SYNC () -> how many docks changed: every user dock written back into its store record
function VRFW.team_docks.sync()
  return (sync())
end

-- ------------------------------------------------------------------------------------------------ reads

-- CMND_VRFW_TEAM_DOCK_INFO () -> usable, docks with a record, the highest dock number, the save slot
function VRFW.team_docks.info()
  local g = geometry()
  if g == nil then return false, 0, 0, 0 end
  local store, slot = slot_store(g)
  if store == nil then return false, 0, 0, 0 end
  return true, #store:numbers(), store:limit(), slot
end

-- CMND_VRFW_TEAM_DOCK_LIST () -> the numbers of the docks with a record as "n,n,..."
function VRFW.team_docks.list()
  local g = geometry()
  local store = g and slot_store(g)
  if store == nil then return "" end
  return table.concat(store:numbers(), ",")
end

-- CMND_VRFW_TEAM_DOCK_OF_SET (team set) -> the dock that team set holds; nil when none
function VRFW.team_docks.of_set(team_set)
  local g = geometry()
  local store = g and slot_store(g)
  local s = VRFW.value.integer(team_set, -1)
  if store == nil or s < g.first or s >= g.first + g.count then return nil end
  return store:resident(s - g.first)
end

-- CMND_VRFW_TEAM_DOCK_SET_OF (dock) -> the team set that holds the dock; nil when it is stored only
function VRFW.team_docks.set_of(dock)
  local g = geometry()
  local store = g and slot_store(g)
  local number = VRFW.value.integer(dock, nil)
  local held = store and number and store:slot_of(number)
  return held and g.first + held or nil
end

-- CMND_VRFW_TEAM_DOCK_REFERENCES (charaStHdl) -> the docks that hold the player as "n,n,..."
function VRFW.team_docks.references(handle)
  local g = geometry()
  local store = g and slot_store(g)
  if store == nil then return "" end
  return table.concat(store:references(VRFW.ids.unsigned(handle)), ",")
end

CardHolders = CardHolders or {}
--- The [exports] function CardHolders.TeamDocks() ([[VRFW.CardHolder]] of Characters/Bank/card_holders.toml): the card ids of
--- every player a dock of the active slot holds (docks kept aside too); nil and why when the store is not readable.
function CardHolders.TeamDocks()
  local g = geometry()
  local store = g and slot_store(g)
  if store == nil then return nil, "the team docks of this slot are not readable" end
  return store:member_cards()
end

-- ------------------------------------------------------------------------------------------------ save events

-- The game is about to save (or has just loaded): the user docks are written back and the store is staged with the save.
-- The store staged last (the store, its revision and slot): the save engine keeps a slot's blob until a new one is staged
-- (modsave commit_staged writes only what is staged), so a save stages the store only when it is another store (a load)
-- or it changed since (its revision; until 2026-11-24 every save encoded and staged all the docks: 79 ms a save).
local staged = { store = nil, revision = nil, slot = nil }

VRFW.on("save:before", function()
  local ok, changed, store, slot = pcall(sync)
  if not ok then
    warn("sync before the save failed: " .. tostring(changed))
  elseif store ~= nil then
    local revision = store:revision()
    if store == staged.store and revision == staged.revision and slot == staged.slot then return nil end
    local kept, where = DOC:put(store, slot)
    if kept then
      staged.store, staged.revision, staged.slot = store, revision, slot
    else
      warn(string.format("slot %d: store not staged with the save: %s", slot, tostring(where)))
    end
  end
  return nil
end)

-- A slot's game data was loaded: the store kept in memory belongs to another save.
VRFW.on("save:loaded", function()
  DOC:forget()
  return nil
end)
