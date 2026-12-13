-- The names of the card rarities (VRFW.Card.Rarity: mods/VRFW/Framework/Profiles/game_rarities.toml and the mods'
-- rarities), the `label` of the rarity engine's effective set, so a mod names a rarity without copying its texts.
--- Library: the names of the card rarities.

local M = {}

--- The name of rarity `key` (hero, fabled, <mod>.<id>) in language `lang` (default: the text language); `fallback`
--- (default: the key itself) when no such rarity is known.
function M.of(key, lang, fallback)
  local ok, label = pcall(VRFW.character.rarity_label, tostring(key), lang)
  if ok and type(label) == "string" and label ~= "" then return label end
  if fallback ~= nil then return fallback end
  return tostring(key)
end

return M
