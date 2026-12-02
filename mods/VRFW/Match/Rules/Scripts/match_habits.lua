-- The human's habits kept across matches (team key HumanHabits with keep, docs/framework/match-ai.md section 4): the
-- match AI keeps them in Rust (VRFW.ai.habits_*); this script gives it the slot's stored profiles at the slot's load
-- and stores them with the slot's save when a match added to them. The document's version and its migration steps are
-- the Rust side's (match_rules::match_ai_habits::HabitDoc): a newer or broken document is set aside, never overwritten.

local info, warn = VRFW.logger("match_habits")

local stored_seq = nil   -- VRFW.ai.habits_seq() when the profiles were last loaded or stored

-- The document is the JSON text the match AI writes: { version, slot = profile, teams = { [team id] = profile } }.
local DOC = VRFW.save.doc.new("match_habits.json", {
  text = true,
  stage = true,
  log = "match_habits",
  default = function() return "" end,
  decode = function(text)
    local ok, why = VRFW.ai.habits_check(text)
    if not ok then return nil, why end
    return text
  end,
})

-- The active slot when habits are kept there; nil on no slot, the locked vanilla slot or a mode's reserved slot.
local function usable_slot()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return nil end
  local okl, locked = pcall(VRFW.slots.locked)
  if okl and locked == slot then return nil end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then return nil end
  return slot
end

-- The slot's profiles go to the match AI; a slot that keeps none (or no usable slot) starts with none.
local function load_profiles()
  local slot = usable_slot()
  local text = slot and DOC:get(slot) or nil
  local ok, why = VRFW.ai.habits_load(type(text) == "string" and text or "")
  if not ok then
    warn(string.format("slot %s: stored habits refused (%s): none kept", tostring(slot), tostring(why)))
    VRFW.ai.habits_load("")
  end
  stored_seq = VRFW.ai.habits_seq()
end

-- Before the game writes the slot: the habits a match added are staged with it.
local function store_profiles()
  local seq = VRFW.ai.habits_seq()
  if seq == stored_seq then return end
  local slot = usable_slot()
  if slot == nil then return end
  local ok, why = DOC:put(VRFW.ai.habits_text(), slot)
  if not ok then
    warn(string.format("slot %d: habits not kept (%s)", slot, tostring(why)))
    return
  end
  stored_seq = seq
  info(string.format("slot %d: habits kept", slot))
end

VRFW.on("save:slot_load", function()
  local ok, why = pcall(load_profiles)
  if not ok then warn("slot load: " .. tostring(why)) end
  return nil
end)

VRFW.on("save:before", function()
  local ok, why = pcall(store_profiles)
  if not ok then warn("save: " .. tostring(why)) end
  return nil
end)
