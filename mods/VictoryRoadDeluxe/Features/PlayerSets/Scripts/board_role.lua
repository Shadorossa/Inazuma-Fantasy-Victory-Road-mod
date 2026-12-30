-- The coach / manager role of a saved player (Features/PlayerSets/player_sets_feature.toml): the role medal he wears on the ability board.
-- The role follows the team slot (owner 2026-11-30): the coach slot gives the coach's medal, a manager slot the
-- manager's, any other place none. The role belongs to each team set, so the medals are those of the team set in use
-- (VRFW.team_loadout.worn_set: the dock a lineup shows, else the active one), written at each roster write
-- (VRFW.team_roster), never in a match nor online. The game's staff slot rule reads only the badge, one player at a
-- time, for whatever team a screen shows (any team set, the 11v11 or the 5v5 team), and a match plays the team its
-- request names: both go through follow_team (roles follow the slots of team T), at each ask of the rule for that
-- player (FollowSlot), at each ask of the game's whole-team check (FollowTeam) and at the match request for the whole
-- team it plays. A player has ONE badge for every team set: the role is never stored per player, each team set keeps
-- its roles in its slots and the badge is put back from them at each check. The skill board's medal only shows it.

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
-- The badge items of the two roles.
local BADGE_ITEM = { [ROLE.COACH] = VRFW.crc32("abl_000002"), [ROLE.MANAGER] = VRFW.crc32("abl_000003") }
-- The role medal thresholds (VRFW, docs/framework/role-medal.md): matches a player needs before a medal, and the same
-- for a player created as staff.
local MATCHES_REQUIRED = "VRFW.role_medal.matches_required"
local MATCHES_REQUIRED_CREATED = "VRFW.role_medal.matches_required_created_role"
local HANDLE_BUFFER_NAME, ITEM_BUFFER_NAME, BUFFER_BYTES = "VictoryRoadDeluxe.role_handle", "VictoryRoadDeluxe.role_item", 8
-- The game's badge equip and unequip (handle buffer, item or badge buffer) and the inventory global
-- (Features/PlayerSets/player_sets_feature.toml).
local BADGE_EQUIP, BADGE_UNEQUIP = "VictoryRoadDeluxe.BadgeEquip", "VictoryRoadDeluxe.BadgeUnequip"
-- The game's refresh of a character (handle buffer, then the ability board commit's arguments 1, 0, 0): the 5 team
-- passive entries of the record are computed from the badge, so a role change without it leaves entries the next load
-- (a carried game's check) computes otherwise.
local CHARA_REFRESH, REFRESH_ARGS = "VictoryRoadDeluxe.CharaRefresh", { 1, 0, 0 }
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
      play_count = "CharaData.PlayCount", item = "InventoryRecord.Item",
      -- the attribute bits of a player created as coach or manager; read only, never written
      coach = "CharaData.AttributeCoach", manager = "CharaData.AttributeManager",
    })
    if not found then warn("the game profile has no field " .. tostring(missing) .. ": no role can change") end
    fields = found or false
  end
  return fields or nil
end

-- Whether the engine functions and the profile fields are there.
local function ready()
  return VRFW.is_on(BADGE_EQUIP) and VRFW.is_on(BADGE_UNEQUIP) and VRFW.is_on(CHARA_REFRESH) and layout() ~= nil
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
  local F = layout()
  if band(attribute, F.coach) ~= 0 then return ROLE.COACH end
  if band(attribute, F.manager) ~= 0 then return ROLE.MANAGER end
  return ROLE.NONE
end

-- What setting `role` takes: drop the badge, put the role's badge on. Only the medal changes: the attribute's
-- creation bits stay (owner 2026-12-01), so a player created as coach or manager keeps that for good.
local function plan(role, badge, item)
  if not role or role < ROLE.NONE or role > ROLE.MANAGER then return nil, STATUS.BAD_ARGUMENTS end
  if role == ROLE.NONE then return { unequip = badge ~= 0 } end
  if role_of_badge(badge, item) == role then return { unequip = false } end
  return { unequip = badge ~= 0, equip = BADGE_ITEM[role] }
end

