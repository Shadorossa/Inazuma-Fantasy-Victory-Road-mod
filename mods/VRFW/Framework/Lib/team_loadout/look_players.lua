--- Advanced: Library: the players of the team set in use as the native table keys of the looks a team set gives its
--- players (the keeper swap and the kit combination, docs/framework/keeper-swap.md and kit-combination.md). Each script
--- runs in a VM of its own, so the scripts that list these players share this module instead of one script's globals;
--- the members come from the team loadout script through its export `TeamLoadout.Members` (another VM). Call: in a
--- handler.

local M = {}

-- the team set the players wear (Features/Docks/Code/team_loadout.toml; -1 = none)
local WORN_SET_STATE = "VRFW.team_loadout.worn_set"
-- the native table keys: { KIND_CARD, saved card handle } or { KIND_CHARA, chara id }. Match models, face icons and the
-- substitution refresh name a card; a menu model names only its character.
local KIND_CARD, KIND_CHARA = 1, 2

--- Advanced: The team set the players wear (-1 = none).
function M.worn_set()
  local ok, set = pcall(VRFW.state.get, WORN_SET_STATE)
  return ok and tonumber(set) or -1
end

-- The chara id of saved card `hdl`, nil when its record is not readable.
local function chara_of(hdl)
  local ok, rec = pcall(VRFW.character.record, hdl)
  if not ok or type(rec) ~= "table" or not rec.param then return nil end
  local okb, chara = pcall(VRFW.character.base_of, rec.param)
  if okb and type(chara) == "number" and chara ~= 0 then return chara end
  return nil
end

--- Advanced: The native table keys of every player of team set `set` ({ 1, saved card handle } and { 2, chara id }) and
--- the listed handles as text words; nil + why when the members are not readable.
function M.member_keys(set)
  local ok, members = pcall(VRFW.call_export, "VRFW", "TeamLoadout.Members", set)
  if not ok then return nil, tostring(members) end
  if type(members) ~= "string" then return nil, "no member list" end
  local keys, words = {}, {}
  for word in string.gmatch(members, "[^,]+") do
    local hdl = tonumber(word)
    if hdl ~= nil and hdl ~= 0 then
      keys[#keys + 1] = { KIND_CARD, hdl }
      words[#words + 1] = word
      local chara = chara_of(hdl)
      if chara ~= nil then keys[#keys + 1] = { KIND_CHARA, chara } end
    end
  end
  return keys, words
end

--- Advanced: The native table entries listing every player of team set `set` with `value` (the keys of
--- M.member_keys) and the listed handles as text words; nil + why when the members are not readable.
function M.member_entries(set, value)
  local keys, words = M.member_keys(set)
  if keys == nil then return nil, words end
  local entries = {}
  for i, key in ipairs(keys) do
    entries[i] = { key, value }
  end
  return entries, words
end

--- Advanced: The native table entries naming the saved card of each character of team set `set` ({ { 2, chara id },
--- saved card handle }: a scene character names only its character) and the listed handles as text words; nil + why
--- when the members are not readable.
function M.chara_entries(set)
  local keys, words = M.member_keys(set)
  if keys == nil then return nil, words end
  local entries, card = {}, nil
  for _, key in ipairs(keys) do
    -- member_keys lists each card first, then its character
    if key[1] == KIND_CARD then
      card = key[2]
    elseif key[1] == KIND_CHARA and card ~= nil then
      entries[#entries + 1] = { key, card }
    end
  end
  return entries, words
end

return M
