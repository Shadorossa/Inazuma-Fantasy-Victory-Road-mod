-- The team planner's plans of one save slot (the save file team_planner.json): which card is planned in which slot of
-- which squad. A squad is keyed "template:set:type": a dock's squad by the team template it holds (set 0), any other
-- squad by its team set (template 0).
--- Library: the planner's plan file of BasicQOL.

local M = {}

--- The file of the plans, kept beside the save slot.
M.BLOB = "team_planner.json"
--- Version 2 keys a dock squad by its team template; version 1 keyed it by bank page and team set.
M.FILE_VERSION = 2
--- Version 1 of the file: its dock squads are keyed again when it is read (Features/TeamPlanner/Scripts/lib/plans_v1.lua).
M.OLD_VERSION = 1

local u32 = VRFW.ids.unsigned

--- A whole number (towards zero) or nil.
function M.int(v)
  if type(v) ~= "number" then return nil end
  if v >= 0 then return math.floor(v) end
  return math.ceil(v)
end

--- The key of squad `ty` of template `template` (> 0), or of team set `set` when `template` is 0.
function M.squad_key(template, set, ty)
  return string.format("%d:%d:%d", template, set, ty)
end

--- The template, team set and team type of a squad key; nil when it is none.
function M.parse_squad_key(k)
  local template, set, ty = tostring(k):match("^(%-?%d+):(%d+):(%d+)$")
  if not template then return nil end
  return tonumber(template), tonumber(set), tonumber(ty)
end

--- True when `slot` is a squad slot (0..18, or the coach card).
function M.valid_slot(slot)
  return type(slot) == "number" and slot == math.floor(slot) and slot >= 0 and slot <= VRFW.teams.config.COACH_SLOT
end

--- An empty plan file of save slot `slot`.
function M.new_file(slot)
  return { slot = slot, version = M.FILE_VERSION, plans = {}, dirty = false }
end

--- Plans `param` in `slot` of squad `key` (0 removes the plan): true when the file changed.
function M.set(f, key, slot, param)
  local squad = f.plans[key]
  local current = squad and squad[slot] or nil
  if param == 0 then
    if current == nil then return false end
    squad[slot] = nil
    if next(squad) == nil then f.plans[key] = nil end
    f.dirty = true
    return true
  end
  if current == param then return false end
  if not squad then
    squad = {}
    f.plans[key] = squad
  end
  squad[slot] = param
  f.dirty = true
  return true
end

-- True when `param` is planned in squad `squad` in any slot but `except`.
local function planned_elsewhere(squad, param, except)
  for slot, p in pairs(squad or {}) do
    if p == param and slot ~= except then return true end
  end
  return false
end

--- Moves the plan of `from_slot` of squad `from_key` to `to_slot` of squad `to_key` (a plan there takes its place):
--- true when moved; nil when there is none to move, a coach card takes part, or a squad would plan one card twice.
function M.move(f, from_key, from_slot, to_key, to_slot)
  if from_slot == VRFW.teams.config.COACH_SLOT or to_slot == VRFW.teams.config.COACH_SLOT then return nil end
  local from_squad = f.plans[from_key]
  local param = from_squad and from_squad[from_slot] or nil
  if param == nil then return nil end
  if from_key == to_key and from_slot == to_slot then return true end
  local to_squad = f.plans[to_key]
  local other = to_squad and to_squad[to_slot] or nil
  if from_key ~= to_key then
    if planned_elsewhere(to_squad, param, to_slot) then return nil end
    if other ~= nil and planned_elsewhere(from_squad, other, from_slot) then return nil end
  end
  M.set(f, from_key, from_slot, other or 0)
  M.set(f, to_key, to_slot, param)
  return true
end

--- "slot:param,..." of squad `key` (slots ascending), "" for none.
function M.list_text(f, key)
  local squad = f.plans[key]
  if not squad then return "" end
  local slots = {}
  for s in pairs(squad) do slots[#slots + 1] = s end
  table.sort(slots)
  local parts = {}
  for _, s in ipairs(slots) do parts[#parts + 1] = string.format("%d:%d", s, squad[s]) end
  return table.concat(parts, ",")
end

--- True when squad `key` has an empty starter place (0 .. starters - 1) and each empty one is planned; `taken`: the places
--- that hold a player ({ [place] = true }).
function M.fills_starters(f, key, taken, starters)
  local squad = f.plans[key] or {}
  local empty = false
  for place = 0, starters - 1 do
    if not taken[place] then
      if squad[place] == nil then return false end
      empty = true
    end
  end
  return empty
end

--- "set:type,..." of the planned squads now in a team set; set_of(template, set) answers that team set or nil.
function M.pending_text(f, set_of)
  local out = {}
  for k in pairs(f.plans) do
    local template, s, t = M.parse_squad_key(k)
    local set = template and set_of(template, s)
    if set then out[#out + 1] = { set, t } end
  end
  table.sort(out, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[2] < b[2]
  end)
  local parts = {}
  for _, x in ipairs(out) do parts[#parts + 1] = string.format("%d:%d", x[1], x[2]) end
  return table.concat(parts, ",")
end

--- The number of planned slots of the file.
function M.count(f)
  local n = 0
  for _, squad in pairs(f.plans) do
    for _ in pairs(squad) do n = n + 1 end
  end
  return n
end

--- The JSON document of a file (slots as text keys).
function M.encode_doc(f)
  local plans = {}
  for k, squad in pairs(f.plans) do
    local o = {}
    for s, p in pairs(squad) do o[tostring(s)] = p end
    plans[k] = o
  end
  return { version = f.version, plans = plans }
end

--- The file of JSON document `doc` of save slot `slot`; nil and why when it is unusable.
function M.decode_doc(doc, slot)
  local f = M.new_file(slot)
  if doc == nil then return f end
  if type(doc) ~= "table" then return nil, "not an object" end
  local v = doc.version or M.OLD_VERSION
  if v ~= M.FILE_VERSION and v ~= M.OLD_VERSION then
    return nil, "version " .. tostring(v) .. " (this BasicQOL reads " .. M.FILE_VERSION .. ")"
  end
  f.version = v
  if type(doc.plans) ~= "table" then return f end
  for k, squad in pairs(doc.plans) do
    if M.parse_squad_key(k) and type(squad) == "table" then
      for s, p in pairs(squad) do
        local n = tonumber(s)
        if M.valid_slot(n) and type(p) == "number" and p > 0 then
          f.plans[k] = f.plans[k] or {}
          f.plans[k][n] = u32(p)
        end
      end
    end
  end
  return f
end

return M