-- The matches the player still needs before he may wear a medal (0 when none; the thresholds the game uses).
local function matches_missing(p, badge, plays, attribute)
  if not p.equip or badge ~= 0 then return 0 end
  local function threshold(key)
    local ok, value = pcall(VRFW.state.get, key)
    return ok and tonumber(value) or 0
  end
  local F = layout()
  local native = band(attribute, F.coach + F.manager) ~= 0
  local need = threshold(native and MATCHES_REQUIRED_CREATED or MATCHES_REQUIRED)
  return math.max(0, need - plays)
end

-- The engine call arguments, made once: the handle buffer holding `hdl`.
local function handle_buffer(hdl)
  if buffers == nil then
    buffers = { handle = VRFW.memory.buffer(HANDLE_BUFFER_NAME, BUFFER_BYTES), item = VRFW.memory.buffer(ITEM_BUFFER_NAME, BUFFER_BYTES) }
  end
  write("u32", buffers.handle, hdl)
  return buffers.handle
end

local function engine(fn, hdl, value)
  local handle = handle_buffer(hdl)
  write("u32", buffers.item, value)
  return (pcall(VRFW.call, fn, handle, buffers.item))
end

-- Recomputes `hdl` as the ability board does after a badge change (`Chara.RefreshByHandle`).
local function refresh(hdl)
  return (pcall(VRFW.call, CHARA_REFRESH, handle_buffer(hdl), table.unpack(REFRESH_ARGS)))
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

-- The role of `hdl` after the change, or nil and the status that stopped it. `missing_out` nil: the matches a medal
-- needs are not asked (the role a team slot gives).
local function change(hdl, role, missing_out)
  local _, badge, item, plays, attribute = state(hdl)
  if badge == nil then return nil, STATUS.NO_RECORD end
  local p, why = plan(role, badge, item)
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
      -- the save is written only through the engine: a medal it kept on stays, and the change is refused
      warn(string.format("SET_ROLE(%s): the engine left badge %s (item %s) on; role not changed", hex(hdl), hex(left), hex(item)))
      return nil, STATUS.EXCEPTION
    end
  end
  if p.equip and not equip_badge(hdl, p.equip) then return nil, STATUS.EXCEPTION end
  if (p.unequip or p.equip) and not refresh(hdl) then
    warn(string.format("SET_ROLE(%s): the character refresh after the role change failed", hex(hdl)))
    return nil, STATUS.EXCEPTION
  end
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

