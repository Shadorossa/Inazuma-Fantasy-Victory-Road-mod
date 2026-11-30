-- The coach / manager role of a saved player (Characters/PlayerSets/player_sets_feature.toml): the role medal he wears on the ability board.
-- The role follows the team slot (owner 2026-11-30): the coach slot gives the coach's medal, a manager slot the
-- manager's, any other place none. The role belongs to each team set, so the medals are those of the team set in use
-- (VRFW.team_loadout.worn_set: the dock a lineup shows, else the active one), written at each roster write
-- (VRFW.team_roster) and at a match request (the party's active set), never in a match nor online. The skill board's
-- medal only shows it.

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.BoardRole = VictoryRoadDeluxe.BoardRole or {}

local SavedRecord = require "lib/saved_record"
local info, warn = VRFW.logger("board role")
local read, write = VRFW.memory.read, VRFW.memory.write
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text
local band = bit32.band

-- The answers of SET_ROLE: done, refused, and why it could not run.
local STATUS = { OK = 1, REFUSED = 0, BAD_ARGUMENTS = -1, NOT_READY = -2, EXCEPTION = -4, NO_RECORD = -5, NEED_MATCHES = -10 }
-- The roles: 0 none, 1 coach, 2 manager, 3 a badge of another item.
local ROLE = { NONE = 0, COACH = 1, MANAGER = 2, OTHER = 3 }
-- The badge items of the two roles (abl_000002 coach, abl_000003 manager).
local BADGE_ITEM = { [ROLE.COACH] = 0x9B6947D9, [ROLE.MANAGER] = 0xEC6E774F }
-- The record's attribute bits of a player created as coach or manager.
local NATIVE_COACH, NATIVE_MANAGER = 0x10, 0x20
-- BasicQOL's role medal thresholds: matches a player needs before a medal, and the same for a player created as staff.
local MATCHES_REQUIRED = "BasicQOL.role_medal.matches_required"
local MATCHES_REQUIRED_CREATED = "BasicQOL.role_medal.matches_required_created_role"
local HANDLE_BUFFER_NAME, ITEM_BUFFER_NAME, BUFFER_BYTES = "VictoryRoadDeluxe.role_handle", "VictoryRoadDeluxe.role_item", 8
-- The game's badge equip and unequip (handle buffer, item or badge buffer) and the inventory global
-- (Characters/PlayerSets/player_sets_feature.toml).
local BADGE_EQUIP, BADGE_UNEQUIP = "VictoryRoadDeluxe.BadgeEquip", "VictoryRoadDeluxe.BadgeUnequip"
-- The game's item add (out handle buffer, item, count, flags 0): a badge stack when the save holds none.
local ITEM_ADD = "VictoryRoadDeluxe.ItemAdd"
local ITEMS = "VictoryRoadDeluxe.items"

local fields = nil         -- the profile offsets, read once (false: one is missing on this build)
local buffers = nil        -- the engine call arguments
local staffed = nil        -- { [handle] = role } of the saved players wearing a coach or manager medal (nil = not read)
local in_match = false     -- from a match request to its end: no role follows a slot

-- The profile offsets this script reads, or nil when one is missing.
local function layout()
  if fields == nil then
    local found, missing = VRFW.game.fields({
      handle = "CharaData.Handle", attribute = "CharaData.Attribute", badge = "CharaData.Badge",
      play_count = "CharaData.PlayCount", item = "InventoryRecord.Item", equipped = "InventoryRecord.Equipped",
    })
    if not found then warn("the game profile has no field " .. tostring(missing) .. ": no role can change") end
    fields = found or false
  end
  return fields or nil
end

-- Whether the engine functions and the profile fields are there.
local function ready()
  return VRFW.is_on(BADGE_EQUIP) and VRFW.is_on(BADGE_UNEQUIP) and layout() ~= nil
end

local function inventory_record(inv)
  if inv == 0 then return nil end
  local items = VRFW.game.global(ITEMS)
  if not items then return nil end
  local ok, p = pcall(VRFW.call, "Board.InvRecord", items, inv)
  if not ok or not VRFW.memory.is_pointer(p) then return nil end
  return p
end

local function item_of(inv)
  local p = inventory_record(inv)
  return p and read("u32", p + layout().item) or 0
end

-- The record, badge handle, badge item, matches played and attribute word of saved player `hdl`.
local function state(hdl)
  local record = SavedRecord.address(hdl, layout().handle)
  if not record then return nil end
  local F = layout()
  local badge = read("u32", record + F.badge)
  if badge == nil then return nil end
  local item = badge ~= 0 and item_of(badge) or 0
  return record, badge, item, read("u16", record + F.play_count) or 0, read("u32", record + F.attribute) or 0
end

local function role_of_badge(badge, item)
  if badge == 0 then return ROLE.NONE end
  for role, badge_item in pairs(BADGE_ITEM) do
    if item == badge_item then return role end
  end
  return ROLE.OTHER
end

local function native_role(attribute)
  if band(attribute, NATIVE_COACH) ~= 0 then return ROLE.COACH end
  if band(attribute, NATIVE_MANAGER) ~= 0 then return ROLE.MANAGER end
  return ROLE.NONE
end

-- What setting `role` takes: drop the badge, clear the creation-time staff bits, put the role's badge on.
local function plan(role, badge, item, attribute)
  if not role or role < ROLE.NONE or role > ROLE.MANAGER then return nil, STATUS.BAD_ARGUMENTS end
  local native = band(attribute, NATIVE_COACH + NATIVE_MANAGER) ~= 0
  if role == ROLE.NONE then
    return { unequip = badge ~= 0, clear_native = native }
  end
  if role_of_badge(badge, item) == role then return { unequip = false, clear_native = false } end
  return { unequip = badge ~= 0, equip = BADGE_ITEM[role], clear_native = native }
end

-- The matches the player still needs before he may wear a medal (0 when none; BasicQOL's thresholds).
local function matches_missing(p, badge, plays, attribute)
  if not p.equip or badge ~= 0 then return 0 end
  local function threshold(key)
    local ok, value = pcall(VRFW.state.get, key)
    return ok and tonumber(value) or 0
  end
  local native = band(attribute, NATIVE_COACH + NATIVE_MANAGER) ~= 0
  local need = threshold(native and MATCHES_REQUIRED_CREATED or MATCHES_REQUIRED)
  return math.max(0, need - plays)
end

local function engine(fn, hdl, value)
  if buffers == nil then
    buffers = { handle = VRFW.memory.buffer(HANDLE_BUFFER_NAME, BUFFER_BYTES), item = VRFW.memory.buffer(ITEM_BUFFER_NAME, BUFFER_BYTES) }
  end
  write("u32", buffers.handle, hdl)
  write("u32", buffers.item, value)
  return (pcall(VRFW.call, fn, buffers.handle, buffers.item))
end

-- Puts the medal of badge item `item` on `hdl`. The engine equips from the stack that holds the item (one stack serves
-- every wearer); with no stack (the medals are no longer sold nor dropped) one copy is added first, once.
local function equip_badge(hdl, item)
  if not engine(BADGE_EQUIP, hdl, item) then return false end
  local _, badge = state(hdl)
  if badge ~= 0 or not VRFW.is_on(ITEM_ADD) then return true end
  if not pcall(VRFW.call, ITEM_ADD, buffers.handle, item, 1, 0) then return false end
  info(string.format("SET_ROLE(%s): no stack of badge item %s; one copy added", hex(hdl), hex(item)))
  return engine(BADGE_EQUIP, hdl, item)
end

-- Takes badge `badge` off by hand when the engine left it on (its equipped count down by one).
local function release_by_hand(record, badge)
  local F = layout()
  local p = inventory_record(badge)
  if p then
    local item, equipped = read("u32", p + F.item), read("u32", p + F.equipped)
    if (item == BADGE_ITEM[ROLE.COACH] or item == BADGE_ITEM[ROLE.MANAGER]) and equipped and equipped > 0 then
      write("u32", p + F.equipped, equipped - 1)
    end
  end
  write("u32", record + F.badge, 0)
end

-- The role of `hdl` after the change, or nil and the status that stopped it. `missing_out` nil: the matches a medal
-- needs are not asked (the role a team slot gives).
local function change(hdl, role, missing_out)
  local _, badge, item, plays, attribute = state(hdl)
  if badge == nil then return nil, STATUS.NO_RECORD end
  local p, why = plan(role, badge, item, attribute)
  if not p then return nil, why end
  if missing_out ~= nil then
    missing_out.count = matches_missing(p, badge, plays, attribute)
    if missing_out.count > 0 then return nil, STATUS.NEED_MATCHES end
  end
  if p.unequip then
    if not engine(BADGE_UNEQUIP, hdl, badge) then return nil, STATUS.EXCEPTION end
    local record, left = state(hdl)
    if not record then return nil, STATUS.NO_RECORD end
    if left ~= 0 then
      warn(string.format("SET_ROLE(%s): the engine left badge %s (item %s); released by hand", hex(hdl), hex(left), hex(item)))
      release_by_hand(record, left)
    end
  end
  if p.clear_native then
    local record, _, _, _, a = state(hdl)
    if not record then return nil, STATUS.NO_RECORD end
    local cleared = a - band(a, NATIVE_COACH + NATIVE_MANAGER)
    write("u32", record + layout().attribute, cleared)
    info(string.format("SET_ROLE(%s): creation-time staff bits cleared (attribute 0x%X -> 0x%X)", hex(hdl), a, cleared))
  end
  if p.equip and not equip_badge(hdl, p.equip) then return nil, STATUS.EXCEPTION end
  local _, b, now = state(hdl)
  if b == nil then return nil, STATUS.NO_RECORD end
  return role_of_badge(b, now)
end

--- CMND_VICTORYROADDELUXE_GET_ROLE (handle) -> role (0 none, 1 coach, 2 manager, 3 another badge), badge handle,
--- matches played, the role he was created with, 0; -5 when the handle has no saved record; false when off.
function VictoryRoadDeluxe.BoardRole.Get(hdl)
  if not ready() then return false end
  hdl = u32(hdl)
  local _, badge, item, plays, attribute = state(hdl)
  if badge == nil then return STATUS.NO_RECORD, 0, 0, 0, 0 end
  return role_of_badge(badge, item), badge, plays, native_role(attribute), 0
end

--- CMND_VICTORYROADDELUXE_SET_ROLE (handle, role 0..2) -> status (1 done, 0 refused, -1 bad arguments, -2 off,
--- -4 engine failure, -5 no record, -10 matches missing), the role now (the matches missing with -10; -1 on a failure).
function VictoryRoadDeluxe.BoardRole.Set(hdl, role)
  if not ready() then return false end
  hdl, role = u32(hdl), VRFW.value.integer(role, -1)
  local missing = { count = 0 }
  local now, why = change(hdl, role, missing)
  if staffed ~= nil and now ~= nil then staffed[hdl] = (now == ROLE.COACH or now == ROLE.MANAGER) and now or nil end
  local status, after
  if now ~= nil then
    status, after = now == role and STATUS.OK or STATUS.REFUSED, now
  elseif why == STATUS.NEED_MATCHES then
    status, after = why, missing.count
  else
    status, after = why, -1
  end
  info(string.format("SET_ROLE(%s, %s) -> status %d, role now %d", hex(hdl), tostring(role), status, after))
  return status, after
end

-- ------------------------------------------------------------------------------------------ the role of the team slot

-- The team set the players wear (Framework/Features/team_loadout.toml of VRFW; -1 = none), the roster write signal, the
-- record struct read in one batch over every saved player (player_sets_feature.toml) and the playing team of a squad.
local WORN_SET_STATE, ROSTER_SIGNAL = "VRFW.team_loadout.worn_set", "script:signal:VRFW.team_roster"
local RECORD_STRUCT, PLAYING_TEAM = "VictoryRoadDeluxe.CharaRecord", 0


-- The role team slot `position` gives.
local function role_of_slot(position)
  local T = VRFW.teams.config
  if type(position) ~= "number" or not T.is_staff(position) then return ROLE.NONE end
  return position == T.COACH_SLOT and ROLE.COACH or ROLE.MANAGER
end

-- { [handle] = role } of every saved player wearing a coach or manager medal: one read of every record's badge, then
-- the item of each badge found.
local function read_staffed()
  local cols = VRFW.character.saved_columns({ "handle", "addr" })
  local out = {}
  if #cols.handle == 0 then return out end
  local badges = (VRFW.memory.read_struct_columns(RECORD_STRUCT, cols.addr, { "Badge" }) or {}).Badge or {}
  for i, hdl in ipairs(cols.handle) do
    local badge = badges[i] or 0
    if badge ~= 0 then
      local role = role_of_badge(badge, item_of(badge))
      if role == ROLE.COACH or role == ROLE.MANAGER then out[hdl] = role end
    end
  end
  return out
end

-- The squad whose slots give the roles: the team set the players wear, else the party's active one (`active_only`: the
-- party's active one, the set a match is built from).
local function squad_in_use(active_only)
  local party = VRFW.squads.party()
  if party == nil then return nil end
  if not active_only then
    local ok, worn = pcall(VRFW.state.get, WORN_SET_STATE)
    worn = ok and tonumber(worn) or -1
    if worn >= 0 then return VRFW.squads.squad(worn, party) end
  end
  local L, active = VRFW.squads.layout(), VRFW.squads.active(party)
  if L == nil or active == nil or active >= L.set_count then return nil end
  local data = VRFW.memory.read_pointer(party + L.sets)
  return VRFW.memory.is_pointer(data) and data + active * L.set_size or nil
end

-- Whether roles may change now: offline, out of a match, on a save slot no mode reserved.
local function roles_follow_slots()
  if in_match or not ready() then return false end
  local okn, online = pcall(VRFW.online_play)
  if not okn or online then return false end
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return false end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  return not (okr and reserved)
end

-- Gives every saved player the role of his slot in the squad in use: a member in a staff slot its medal, anyone else
-- wearing a coach or manager medal none. Only a player whose role differs is written. `why` is for the log.
local function follow_slots(why, active_only)
  if not roles_follow_slots() then return end
  local squad = squad_in_use(active_only)
  if squad == nil then return end
  staffed = staffed or read_staffed()
  local want = {}
  for _, m in ipairs(VRFW.squads.members(squad, PLAYING_TEAM)) do
    local role = role_of_slot(m.position)
    if role ~= ROLE.NONE then want[m.handle] = role end
  end
  local changed = 0
  local function put(hdl, role)
    local now, err = change(hdl, role, nil)
    staffed[hdl] = (now == ROLE.COACH or now == ROLE.MANAGER) and now or nil
    if now == role then
      changed = changed + 1
    else
      warn(string.format("%s: %s keeps role %s (status %s), his slot gives %d", why, hex(hdl), tostring(now), tostring(err), role))
    end
  end
  for hdl in pairs(staffed) do
    if want[hdl] == nil then put(hdl, ROLE.NONE) end
  end
  for hdl, role in pairs(want) do
    if staffed[hdl] ~= role then put(hdl, role) end
  end
  if changed > 0 then info(string.format("%s: %d role(s) follow their team slots", why, changed)) end
end

VRFW.on(ROSTER_SIGNAL, function()
  local ok, e = pcall(follow_slots, "roster written", false)
  if not ok then warn("roster written: roles not followed: " .. tostring(e)) end
end)

-- A match is built from the party's active team set: its slots give the roles, then nothing changes until it ends.
VRFW.on("match:start_request", function()
  local ok, e = pcall(follow_slots, "match request", true)
  if not ok then warn("match request: roles not followed: " .. tostring(e)) end
  in_match = true
end)

for _, event in ipairs({ "match:end", "mode:leave", "game:reset", "save:slot_load" }) do
  VRFW.on(event, function()
    in_match = false
    if event ~= "match:end" then staffed = nil end
  end)
end
