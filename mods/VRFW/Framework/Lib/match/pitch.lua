-- The pitch of the running match as the game holds it: half length, centre and the boxes at each end. Call: in a handler (not while the script loads).
--- Library: the match pitch, its penalty boxes and goal areas (the game's field record), and the teams' attack signs.

local Pitch = {}

-- The game's field record (FieldData) holds four boxes: the two penalty boxes, then the two goal areas.
local FIRST_BOX = { penalty_box = 0, goal_area = 2 }
local LAYOUT_NAMES = {
  valid = "FieldData.Valid", half_x = "FieldData.HalfWidth", half_z = "FieldData.HalfLength",
  centre_x = "FieldData.CentreX", centre_z = "FieldData.CentreZ", boxes = "FieldData.Boxes",
  box = "FieldBox", box_x0 = "FieldBox.X0", box_z0 = "FieldBox.Z0", box_x1 = "FieldBox.X1", box_z1 = "FieldBox.Z1",
  box_cz = "FieldBox.CentreZ",
  teams = "MatchInfo.Teams", team = "MatchTeam", team_sign = "MatchTeam.AttackSign",
}

local rd = VRFW.memory.read

-- the shared framework global of the field record pointer (Framework/Lib/shared.toml) and the built-in game root with
-- its match info member: names that resolve in every mod's VM, since this library runs in the VM that reads it
local FIELD_GLOBAL, GAME_ROOT, ROOT_MATCH = "Match.Field", "game_root", "Game.RootMatch"

local LAYOUT = nil
local function layout()
  if LAYOUT == nil then
    LAYOUT = VRFW.game.fields(LAYOUT_NAMES)
  end
  return LAYOUT
end

-- the f32 run from the lowest to the highest of `offsets`; false when one is not 4-aligned
local function f32_run(offsets)
  local low, high = offsets[1], offsets[1]
  for _, o in ipairs(offsets) do
    if o % 4 ~= 0 then return false end
    low, high = math.min(low, o), math.max(high, o)
  end
  return { at = low, count = (high - low) / 4 + 1 }
end

-- the record's head fields and its boxes lie far apart: one array read per run; false = the layout is not 4-aligned
local FIELD_RUNS = nil
local function field_values(f, L)
  if FIELD_RUNS == nil then
    local in_boxes, last = {}, L.boxes + 3 * L.box
    for _, k in ipairs({ L.box_x0, L.box_z0, L.box_x1, L.box_z1, L.box_cz }) do
      in_boxes[#in_boxes + 1] = L.boxes + k
      in_boxes[#in_boxes + 1] = last + k
    end
    local head, boxes = f32_run({ L.half_x, L.half_z, L.centre_x, L.centre_z }), f32_run(in_boxes)
    FIELD_RUNS = head and boxes and L.box % 4 == 0 and { head, boxes } or false
  end
  if not FIELD_RUNS then return nil end
  local values = {}
  for i, run in ipairs(FIELD_RUNS) do
    local arr = VRFW.memory.read_array("f32", f + run.at, run.count)
    if type(arr) ~= "table" then return nil end
    values[i] = arr
  end
  return function(at)
    local offset = at - f
    for i, run in ipairs(FIELD_RUNS) do
      if offset >= run.at and offset < run.at + run.count * 4 then return values[i][(offset - run.at) / 4 + 1] end
    end
    return nil
  end
end

--- VRFW.match.pitch.field(): the pitch of the running match { half_x, half_z, centre_x, centre_z, boxes = { 4 x { x0, z0, x1, z1, cz } } } (penalty boxes 1-2, goal areas 3-4), or nil outside a match. Call: in a handler (not while the script loads).
function Pitch.field()
  local holder = VRFW.game.global(FIELD_GLOBAL)
  local f = holder and VRFW.memory.read_pointer(holder)
  local L = layout()
  if not f or not L or (rd("u8", f + L.valid) or 0) == 0 then return nil end
  local get = field_values(f, L) or function(at) return rd("f32", at) end
  local field = { half_x = get(f + L.half_x), half_z = get(f + L.half_z), centre_x = get(f + L.centre_x),
    centre_z = get(f + L.centre_z), boxes = {} }
  if not (field.half_x and field.half_z and field.centre_x and field.centre_z) then return nil end
  for i = 0, 3 do
    local a = f + L.boxes + i * L.box
    local b = { x0 = get(a + L.box_x0), z0 = get(a + L.box_z0), x1 = get(a + L.box_x1),
      z1 = get(a + L.box_z1), cz = get(a + L.box_cz) }
    if not (b.x0 and b.z0 and b.x1 and b.z1 and b.cz) then return nil end
    field.boxes[i + 1] = b
  end
  return field
end

--- VRFW.match.pitch.attack_sign(team): the direction team 0 / 1 attacks along z (1 / -1; 0 = unknown). Call: in a handler (not while the script loads).
function Pitch.attack_sign(team)
  local L = layout()
  local root, member = VRFW.game.global(GAME_ROOT), VRFW.game.field(ROOT_MATCH)
  local mi = root and type(member) == "number" and VRFW.memory.read_pointer(root + member) or nil
  if not mi or not L then return 0 end
  return rd("i8", mi + L.teams + team * L.team + L.team_sign) or 0
end

--- VRFW.match.pitch.box(field, sign, kind): the box of `kind` ("penalty_box" / "goal_area") at the end attack sign `sign` points to, or nil. Call: in a handler (not while the script loads).
function Pitch.box(field, sign, kind)
  local first = FIRST_BOX[kind or "penalty_box"]
  if not field or not first or sign == 0 then return nil end
  for i = first + 1, first + 2 do
    local b = field.boxes[i]
    if (b.cz - field.centre_z) * sign > 0 then return b end
  end
  return nil
end

--- VRFW.match.pitch.inside(b, x, z): whether the point (x, z) lies in box `b` (its corners in any order). Call: in a handler (not while the script loads).
function Pitch.inside(b, x, z)
  return b ~= nil and x >= math.min(b.x0, b.x1) and x <= math.max(b.x0, b.x1)
    and z >= math.min(b.z0, b.z1) and z <= math.max(b.z0, b.z1)
end

return Pitch
