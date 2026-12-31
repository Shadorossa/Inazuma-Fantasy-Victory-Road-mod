-- vrfw: order = 220
-- The equipment bonus (docs/framework/equipment-bonus.md), glue only: the points VRFW.item.equipment_additions works
-- out are kept in the two native tables the match stats of Features/Equipment/Code/equipment.toml read, the game's best equipment
-- command goes to VRFW.item.equip_best, and the team view shows the match equipment of the rivals.

VRFW.equipment_bonus = VRFW.equipment_bonus or {}
local EquipmentBonus = VRFW.equipment_bonus

local info, warn = VRFW.logger("equipment_bonus")
local unsigned = VRFW.ids.unsigned

local MatchEquipment = VRFW.match.equipment
-- The match equipment rules are read at load, so the match request stays short.
MatchEquipment.prepare()

-- Some mod declares a bonus (an item with equipment stats or a set tier): without one no table is kept.
local DECLARED = VRFW.item.equipment_bonus_declared()
-- [saved character handle, stat] = points; [rival card, stat] = points.
local PLAYER_TABLE, RIVAL_TABLE = "VRFW.EquipmentStatAdd", "VRFW.RivalEquipmentStatAdd"

-- Adds the rows of one wearer; answers whether he gets any point.
local function add_rows(rows, wearer, points)
  local any = false
  for stat, value in ipairs(points or {}) do
    if value ~= 0 then
      rows[#rows + 1] = { { wearer, stat - 1 }, value }
      any = true
    end
  end
  return any
end

local function replace(name, wearer, rows)
  local ok, problem = pcall(VRFW.native.table_replace, name, wearer, rows)
  if not ok then warn(name .. ": " .. tostring(problem)) end
end

local function clear(name)
  pcall(VRFW.native.table_clear, name)
end

local function refresh_player(handle)
  local rows = {}
  add_rows(rows, handle, VRFW.item.equipment_additions(handle))
  replace(PLAYER_TABLE, handle, rows)
end

local function refresh_saved_players()
  local ok, columns = pcall(VRFW.character.saved_columns, { "handle" })
  local handles = (ok and columns and columns.handle) or {}
  -- one call for the whole save: only the players who wear something are worked out (5 of 3626 on the owner's save;
  -- one call per player took 24 ms of each slot load, 2026-12-05)
  local okp, points = pcall(VRFW.item.equipment_additions_of, handles)
  if not okp or type(points) ~= "table" then
    warn("save load: the saved players' points not read (" .. tostring(points) .. ")")
    points = {}
  end
  local rows, players = {}, 0
  for _, handle in ipairs(handles) do
    if points[handle] ~= nil and add_rows(rows, handle, points[handle]) then players = players + 1 end
  end
  replace(PLAYER_TABLE, nil, rows)
  info(string.format("save load: %d of %d saved character(s) get affinity or set points", players, #handles))
end

-- The rivals of the requested match who wear match equipment ([[VRFW.Match.Equipment]]): card -> 4 items, or nil.
local function rival_equipment(request)
  local offset = VRFW.game.field("Match.StartRequestInfo")
  if type(offset) ~= "number" or type(request) ~= "number" or not VRFW.memory.is_pointer(request) then return nil end
  return MatchEquipment.for_match_info(request + offset)
end

local RIVALS_FILLED = false

local function refresh_rivals(worn)
  if not worn then
    if RIVALS_FILLED then clear(RIVAL_TABLE) end
    RIVALS_FILLED = false
    return
  end
  local rows, players = {}, 0
  for card, items in pairs(worn) do
    local points = VRFW.item.equipment_additions_of_card(items[1], items[2], items[3], items[4], card)
    if add_rows(rows, card, points) then players = players + 1 end
  end
  replace(RIVAL_TABLE, nil, rows)
  RIVALS_FILLED = players > 0
  info(string.format("match request: %d rival player(s) get equipment points", players))
end

-- The team view of a match: a rival has no inventory, so each item he wears gets a handle no inventory record has.
local FIRST_VIEW_HANDLE = 0xFE000000
local ITEM_FIELD = 0
-- worn = card -> 4 items; card_of_chara caches the card of each chara asked; item_of_handle = the handles given out;
-- handle_of_slot = card -> slot -> handle.
local RIVAL_VIEW = nil

local function set_rival_view(worn)
  RIVAL_VIEW = worn and { worn = worn, card_of_chara = {}, item_of_handle = {}, handle_of_slot = {}, handles = 0 } or nil
end

-- The card of a rival chara who wears match equipment; nil for any other chara.
local function rival_card(view, chara)
  local cached = view.card_of_chara[chara]
  if cached ~= nil then return cached or nil end
  local card = false
  local ok, record = pcall(VRFW.character.record, chara)
  local id = (ok and type(record) == "table" and type(record.param) == "number") and unsigned(record.param) or nil
  if id and view.worn[id] then
    local owned, owner = pcall(VRFW.character.owner, chara)
    if owned and owner == nil then card = id end
  end
  view.card_of_chara[chara] = card
  return card or nil
end

-- [[VRFW.CommandFilter]] of the equip handle of a chara slot: a rival's match equipment answers a view handle.
function EquipmentBonus.rival_equip_handle(chara, slot)
  local view = RIVAL_VIEW
  if not view or type(chara) ~= "number" or type(slot) ~= "number" or chara == 0 then return false end
  local card = rival_card(view, unsigned(chara))
  if not card then return false end
  local worn = view.worn[card]
  if slot < 0 or slot >= #worn then return false end
  local item = worn[slot + 1]
  if not item or item == 0 then return true, 0 end
  local handles = view.handle_of_slot[card] or {}
  view.handle_of_slot[card] = handles
  local handle = handles[slot]
  if not handle then
    handle = FIRST_VIEW_HANDLE + view.handles
    view.handles = view.handles + 1
    handles[slot], view.item_of_handle[handle] = handle, item
  end
  return true, handle
end

-- [[VRFW.CommandFilter]] of an inventory record's field: a view handle answers its item, 0 for any other field.
function EquipmentBonus.rival_inventory_field(inventory, field)
  if not RIVAL_VIEW or type(inventory) ~= "number" then return false end
  local item = RIVAL_VIEW.item_of_handle[unsigned(inventory)]
  if not item then return false end
  return true, field == ITEM_FIELD and item or 0
end

-- The native table the hook VRFW.EquipRole answers Item.CharaEquipRole from: [charaHdl] = scPosType bits.
local ROLE_TABLE = "EquipRole.Place"

-- CMND_VRFW_EQUIP_ROLE(chara, bits): the place the player holds in the screen's team, kept for the best equipment
-- command that follows (0 = none: the game's own role).
function EquipmentBonus.equip_role(chara, bits)
  clear(ROLE_TABLE)
  if type(bits) == "number" and bits > 0 then
    local ok, problem = pcall(VRFW.native.table_set, ROLE_TABLE, unsigned(chara), bits)
    if not ok then warn(ROLE_TABLE .. ": " .. tostring(problem)) end
  end
  return true
end

local stats_warned = false

-- [[VRFW.CommandFilter]] of the game's best equipment command: false = the game's own pick runs (it drops the place
-- in equip_best_done).
function EquipmentBonus.equip_best(chara)
  if not DECLARED then return false end
  -- the stats the picked items may not lower below 0, when a mod refuses such items (equip_list.lua)
  local known, held = pcall(VRFW.call_script, "EquipList.StatsHeld", unsigned(chara))
  if not known then
    if not stats_warned then warn("best equipment without the stat limit: " .. tostring(held)) end
    stats_warned, held = true, nil
  end
  local ok, handled = pcall(VRFW.item.equip_best, unsigned(chara), held)
  clear(ROLE_TABLE)
  return ok and handled == true
end

-- [[VRFW.CommandFilter]] after the game's own best equipment pick: the place sent for it is dropped.
function EquipmentBonus.equip_best_done()
  clear(ROLE_TABLE)
end

VRFW.on("match:start_request", function(event)
  set_rival_view(nil)
  local done, problem = pcall(function()
    local worn = rival_equipment(event.args and event.args[2])
    set_rival_view(worn)
    if DECLARED then refresh_rivals(worn) end
  end)
  if not done then warn("match request: " .. tostring(problem)) end
end)

VRFW.on("match:end", function() set_rival_view(nil) end)

-- A reset that keeps the game in memory (a straight reset, a title return right after a save: ev.game_kept = 1) loads
-- the same players back and no save:slot_load follows: their points stay.
VRFW.on("game:reset", function(ev)
  set_rival_view(nil)
  if not (ev ~= nil and ev.game_kept == 1) then clear(PLAYER_TABLE) end
  clear(RIVAL_TABLE)
  RIVALS_FILLED = false
end)

if DECLARED then
  VRFW.on("chara:equip:post", function(event)
    local handle = unsigned(event.args and event.args[1])
    -- Only a saved character has a row of his own: a match copy reads the row of the character he comes from.
    local ok, saved = pcall(VRFW.character.user_owned, handle)
    if handle == 0 or not ok or saved ~= handle then return nil end
    local done, problem = pcall(refresh_player, handle)
    if not done then warn("equip change: " .. tostring(problem)) end
    return nil
  end)

  VRFW.on("save:slot_load", function()
    local done, problem = pcall(refresh_saved_players)
    if not done then warn("save load: " .. tostring(problem)) end
  end)
end
