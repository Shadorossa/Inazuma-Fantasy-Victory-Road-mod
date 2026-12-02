--- Advanced: Library: the attribute bits mods protect.

local M = {}

-- the type of the files that declare the protected bits (their [[add]] records)
local TYPE = "VRFW.Character.ProtectedAttribute"

local BITS = nil
--- Advanced: The attribute bits mods protect, as an array.
function M.bits()
  if BITS then return BITS end
  BITS = {}
  for _, f in ipairs(VRFW.declarations.entries(TYPE)) do
    local d = f.record
    local bit = type(d) == "table" and tonumber(d.bit) or nil
    if bit and bit >= 1 and bit <= 0xFFFFFFFF and bit == math.floor(bit) then
      BITS[#BITS + 1] = { key = tostring(f.mod) .. "." .. tostring(d.name), bit = bit }
    end
  end
  return BITS
end

local function has_bit(v, bit) return math.floor(v / bit) % 2 == 1 end

--- Internal: True when `attribute` holds a protected bit.
function M.has_any(attribute)
  attribute = tonumber(attribute) or 0
  for _, b in ipairs(M.bits()) do
    if has_bit(attribute, b.bit) then return true end
  end
  return false
end

return M
