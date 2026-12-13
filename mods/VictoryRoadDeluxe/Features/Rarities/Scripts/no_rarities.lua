-- «Sin rarezas»: fills the effective rarity table from the option row and the part's data.
-- No rarities: every saved rarity of [config.no_rarities] flattened is used as its used_rarity for passives through
-- VRFW's effective rarity table; the save keeps every real rarity (docs/plans/mods/victoryroaddeluxe-no-rarities-port.md).

local info, warn = VRFW.logger("VictoryRoadDeluxe.no_rarities")

local EFFECTIVE_RARITY = "Chara.EffectiveRarity"

-- Writes the effective rarity table from [config.no_rarities].
local function apply()
  local used = VRFW.config("no_rarities.used_rarity")
  local flattened = VRFW.config("no_rarities.flattened")
  if type(used) ~= "number" or type(flattened) ~= "table" then
    warn("[config.no_rarities] used_rarity or flattened is missing: the retail rarities stay")
    return
  end
  local entries = {}
  for _, rarity in ipairs(flattened) do entries[#entries + 1] = { rarity, used } end
  local ok, why = VRFW.native.table_replace(EFFECTIVE_RARITY, nil, entries)
  if ok == false then
    warn("the effective rarity table was not written: " .. tostring(why))
    return
  end
  info(string.format("%d saved rarities used as rarity %d", #entries, used))
end

apply()
