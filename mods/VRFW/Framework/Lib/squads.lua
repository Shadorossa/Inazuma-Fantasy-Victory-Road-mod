-- The player's squads (team docks): active squad, its members. Call: in a handler (not while the script loads).
--- Library: team squads and their physical and logical layout.
local Memory = VRFW.memory

local M = {}

local LOGICAL_TO_PHYSICAL = "Party.LogicalToPhysical"
local RECOUNT_TEAM_INFO = "Party.RecountTeamInfo"
local SET_ORGANIZED_FLAG_BIT = "Party.SetOrganizedFlagBit"
-- the built-in game root global and the profile offset of its party block
local GAME_ROOT, ROOT_PARTY = "game_root", "Game.RootParty"

local LAYOUT = nil
local LAYOUT_WHY = nil

--- Advanced: The squad layout from the game profile; nil, why when a field is missing.
function M.layout()
  if LAYOUT ~= nil or LAYOUT_WHY ~= nil then
    return LAYOUT, LAYOUT_WHY
  end
  local names = {
    sets = "Party.TeamSets", set_count = "Party.TeamSetCount", active = "Party.ActiveTeamSet", set_size = "TeamSet",
    team_size = "TeamInfo", members = "TeamInfo.Members", member_count = "Party.TeamSetMemberCount",
    member_size = "TeamSetMember", member_handle = "TeamSetMember.Handle", member_position = "TeamSetMember.Position",
    counters = "TeamInfo.Counters",
  }
  local out, missing = VRFW.game.fields(names)
  if out == nil then
    LAYOUT_WHY = "the game profile has no " .. tostring(missing)
    VRFW.warn("party_squads: " .. LAYOUT_WHY)
    return nil, LAYOUT_WHY
  end
  LAYOUT = out
  return LAYOUT
end

--- VRFW.squads.physical_index(logical): the stored index of a squad shown as `logical`, or nil. Call: in a handler (not while the script loads).
function M.physical_index(logical)
  local L = M.layout()
  if L == nil or type(logical) ~= "number" then
    return nil
  end
  local ok, p = pcall(VRFW.call, LOGICAL_TO_PHYSICAL, 0, logical)
  if ok and type(p) == "number" and p >= 0 and p < L.set_count then
    return p
  end
  return nil
end

--- VRFW.squads.logical_index(physical): the shown number of the squad stored at `physical`, or nil (the inverse of
--- physical_index). Call: in a handler (not while the script loads).
function M.logical_index(physical)
  local L = M.layout()
  if L == nil or type(physical) ~= "number" then
    return nil
  end
  for logical = 0, L.set_count - 1 do
    if M.physical_index(logical) == physical then
      return logical
    end
  end
  return nil
end

--- VRFW.squads.active([party]): the active team set as its shown (logical) number, the party's vsUseTeamSet, or nil;
--- its squad is VRFW.squads.squad(active, party), never the stored index. Call: in a handler (not while the script loads).
function M.active(party)
  local L = M.layout()
  if L == nil or not Memory.is_pointer(party) then
    return nil
  end
  return Memory.read("u8", party + L.active)
end

--- VRFW.squads.squad(logical[, party]): the address of a squad by its shown number, or nil. Call: in a handler (not while the script loads).
function M.squad(logical, party)
  local L = M.layout()
  if L == nil or not Memory.is_pointer(party) then
    return nil
  end
  local data = Memory.read_pointer(party + L.sets)
  local p = data and M.physical_index(logical)
  if p == nil then
    return nil
  end
  return data + p * L.set_size
end

--- Internal: The address of team `team` of `squad`; nil when unreadable.
function M.team(squad, team)
  local L = M.layout()
  if L == nil or not Memory.is_pointer(squad) or type(team) ~= "number" then
    return nil
  end
  return squad + team * L.team_size
end