-- The team set the players wear (Teams/Docks/Features/team_loadout.toml of VRFW; -1 = none), the roster write signal, the
-- record struct read in one batch over every saved player (player_sets_feature.toml), and the two teams of a team set:
-- the 11-a-side and the 5-a-side one (retail soccer_formation_menu_inc OnInitFormationCommon: team 0, small team 1).
local WORN_SET_STATE, ROSTER_SIGNAL = "VRFW.team_loadout.worn_set", "script:signal:VRFW.team_roster"
local RECORD_STRUCT, ELEVEN_TEAM, FIVE_TEAM = "VictoryRoadDeluxe.CharaRecord", 0, 1
-- A match request (Match.StartRequest's second argument): the team set of the player's team and the match info's type.
local REQUEST_FIELDS = { set = "MatchStartRequest.TeamSet", info = "Match.StartRequestInfo", type = "MatchInfo.MatchType" }


-- The role team slot `position` gives.
local function role_of_slot(position)
  local T = VRFW.teams.config
  if type(position) ~= "number" or not T.is_staff(position) then return ROLE.NONE end
  return position == T.COACH_SLOT and ROLE.COACH or ROLE.MANAGER
end

-- The role `hdl` wears now (his badge read back), nil without a saved record.
local function worn_role(hdl)
  local _, badge, item = state(hdl)
  if badge == nil then return nil end
  return role_of_badge(badge, item)
end

-- Whether a player wearing `now` must change to wear the role `want` of his slot: a coach or manager medal on a player
-- whose slot gives another role, or no such medal on a staff slot. A badge of another item stays off a staff role's way
-- only outside staff slots.
local function differs(now, want)
  if now == want then return false end
  return not (want == ROLE.NONE and now == ROLE.OTHER)
end

-- Gives `hdl` the role `role` of his slot and keeps the staffed cache on what he wears after it, also when the change
-- failed half way. Answers the role he wears and the status that stopped the change (nil when done).
local function follow(hdl, role, why)
  local now, err = change(hdl, role, nil)
  if now == nil then now = worn_role(hdl) end
  if staffed ~= nil then staffed[hdl] = (now == ROLE.COACH or now == ROLE.MANAGER) and now or nil end
  if now ~= role then
    warn(string.format("%s: %s keeps role %s (status %s), his slot gives %d", why, hex(hdl), tostring(now), tostring(err), role))
  end
  return now, err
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

-- The team set whose 11-a-side team the roster sync follows: the one the players wear, else the party's active one.
local function set_in_use()
  local party = VRFW.squads.party()
  if party == nil then return nil end
  local ok, worn = pcall(VRFW.state.get, WORN_SET_STATE)
  worn = ok and tonumber(worn) or -1
  if worn >= 0 then return worn end
  return VRFW.squads.active(party)
end

-- Whether the active slot `slot` is a mode's own game whose teams play as the player's ([config.player_sets] role_games).
local function role_game(slot)
  for _, claim in ipairs(VRFW.config("player_sets.role_games") or {}) do
    if VRFW.slots.claimed(claim) == slot then return true end
  end
  return false
end

-- Whether roles may change now: offline, out of a match, with the players of the active save slot in memory (not between
-- a game reset and the next load), on a slot no mode reserved or in a mode's own game that takes the roles.
local function roles_follow_slots()
  if in_match or not ready() or not VRFW.character.card_ids_ready() then return false end
  local okn, online = pcall(VRFW.online_play)
  if not okn or online then return false end
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return false end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  return not (okr and reserved) or role_game(slot)
end

-- Gives every saved player the role of his slot in the squad in use: a member in a staff slot its medal, anyone else
-- wearing a coach or manager medal none. Only a player whose role differs is written. `why` is for the log.
local function follow_slots(why)
  if not roles_follow_slots() then return end
  local party, set = VRFW.squads.party(), set_in_use()
  local squad = party and set and VRFW.squads.squad(set, party)
  if squad == nil then return end
  staffed = staffed or read_staffed()
  local want = {}
  for _, m in ipairs(VRFW.squads.members(squad, ELEVEN_TEAM)) do
    local role = role_of_slot(m.position)
    if role ~= ROLE.NONE then want[m.handle] = role end
  end
  local changed = 0
  local function put(hdl, role)
    if follow(hdl, role, why) == role then changed = changed + 1 end
  end
  for hdl in pairs(staffed) do
    if want[hdl] == nil then put(hdl, ROLE.NONE) end
  end
  for hdl, role in pairs(want) do
    if staffed[hdl] ~= role then put(hdl, role) end
  end
  if changed > 0 then info(string.format("%s: %d role(s) follow their team slots", why, changed)) end
end

-- Roles follow the slots of team `team` of team set `set`: each member (only `only` when given) whose worn role differs
-- from the one his slot there gives takes it. Answers how many changed and the role `only` wears after it (nil when he
-- is not in that team). `why` is for the log.
local function follow_team(set, team, why, only)
  local party = VRFW.squads.party()
  local squad = party and VRFW.squads.squad(set, party)
  if squad == nil then return 0, nil end
  local changed, worn = 0, nil
  for _, m in ipairs(VRFW.squads.members(squad, team)) do
    if only == nil or m.handle == only then
      local want, now = role_of_slot(m.position), worn_role(m.handle)
      if now ~= nil and differs(now, want) then
        now = follow(m.handle, want, why)
        if now == want then
          changed = changed + 1
          info(string.format("%s: %s wears role %d of his slot %d", why, hex(m.handle), want, m.position))
        end
      end
      if only ~= nil then return changed, now end
    end
  end
  return changed, nil
end

--- CMND_VICTORYROADDELUXE_FOLLOW_SLOT_ROLE (handle, team set, team) -> the role he wears now (0 none, 1 coach, 2
--- manager, 3 another badge); false when roles do not follow slots now or he is not in that team. The game asks its
--- staff slot rule (CMND_CHECK_TEAM_CHARA_ORGANIZATION, a badge read per member) for the team a screen shows, which
--- may be any team set and either of its teams: the role of his slot there is put on first, so the answer is always
--- about the roles that team gives (Features/PlayerSets/Patches/all/100_victoryroaddeluxe_staff_slot_roles.lua).
function VictoryRoadDeluxe.BoardRole.FollowSlot(hdl, set, team)
  if not roles_follow_slots() then return false end
  hdl, set, team = u32(hdl), VRFW.value.integer(set, -1), VRFW.value.integer(team, -1)
  if hdl == 0 or set < 0 or team < 0 then return false end
  local _, now = follow_team(set, team, string.format("staff slot check (team set %d, team %d)", set, team), hdl)
  return now or false
end

-- Roles follow the slots of every member of team `team` of team set `set`; logs how many changed. Answers that count.
local function follow_whole_team(set, team, why)
  local changed = follow_team(set, team, why)
  if changed > 0 then info(string.format("%s: %d role(s) follow their team slots", why, changed)) end
  return changed
end

--- CMND_VICTORYROADDELUXE_FOLLOW_TEAM_ROLES (team set, team) -> how many members changed role; false when roles do not
--- follow slots now. The game's whole-team check (CMND_TEAM_MEMBER_CHECK 1538643580, MENU_DEF.IsRequestToDisplay-
--- TeamDockMemberErrorMessage: the active team at the dock's Back / edit rows, a match's start screens) reads every
--- member's badge at once without asking the per-player rule: each member takes the role of his slot in that team
--- first, so a team list that shows another team set (whose slots gave the roles meanwhile) never fails the active one
--- (Features/PlayerSets/Patches/all/100_victoryroaddeluxe_staff_slot_roles.lua).
function VictoryRoadDeluxe.BoardRole.FollowTeam(set, team)
  if not roles_follow_slots() then return false end
  set, team = VRFW.value.integer(set, -1), VRFW.value.integer(team, -1)
  if set < 0 or team < 0 then return false end
  return follow_whole_team(set, team, string.format("team check (team set %d, team %d)", set, team))
