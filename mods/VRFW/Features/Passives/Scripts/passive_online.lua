-- vrfw: order = 655
-- the other PC's players' passive slots in a native online match (online.md §3.2)
-- Passive data in a native online match (docs/framework/online.md §3.2): each PC answers its own players' passive slots
-- and equipment from its own save (the passive configuration, a card build, the inventory), which the other PC does not
-- hold. So each PC sends them in the match manifest (VRFW.passive_config.online), and the other PC answers those players'
-- slot readers with them (tables Passive.OnlineSlot / Passive.OnlineOpen, read by the order = 100 detours of
-- Features/Archetypes/archetype.toml); the passive engine reads their equipment from the manifest too (passives.lua).
-- A player with a change mode also sends the card he changes into (VRFW.native_online.set_change_passives): while his
-- change runs on the other PC, that PC answers him with the changed-into card's slots and equipment instead.

local Online = VRFW.passive_config.online
local N = VRFW.passive_config.rules.N_SLOTS

local info, warn = VRFW.logger("passive_online")

local T_SLOT, T_OPEN = "Passive.OnlineSlot", "Passive.OnlineOpen"
-- the slot readers through every detour (Features/Archetypes/archetype.toml [[VRFW.Function]]) and the copy flag the
-- match reads with (archetype.lua reads a match player the same way)
local READ_ID, READ_OPEN, COPY = "ArchPassiveId", "ArchPassiveUnlocked", 1
-- the passive engine reads the characters' slots and equipment again on this signal (passives.lua INVALIDATE)
local REFRESH_SIGNAL = "VRFW.passives.refresh"

local BUF = nil
local SENT = ""       -- the own actors whose values are in the manifest this match (their handles, in list order)
local WRITTEN = false -- the tables hold the other PC's players
local APPLIED = ""    -- the other PC's actors last answered

-- this PC's side in a native online match (0 / 1) and its role word; nil when it plays no online match
local function online_side()
  local state, team = VRFW.native_online.state()
  if (state == "host" or state == "guest") and team >= 0 then return team, state end
  return nil
end

-- the slots of character `chara` as this PC answers them: { { passive, open } x N }
local function slots_of(chara)
  if not BUF then BUF = VRFW.memory.buffer("passive_online_slot", 8) end
  local out = {}
  for k = 0, N - 1 do
    local ok, open = pcall(VRFW.call, READ_OPEN, chara, k, COPY)
    local id = 0
    VRFW.memory.write("u32", BUF, 0)
    if pcall(VRFW.call, READ_ID, BUF, chara, k, COPY) then id = VRFW.memory.read("u32", BUF) or 0 end
    out[k + 1] = { id, (ok and open ~= 0 and open ~= false) and 1 or 0 }
  end
  return out
end

local function worn_of(chara)
  local ok, a, b, c, d = pcall(VRFW.item.equipped, chara)
  if not ok or a == nil then return { 0, 0, 0, 0 } end
  return { a or 0, b or 0, c or 0, d or 0 }
end

-- the actors of side `team` (own = true) or of the other side: { { handle, chara } }, and their handles as one text
local function actors(team, own)
  local out, keys = {}, {}
  for _, a in ipairs(VRFW.players.list({ chara = true })) do
    if a.team <= 1 and (a.team == team) == own and a.chara ~= 0 then
      out[#out + 1] = a
      keys[#keys + 1] = string.format("%X", a.handle)
    end
  end
  return out, table.concat(keys, " ")
end

-- the manifest value of saved character `chara` (nil when he has no record)
local function value_of(chara)
  local rec = VRFW.character.record(chara)
  if not (rec and rec.param) then return nil end
  return Online.encode(rec.param, slots_of(chara), worn_of(chara))
end

-- puts this PC's players into the manifest when its lineup changed since the last time, with the card each one's
-- change turns him into
local function send(team, role)
  local own, keys = actors(team, true)
  if #own == 0 or keys == SENT then return end
  SENT = keys
  local changes = 0
  for _, a in ipairs(own) do
    local v = value_of(a.chara)
    if v then VRFW.native_online.set_value(Online.KEY, a.handle, v) end
    local card = VRFW.native_online.change_card(a.handle)
    local cv = card and value_of(card)
    if cv then
      VRFW.native_online.set_change_passives(a.handle, cv)
      changes = changes + 1
    end
  end
  info(string.format("online %s: the passive slots and equipment of %d player(s) of this PC's team %d put in the match manifest, with %d change card(s) (the other PC plays them with these)", role, #own, team, changes))
end

local function clear()
  if WRITTEN then
    VRFW.native.table_replace(T_SLOT, nil, {})
    VRFW.native.table_replace(T_OPEN, nil, {})
    WRITTEN = false
  end
end

-- answers the other PC's players on the pitch with the slots its manifest sent; `why` names the cause in the log
local function apply(team, role, why)
  local other = actors(team, false)
  local slots, open, answered, keyed, wrong, missing = {}, {}, {}, {}, {}, 0
  for _, a in ipairs(other) do
    -- while his change runs here, the card he changed into answers (his unit's character is this PC's copy of it)
    local changed = VRFW.native_online.change_passives(a.handle)
    local param, sent = Online.decode(changed or VRFW.native_online.value(Online.KEY, a.handle), N)
    local rec = VRFW.character.record(a.chara)
    if not param then
      missing = missing + 1
    elseif changed or (rec and rec.param == param) then
      for k = 1, N do
        slots[#slots + 1] = { { a.chara, k - 1 }, sent[k][1] }
        open[#open + 1] = { { a.chara, k - 1 }, sent[k][2] }
      end
      answered[#answered + 1] = string.format("%X", a.handle)
      keyed[#keyed + 1] = string.format("%X%s", a.chara, changed and "*" or "")
    else
      wrong[#wrong + 1] = string.format("0x%08X (card %d sent, %s here)", a.handle, param, tostring(rec and rec.param))
    end
  end
  local now = table.concat(answered, " ") .. "|" .. table.concat(keyed, " ")
  if now == APPLIED and #wrong == 0 then return end
  APPLIED = now
  VRFW.native.table_replace(T_SLOT, nil, slots)
  VRFW.native.table_replace(T_OPEN, nil, open)
  WRITTEN = #slots > 0
  VRFW.signal(REFRESH_SIGNAL)
  info(string.format("online %s (%s): %d of the other PC's %d player(s) on the pitch play with the passive slots and equipment his PC sent (%d not sent yet)",
    role, why, #answered, #other, missing))
  if #wrong > 0 then
    warn("online: the other PC's passive data left out, not the same card here: " .. table.concat(wrong, ", "))
  end
end

for _, event in ipairs({ "match:start", "match:end" }) do
  VRFW.on(event, function()
    SENT, APPLIED = "", ""
    clear()
  end)
end

-- the actors are on the pitch from the first possession; a substitution changes them
for _, event in ipairs({ "match:possession", "match:substitution:post" }) do
  VRFW.on(event, function()
    local team, role = online_side()
    if not team then return end
    send(team, role)
    apply(team, role, event)
  end)
end

-- the manifest changed, or a change of the other PC's player started or ended here
for _, event in ipairs({ "native_online:manifest", "match:extra_slot:net_change_on", "match:extra_slot:net_change_off" }) do
  VRFW.on(event, function()
    local team, role = online_side()
    if team then apply(team, role, event) end
  end)
end