--- VRFW.squads.members(squad, team): the members of one team of a squad, as a list of { slot, handle, address,
--- position } (position: the member's place byte, VRFW.teams.config.is_staff tells a staff place). Call: in a handler
--- (not while the script loads).
function M.members(squad, team)
  local out = {}
  local L = M.layout()
  local first = M.team(squad, team)
  if first == nil then
    return out
  end
  first = first + L.members
  local handles = VRFW.memory.read_array("u32", first + L.member_handle, L.member_count, L.member_size)
  local ok = handles ~= nil
  if not ok or type(handles) ~= "table" then
    return out
  end
  local positions = VRFW.memory.read_array("u8", first + L.member_position, L.member_count, L.member_size)
  if type(positions) ~= "table" then positions = {} end
  for k = 0, L.member_count - 1 do
    local handle = handles[k + 1] or 0
    if handle ~= 0 then
      out[#out + 1] = { slot = k, handle = handle, address = first + k * L.member_size, position = positions[k + 1] }
    end
  end
  return out
end

--- Advanced: The address of team `kind` (0..2) of stored team set `set` (its physical index, as the match setup reads
--- it: VRFW.ai.team_set) in `party` (the party block when nil); nil when unreadable.
function M.stored_team(set, kind, party)
  local L = M.layout()
  party = party or M.party()
  if L == nil or not Memory.is_pointer(party) or type(set) ~= "number" or type(kind) ~= "number" then
    return nil
  end
  if set < 0 or set >= L.set_count or kind < 0 or (kind + 1) * L.team_size > L.set_size then
    return nil
  end
  local data = Memory.read_pointer(party + L.sets)
  if not Memory.is_pointer(data) then
    return nil
  end
  return data + set * L.set_size + kind * L.team_size
end

--- Advanced: The party block from the built-in game root (the block every squad lives in); nil when unreadable.
function M.party()
  local root, at = VRFW.game.global(GAME_ROOT), VRFW.game.field(ROOT_PARTY)
  if not Memory.is_pointer(root) or type(at) ~= "number" then
    return nil
  end
  local party = Memory.read_pointer(root + at)
  return Memory.is_pointer(party) and party or nil
end

-- The entries of the field party: address, count, bytes of one; nil when unreadable.
local function field_entries()
  local L, missing = VRFW.game.fields({ list = "Party.FieldParty", count = "Party.FieldPartyCount", size = "Party.FieldPartyMember" })
  if L == nil then
    VRFW.warn("party_squads: the game profile has no " .. tostring(missing))
    return nil
  end
  local party = M.party()
  local list = party and Memory.read_pointer(party + L.list)
  if not Memory.is_pointer(list) then
    return nil
  end
  return list, L.count, L.size
end

--- Advanced: The handles of the players who walk the field (the story party), the leader's place first; nil when unreadable.
function M.field_party()
  local list, count, size = field_entries()
  local handles = list and Memory.read_array("u32", list, count, size)
  if type(handles) ~= "table" then
    return nil
  end
  local out = {}
  for k = 1, count do
    if (handles[k] or 0) ~= 0 then out[#out + 1] = handles[k] end
  end
  return out
end

--- Advanced: Makes `handles` the players who walk the field, the first one their leader; true, or false when not written.
function M.set_field_party(handles)
  local list, count, size = field_entries()
  local root, at = VRFW.game.global(GAME_ROOT), VRFW.game.field("Game.RootPlayData")
  local leader = VRFW.game.field("PlayData.FieldLeader")
  local play = Memory.is_pointer(root) and at and Memory.read_pointer(root + at)
  if list == nil or leader == nil or not Memory.is_pointer(play) or #handles < 1 or #handles > count then
    return false
  end
  local ok = true
  for k = 0, count - 1 do
    local entry = list + k * size
    if handles[k + 1] ~= nil then
      ok = Memory.write("u32", entry, handles[k + 1]) and ok
    else
      ok = Memory.write_bytes(entry, string.rep("\0", size)) and ok
    end
  end
  return Memory.write("u8", play + leader, 0) and ok
end

--- Advanced: The address of the field team, the stored team the game fills the field party from at every field build;
--- nil when unreadable.
function M.field_team()
  local at, missing = VRFW.game.fields({ set = "Party.FieldTeamSet", kind = "Party.FieldTeam" })
  if at == nil then
    VRFW.warn("party_squads: the game profile has no " .. tostring(missing))
    return nil
  end
  return M.stored_team(at.set, at.kind)
end

--- Advanced: The member handles of every team of every stored squad of `party` (the party block when nil), each once.
function M.every_member(party)
  party = party or M.party()
  local L = M.layout()
  local data = L ~= nil and Memory.is_pointer(party) and Memory.read_pointer(party + L.sets) or nil
  if not Memory.is_pointer(data) then
    return {}
  end
  local out, seen = {}, {}
  for p = 0, L.set_count - 1 do
    for team = 0, math.floor(L.set_size / L.team_size) - 1 do
      for _, m in ipairs(M.members(data + p * L.set_size, team)) do
        if not seen[m.handle] then
          seen[m.handle] = true
          out[#out + 1] = m.handle
        end
      end
    end
  end
  return out
end

-- The position bytes the game's member count groups (count 0xDA5690): coach, managers, bench; anything else is pitch.
local POSITION = { COACH = 0x13, SUPPORT_FIRST = 0x10, SUPPORT_LAST = 0x12, BENCH_FIRST = 0x14, BENCH_LAST = 0x1C }
--- Advanced: The place groups of the member counters after the total (TeamInfo.Counters + group).
M.PLACE_GROUP = { PITCH = 1, COACH = 2, SUPPORT = 3, BENCH = 4 }

--- Advanced: The place group (M.PLACE_GROUP) the game counts a member of position byte `pos` in.
function M.place_group(pos)
  if pos == POSITION.COACH then return M.PLACE_GROUP.COACH end
  if pos >= POSITION.SUPPORT_FIRST and pos <= POSITION.SUPPORT_LAST then return M.PLACE_GROUP.SUPPORT end
  if pos >= POSITION.BENCH_FIRST and pos <= POSITION.BENCH_LAST then return M.PLACE_GROUP.BENCH end
  return M.PLACE_GROUP.PITCH
end

-- Writes the member counters of the team at `team` (`memberNum`, then the four place groups) from its member places,
-- as the game's own count 0xDA5690 does and Party.Load does for every team after a load: true; false, why.
local function count_members(L, team)
  local counts = { [0] = 0, 0, 0, 0, 0 }
  for m = 0, L.member_count - 1 do
    local at = team + L.members + m * L.member_size
    local h = Memory.read("u32", at + L.member_handle)
    if h == nil then return false, "member place " .. m .. " not readable" end
    if h ~= 0 then
      local pos = Memory.read("u8", at + L.member_position)
      if pos == nil then return false, "member place " .. m .. " position not readable" end
      local g = M.place_group(pos)
      counts[0], counts[g] = counts[0] + 1, counts[g] + 1
    end
  end
  for i = 0, 4 do
    if not Memory.write("u8", team + L.counters + i, counts[i]) then return false, "counter " .. i .. " not written" end
  end
  return true
end

--- Advanced: Makes the game recount the team at `team_address` as a load does: the member counters (`memberNum`
--- and the place groups) from its member places, then Party.RecountTeamInfo (synergy marks): true; false, why.
function M.recount(team_address)
  local L, why = M.layout()
  if L == nil then
    return false, why
  end
  local counted, cerr = count_members(L, team_address)
  if not counted then
    return false, cerr
  end
  local ok, e = pcall(VRFW.call, RECOUNT_TEAM_INFO, team_address)
  if ok then
    return true
  end
  return false, tostring(e)
end

--- Advanced: Empties the places of the team at `team_address` whose member `gone(handle)` answers true for, and recounts
--- it: how many left; nil, why. The place keeps its number and position.
function M.take_out(team_address, gone)
  local L, why = M.layout()
  if L == nil then
    return nil, why
  end
  local left = 0
  for m = 0, L.member_count - 1 do
    local at = team_address + L.members + m * L.member_size + L.member_handle
    local handle = Memory.read("u32", at)
    if handle == nil then return nil, "member place " .. m .. " not readable" end
    if handle ~= 0 and gone(handle) then
      if not Memory.write("u32", at, 0) then return nil, "member place " .. m .. " not written" end
      left = left + 1
    end
  end
  if left > 0 then
    local ok, e = M.recount(team_address)
    if not ok then return nil, e end
  end
  return left
end

--- Advanced: Sets the organized flag of `member` in dock `dock`: true; false, why.
function M.set_organized(member, dock, on)
  local ok, e = pcall(VRFW.call, SET_ORGANIZED_FLAG_BIT, member, dock, on)
  if ok then
    return true
  end
  return false, tostring(e)
end

return M
