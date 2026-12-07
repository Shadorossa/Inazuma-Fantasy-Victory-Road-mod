-- Locked skills (docs/mods/basicqol.md B10): where a technique the bag does not hold comes from, for the card of a
-- locked row of the skill board pickers. The move list asks through CMND_BASICQOL_LOCKED_SKILL_SOURCE
-- (Features/LockedSkills/locked_skills.toml) when a locked row gets the focus, once per row while the list is open.
local ActiveSquad = require "lib/active_squad"

BasicQOL = BasicQOL or {}
BasicQOL.LockedSkills = BasicQOL.LockedSkills or {}
local LS = BasicQOL.LockedSkills

local info, warn = VRFW.logger("locked_skills")
local u32 = VRFW.ids.unsigned

-- The served shop rows' items (shop/shop_item, its item column): [item] = true, read once.
local SHOP_TABLE, SHOP_ITEM = "shop/shop_item", "item"
local shop_items = nil

local function sold(item)
  if shop_items == nil then
    shop_items = {}
    local ok, rows = pcall(VRFW.table.rows, SHOP_TABLE, { SHOP_ITEM })
    if ok and type(rows) == "table" then
      for _, r in ipairs(rows) do
        local id = tonumber(r[SHOP_ITEM])
        if id ~= nil and id ~= 0 then shop_items[u32(id)] = true end
      end
    else
      warn(SHOP_TABLE .. " not readable (" .. tostring(rows) .. "): no shop source")
    end
  end
  return shop_items[u32(item)] == true
end

-- The level the player of status handle `chara` learns `move` at, else 0.
local function learn_level(chara, move)
  if (tonumber(chara) or 0) == 0 or (tonumber(move) or 0) == 0 then return 0 end
  local ok, r = pcall(VRFW.character.record, chara)
  if not ok or type(r) ~= "table" or type(r.param) ~= "number" then return 0 end
  return tonumber(ActiveSquad.learn_level(u32(r.param), move)) or 0
end

-- CMND_BASICQOL_LOCKED_SKILL_SOURCE(item, move, chara) -> learn level (0 = he never learns it), sold in a shop,
-- a Chronicle match gives it, a Taisen Route tile gives it (VRFW.earned.sources)
function LS.Source(item, move, chara)
  item = u32(tonumber(item) or 0)
  if item == 0 then return 0, false, false, false end
  local level = learn_level(chara, u32(tonumber(move) or 0))
  local shop = sold(item)
  local ok, games, tiles = pcall(VRFW.earned.sources, item)
  local chronicle = ok and type(games) == "table" and #games > 0
  local taisen = ok and type(tiles) == "table" and #tiles > 0
  return level, shop, chronicle, taisen
end

info("ready")
