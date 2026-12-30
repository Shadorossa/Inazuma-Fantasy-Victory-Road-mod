-- Cards that join a team set's side for one match and are no saved characters (docs/framework/match-guests.md). Call: in
-- a post handler of a hook of Match.BuildTeam (u8 side, ptr setup).
--- Library: puts guest cards in the empty places of a match team while the game builds it from a team set.

local Memory = VRFW.memory
local read, write = Memory.read, Memory.write

local M = {}

local CREATE, ADD = "Chara.CreateMatchCard", "Match.TeamAddEntry"
local MAX_LEVEL = 0xFFFF   -- the level argument of Chara.CreateMatchCard is a u16

local LAYOUT_NAMES = {
  teams = "Party.MatchTeams", team_size = "PartyMatchTeam", members = "PartyMatchTeam.Members",
  member_count = "Party.MatchTeamMemberCount", member_size = "PartyMatchMember", handle = "PartyMatchMember.Handle",
  number = "PartyMatchMember.Number", position = "PartyMatchMember.Position",
  setup_team = "MatchTeamSetup.Team", setup_set = "MatchTeamSetup.TeamSet", setup_kind = "MatchTeamSetup.Kind",
  setup_user = "MatchTeamSetup.UserSide",
  context_size = "MatchTeamContext", context_party = "MatchTeamContext.Party", context_setup = "MatchTeamContext.Setup",
  entry_size = "MatchTeamEntry", entry_side = "MatchTeamEntry.Side", entry_handle = "MatchTeamEntry.Handle",
  entry_position = "MatchTeamEntry.Position", entry_number = "MatchTeamEntry.Number", entry_card = "MatchTeamEntry.Card",
  options_size = "CharaCreateOptions", rates = "CharaCreateOptions.StatRates",
  rarity = "CharaCreateOptions.Rarity", kind = "CharaCreateOptions.Kind", own_rarity = "Chara.CardOwnRarity",
  default_kind = "Chara.CreateDefaultKind", rate_count = "Chara.CreateRateCount",
  user_pool = "Match.UserCardPool",
  rival_pool = "Match.RivalCardPool",
}

local LAYOUT, WHY = nil, nil
local function layout()
  if LAYOUT == nil and WHY == nil then
    local out, missing = VRFW.game.fields(LAYOUT_NAMES)
    if out == nil then
      WHY = "the game profile has no " .. tostring(missing)
    else
      LAYOUT = out
    end
  end
  return LAYOUT, WHY
end

-- A cleared buffer of the calling mod; nil when it has none.
local function cleared(name, size)
  local at = Memory.buffer("vrfw_guests_" .. name, size)
  return at ~= nil and Memory.write_bytes(at, string.rep("\0", size)) and at or nil
end

--- Advanced: true when the team setup is the user's side of the match.
function M.is_user_side(setup)
  local L = layout()
  return L ~= nil and Memory.is_pointer(setup) and (read("u8", setup + L.setup_user) or 0) ~= 0
end

--- Advanced: The team set a team setup builds a side from: { set (as the menus number it), kind (0 = 11 a side, 1 = 5 a
--- side) }; nil for a team_config team and an unreadable setup.
function M.squad_of(setup)
  local L = layout()
  if L == nil or not Memory.is_pointer(setup) or read("u32", setup + L.setup_team) ~= 0 then return nil end
  local set, kind = read("u8", setup + L.setup_set), read("u8", setup + L.setup_kind)
  if set == nil or kind == nil then return nil end
  return { set = set, kind = kind }
end

-- The members of the match team at `team`: taken places, taken shirt numbers and their mean level rounded up (nil
-- without a member).
local function built_members(L, team)
  local first = team + L.members
  local handles = Memory.read_array("u32", first + L.handle, L.member_count, L.member_size)
  local places = Memory.read_array("u8", first + L.position, L.member_count, L.member_size)
  local numbers = Memory.read_array("u16", first + L.number, L.member_count, L.member_size)
  if type(handles) ~= "table" or type(places) ~= "table" or type(numbers) ~= "table" then return nil end
  local out = { places = {}, numbers = {}, level = nil }
  local sum, count = 0, 0
  for i = 1, L.member_count do
    if (handles[i] or 0) ~= 0 then
      out.places[places[i]], out.numbers[numbers[i]] = true, true
      local ok, record = pcall(VRFW.character.record, handles[i])
      if ok and type(record) == "table" and tonumber(record.level) then
        sum, count = sum + record.level, count + 1
      end
    end
  end
  if count > 0 then out.level = math.ceil(sum / count) end
  return out
end

local function free_number(numbers)
  local n = 1
  while numbers[n] do n = n + 1 end
  return n
end

-- The match card of `param` at `level` in character pool `pool`: its handle; nil, why.
local function create(L, pool, param, level)
  local handle, options = cleared("handle", 4), cleared("options", L.options_size)
  if handle == nil or options == nil then return nil, "no native buffer" end
  local rates = {}
  for i = 1, L.rate_count do rates[i] = 1 end
  Memory.write_array("f32", options + L.rates, rates)
  write("u32", options + L.rarity, L.own_rarity)
  write("u32", options + L.kind, L.default_kind)
  local ok, err = pcall(VRFW.call, CREATE, handle, pool, param, level, options)
  if not ok then return nil, tostring(err) end
  local made = read("u32", handle) or 0
  if made == 0 then return nil, "the game made no character" end
  return made
end

--- Advanced: Puts `cards` ({ [place] = chara_param }) in the places of side `side` that no member holds, once the game has
--- built the team of `setup`: how many joined, and the refused ones as a list of { place, card, why }. They play at the
--- mean level of the built members (`alone_level` when there is none), with their card's own moves, and are no saved
--- characters: no EXP, nothing kept after the match. nil, why when the team cannot be written.
function M.add(side, setup, cards, alone_level)
  local L, why = layout()
  local party = VRFW.squads.party()
  if L == nil or party == nil then return nil, why or "no party block" end
  local teams = Memory.read_pointer(party + L.teams)
  if not Memory.is_pointer(teams) then return nil, "no match teams" end
  local built = built_members(L, teams + side * L.team_size)
  if built == nil then return nil, "the match team is not readable" end
  local level = math.max(1, math.min(MAX_LEVEL, math.floor(built.level or alone_level)))
  local pool = M.is_user_side(setup) and L.user_pool or L.rival_pool
  local places = {}
  for place in pairs(cards) do
    if not built.places[place] then places[#places + 1] = place end
  end
  table.sort(places)
  local joined, refused = 0, {}
  for _, place in ipairs(places) do
    local handle, err = create(L, pool, cards[place], level)
    local context, entry = cleared("context", L.context_size), cleared("entry", L.entry_size)
    if handle ~= nil and context ~= nil and entry ~= nil then
      local number = free_number(built.numbers)
      write("u64", context + L.context_party, party)
      write("u64", context + L.context_setup, setup)
      write("u8", entry + L.entry_side, side)
      write("u32", entry + L.entry_handle, handle)
      write("u8", entry + L.entry_position, place)
      write("u16", entry + L.entry_number, number)
      write("u32", entry + L.entry_card, cards[place])
      local ok, failed = pcall(VRFW.call, ADD, context, entry)
      if ok then
        built.numbers[number] = true
        joined = joined + 1
      else
        err = tostring(failed)
      end
    else
      err = err or "no native buffer"
    end
    if err ~= nil then refused[#refused + 1] = { place = place, card = cards[place], why = err } end
  end
  return joined, refused
end

return M
