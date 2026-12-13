-- vrfw: budget = 200000, memory_kb = 4096
-- BasicQOL's scripts of the view forms (docs/mods/basicqol.md).
-- View forms: the form indicator's layout for the graft.
-- View forms: the form indicator of «Ver apariencia» (graft basicqol_view_forms) reads its layout from here, which is
-- options.toml [config.view_forms] (screen px of a 1920 x 1080 frame, y down).
BasicQOL = BasicQOL or {}
BasicQOL.ViewForms = BasicQOL.ViewForms or {}
local ViewForms = BasicQOL.ViewForms

-- The layout values the graft needs, each a number.
local KEYS = { "badge_x", "badge_y", "badge_scale", "badge_priority", "tile_size", "tile_gap", "key_scale", "key_dx", "key_dy" }

local function read_settings()
  local c = VRFW.config("view_forms")
  local missing = {}
  for _, k in ipairs(KEYS) do
    if type(c) ~= "table" or type(c[k]) ~= "number" then
      missing[#missing + 1] = k
    end
  end
  if #missing > 0 then
    VRFW.warn("view_forms: options.toml [config.view_forms] lacks " .. table.concat(missing, ", ") .. ": the indicator keeps the graft's layout")
    return nil
  end
  local answer = {}
  for _, k in ipairs(KEYS) do
    answer[k] = c[k]
  end
  return answer
end

local settings = read_settings()

-- CMND_BASICQOL_VIEW_FORMS_CFG() -> a copy of the settings, or nil when options.toml lacks one.
function ViewForms.Config()
  if settings == nil then
    return nil
  end
  local answer = {}
  for k, v in pairs(settings) do
    answer[k] = v
  end
  return answer
end