end

VRFW.on(ROSTER_SIGNAL, function()
  local ok, e = pcall(follow_slots, "roster written")
  if not ok then warn("roster written: roles not followed: " .. tostring(e)) end
end)

-- The team a match request plays: the request's team set and, in it, the 5-a-side team for a small match (the match
-- mode catalog's small types, VRFW.match.is_small) or the 11-a-side one. Nil when the request is not readable.
local function request_team(request)
  if type(request) ~= "number" or not VRFW.memory.readable(request) then return nil end
  local F, missing = VRFW.game.fields(REQUEST_FIELDS)
  if not F then
    warn("match request: the game profile has no field " .. tostring(missing) .. ": roles not followed")
    return nil
  end
  local set, kind = VRFW.memory.read("u8", request + F.set), VRFW.memory.read("u8", request + F.info + F.type)
  if set == nil or kind == nil then return nil end
  return set, VRFW.match.is_small(kind) and FIVE_TEAM or ELEVEN_TEAM
end

-- A match is built from the team its request names: that team's slots give the roles, then nothing changes until it
-- ends.
VRFW.on("match:start_request", function(ev)
  local ok, e = pcall(function()
    if not roles_follow_slots() then return end
    local set, team = request_team(ev.args and ev.args[2])
    if set == nil then return end
    follow_whole_team(set, team, string.format("match request (team set %d, team %d)", set, team))
  end)
  if not ok then warn("match request: roles not followed: " .. tostring(e)) end
  in_match = true
end)

-- save:in_memory: a framework restore replaced the game in memory (a team dock session's end drops its temporary
-- players, the career's club among them): the medals read before it belong to players who may be gone.
for _, event in ipairs({ "match:end", "mode:leave", "game:reset", "save:slot_load", "save:in_memory" }) do
  VRFW.on(event, function()
    in_match = false
    if event ~= "match:end" then staffed = nil end
  end)
end
