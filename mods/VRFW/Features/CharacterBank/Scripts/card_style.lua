-- vrfw: order = 80
-- Card style layers: the VRFW.Card.Style declarations of the active mods, checked and ordered for the menu composer
-- (Features/CharacterBank/Patches/all/088_card_style.lua; docs/framework/card-style.md).
--- Internal: The declared card style layers of the script VM, answered by CMND_VRFW_CARD_STYLES.
VRFW.card_styles = VRFW.card_styles or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("card_style")

local TYPE = "VRFW.Card.Style"

local LAYERS = nil     -- the declared layers, the highest order first; among equals the later declared first

-- A card layer's cards as unsigned chara_param ids: its `cards` names and the members of its `series` (the card filter's
-- count of each series); nil for a look layer.
local function card_ids(layer, where)
  if type(layer.cards) ~= "table" and type(layer.series) ~= "table" then return nil end
  local ids, seen = {}, {}
  local function add(id)
    id = VRFW.ids.unsigned(id)
    if id ~= nil and id ~= 0 and not seen[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
  end
  for _, name in ipairs(layer.cards or {}) do add(VRFW.crc32(name)) end
  for _, series in ipairs(layer.series or {}) do
    local members = VRFW.character.series_cards(VRFW.character.series_id(series))
    if #members == 0 then
      warn(string.format("%s: layer %s: series %s has no card in the card filter", where, layer.key, series))
    end
    for _, id in ipairs(members) do add(id) end
  end
  return ids
end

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
      layer.card_ids = card_ids(layer, d.where)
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

--- CMND_VRFW_CARD_STAFF_ROLE(card id[, chara id]) -> "coach" (chara_param flag_37), "manager" (flag_38), false for a
--- player card, nil for no such card. With no such card, the role of character `chara`'s main card (the first of its
--- cards). The menus ask it (VRFW.card_style.staff_role, VRFW.face_icon's fixed roles): VRFW.character is a script VM
--- table.
function VRFW.card_styles.staff_role(id, chara)
  local card = type(id) == "number" and id ~= 0 and VRFW.character.card(id) or nil
  if card == nil and type(chara) == "number" and chara ~= 0 then
    local character = VRFW.character.character(chara)
    local main = character ~= nil and character.main_card or nil
    card = type(main) == "number" and main ~= 0 and VRFW.character.card(main) or nil
  end
  if card == nil then
    return nil
  end
  return (card.coach == true and "coach") or (card.manager == true and "manager") or false
end

-- the declarations are read while the script loads (the loader's thread), not in the first menu frame that asks
local ok_load, why_load = pcall(load)
if not ok_load then
  LAYERS = nil
  warn("card style layers not read at load (" .. tostring(why_load) .. "): read on the first ask")
end
