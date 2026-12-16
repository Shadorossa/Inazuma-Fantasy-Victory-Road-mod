--- Advanced: Library: the passive data (built in Rust: VRFW.prebuilt), events and card passives.

local M = {}

-- the types of the passive blocks and of the passives, each read wherever its files sit
local BLOCK_TYPE = "VRFW.Passive.Block"
local PASSIVE_TYPE = "VRFW.Passive"

local Id = VRFW.ids
local Decl = VRFW.declarations
local u32 = Id.unsigned
--- Advanced: Normalises an id to an unsigned 32-bit number.
M.u32 = u32
--- Advanced: The declaration type of the passive blocks (its schema holds the `[move_kinds]` words).
M.BLOCK_TYPE = BLOCK_TYPE

--- Advanced: a number, "0x…", decimal text, or a key (its crc32) -> id; nil for nothing usable
function M.id_of(v)
  return Id.parse(v, { hash_names = true })
end

--- Advanced: Formats an id as hex text.
M.hex = Id.hex_text

local function lookup(map, mod, name)
  if type(name) ~= "string" then return nil end
  return map[mod .. "." .. name] or map[name]
end

--- Internal: a passive's condition blocks with the parts of its AnyOf / NoneOf blocks and the `when` conditions of its
--- effects and triggers (one level each: a bounded walk)
function M.conditions_of(p)
  local out = {}
  local function add(b)
    out[#out + 1] = b
    for _, c in ipairs(b.parts or {}) do out[#out + 1] = c end
  end
  for _, b in ipairs(p.conditions) do add(b) end
  for _, e in ipairs(p.effects or {}) do
    for _, c in ipairs(e.when or {}) do add(c) end
  end
  for _, t in ipairs(p.triggers or {}) do
    for _, c in ipairs(t.when or {}) do add(c) end
  end
  return out
end

local function event_key(b)
  return b.v.arg ~= "" and (b.v.on .. ":" .. b.v.arg) or b.v.on
end

local DATA = nil
-- the passive schema's [grant] flag_prefix, read at the first grant_flag call
local GRANT_PREFIX = nil
-- the events the interpreter makes itself (no behaviour-rule trigger): `carried`, `half_start`, `interval:<seconds>`,
-- `substitution`
local ENGINE_EVENTS = { carried = true, half_start = true, interval = true, substitution = true }
--- Internal: Set of the events the passive interpreter raises itself (carried, half_start, interval, substitution).
M.ENGINE_EVENTS = ENGINE_EVENTS

--- Advanced: the passive data of every active mod (blocks, passives, characters, spirits, caps, tags, pools, the event
--- and hook maps): built in Rust once per change of the passive declarations and kept between starts
--- (VRFW.prebuilt "passive_data", docs/internal/scripts.md 3.10b); one copy per VM.
function M.data()
  if DATA == nil then DATA = VRFW.prebuilt("passive_data") end
  return DATA
end

local TAG_DATA = nil

--- Advanced: the archetype tags only, { tags = { [name] = { name, text, mod, icon } }, character_tags = { { character,
--- tags, where } } } (the same two fields as data()): a script that lists tags reads this, not the whole passive data.
--- The VM's full data when it is already read, else VRFW.prebuilt "passive_tags".
function M.tag_data()
  if DATA then return DATA end
  if TAG_DATA == nil then TAG_DATA = VRFW.prebuilt("passive_tags") end
  return TAG_DATA
end

--- Advanced: drops this VM's copy of the data; a script that only reads it at load calls this at the end of its top-level run, so the collector frees it before the first command and every later collection cycle stays small.
function M.release_data()
  DATA = nil
  TAG_DATA = nil
end

--- Advanced: The rule flag that grants passive `key` (<mod>.<name>, declared with grant = true) to player `hdl`: its value
--- is the passive's level, 0 = off. `prefix` is the passive schema's [grant] flag_prefix (read once when not given);
--- nil when the schema names no prefix.
function M.grant_flag(key, hdl, prefix)
  if prefix == nil then
    if GRANT_PREFIX == nil then
      local schema = Decl.schema(PASSIVE_TYPE)
      local grant = schema and type(schema.grant) == "table" and schema.grant or {}
      GRANT_PREFIX = tostring(grant.flag_prefix or "")
    end
    prefix = GRANT_PREFIX
  end
  if prefix == "" then return nil end
  return string.format("%s.%s.%d", prefix, key, hdl)
end

--- Advanced: The rule flag beside grant flag `M.grant_flag(key, hdl, prefix)` that holds the whole seconds the granted
--- passive has left, for the match HUD (CMND_VRFW_PASSIVE_GRANTED): its granter writes it while the grant runs and
--- clears it with the grant; 0 or unset = no timer (the grant lasts until its granter clears it). nil when the schema
--- names no prefix.
function M.grant_seconds_flag(key, hdl, prefix)
  local flag = M.grant_flag(key, hdl, prefix)
  return flag and (flag .. ".seconds") or nil
end

--- Advanced: The rule flag beside grant flag `M.grant_flag(key, hdl, prefix)` that holds the match HUD icon of this
--- grant, for CMND_VRFW_PASSIVE_GRANTED: the CRC-32 of a sprite of the game's team buff icon atlas (icon_teambuff) its
--- granter writes with the grant and clears with it, when the grant has an icon of its own (a totem reel result: its
--- reel card's icon); 0 or unset = the passive's `icon`. nil when the schema names no prefix.
function M.grant_icon_flag(key, hdl, prefix)
  local flag = M.grant_flag(key, hdl, prefix)
  return flag and (flag .. ".icon") or nil
end

--- Advanced: The signal a granter fires after it changed a grant (VRFW.signal); the passive engine reads the granted
--- passives again at once (else only at its next re-read: a cut-in's end, a resource change, an aura).
M.GRANTED_SIGNAL = "VRFW.passives.granted"

--- Advanced: Grants passive `key` (<mod>.<name>, declared with grant = true) to player `hdl` at `level` (0 = takes it
--- back), with the optional `opts.seconds` (the whole seconds left for the match HUD) and `opts.icon` (the CRC-32 of an
--- icon_teambuff sprite), then tells the passive engine (M.GRANTED_SIGNAL): the effects apply at once. Needs the
--- `flags` permission. Answers true, or nil and an error text.
function M.grant(key, hdl, level, opts)
  local flag = M.grant_flag(key, hdl)
  if not flag then return nil, "passives: the passive schema names no [grant] flag_prefix" end
  level = math.floor(tonumber(level) or 0)
  if level > 0 then
    VRFW.set_flag(flag, level)
  else
    VRFW.clear_flag(flag)
  end
  local o = opts or {}
  local seconds_flag, icon_flag = M.grant_seconds_flag(key, hdl), M.grant_icon_flag(key, hdl)
  if level > 0 and o.seconds then VRFW.set_flag(seconds_flag, o.seconds) else VRFW.clear_flag(seconds_flag) end
  if level > 0 and o.icon then VRFW.set_flag(icon_flag, o.icon) else VRFW.clear_flag(icon_flag) end
  VRFW.signal(M.GRANTED_SIGNAL, hdl)
  return true
end

--- Internal: Event key of a behaviour: its trigger, plus ":arg" when it has an argument.
M.event_key = event_key
--- Advanced: Reads map[mod.name], else map[name]; answers the value, or nil when name is not text.
M.lookup = lookup

--- Internal: a character entry's chara_base id (a key / id resolved by the framework)
function M.character_id(value)
  if type(value) ~= "number" and (type(value) ~= "string" or value == "") then return nil end
  return Id.character(value, { hash_names = true })
end

-- [chara_base id] = { card ids }: built once per VM from the character index
local CARDS_BY_BASE = nil

local function cards_of_character(value)
  local base = M.character_id(value)
  if base == nil or base == 0 then return {} end
  if CARDS_BY_BASE == nil then
    local index = {}
    for _, card in ipairs(VRFW.character.cards()) do
      local b = u32(card.base)
      local list = index[b]
      if list == nil then
        list = {}
        index[b] = list
      end
      list[#list + 1] = u32(card.id)
    end
    CARDS_BY_BASE = index
  end
  local out = {}
  for i, c in ipairs(CARDS_BY_BASE[base] or {}) do out[i] = c end
  return out
end

--- Advanced: the cards of a character entry ({ character } or { card })
function M.cards_of(e)
  if e.card ~= nil and e.card ~= "" then
    local c = Id.parse(e.card, { hash_names = true })
    return (c and c ~= 0) and { c } or {}
  end
  return cards_of_character(e.character)
end

local TEAM_PASSIVE_UNLOCKED = "Passive.TeamPassiveUnlocked"
local TEAM_PASSIVE_ID = "Passive.TeamPassiveId"
local SIGNATURE_ID = "Passive.SignatureSlotId"
local SIGNATURE_OPEN = "Passive.SignaturePieceOpen"

local BUF_ID, BUF_HDL = nil, nil

local function buffers()
  if BUF_ID == nil then
    BUF_ID = VRFW.memory.buffer("passive_reader_id", 8)
    BUF_HDL = VRFW.memory.buffer("passive_reader_hdl", 4)
  end
  return BUF_ID, BUF_HDL
end

local function truthy(v)
  return v == true or (type(v) == "number" and v ~= 0)
end

--- Advanced: The passive of character `hdl` in slot `k`; nil when none.
function M.slot_passive(hdl, k, copy)
  local id_buf = buffers()
  local oku, unlocked = pcall(VRFW.call, TEAM_PASSIVE_UNLOCKED, hdl, k, copy)
  VRFW.memory.write("u32", id_buf, 0)
  local oki = pcall(VRFW.call, TEAM_PASSIVE_ID, id_buf, hdl, k, copy)
  if not (oku and oki) then
    return nil
  end
  return VRFW.memory.read("u32", id_buf) or 0, truthy(unlocked)
end

--- Advanced: The own passive of character `hdl`; nil when none.
function M.own_passive(hdl, opts)
  opts = opts or {}
  local id_buf, hdl_buf = buffers()
  VRFW.memory.write("u32", id_buf, 0)
  if not pcall(VRFW.call, opts.id or SIGNATURE_ID, id_buf, hdl) then
    return 0, false
  end
  local id = VRFW.memory.read("u32", id_buf) or 0
  if opts.open == false then
    return id, nil
  end
  VRFW.memory.write("u32", hdl_buf, hdl)
  local ok, open = pcall(VRFW.call, opts.open or SIGNATURE_OPEN, hdl_buf)
  return id, ok and tonumber(open) ~= nil and tonumber(open) % 256 ~= 0
end

return M
