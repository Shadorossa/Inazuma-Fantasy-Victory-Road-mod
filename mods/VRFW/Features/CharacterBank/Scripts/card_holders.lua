-- vrfw: order = 60
-- Player holders ([[VRFW.CardHolder]], docs/framework/card-box.md §2c): the stores of the mods that keep owned players
-- in teams (templates, docks, team slots) each answer the card ids they hold; CardHolders.Held joins them for a
-- service that must never take such a copy (the card box's release rule).

CardHolders = CardHolders or {}

local _, warn = VRFW.logger("card_holders")
local HOLDER_TYPE = "VRFW.CardHolder"

-- The declared holders, read once: { { mod, key, held } }.
local HOLDERS = nil
local function holders()
  if HOLDERS ~= nil then return HOLDERS end
  HOLDERS = {}
  local schema, why = VRFW.declarations.schema(HOLDER_TYPE)
  if not schema then
    warn(tostring(why) .. ": no player holder is known")
    return HOLDERS
  end
  for _, d in ipairs(VRFW.declarations.load(schema, warn)) do
    HOLDERS[#HOLDERS + 1] = { mod = d.mod, key = d.key or d.where, held = d.v.held }
  end
  return HOLDERS
end

--- The [exports] function CardHolders.Held(): every card id a declared holder keeps for the active save slot, each once
--- (a list); nil and why when one holder cannot answer, since a copy it may hold must not be taken then.
function CardHolders.Held()
  local seen, out = {}, {}
  for _, h in ipairs(holders()) do
    local ok, ids, why = pcall(VRFW.call_export, h.mod, h.held)
    if not ok then return nil, string.format("%s: %s", tostring(h.key), tostring(ids)) end
    if type(ids) ~= "table" then return nil, string.format("%s: %s", tostring(h.key), tostring(why or "no answer")) end
    for _, id in ipairs(ids) do
      if type(id) == "string" and not seen[id] then
        seen[id] = true
        out[#out + 1] = id
      end
    end
  end
  return out
end
