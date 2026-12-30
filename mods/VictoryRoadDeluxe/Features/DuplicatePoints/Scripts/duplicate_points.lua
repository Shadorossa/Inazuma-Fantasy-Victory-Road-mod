-- Duplicate players into points (docs/mods/victoryroaddeluxe-duplicate-points.md): the release rule's switch, the held
-- players published at each save and the points the released copies pay (Features/duplicate_points.toml).
-- Duplicate players into points (owner 2026-11-29, docs/mods/victoryroaddeluxe-duplicate-points.md): the loose
-- duplicate copies of the club leave the save at the slot's next read (VRFW's duplicate release,
-- docs/framework/duplicate-release.md) and pay Passion and Friendship Points by their look rarity and level
-- ([config.duplicate_points]). The rule is always on (Content/Removed.toml OneCardPerPlayer; the row «Jugadores
-- duplicados» is gone, owner 2026-12-01). This script publishes at each save the players the team stores hold (no copy they hold is ever
-- released, and no copy at all is released before the first publish) and answers what the released copies pay; «Plantilla de equipo» pays and tells
-- it (Features/DuplicatePoints/Patches/soccer_team_dock_menu/950_duplicates_converted.lua).

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.DuplicatePoints = VictoryRoadDeluxe.DuplicatePoints or {}
local DP = VictoryRoadDeluxe.DuplicatePoints

local Points = require "lib/duplicate_points"
local info, warn = VRFW.logger("duplicate_points")
local CONFIG = "duplicate_points"
local HELD_EXPORT = "CardHolders.Held"
local FRAMEWORK = "VRFW"

local TABLE, table_why = Points.table_of(VRFW.config(CONFIG))
if TABLE == nil then
  warn(tostring(table_why) .. ": duplicate players are not converted")
elseif VRFW.duplicate_release == nil then
  TABLE = nil
  warn("the duplicate release is not reachable: duplicate players are not converted")
else
  info("duplicate players pay into " .. table.concat(TABLE.currencies, ", ") .. " while the save keeps one card per player")
end

-- The players the team stores hold now, or nil with why.
local function held()
  local ok, ids, why = pcall(VRFW.call_export, FRAMEWORK, HELD_EXPORT)
  if not ok then return nil, tostring(ids) end
  if type(ids) ~= "table" then return nil, tostring(why or "no answer") end
  return ids
end

-- The player slot the last load opened: not the vanilla (locked) slot nor a slot a mode reserved; nil before any load
-- (the title's saves write no player slot, and the release and the team docks have none to answer for).
local loaded_slot = nil

VRFW.on("save:loaded", function()
  loaded_slot = VRFW.slots.usable()
  return nil
end)

-- Each save of the loaded player slot: the release learns which players the team stores hold, for the release at the slot's
-- next read. It notes them with the game's next write of the slot, so a game only kept in memory changes nothing. Stores
-- that cannot be read are published as unknown: the players noted with an older save may not be those of this one, and a
-- copy a team holds must never be released.
VRFW.on("save:before", function()
  if TABLE == nil or loaded_slot == nil or VRFW.slots.usable() ~= loaded_slot then return nil end
  local ids, why = held()
  if ids == nil then warn("the team stores' players are not known (" .. tostring(why) .. "): no duplicate is released until a save where they are") end
  local n, err = VRFW.duplicate_release.hold(ids)
  if n == nil then warn("the held players were not noted: " .. tostring(err)) end
  return nil
end)

--- CMND_VICTORYROADDELUXE_DUPLICATE_POINTS (after, upto) -> what the released copies numbered after `after` (up to `upto`
--- when above 0) pay, one page of [config.duplicate_points] page copies per call: { through, more (ask again after
--- `through`), count, points = { [currency] = n }, rows = { { param, level, rarity_key, points } } };
--- nil when the conversion is off or the release answers nothing.
function DP.Due(after, upto)
  if TABLE == nil then return nil end
  after, upto = tonumber(after) or 0, tonumber(upto) or 0
  local lines, why = VRFW.duplicate_release.released(after, TABLE.page)
  if lines == nil then
    warn("the released copies are not readable: " .. tostring(why))
    return nil
  end
  local due = Points.due(TABLE, lines, after, upto)
  due.more = #lines >= TABLE.page and (upto <= 0 or due.through < upto) and due.through > after
  return due
end

--- CMND_VICTORYROADDELUXE_DUPLICATE_POINTS_PAID (through) -> the release forgets the paid copies up to `through` at the next
--- game write; answers the paid number, nil when not noted.
function DP.Paid(through)
  if TABLE == nil then return nil end
  local n, why = VRFW.duplicate_release.paid(tonumber(through) or 0)
  if n == nil then warn("the paid copies were not noted: " .. tostring(why)) end
  return n
end
