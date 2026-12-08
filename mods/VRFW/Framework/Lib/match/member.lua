--- Advanced: Library: what one player of the running match plays as in THIS match only, set by a mod's code: his
--- element (his match units, which every element check of the match reads). Nothing is saved, no card and no other
--- team changes (docs/framework/match-member.md). Call: in a handler (not while the script loads).

local M = {}

local Memory = VRFW.memory
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text
local _, warn, _, debug = VRFW.logger("VRFW.match.member")

local LAYOUT, LAYOUT_WHY = nil, nil

-- The match unit layout from the game profile; nil, why when a field is missing.
local function layout()
  if LAYOUT or LAYOUT_WHY then return LAYOUT, LAYOUT_WHY end
  local out, missing = VRFW.game.fields({
    stride = "Match.UnitStride", handle = "Match.UnitHandle", count = "Match.UnitPoolSize",
    member = "MatchUnit.Member", element = "MatchUnit.Element",
  })
  if out == nil then
    LAYOUT_WHY = "the game profile has no " .. tostring(missing)
    warn(LAYOUT_WHY)
    return nil, LAYOUT_WHY
  end
  LAYOUT = out
  return LAYOUT
end

-- The game value of chara_element `v` (a key such as "fire", or its number); nil for an unlisted value or «none».
local function element_value(v)
  if type(v) == "string" then v = VRFW.enum_value("chara_element", v) end
  if type(v) ~= "number" then return nil end
  v = math.floor(v)
  if VRFW.enum_key("chara_element", v) == nil or v == VRFW.enum_value("chara_element", "none") then return nil end
  return v
end

-- The member record of actor handle `hdl` (his match unit's +Member); nil, why.
local function member_of(hdl)
  local L, why = layout()
  if not L then return nil, why end
  local a = VRFW.players.of(u32(hdl))
  if not a then return nil, "no match actor " .. hex(u32(hdl)) end
  local unit = VRFW.players.unit_of(a.address)
  if not unit then return nil, "actor " .. hex(u32(hdl)) .. " has no match unit" end
  local member = Memory.read("u64", unit + L.member) or 0
  if member == 0 then return nil, "actor " .. hex(u32(hdl)) .. " has no member record" end
  return member
end

-- Writes element `v` into every live match unit of member record `member` (the player and the forms built for him so
-- far); answers how many.
local function write_units(member, v)
  local L = layout()
  local units = VRFW.game.global("Match.SoccerUnits")
  if not L or not units then return 0 end
  local handles = Memory.read_array("u32", units + L.handle, L.count, L.stride)
  local members = Memory.read_array("u64", units + L.member, L.count, L.stride)
  if type(handles) ~= "table" or type(members) ~= "table" then return 0 end
  local n = 0
  for k = 1, L.count do
    if (handles[k] or 0) ~= 0 and members[k] == member then
      if Memory.write("u8", units + (k - 1) * L.stride + L.element, v) then n = n + 1 end
    end
  end
  return n
end

--- Advanced: Player `hdl` (a match actor handle) plays this match with `traits.element` (a chara_element key such as
--- "fire", or its number): it is written into his match units (the forms built so far too; call it again after a
--- transformation for the new form's unit). Needs the mod's `memory` permission. Answers true, or false, why.
function M.set(hdl, traits)
  traits = type(traits) == "table" and traits or {}
  if traits.element == nil then return true end
  local element = element_value(traits.element)
  if not element then return false, "element " .. tostring(traits.element) .. " is no chara_element" end
  local member, why = member_of(hdl)
  if not member then return false, why end
  local n = write_units(member, element)
  if n == 0 then return false, "actor " .. hex(u32(hdl)) .. ": no match unit written" end
  debug(string.format("actor %s: element %s (%d unit(s))", hex(u32(hdl)), VRFW.enum_key("chara_element", element), n))
  return true
end

return M
