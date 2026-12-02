-- Card style layers: the VRFW.Card.Style declarations of the active mods, checked and ordered for the menu composer
-- (Characters/Bank/Patches/all/088_card_style.lua; docs/framework/card-style.md).
--- Internal: The declared card style layers of the script VM, answered by CMND_VRFW_CARD_STYLES.
VRFW.card_styles = VRFW.card_styles or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("card_style")

local TYPE = "VRFW.Card.Style"

local LAYERS = nil     -- the declared layers, the highest order first; among equals the later declared first

local function load()
  if LAYERS then return LAYERS end
  LAYERS = {}
  local schema, why = D.schema(TYPE)
  if not schema then
    warn(why .. ": every card keeps its retail look")
    return LAYERS
  end
  local seen = {}
  for place, d in ipairs(D.load(schema, warn)) do
    if seen[d.key] then
      warn(string.format("%s: layer %s is declared twice: left out", d.where, d.key))
    else
      seen[d.key] = true
      local layer = { key = d.key, place = place }
      for name, value in pairs(d.v) do
        if name ~= "when" and name ~= "id" and name ~= "name" then layer[name] = value end
      end
      LAYERS[#LAYERS + 1] = layer
    end
  end
  table.sort(LAYERS, function(a, b)
    if a.order ~= b.order then return a.order > b.order end
    return a.place > b.place
  end)
  info(string.format("%d card style layer(s)", #LAYERS))
  return LAYERS
end

--- CMND_VRFW_CARD_STYLES() -> array of the declared layers, the highest order first.
function VRFW.card_styles.layers()
  return load()
end

-- the declarations are read while the script loads (the loader's thread), not in the first menu frame that asks
local ok_load, why_load = pcall(load)
if not ok_load then
  LAYERS = nil
  warn("card style layers not read at load (" .. tostring(why_load) .. "): read on the first ask")
end
