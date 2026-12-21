-- vrfw: library = true
-- The miximax cleanup at load (owner 2026-12-21, docs/plans/bank-sets.md §5): a save made while the skill board's
-- miximax went to a new «Miximax: X» extra build instead of the set the player plays (fixed the same day) keeps
-- fusions on extra builds no team plays and leftover «Set N» copies. Each save slot load (save:loaded:post) puts that
-- right; what it changes no longer matches, so a second load changes nothing. Every case is logged.
--   A  a fusion on a «Miximax: X» extra build no team plays, while the base's one team slot of the active team plays a
--      set S with no fusion and a Mix slot that is empty or holds the carrier: the fusion moves to S (SetsPut, which
--      also puts the carrier on him when he wears S), S's text holds the carrier, the extra build is deleted.
--   B  as A, but S holds a fusion or another item on its Mix slot: nothing changes.
--   C  as A, but his team slot names no set: it plays the extra build (same content), the fusion stays on it.
--   D  a set no team slot names, with its automatic name, no fusion on either side and the carrier on its Mix slot, whose
--      content is identical to another set of the same player: deleted (of identical ones, the lowest slot stays).
--   E  everything else: untouched.
-- The cards looked at are the fusions' bases and the active team's players (the loop that made the copies ran on them).
local Id = VRFW.ids
local u32 = Id.unsigned
local hex = Id.hex_text
local info, warn = VRFW.logger("miximax cleanup")

local KIND = "miximax"   -- the extra build kind of a miximax (Scripts/miximax.lua SYSTEM)
local SET = "set"        -- the kind of a plain set (VRFW team_loadout shape SET)

-- VRFW's team loadout export `name` (Features/Docks/Scripts/team_loadout.lua); nil when the call fails.
local function loadout(name, ...)
  local r = table.pack(pcall(VRFW.call_export, "VRFW", "TeamLoadout." .. name, ...))
  if not r[1] then
    warn(string.format("TeamLoadout.%s failed: %s", name, tostring(r[2])))
    return nil
  end
  return table.unpack(r, 2, r.n)
end

-- The player sets script's `name` (Features/PlayerSets/Scripts/player_sets.lua); nil when the call fails.
local function player_sets(name, ...)
  local r = table.pack(pcall(VRFW.call_script, "VictoryRoadDeluxe.PlayerSets." .. name, ...))
  if not r[1] then return nil end
  return table.unpack(r, 2, r.n)
end

-- Every build of card `card` ({ slot, kind, name, teams }; `teams` = "" when no team slot names it), by slot.
local function builds_of(card)
  local out = {}
  for line in tostring(loadout("SetList", card) or ""):gmatch("[^\n]+") do
    local f = {}
    for v in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = v end
    local slot = tonumber(f[1])
    if slot ~= nil then out[slot] = { slot = slot, kind = f[2], name = f[3] or "", teams = f[5] or "" } end
  end
  return out
end

-- The active team's cards: { [card handle] = how many team slots he has there }.
local function active_cards()
  local out = {}
  for _, r in ipairs(loadout("WornSets") or {}) do
    local c = u32(r[2] or 0)
    if c ~= 0 then out[c] = (out[c] or 0) + 1 end
  end
  return out
end

local function key(card, set) return u32(card) .. ":" .. tostring(set) end

