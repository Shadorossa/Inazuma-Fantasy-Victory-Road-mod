-- VRFW.teams.members(ref): the new teams of the mods as the team build made them (VRFW.teams.records and the built
-- team table, never a VRFW.Team file). `ref` = `<mod>.<name>`: that team; `ref` = a mod id: a list of every team of
-- that mod the build made. A team is { id, key, internal key, formation, level, name_text, series ("" = none),
-- season (the Estadio BB season that lists it, "" = none), same_as = { team ids }, members =
-- { { slot, card, number, captain } } in row order }; nil, why when there is none. Call: at load or in a handler.

-- the team table cells read, in this order (SOCCER_TEAM_INFO column names)
local COLUMNS = { "id", "key", "formation", "level", "name_text" }

local u32 = VRFW.ids.unsigned

local ROWS = nil   -- team id -> its team table row, read once

local function row_of(id)
  if ROWS == nil then
    local rows, why = VRFW.catalogue.pool({ columns = COLUMNS })
    if not rows then return nil, why end
    ROWS = {}
    for _, r in ipairs(rows) do
      local tid = u32(r.id or r[1] or 0)
      if tid ~= 0 and ROWS[tid] == nil then ROWS[tid] = r end
    end
  end
  return ROWS[id]
end

-- the team of record `record` (VRFW.teams.records)
local function team(record)
  local id = u32(record.id or 0)
  local r, why = row_of(id)
  if not r then return nil, why or (VRFW.teams.ids.TEAM_TYPE .. ": " .. tostring(record.key) .. " has no team row") end
  local same_as = {}
  for _, other in ipairs(type(record.same_as) == "table" and record.same_as or {}) do same_as[#same_as + 1] = u32(other) end
  local out = { id = id, key = record.key, internal = r.key or r[2], formation = u32(r.formation or r[3] or 0),
                level = math.floor(tonumber(r.level or r[4]) or 0), name_text = u32(r.name_text or r[5] or 0),
                series = tostring(record.series or ""), season = tostring(record.season or ""), same_as = same_as, members = {} }
  for _, m in ipairs(VRFW.catalogue.members(id)) do
    out.members[#out.members + 1] = { slot = m.slot, card = m.card, number = m.number, captain = m.captain }
  end
  return out
end

local function members(ref)
  if type(ref) ~= "string" or ref == "" then return nil, "a <mod>.<name> or a mod id, not " .. tostring(ref) end
  ref = VRFW.strings.trim(ref)
  local ok, records = pcall(VRFW.teams.records, ref)
  if not ok or type(records) ~= "table" then
    return nil, VRFW.teams.ids.TEAM_TYPE .. ": the built teams are not readable (" .. tostring(records) .. ")"
  end
  if ref:find(".", 1, true) then
    if records[1] == nil then return nil, VRFW.teams.ids.TEAM_TYPE .. ": no active mod's team build made " .. ref end
    return team(records[1])
  end
  local out = {}
  for _, record in ipairs(records) do
    local t = team(record)
    if t then out[#out + 1] = t end
  end
  return out
end

return members
