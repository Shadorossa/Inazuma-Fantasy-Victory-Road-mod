-- vrfw: order = 600
-- Number fits: every active mod's `VRFW.Menu.NumberFit` declarations. The whole-layer rules are applied by
-- Patches/all/097_number_fit.lua; a rule with `number` is applied by the framework where the game sets the number
-- (native number_fit.rs reads the same declarations), and is listed here for the scripts that place things beside it.

NumberFit = NumberFit or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("number_fit")

local FITS = {}               -- { key, layer, digits, both, number }
local ANY_LAYER = -1          -- the layer answered for a number's rule without a layer: it holds in every layer

local function load()
  local schema, why = D.schema("VRFW.Menu.NumberFit")
  if not schema then
    warn(tostring(why))
    return
  end
  local seen = {}
  for _, d in ipairs(D.load(schema, warn)) do
    if d.entry == "NumberFit" then
      local shrink = d.v.shrink or "width"
      local number = d.v.number ~= nil and D.id_of(d.v.number) or 0
      -- a number's rule without a layer holds in every layer that draws it (copies of a menu object included)
      local layer = d.v.layer ~= nil and D.id_of(d.v.layer) or (number ~= 0 and ANY_LAYER or nil)
      -- a layer has one rule as a whole and one per number
      local place = number ~= 0 and (tostring(layer) .. ":" .. tostring(number)) or layer
      if layer == nil then
        warn(d.key .. ": needs a layer or a number")
      elseif shrink ~= "width" and shrink ~= "both" then
        warn(d.key .. ": shrink must be \"width\" or \"both\", got " .. tostring(shrink))
      elseif number ~= 0 and shrink == "both" then
        warn(d.key .. ": shrink = \"both\" is for a whole layer: its number is only drawn narrower")
      elseif seen[place] then
        warn(d.key .. ": " .. (number ~= 0 and "number " .. tostring(d.v.number) or "layer " .. tostring(d.v.layer)) .. " already declared by " .. seen[place] .. " (kept)")
      else
        seen[place] = d.key
        FITS[#FITS + 1] = { key = d.key, layer = layer, digits = d.v.digits or 3, both = shrink == "both", number = number }
      end
    end
  end
  if #FITS > 0 then
    local names = {}
    for _, f in ipairs(FITS) do names[#names + 1] = f.key .. " (" .. f.digits .. ")" end
    info("number fits: " .. table.concat(names, ", "))
  end
end

function NumberFit.Cmd(i)
  local f = FITS[tonumber(i) or 0]
  if f == nil then
    return 0, 0, false, 0
  end
  return f.layer, f.digits, f.both, f.number
end

do
  local ok, e = pcall(load)
  if not ok then warn("declarations: " .. tostring(e)) end
end
