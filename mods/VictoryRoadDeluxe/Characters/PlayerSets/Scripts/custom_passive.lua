-- The custom passive slot of a saved player: the six sense item he wears on board equip slot Chara.CustomPassiveSlot
-- (Characters/PlayerSets/player_sets_feature.toml). A player set keeps it and loads it back.

VictoryRoadDeluxe = VictoryRoadDeluxe or {}
VictoryRoadDeluxe.CustomPassive = VictoryRoadDeluxe.CustomPassive or {}

local SavedRecord = require "lib/saved_record"
local info, warn = VRFW.logger("custom passive")
local read = VRFW.memory.read
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

-- The answers: done, refused, and why it could not run.
local STATUS = { OK = 1, REFUSED = 0, BAD_ARGUMENTS = -1, NOT_READY = -2, EXCEPTION = -4, NO_RECORD = -5 }
local OPERATION = { READ = 0, EQUIP = 1 }
-- The game's board slot equip (handle, inventory handle or 0, slot, native) (Characters/PlayerSets/player_sets_feature.toml).
local EQUIP_SLOT = "VictoryRoadDeluxe.BoardEquipSlot"
-- A board slot holds one u32 inventory handle.
local PLACED_SLOT_BYTES = 4

local fields = nil         -- the profile offsets, read once (false: one is missing on this build)

-- The profile offsets this script reads, or nil when one is missing.
local function layout()
  if fields == nil then
    local found, missing = VRFW.game.fields({
      handle = "CharaData.Handle", placed = "CharaData.PlacedSkills", slot = "Chara.CustomPassiveSlot",
    })
    if not found then warn("the game profile has no field " .. tostring(missing) .. ": the custom passive slot is off") end
    fields = found or false
  end
  return fields or nil
end

-- The inventory handle worn on the slot and its item.
local function worn(record)
  local F = layout()
  local inventory = u32(read("u32", record + F.placed + F.slot * PLACED_SLOT_BYTES) or 0)
  if inventory == 0 then return 0, 0 end
  local ok, item = pcall(VRFW.item.of_inv, inventory)
  return inventory, ok and u32(item or 0) or 0
end

--- CMND_VICTORYROADDELUXE_CUSTOM_PASSIVE (handle, operation 0 read | 1 equip, inventory handle | 0 to empty the slot) ->
--- status (1 done, 0 refused, -1 bad arguments, -2 off, -4 engine failure, -5 no record), the inventory handle on the
--- slot, its item.
function VictoryRoadDeluxe.CustomPassive.Slot(hdl, operation, inventory)
  if not layout() or not VRFW.is_on(EQUIP_SLOT) then return STATUS.NOT_READY, 0, 0 end
  hdl, operation, inventory = u32(hdl), VRFW.value.integer(operation, -1), u32(inventory or 0)
  if operation ~= OPERATION.READ and operation ~= OPERATION.EQUIP then return STATUS.BAD_ARGUMENTS, 0, 0 end
  local record = SavedRecord.address(hdl, layout().handle)
  if not record then return STATUS.NO_RECORD, 0, 0 end
  local status = STATUS.OK
  if operation == OPERATION.EQUIP then
    local ok, why = pcall(VRFW.call, EQUIP_SLOT, hdl, inventory, layout().slot, 0)
    if not ok then
      warn(string.format("EquipSlot(%s, %s) raised: %s", hex(hdl), hex(inventory), tostring(why)))
      status = STATUS.EXCEPTION
    else
      local now = worn(record)
      status = now == inventory and STATUS.OK or STATUS.REFUSED
      info(string.format("custom passive of %s -> %s: status %d", hex(hdl), hex(inventory), status))
    end
  end
  local now, item = worn(record)
  return status, now, item
end
