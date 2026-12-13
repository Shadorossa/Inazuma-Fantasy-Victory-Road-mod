-- vrfw: order = 985
-- no allow: every permission (effects for VRFW.extra_slot.member_sets, flags for the roster signal, save)
-- Team shadows (docs/framework/shadow-records.md): a card's second and later appearances in a team play as shadow
-- records (VRFW.shadows). No save holds one: the save serializer's hook takes them out of every written image and keeps
-- their places in the slot blob team_shadows.json. After a load this script puts them back (member, captain and aura
-- places), only into a team that is the one that save held, and drops the shadows no team holds any more. Opening a
-- menu that leads into the game's online rooms holds the shadows out of their teams first (synchronously, before the
-- menu opens), so no team a room builds or sends holds one; they come back when an offline menu opens again. It also
-- answers the CMND_VRFW_SHADOW_* commands the menus use.

local info, warn = VRFW.logger("team_shadows")
local Squads = VRFW.squads
local Memory = VRFW.memory
local Keys = VRFW.save.card_keys
local Shadows = VRFW.shadows

TeamShadows = TeamShadows or {}

local GEOMETRY = nil

-- The team set layout from the game profile; nil when a field is missing (logged once).
local function geometry()
  if GEOMETRY ~= nil then return GEOMETRY or nil end
  local L = Squads.layout()
  local f, missing = VRFW.game.fields({
    captain = "TeamInfo.CaptainHandle", captain_param = "TeamInfo.CaptainCharacter", auras = "TeamInfo.AuraSlots",
    aura_count = "Party.TeamAuraSlotCount", aura_size = "TeamAuraSlot", aura_handle = "TeamAuraSlot.Handle",
    aura_skill = "TeamAuraSlot.Skill",
  })
  if L == nil or f == nil then
    warn("off: the game profile has no " .. tostring(missing or "squad layout"))
    GEOMETRY = false
    return nil
  end
  f.L, f.teams = L, math.floor(L.set_size / L.team_size)
  GEOMETRY = f
  return f
end

local function hex(h)
  return string.format("%08X", VRFW.ids.unsigned_or(h, 0))
end

-- The address of team `info` of physical team set `set`; nil when unreadable.
local function team_address(g, party, set, info_index)
  local data = Memory.read_pointer(party + g.L.sets)
  if not Memory.is_pointer(data) or set < 0 or set >= g.L.set_count or info_index < 0 or info_index >= g.teams then return nil end
  return data + set * g.L.set_size + info_index * g.L.team_size
end

local function member_address(g, team, member)
  return team + g.L.members + member * g.L.member_size
end

local function aura_address(g, team, slot)
  return team + g.auras + slot * g.aura_size
end

-- True when `handle` stands in a member place of team `team`.
local function in_team(g, team, handle)
  if handle == nil or handle == 0 then return false end
  for m = 0, g.L.member_count - 1 do
    if Memory.read("u32", member_address(g, team, m) + g.L.member_handle) == handle then return true end
  end
  return false
end

-- Gives aura place `a` ({ slot, skill }) of team `team` back to shadow `shadow`: the place must hold its card (the
-- shape a save or a hold-out leaves while the card stands in the team) or no one. Answers true, or false and why.
local function aura_back(g, team, a, shadow)
  if a.slot < 0 or a.slot >= g.aura_count then return false, "no such aura place" end
  local at = aura_address(g, team, a.slot)
  local now = Memory.read("u32", at + g.aura_handle) or 0
  if now ~= 0 and now ~= Shadows.source(shadow) then return false, "the aura place holds another player" end
  if not (Memory.write("u32", at + g.aura_handle, shadow) and Memory.write("u32", at + g.aura_skill, a.skill)) then
    return false, "the aura place could not be written"
  end
  return true
end

-- Gives the aura places `auras` of team `team` back to the shadows `made` (handle the places name -> shadow now).
-- Each one left as it is is logged under `where`.
local function auras_back(g, team, auras, made, where)
  for _, a in ipairs(auras or {}) do
    local shadow = made[a.handle]
    local ok, why = false, "its shadow did not come back"
    if shadow ~= nil then ok, why = aura_back(g, team, a, shadow) end
    if not ok then warn(string.format("%s aura place %d (shadow %s) stays as it is: %s", where, a.slot, hex(a.handle), tostring(why))) end
  end
