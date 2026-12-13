-- vrfw: budget = 200000, memory_kb = 8192, allow = ["effects", "save", "flags"]
-- The South Cirrus school's scripts: every top-level .lua of this folder (school_stalls.lua: the market stalls' data).
-- The built-in values, kept over the mod's [defaults.script] (options.toml).
-- The school hub's market stalls, script side: the stalls of stalls.toml and the shops the mods put in
-- them ([[VictoryRoadDeluxe.SchoolStallShop]] of any mod's Stalls folder) for the field menus (CMND_VICTORYROADDELUXE_SCHOOL_STALLS,
-- features.toml). Who sells and what opens is decided by the menu side (Modes/SouthCirrus/Patches/school_stalls); this
-- file only reads the declarations.

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.SchoolStalls = VictoryRoadDeluxe.SchoolStalls or {}
local info, warn = VRFW.logger("school_stalls")

local STALL_TYPE = "VictoryRoadDeluxe.SouthCirrus.Stall"   -- the declaration type (Framework/Schemas/school_stalls.toml)
local STALL_KIND = "SchoolStall"
local SHOP_KIND = "SchoolStallShop"
local STALLS = nil

-- The entries of kind `kind` of one declaration file (an answer of VRFW.declarations.tables).
local function entries_of(file, kind)
  return type(file.value[kind]) == "table" and file.value[kind] or {}
end

-- The stall places ({ id -> stall } and their ids in file order) and the shop of each stall ({ stall id -> shop }, the
-- first mod in load order that puts one there) of the declaration files.
local function places_and_shops(files)
  local places, order, shops = {}, {}, {}
  for _, file in ipairs(files) do
    for _, s in ipairs(entries_of(file, STALL_KIND)) do
      if type(s.id) == "string" and places[s.id] == nil then
        places[s.id] = s
        order[#order + 1] = s.id
      else
        warn("a stall without id, or declared twice, is left out: " .. tostring(s.id))
      end
    end
    for _, s in ipairs(entries_of(file, SHOP_KIND)) do
      if type(s.stall) == "string" and type(s.shop) == "string" and type(s.seller) == "string"
          and shops[s.stall] == nil then
        shops[s.stall] = s
      else
        warn("a stall shop without stall, shop or seller, or for a stall that already sells, is left out: "
          .. tostring(s.stall))
      end
    end
  end
  return places, order, shops
end

-- Every stall that sells, in file order: { id, map, x, z, shop, screen, seller }. A stall no mod puts a shop in stands
-- closed (its props stand, nobody sells).
local function load_stalls()
  if STALLS ~= nil then return STALLS end
  STALLS = {}
  local schema, why = VRFW.declarations.schema(STALL_TYPE)
  if not schema then
    warn(STALL_TYPE .. " could not be read (" .. tostring(why) .. ")")
    return STALLS
  end
  local files, notes = VRFW.declarations.tables(STALL_TYPE)
  for _, note in ipairs(notes) do warn(note) end
  local places, order, shops = places_and_shops(files)
  for _, id in ipairs(order) do
    local place, shop = places[id], shops[id]
    if shop ~= nil then
      STALLS[#STALLS + 1] = { id = id, map = place.map, x = place.x, z = place.z, shop = shop.shop,
        screen = shop.screen, seller = shop.seller }
      shops[id] = nil
    else
      info("stall " .. id .. ": no mod puts a shop in it, it stands closed")
    end
  end
  for id in pairs(shops) do
    warn("the shop for stall " .. id .. " is left out: no such stall")
  end
  info(string.format("%d stall(s) declared, %d selling", #order, #STALLS))
  return STALLS
end

--- CMND_VICTORYROADDELUXE_SCHOOL_STALLS() -> the declared stalls, in file order: { { id, map, x, z, shop, screen, seller } … }.
function VictoryRoadDeluxe.SchoolStalls.CommandStalls()
  return load_stalls()
end
