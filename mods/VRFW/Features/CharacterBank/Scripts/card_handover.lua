-- vrfw: order = 50
-- The card hand-over's script side (docs/framework/card-handover.md): the per-save list of the cards already handed
-- over and the record copy. The menu side (Features/CharacterBank/Patches/all/063_card_handover.lua) signs the successor.
VRFW.card_handover = VRFW.card_handover or {}

-- Per save slot: the identity of a handed-over card ("<card id>:<get order>") -> true, or why its record was not carried.
-- Written with the game save of the slot (never before it), together with the successor and its carried record.
local DONE_KEY = "card_handover.done"

local function done_cards()
  local done = VRFW.save.get(DONE_KEY, {})
  return type(done) == "table" and done or {}
end

-- The owned cards a declared substitute pair has to hand over; none while a match runs or the slot is locked.
function VRFW.card_handover.pending()
  if VRFW.character.handover_blocked() ~= nil then
    return {}
  end
  return VRFW.character.handover_candidates(done_cards())
end

-- True once the active slot's save is in the backup store, else why not.
function VRFW.card_handover.protect()
  local protected, why = VRFW.character.handover_protect()
  return protected == true or tostring(why)
end

-- Carries the declared record fields of `source` to its signed successor (0 = the newest copy of the substitute card)
-- and records the card as handed over; true when the fields were carried, else why not.
function VRFW.card_handover.carry(source, successor)
  local done = done_cards()
  local identity, why = VRFW.character.handover_carry(source, successor or 0, done)
  if identity == nil then
    VRFW.log("card hand-over: nothing carried from " .. tostring(source) .. ": " .. tostring(why))
    return tostring(why)
  end
  done[identity] = why or true
  VRFW.save.set(DONE_KEY, done)
  VRFW.log("card hand-over: " .. identity .. " handed over" .. (why and (", record not carried: " .. why) or ""))
  return why or true
end