end

-- The shown (logical) number of physical team set `set`: the organized bit is kept per logical set.
local function logical_of(g, set)
  for logical = 0, g.L.set_count - 1 do
    if Squads.physical_index(logical) == set then return logical end
  end
  return nil
end

-- Every member handle of every team of every team set, as a set.
local function every_member(g, party)
  local held = {}
  for set = 0, g.L.set_count - 1 do
    for i = 0, g.teams - 1 do
      local team = team_address(g, party, set, i)
      for m = 0, (team and g.L.member_count or 0) - 1 do
        local h = Memory.read("u32", member_address(g, team, m) + g.L.member_handle)
        if h ~= nil and h ~= 0 then held[h] = true end
      end
    end
  end
  return held
end

-- True when team `team` holds the members `cards` names (the saved team): a place the save named by card id holds that
-- card now, any other place holds no bank card (empty, an avatar or a staff member).
local function same_team(g, team, cards)
  for m = 0, g.L.member_count - 1 do
    local h = Memory.read("u32", member_address(g, team, m) + g.L.member_handle) or 0
    local id = h ~= 0 and Keys.of(h) or nil
    local want = cards[m + 1] or ""
    if want ~= "" then
      if id ~= want then return false end
    elseif id ~= nil and id:sub(1, 7) ~= "avatar:" then
      return false
    end
  end
  return true
end

-- Puts saved place `p` of team `team` (set `set`, its logical number `logical`) back: a shadow of its card in the
-- empty member place, organized in the set, the captain again when it led. Answers the shadow, or nil and why.
local function put_back(g, team, logical, p)
  local at = member_address(g, team, p.member)
  if (Memory.read("u32", at + g.L.member_handle) or 0) ~= 0 then return nil, "the place holds a player" end
  local source = Keys.handle(p.card)
  if source == nil then return nil, "card " .. tostring(p.card) .. " is not in the bank" end
  local shadow, why = Shadows.make(source, p.handle)
  if shadow == nil then return nil, why end
  if not Memory.write("u32", at + g.L.member_handle, shadow) then
    Shadows.drop(shadow)
    return nil, "the member place could not be written"
  end
  local ok, oerr = Squads.set_organized(at, logical, true)
  if not ok then warn("shadow " .. hex(shadow) .. ": organized bit not set: " .. tostring(oerr)) end
  if p.captain then
    local r = VRFW.character.record(source)
    Memory.write("u32", team + g.captain, shadow)
    if r ~= nil and (Memory.read("u32", team + g.captain_param) or 0) == 0 then Memory.write("u32", team + g.captain_param, r.param) end
  end
  return shadow
end

local function roster_changed()
  local sent, serr = pcall(VRFW.signal, "VRFW.team_roster")
  if not sent then warn("signal VRFW.team_roster not sent: " .. tostring(serr)) end
end

-- options.toml [config.team_shadows] online_menus: the menus that lead into the game's online rooms, by crc32 of
-- their name (the hash Menu.Open receives).
local ONLINE_MENUS = {}
for _, name in ipairs(VRFW.config("team_shadows.online_menus", {})) do ONLINE_MENUS[VRFW.crc32(name)] = name end

-- The places held out while an online room is open: { { set, info, places = { { member, handle, captain } },
-- auras = { { slot, handle, skill } }, captain_param } }; nil when none are held out.
local HELD = nil

