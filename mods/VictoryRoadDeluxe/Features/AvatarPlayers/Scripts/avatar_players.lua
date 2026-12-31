-- vrfw: budget = 5000000, memory_kb = 32768
-- Avatars saved as players (docs/mods/victoryroaddeluxe-avatar-players.md). The mod declares a fixed set of characters
-- nobody has (Content/Characters/Series/IEVictoryRoad/avatar_players.toml); a saved avatar takes the first free one of
-- his element and position. This script keeps, in the slot's data, the editor entry the game composes the avatar from and
-- his name, and gives both back to the game at each slot load. A player the club released is free again.
VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.AvatarPlayers = VictoryRoadDeluxe.AvatarPlayers or {}

local info, warn = VRFW.logger("avatar_players")
local Bytes, Memory = VRFW.bytes, VRFW.memory
local u32 = VRFW.ids.unsigned

-- the saved players of the slot: { [reserved player's id] = { name, entry = the editor entry as hex digits } }
local SAVED_KEY = "avatar_players"
-- the declared global of the avatar editor's store (avatar_players.toml)
local STORE = "victoryroaddeluxe_avatar_edit_store"
local ID = "VictoryRoadDeluxe.avatar_player_%s_%s_%d"
-- the names of the reserved players' ids, by the game's numbers (chara_element, main_position)
local ELEMENTS, POSITIONS = { "wind", "forest", "fire", "mountain" }, { "gk", "fw", "mf", "df" }
-- the cells of a character that name him (the full, the short and the capitals name)
local NAME_CELLS = { "name_text", "short_name_text", "upper_name_text" }
local LOAD_JOB = "avatar_players.load"

local fields = nil      -- the profile offsets, read once (false: one is missing on this build)
local reserved = nil    -- the reserved players: { list = { { id, base, card, model, texts, element, position } }, by_id, by_card }

local function layout()
  if fields == nil then
    local found, missing = VRFW.game.fields({
      entries = "Kizuna.Entries", count = "CharaEdit.Entries", size = "CharaEditEntry", model = "CharaEditEntry.ModelId",
      name = "CharaEditEntry.Name", name_bytes = "CharaEdit.NameBytes", element = "CharaEditEntry.Element",
      position = "CharaEditEntry.MainPosition",
    })
    if not found then warn("the game profile has no " .. tostring(missing) .. ": no avatar can become a player") end
    fields = found or false
  end
  return fields or nil
end

local function settings()
  return VRFW.config("avatar_players")
end

-- The model id and the texts of the names of each character of `wanted` (chara_base id -> true); nil when unreadable.
local function rows_of(wanted)
  local rows, at = VRFW.table_files.read("character/chara_base", "CHARA_BASE_INFO", { "id", "model", table.unpack(NAME_CELLS) })
  local out = {}
  if rows == nil then
    warn("character rows not readable: " .. tostring(at))
    return nil
  end
  for _, row in ipairs(rows) do
    VRFW.job.step()   -- (inside the slot load's job only: the walk over every character is shared among frames)
    local id = u32(row[at.id])
    if wanted[id] then
      local texts = {}
      for _, cell in ipairs(NAME_CELLS) do
        local text = u32(row[at[cell]] or 0)
        if text ~= 0 then texts[text] = true end
      end
      out[id] = { model = u32(row[at.model]), texts = texts }
    end
  end
  return out
end

-- The reserved players the build made, read once; an empty list that is not kept when the tables cannot be read.
local function players()
  if reserved ~= nil then return reserved end
  local list, wanted = {}, {}
  for e, element in ipairs(ELEMENTS) do
    for p, position in ipairs(POSITIONS) do
      for number = 1, settings().per_kind do
        local id = ID:format(element, position, number)
        local base = u32(VRFW.character(id) or 0)
        local character = base ~= 0 and VRFW.character.character(base) or nil
        if character then
          list[#list + 1] = { id = id, base = base, card = u32(character.main_card), element = e, position = p }
          wanted[base] = true
        end
      end
    end
  end
  local rows = rows_of(wanted)
  local found = { list = {}, by_id = {}, by_card = {} }
  if rows == nil then return found end
  for _, player in ipairs(list) do
    local row = rows[player.base]
    if row and player.card ~= 0 then
      player.model, player.texts = row.model, row.texts
      found.list[#found.list + 1] = player
      found.by_id[player.id], found.by_card[player.card] = player, player
    end
  end
  if #found.list == 0 then warn("no reserved player found: no avatar can become a player") end
  reserved = found
  return found
end

local function saved()
  local map = VRFW.save.get(SAVED_KEY, nil)
  return type(map) == "table" and map or {}
end

local function store(map)
  local ok, stored = pcall(VRFW.save.set, SAVED_KEY, map)
  if not ok or stored ~= true then
    warn("the saved players were not stored: " .. tostring(stored))
    return false
  end
  return true
end

-- The cards of the save's characters, listed by the club now or not; nil when they cannot be read.
local function cards_in_save()
  local ok, columns = pcall(VRFW.character.saved_columns, { "param" })
  if not ok or type(columns) ~= "table" then return nil end
  local out = {}
  for _, card in ipairs(columns.param) do out[u32(card)] = true end
  return out
end

-- The bytes of the saved editor entry of editor mode `mode` (nil: entry `index`); nil when there is none.
local function editor_entry(mode, index)
  local L, at = layout(), VRFW.game.global(STORE)
  if not L or not at then return nil end
  for i = index or 0, index or L.count - 1 do
    local entry = at + L.entries + i * L.size
    if mode == nil or Memory.read("u32", entry + L.model) == mode then return Memory.read_bytes(entry, L.size) end
  end
  return nil
end

-- What an entry's bytes say: the name, the element and the position.
local function described(entry)
  local L = layout()
  local name = Bytes.before_zero(entry:sub(L.name + 1, L.name + L.name_bytes))
  return VRFW.strings.trim(name), entry:byte(L.element + 1), entry:byte(L.position + 1)
end

-- Gives `player` its look (its face icons with it) and its name in the game; true, or false and why.
local function show(player, entry, name)
  local kept, why = VRFW.form.keep_avatar_look(player.base, player.card, player.model, entry)
  if kept ~= true then return false, why end
  for text in pairs(player.texts) do
    local written, reason = VRFW.live_text.set(text, name)
    if not written then return false, reason end
  end
  return true
end

-- Waits, inside the load's job, until the game's texts hold the reserved names; false once the time is over.
local function texts_loaded()
  local first = players().list[1]
  if not first then return false end
  local text, ready = next(first.texts), false
  local last = VRFW.now_ms() + settings().texts_seconds * 1000
  VRFW.job.wait_for(function()
    ready = VRFW.live_text.ready(text)
    return ready or VRFW.now_ms() > last
  end)
  return ready
end

-- Every reserved player's look and name for the loaded slot. One nobody took has those of the save's own avatar: no name
-- of another save stays, and the game finds an entry for each of these models, whoever asks for it.
local function show_all()
  if not texts_loaded() then warn("the game's texts have no reserved name: the names are not shown") end
  local spare = editor_entry(nil, 0)
  local spare_name = spare and described(spare)
  local map, shown = saved(), 0
  for _, player in ipairs(players().list) do
    local own = map[player.id]
    if own then
      local ok, why = show(player, Bytes.from_hex_text(own.entry), own.name)
      if ok then shown = shown + 1 else warn(string.format("%s (%s) not shown: %s", player.id, own.name, tostring(why))) end
    elseif spare then
      show(player, spare, spare_name)
    end
  end
  info(string.format("%d player(s) made from avatars, %d reserved", shown, #players().list))
end

-- The first saved player called `name` the save still holds, or nil.
local function player_named(name, map, held)
  for _, player in ipairs(players().list) do
    local own = map[player.id]
    if own and own.name == name and held[player.card] then return player end
  end
  return nil
end

-- The first reserved player of the element and position that the save does not hold; one with no data before a released one.
local function free_player(element, position, map, held)
  local released = nil
  for _, player in ipairs(players().list) do
    if player.element == element and player.position == position and not held[player.card] then
      if map[player.id] == nil then return player end
      released = released or player
    end
  end
  return released
end

--- CMND_VICTORYROADDELUXE_AVATAR_PLAYER_PLAN(mode): the player the avatar of editor mode `mode` would become.
function VictoryRoadDeluxe.AvatarPlayers.Plan(mode)
  local entry = editor_entry(u32(mode or 0))
  if not entry then return nil, "no_avatar" end
  local name, element, position = described(entry)
  if name == "" then return nil, "no_name" end
  if #players().list == 0 then return nil, "the reserved players cannot be read" end
  if not ELEMENTS[element] or not POSITIONS[position] then
    return nil, string.format("no reserved player has element %s and position %s", tostring(element), tostring(position))
  end
  local held = cards_in_save()
  if not held then return nil, "the save's characters cannot be read" end
  local map = saved()
  local known = player_named(name, map, held)
  local player = known or free_player(element, position, map, held)
  if not player then return nil, "full" end
  return { name = name, card = player.card, level = settings().level, known = known ~= nil }
end

--- CMND_VICTORYROADDELUXE_AVATAR_PLAYER_KEEP(mode, card): the avatar's look and name become the card's.
function VictoryRoadDeluxe.AvatarPlayers.Keep(mode, card)
  local player = players().by_card[u32(card or 0)]
  local entry = editor_entry(u32(mode or 0))
  if not player or not entry then return false, "no such avatar or card" end
  local name = described(entry)
  local ok, why = show(player, entry, name)
  if not ok then return false, why end
  local map = saved()
  map[player.id] = { name = name, entry = Bytes.hex_text(entry) }
  if not store(map) then return false, "not stored" end
  info(string.format("%s is %s", player.id, name))
  return true
end

--- CMND_VICTORYROADDELUXE_AVATAR_PLAYER_DROP(card): a kept card the club did not take is nobody's again.
function VictoryRoadDeluxe.AvatarPlayers.Drop(card)
  local player = players().by_card[u32(card or 0)]
  if not player then return false end
  local map = saved()
  map[player.id] = nil
  return store(map)
end

local function start_showing()
  VRFW.job.start(LOAD_JOB, function()
    local ok, err = pcall(show_all)
    if not ok then warn("the players made from avatars were not shown: " .. tostring(err)) end
  end)
end

-- the slot's game is in memory at save:loaded:post, and at the slot load the start of the game replays
VRFW.on("save:loaded:post", function()
  start_showing()
  return nil
end)
VRFW.on("save:slot_load", function(ev)
  if ev and ev.after_load then start_showing() end
  return nil
end)
