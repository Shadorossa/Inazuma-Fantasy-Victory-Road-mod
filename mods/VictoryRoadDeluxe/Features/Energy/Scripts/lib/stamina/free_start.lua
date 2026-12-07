-- The aura starts the PE makes free: every aura of a type in [config.stamina] free_start_aura_types, written as rows of
-- the native table the Spirit / Mix plate's rule `start_free` reads (Features/MatchResources/points_rules.toml). The plates then
-- pass the plate, the engine's cost check and the pay of such a start without the hyper gauge, for both teams; the PE
-- still refuses a miximax at 0 (stamina.toml state `drained`).

local M = {}

-- The native table of the rule, keyed by aura id.
M.TABLE = VRFW.mod .. ".StaminaAura"
-- The field the rule tests.
M.FIELD = "free_start"

local written = false

-- The rows { aura, { free_start = 1 } } of every aura whose type is in `types`.
local function rows_of(types)
  local Auras = VRFW.auras
  local wanted = {}
  for _, t in ipairs(types) do wanted[t] = true end
  local rows = {}
  for _, id in ipairs(Auras.ids()) do
    if wanted[Auras.type(id)] then rows[#rows + 1] = { id, { [M.FIELD] = 1 } } end
  end
  return rows
end

-- Writes the table once per session; answers whether it is written, then the number of rows or the reason it is not.
function M.publish(types)
  if written then return true end
  if not VRFW.auras.load() then return false, "the aura table is not readable yet" end
  local rows = rows_of(types)
  local ok, err = pcall(VRFW.native.table_replace, M.TABLE, nil, rows)
  if not ok then return false, tostring(err) end
  written = true
  return true, #rows
end

return M
