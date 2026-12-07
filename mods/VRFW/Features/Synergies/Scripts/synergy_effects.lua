-- Synergy effects the game shows but does not apply ([[VRFW.SynergyEffect]] of the synergy files, docs/framework/synergy.md
-- section 11): while an equipped synergy with such an effect is active, every player of its team on the pitch is granted
-- the effect's passive at the level of the effect's value in that synergy. Event-driven: each kick-off and substitution
-- works the grants out again; the match end takes them away. A side not built from a team set (a CPU team) has no
-- equipped synergies.

local info, warn = VRFW.logger("synergy_effects")
local Id = VRFW.ids
local u32 = Id.unsigned
local Passives = VRFW.passives
local rd = VRFW.memory.read

local TYPE, SCHEMA = "VRFW.Synergy", 1

-- effect id (u32, crc32 of the soccer/synergy_flag_effect_info key) -> passive key "<mod>.<name>"
local EFFECTS = {}
local N_EFFECTS = 0

local function read_declarations()
  local schema = VRFW.declarations.schema(TYPE)
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  for _, f in ipairs((schema and ok and type(files) == "table") and files or {}) do
    local d = f.data or {}
    if tonumber(d.schema) == nil or tonumber(d.schema) == SCHEMA then
      for i, r in ipairs(VRFW.declarations.records(schema, d, "SynergyEffect") or {}) do
        local where = string.format("mods/%s/%s: [[VRFW.SynergyEffect]] #%d", tostring(f.mod), tostring(f.file), i)
        local passive = type(r.passive) == "string" and r.passive or ""
        if passive ~= "" and not passive:find(".", 1, true) then passive = tostring(f.mod) .. "." .. passive end
        local id = type(r.effect) == "string" and r.effect ~= "" and Id.parse(r.effect, { hash_names = true }) or nil
        if not id or passive == "" then
          warn(where .. ": effect = \"<synergy_flag_effect_info key>\" and passive = \"<mod>.<name>\" are required: left out")
        elseif EFFECTS[u32(id)] then
          warn(where .. ": effect " .. r.effect .. " declared twice: the second left out")
        else
          EFFECTS[u32(id)] = passive
          N_EFFECTS = N_EFFECTS + 1
        end
      end
    end
  end
end

read_declarations()

if N_EFFECTS == 0 then return end

-- synergy id (u32) -> { { effect = u32, value = n } } of the served synergy_flag_config, the declared effects only; read once
local ROWS = nil

local function synergy_rows()
  if ROWS then return ROWS end
  ROWS = {}
  local ok, ents = pcall(VRFW.teams.groups.synergy_flag_entries, { "SYNERGY_FLAG_INFO", "SYNERGY_FLAG_INFO_REF_EFFECT", "SYNERGY_FLAG_EFFECT" })
  if not ok or type(ents) ~= "table" then
    warn("synergy_flag_config not readable (" .. tostring(ents) .. "): no synergy effect is granted")
    return ROWS
  end
  local effects = {}
  for _, e in ipairs(ents) do
    if e.name == "SYNERGY_FLAG_EFFECT" then effects[#effects + 1] = e end
  end
  local sid = nil
  for _, e in ipairs(ents) do
    if e.name == "SYNERGY_FLAG_INFO" then
      sid = u32(tonumber(e[1]) or 0)
    elseif e.name == "SYNERGY_FLAG_INFO_REF_EFFECT" and sid and sid ~= 0 then
      for k = 0, (tonumber(e[2]) or 0) - 1 do
        local x = effects[(tonumber(e[1]) or 0) + k + 1]
        local fx = x and u32(tonumber(x[1]) or 0) or 0
        if EFFECTS[fx] then
          ROWS[sid] = ROWS[sid] or {}
          ROWS[sid][#ROWS[sid] + 1] = { effect = fx, value = math.floor(tonumber(x[2]) or 0) }
        end
      end
      sid = nil
    end
  end
  return ROWS
end

-- the equipped synergy slots' layout from the game profile; false when a field is missing
local LAYOUT = nil

local function layout()
  if LAYOUT ~= nil then return LAYOUT end
  local out, missing = VRFW.game.fields({ at = "TeamInfo.Synergies", count = "Party.TeamSynergySlotCount",
    size = "TeamSynergySlot", item = "TeamSynergySlot.Item", active = "TeamSynergySlot.Active" })
  if out == nil then
    warn("the game profile has no " .. tostring(missing) .. ": no synergy effect is granted")
    LAYOUT = false
  else
    LAYOUT = out
  end
  return LAYOUT
end

-- passive key -> level the active equipped synergies of side `side` give (the values of one effect add up)
local function wanted(side, logged)
  local out = {}
  local okt, set, kind = pcall(VRFW.ai.team_set, side)
  if not okt or set == nil or kind == nil then
    if not logged[side] then
      logged[side] = true
      info(string.format("side %d: not built from a team set: no equipped synergies", side))
    end
    return out
  end
  local L = layout()
  local team = L and VRFW.squads.stored_team(set, kind) or nil
  if team == nil then return out end
  local rows = synergy_rows()
  local parts = {}
  for i = 0, L.count - 1 do
    local slot = team + L.at + i * L.size
    local item = u32(rd("u32", slot + L.item) or 0)
    local active = rd("u8", slot + L.active) or 0
    if item ~= 0 and active ~= 0 then
      for _, r in ipairs(rows[item] or {}) do
        local p = EFFECTS[r.effect]
        if r.value > 0 then
          out[p] = (out[p] or 0) + r.value
          parts[#parts + 1] = string.format("%08X %s Lv%d", item, p, r.value)
        end
      end
    end
  end
  if not logged[side] then
    logged[side] = true
    info(string.format("side %d (team set %d/%d): %s", side, set, kind, #parts > 0 and table.concat(parts, ", ") or "no granted synergy effect"))
  end
  return out
end

local SET = {}       -- grant flag name -> level set this match
local LOGGED = {}    -- side -> the side's grants were logged this match

local function clear_all()
  for name in pairs(SET) do pcall(VRFW.set_flag, name, 0) end
  SET = {}
end

-- every player of both sides on the pitch gets his side's synergy passives; a flag no longer wanted goes back to 0
local function grant_all()
  local want = {}
  for side = 0, 1 do
    local levels = wanted(side, LOGGED)
    if next(levels) ~= nil then
      local okp, players = pcall(VRFW.ai.players, side)
      for _, pl in ipairs(okp and type(players) == "table" and players or {}) do
        for p, lv in pairs(levels) do
          local name = Passives.grant_flag(p, pl.handle)
          if name then want[name] = lv end
        end
      end
    end
  end
  for name, lv in pairs(want) do
    if SET[name] ~= lv then
      pcall(VRFW.set_flag, name, lv)
      SET[name] = lv
    end
  end
  for name in pairs(SET) do
    if want[name] == nil then
      pcall(VRFW.set_flag, name, 0)
      SET[name] = nil
    end
  end
end

VRFW.on("match:start", function()
  clear_all()
  LOGGED = {}
  return nil
end)

VRFW.on("match:kickoff", function()
  local ok, why = pcall(grant_all)
  if not ok then warn("kick-off: " .. tostring(why)) end
  return nil
end)

VRFW.on("match:substitution:post", function()
  local ok, why = pcall(grant_all)
  if not ok then warn("substitution: " .. tostring(why)) end
  return nil
end)

VRFW.on("match:end", function()
  clear_all()
  return nil
end)

info(string.format("%d synergy effect(s) granted as passives", N_EFFECTS))