-- Cases A, B and C for fusion `p` (VictoryRoadDeluxe.Miximax.Pairs): what was done, for the summary.
local function fusion_case(p, builds, active, fused, carrier)
  local b = builds[p.base_set]
  if b == nil or b.kind ~= KIND or b.teams ~= "" then return nil end
  local base, x = p.base, p.base_set
  if active[base] ~= 1 then
    info(string.format("E: fusion of %s on extra build %d no team plays: he has %d team slot(s) in the active team, kept",
      hex(base), x, active[base] or 0))
    return "E"
  end
  local s = tonumber(loadout("BuildRefGet", "", base, 1)) or -1
  if s < 0 then
    if loadout("BuildRefPut", "", base, 1, x) ~= true then
      warn(string.format("C: team slot of %s not put on extra build %d", hex(base), x))
      return "E"
    end
    if carrier ~= 0 and VictoryRoadDeluxe.SpiritSlots.MixGet(base) == 0 then
      VictoryRoadDeluxe.SpiritSlots.MixSet(base, carrier)
    end
    info(string.format("C: team slot of %s named no set: it plays extra build %d, the fusion stays on it", hex(base), x))
    return "C"
  end
  local sb = builds[s]
  if sb == nil or sb.kind ~= SET then
    info(string.format("E: fusion of %s on extra build %d: his team slot plays build %d, no plain set, kept", hex(base), x, s))
    return "E"
  end
  if fused[key(base, s)] then
    info(string.format("B: fusion of %s on extra build %d: his set %d holds a fusion, kept", hex(base), x, s))
    return "B"
  end
  local text = loadout("BuildGet", base, s)
  local mix = player_sets("Mix", text or "", base)
  if mix == nil or (u32(mix) ~= 0 and u32(mix) ~= carrier) then
    info(string.format("B: fusion of %s on extra build %d: the Mix slot of his set %d holds %s, kept", hex(base), x, s,
      mix ~= nil and hex(mix) or "an unreadable build"))
    return "B"
  end
  if VictoryRoadDeluxe.Miximax.SetsPut(base, x, s, p.partner_set) ~= true then
    warn(string.format("A: fusion of %s not moved from extra build %d to set %d", hex(base), x, s))
    return "E"
  end
  fused[key(base, x)], fused[key(base, s)] = nil, true
  if carrier ~= 0 and u32(mix) ~= carrier then
    local new, match = player_sets("WithMix", text, base, carrier)
    if new == nil or loadout("BuildPut", base, s, new, match or "") ~= true then
      warn(string.format("A: set %d of %s keeps no carrier in its text", s, hex(base)))
    end
  end
  local deleted = loadout("ExtraDelete", base, x) == true
  info(string.format("A: fusion of %s moved from extra build %d to his set %d; extra build %s", hex(base), x, s,
    deleted and "deleted" or "NOT deleted"))
  builds[x] = nil
  return "A"
end

-- Case D for card `card`: how many sets were deleted.
local function copies_case(card, builds, fused, partnered, carrier)
  if carrier == 0 then return 0 end
  local slots, texts = {}, {}
  for slot, b in pairs(builds) do
    if b.kind == SET then
      slots[#slots + 1] = slot
      texts[slot] = loadout("BuildGet", card, slot)
    end
  end
  table.sort(slots)
  local function copy(slot)
    local b = builds[slot]
    return b.teams == "" and b.name == "" and not fused[key(card, slot)] and not partnered[key(card, slot)]
      and u32(player_sets("Mix", texts[slot] or "", card) or 0) == carrier
  end
  local gone, n = {}, 0
  for _, slot in ipairs(slots) do
    if copy(slot) then
      for _, other in ipairs(slots) do
        -- the same as a set that stays: a set that is no copy, or a copy of a lower slot (kept as the first of them)
        if other ~= slot and not gone[other] and (other < slot or not copy(other))
          and player_sets("Same", texts[slot], texts[other], card) == true then
          local deleted = loadout("SetDelete", card, slot) == true
          info(string.format("D: set %d of %s is the same as his set %d: %s", slot, hex(card), other,
            deleted and "deleted" or "NOT deleted"))
          if deleted then gone[slot], n = true, n + 1 end
          break
        end
      end
    end
  end
  return n
end

local function clean()
  local carrier = u32(VictoryRoadDeluxe.SpiritSlots.FusionCarrier() or 0)
  local list = VictoryRoadDeluxe.Miximax.Pairs()
  local fused, partnered, cards = {}, {}, {}
  for _, p in ipairs(list) do
    fused[key(p.base, p.base_set)] = true
    partnered[key(p.partner, p.partner_set)] = true
    cards[p.base] = true
  end
  local active = active_cards()
  for c in pairs(active) do cards[c] = true end
  local builds, counts = {}, { A = 0, B = 0, C = 0, D = 0, E = 0 }
  local function of(card)
    builds[card] = builds[card] or builds_of(card)
    return builds[card]
  end
  for _, p in ipairs(list) do
    if p.base_set > 0 and p.partner_set > 0 then
      local case = fusion_case(p, of(p.base), active, fused, carrier)
      if case ~= nil then counts[case] = counts[case] + 1 end
    end
  end
  for card in pairs(cards) do
    counts.D = counts.D + copies_case(card, of(card), fused, partnered, carrier)
  end
  if counts.A + counts.B + counts.C + counts.D + counts.E > 0 then
    info(string.format("done: %d fusion(s) moved to the set played (A), %d kept (B), %d team slot(s) on their fusion (C), %d copy set(s) deleted (D), %d left (E)",
      counts.A, counts.B, counts.C, counts.D, counts.E))
  end
end

-- After the game applied the save: its cards, team loadout store and fusions are the loaded slot's.
VRFW.on("save:loaded:post", function()
  local ok, why = pcall(clean)
  if not ok then warn("failed: " .. tostring(why)) end
  return nil
end)
