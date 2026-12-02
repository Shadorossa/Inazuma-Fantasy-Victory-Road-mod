--- Advanced: Library: the roster place of the cards the passive configuration follows (docs/framework/passive-config.md
--- section 2c): a player place, a staff place (a manager or the coach, VRFW.teams.config.is_staff) or no team at all.
--- Out of a match the places come from the save's squads (the active one first); in a match from the two match teams.
--- A place is { place = rules.PLACE_PLAYER | PLACE_STAFF, role = staff role name or nil }.
local Memory = VRFW.memory
local Rules = VRFW.passive_config.rules

local M = {}

-- the team of a squad that plays (the other two are the bench pages of that squad)
local PLAYING_TEAM = 0

local MATCH_LAYOUT, MATCH_WHY = nil, nil

--- Advanced: The staff roles of the staff places: the names of the [[VRFW.Passive.ConfigStaffRole]] records whose
--- passives a card in that place takes.
M.ROLE_COACH, M.ROLE_MANAGER = "coach", "manager"

local PLAYER_PLACE = { place = Rules.PLACE_PLAYER }
local COACH_PLACE = { place = Rules.PLACE_STAFF, role = M.ROLE_COACH }
local MANAGER_PLACE = { place = Rules.PLACE_STAFF, role = M.ROLE_MANAGER }

--- Advanced: The roster place of a member whose place byte is `position`.
function M.place_of(position)
  local T = VRFW.teams.config
  if type(position) ~= "number" or not T.is_staff(position) then return PLAYER_PLACE end
  return position == T.COACH_SLOT and COACH_PLACE or MANAGER_PLACE
end

--- Advanced: One text of a place (nil = outside), to compare places.
function M.text(p)
  if p == nil then return Rules.PLACE_OUTSIDE end
  return p.role and (p.place .. ":" .. p.role) or p.place
end

-- the members of the playing team of squad address `squad` into `out` ({ [handle] = place }); a handle already placed
-- keeps its place unless `staff_wins` and this squad seats him as staff
local function add_squad(out, squad, staff_wins)
  for _, m in ipairs(VRFW.squads.members(squad, PLAYING_TEAM)) do
    local place = M.place_of(m.position)
    if out[m.handle] == nil or (staff_wins and place.place == Rules.PLACE_STAFF) then out[m.handle] = place end
  end
end

-- the VRFW.State key of the team set the players wear (Teams/Docks/Features/team_loadout.toml; -1 = none)
local WORN_SET_STATE = "VRFW.team_loadout.worn_set"

-- The address of the squad in use: the team set the players wear (a lineup shows it, else the active one), else the
-- party's active squad; nil when none.
local function squad_in_use(party, data, L)
  local ok, worn = pcall(VRFW.state.get, WORN_SET_STATE)
  worn = ok and tonumber(worn) or -1
  if worn >= 0 then
    local squad = VRFW.squads.squad(worn, party)
    if squad ~= nil then return squad end
  end
  local active = VRFW.squads.active(party)
  if active ~= nil and active < L.set_count then return data + active * L.set_size end
  return nil
end

--- Advanced: { [saved handle] = place } of every card in the save's squads: the place in the squad in use (the team
--- set the players wear: a lineup shows it, else the active one), else a staff place in any other squad, else a player
--- place; a card in no squad is not listed (outside). nil, why when the party block is not readable. Call: in a handler.
function M.squads()
  local party = VRFW.squads.party()
  local L, why = VRFW.squads.layout()
  if party == nil or L == nil then return nil, why or "no party block" end
  local data = Memory.read_pointer(party + L.sets)
  if not Memory.is_pointer(data) then return nil, "no team sets" end
  local in_use = squad_in_use(party, data, L)
  local out = {}
  if in_use ~= nil then add_squad(out, in_use, false) end
  local others = {}
  for p = 0, L.set_count - 1 do
    local squad = data + p * L.set_size
    if squad ~= in_use then add_squad(others, squad, true) end
  end
  for handle, place in pairs(others) do
    if out[handle] == nil then out[handle] = place end
  end
  return out
end

local LAST_ACTIVE = nil   -- "handle:position ..." of the active squad's playing team at the last check

--- Advanced: True when the active squad's playing team differs from the last check (members or places): the one read
--- a look at a character makes, so a write no signal named (another mod's) is still seen when a panel next needs it.
--- Call: in a handler.
function M.active_changed()
  local party = VRFW.squads.party()
  local L = VRFW.squads.layout()
  if party == nil or L == nil then return false end
  local data = Memory.read_pointer(party + L.sets)
  local active = VRFW.squads.active(party)
  if not Memory.is_pointer(data) or active == nil or active >= L.set_count then return false end
  local first = data + active * L.set_size + PLAYING_TEAM * L.team_size + L.members
  local handles = Memory.read_array("u32", first + L.member_handle, L.member_count, L.member_size)
  local positions = Memory.read_array("u8", first + L.member_position, L.member_count, L.member_size)
  if type(handles) ~= "table" or type(positions) ~= "table" then return false end
  local parts = { tostring(active) }
  for i = 1, L.member_count do parts[#parts + 1] = (handles[i] or 0) .. ":" .. (positions[i] or 0) end
  local now = table.concat(parts, " ")
  local changed = LAST_ACTIVE ~= nil and now ~= LAST_ACTIVE
  LAST_ACTIVE = now
  return changed
end

local function match_layout()
  if MATCH_LAYOUT ~= nil or MATCH_WHY ~= nil then return MATCH_LAYOUT, MATCH_WHY end
  local out, missing = VRFW.game.fields({
    teams = "Party.MatchTeams", team_size = "PartyMatchTeam", members = "PartyMatchTeam.Members",
    member_count = "Party.MatchTeamMemberCount", member_size = "PartyMatchMember", handle = "PartyMatchMember.Handle",
    position = "PartyMatchMember.Position",
  })
  if out == nil then
    MATCH_WHY = "the game profile has no " .. tostring(missing)
    return nil, MATCH_WHY
  end
  MATCH_LAYOUT = out
  return MATCH_LAYOUT
end

--- Advanced: { [match handle] = place } of the members of both match teams (the copies the match reads); nil, why when
--- the match teams are not readable. Call: in a handler, in a match.
function M.match()
  local party = VRFW.squads.party()
  local L, why = match_layout()
  if party == nil or L == nil then return nil, why or "no party block" end
  local teams = Memory.read("u64", party + L.teams)
  if not Memory.is_pointer(teams) then return nil, "no match teams" end
  local out, n = {}, 0
  for team = 0, 1 do
    local first = teams + team * L.team_size + L.members
    local handles = Memory.read_array("u32", first + L.handle, L.member_count, L.member_size)
    local positions = Memory.read_array("u8", first + L.position, L.member_count, L.member_size)
    if type(handles) == "table" and type(positions) == "table" then
      for i = 1, L.member_count do
        local h = handles[i] or 0
        if h ~= 0 then
          out[h], n = M.place_of(positions[i]), n + 1
        end
      end
    end
  end
  if n == 0 then return nil, "the match teams have no members yet" end
  return out
end

--- Advanced: The handles whose place differs between the maps `old` and `new` ({ [handle] = place }; nil = empty).
function M.changed(old, new)
  local out = {}
  for h, place in pairs(new or {}) do
    if M.text(old and old[h]) ~= M.text(place) then out[#out + 1] = h end
  end
  for h in pairs(old or {}) do
    if new == nil or new[h] == nil then out[#out + 1] = h end
  end
  return out
end

return M