-- Forgets the held-out places and tells the save side they are back (or that a load brings the slot's own places).
local function release_hold()
  if HELD == nil then return end
  HELD = nil
  Shadows.hold_out(false)
end

-- Takes the shadows out of team `team` (set `set`, team `i`) into a held entry: each member place empties, a captain
-- or aura place goes to the shadow's card when the card stands in the team, else empties. Nil when it held none.
local function hold_team(g, team, set, i)
  local held = { set = set, info = i, places = {}, auras = {} }
  for m = 0, g.L.member_count - 1 do
    local at = member_address(g, team, m) + g.L.member_handle
    local h = Memory.read("u32", at) or 0
    if h ~= 0 and Shadows.source(h) ~= nil and Memory.write("u32", at, 0) then
      held.places[#held.places + 1] = { member = m, handle = h, captain = Memory.read("u32", team + g.captain) == h }
    end
  end
  if #held.places == 0 then return nil end
  for _, p in ipairs(held.places) do
    if p.captain then
      local source = Shadows.source(p.handle)
      local keeps = in_team(g, team, source)
      held.captain_param = Memory.read("u32", team + g.captain_param)
      Memory.write("u32", team + g.captain, keeps and source or 0)
      if not keeps then Memory.write("u32", team + g.captain_param, 0) end
    end
  end
  for slot = 0, g.aura_count - 1 do
    local at = aura_address(g, team, slot)
    local h = Memory.read("u32", at + g.aura_handle) or 0
    local source = h ~= 0 and Shadows.source(h) or nil
    if source ~= nil then
      held.auras[#held.auras + 1] = { slot = slot, handle = h, skill = Memory.read("u32", at + g.aura_skill) or 0 }
      local keeps = in_team(g, team, source)
      Memory.write("u32", at + g.aura_handle, keeps and source or 0)
      if not keeps then Memory.write("u32", at + g.aura_skill, 0) end
    end
  end
  local rok, rerr = Squads.recount(team)
  if not rok then warn(string.format("online: recount of set %d team %d: %s", set, i, tostring(rerr))) end
  return held
end

-- A menu that leads into the online rooms is opening: every shadow leaves every team of every team set (hold_team)
-- and stays live with its build, so no room sees one; hold_back puts them back when an offline menu opens. Runs at
-- each such menu: it holds only what is still in a team.
local function hold_out()
  local g = geometry()
  local party = Squads.party()
  if g == nil or party == nil or next(Shadows.list()) == nil then return end
  local count = 0
  for set = 0, g.L.set_count - 1 do
    for i = 0, g.teams - 1 do
      local team = team_address(g, party, set, i)
      local held = team and hold_team(g, team, set, i) or nil
      if held ~= nil then
        HELD = HELD or {}
        HELD[#HELD + 1] = held
        count = count + #held.places
      end
    end
  end
  if count > 0 then
    Shadows.hold_out(true)
    info(string.format("online: %d shadow place(s) held out of their teams before an online menu", count))
    roster_changed()
  end
end

-- An offline menu opened after the online menus (the game is no longer online): each held shadow still live goes back
-- into its place when it is still empty, with its captain and aura places.
local function hold_back()
  if HELD == nil then return end
  local held = HELD
  release_hold()
  local g = geometry()
  local party = Squads.party()
  if g == nil or party == nil then return end
  local back, left = 0, 0
  for _, t in ipairs(held) do
    local team = team_address(g, party, t.set, t.info)
    local made = {}
    for _, p in ipairs(team and t.places or {}) do
      local at = member_address(g, team, p.member) + g.L.member_handle
      local live = Shadows.source(p.handle) ~= nil
      if live and (Memory.read("u32", at) or 0) == 0 and Memory.write("u32", at, p.handle) then
        made[p.handle] = p.handle
        back = back + 1
        if p.captain then
          Memory.write("u32", team + g.captain, p.handle)
          if t.captain_param ~= nil and (Memory.read("u32", team + g.captain_param) or 0) == 0 then Memory.write("u32", team + g.captain_param, t.captain_param) end
        end
      else
        left = left + 1
        warn(string.format("online: set %d team %d place %d (shadow %s) stays empty: %s", t.set, t.info, p.member, hex(p.handle), live and "the place holds a player" or "the shadow is gone"))
      end
    end
    if team ~= nil then
      auras_back(g, team, t.auras, made, string.format("online: set %d team %d", t.set, t.info))
      local rok, rerr = Squads.recount(team)
      if not rok then warn(string.format("online: recount of set %d team %d: %s", t.set, t.info, tostring(rerr))) end
    end
  end
  info(string.format("online: offline again: %d shadow place(s) back, %d left empty", back, left))
  roster_changed()
end

-- After a load: the shadows no team holds are dropped, then the places the slot's save took out come back where the
-- team is still the one that save held.
local function restore()
  release_hold()
  local g = geometry()
  local party = Squads.party()
  local ok, slot = pcall(VRFW.slots.active)
  if g == nil or party == nil or not ok or type(slot) ~= "number" or slot == 0 then return end
  local held = every_member(g, party)
  local dropped = 0
  for shadow in pairs(Shadows.list()) do
    if not held[shadow] and Shadows.drop(shadow) then dropped = dropped + 1 end
  end
  local saved = Shadows.saved_places(slot)
  local back, skipped, teams = 0, 0, 0
  for _, t in ipairs(saved or {}) do
    local team = team_address(g, party, t.set, t.info)
    local logical = logical_of(g, t.set)
    if team == nil or logical == nil then
      skipped = skipped + #t.places
      warn(string.format("slot %d: set %d team %d is not readable: %d shadow place(s) stay empty", slot, t.set, t.info, #t.places))
    elseif not same_team(g, team, t.cards) then
      skipped = skipped + #t.places
      info(string.format("slot %d: set %d team %d changed since the save that kept its shadow places (saved without VRFW, or its places were never kept): %d place(s) stay empty", slot, t.set, t.info, #t.places))
    else
      local made = {}
      for _, p in ipairs(t.places) do
        local shadow, why = put_back(g, team, logical, p)
        if shadow ~= nil then
          made[p.handle] = shadow
          back = back + 1
        else
          skipped = skipped + 1
          warn(string.format("slot %d: set %d team %d place %d (card %s) stays empty: %s", slot, t.set, t.info, p.member, tostring(p.card), tostring(why)))
        end
      end
      auras_back(g, team, t.auras, made, string.format("slot %d: set %d team %d", slot, t.set, t.info))
      local rok, rerr = Squads.recount(team)
      if not rok then warn(string.format("slot %d: recount of set %d team %d: %s", slot, t.set, t.info, tostring(rerr))) end
      teams = teams + 1
    end
  end
  if back > 0 or skipped > 0 or dropped > 0 then
    info(string.format("slot %d: %d shadow place(s) of %d team(s) back, %d left empty, %d shadow(s) no team held dropped", slot, back, teams, skipped, dropped))
    roster_changed()
  end
end

-- An event handler that runs `f` when the shadow records exist, its error logged with `what`.
local function guarded(what, f)
  return function()
    if Shadows == nil then return nil end
    local ok, e = pcall(f)
    if not ok then warn(what .. ": " .. tostring(e)) end
    return nil
  end
end

VRFW.on("save:loaded:post", guarded("the shadow places did not come back", restore))
-- Menu.Open(controller, hash_ptr, param), before the game opens the menu: an online menu holds the shadows out, any
-- other menu while they are held out and the game is offline puts them back. Event driven: no timer, no watcher.
local function on_menu_open(ev)
  local okh, hash = pcall(Memory.read, "u32", ev.args[2])
  if not okh or hash == nil then return end
  if ONLINE_MENUS[hash] ~= nil then
    hold_out()
  elseif HELD ~= nil and not VRFW.online_play() then
    hold_back()
  end
end

VRFW.on("menu:open", function(ev)
  if type(ev) ~= "table" or type(ev.args) ~= "table" then return nil end
  return guarded("the shadows were not held out of (or put back after) the online menus", function() on_menu_open(ev) end)()
end)

-- CMND_VRFW_SHADOW_LIST () -> every live shadow as "shadow hex:card hex,..."
function TeamShadows.List()
  local out = {}
  for shadow, source in pairs(Shadows ~= nil and Shadows.list() or {}) do out[#out + 1] = hex(shadow) .. ":" .. hex(source) end
  return table.concat(out, ",")
end

-- CMND_VRFW_SHADOW_MAKE (card handle) -> a new shadow record of that bank card, or nil and why
function TeamShadows.Make(handle)
  if Shadows == nil then return nil, "no shadow records in this game" end
  -- a shadow nobody could hold out of its team before an online room is never made
  if geometry() == nil then return nil, "the team set layout is missing from the game profile" end
  if next(ONLINE_MENUS) == nil then return nil, "no online menu is listed ([config.team_shadows] online_menus)" end
  local h = VRFW.ids.unsigned_or(handle, nil)
  if h == nil then return nil, "not a handle" end
  return Shadows.make(h)
end

-- CMND_VRFW_SHADOW_DROP (shadow handle) -> true when it was live and is dropped
function TeamShadows.Drop(handle)
  local h = VRFW.ids.unsigned_or(handle, nil)
  return Shadows ~= nil and h ~= nil and Shadows.drop(h) or false
end
