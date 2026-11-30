-- The [[VRFW.MatchDropPity]] counters (docs/framework/drops.md §6): the match end rolls them in Rust
-- (VRFW.match_pity); this script gives them the slot's stored values at its load and stores them with its save.

local info, warn = VRFW.logger("match_drop_pity")

local FILE_VERSION = 1
local stored_seq = nil   -- VRFW.match_pity.seq() when the counters were last loaded or stored

-- { version, counters = { [counter key] = matches without a hit } }
local DOC = VRFW.save.doc.new("match_drop_pity.json", {
  version = FILE_VERSION,
  stage = true,
  log = "match_drop_pity",
  default = function() return { version = FILE_VERSION, counters = {} } end,
  decode = function(d)
    d.counters = type(d.counters) == "table" and d.counters or {}
    return d
  end,
})

-- The active slot when counters are kept there; nil on no slot, the locked vanilla slot or a mode's slot.
local function usable_slot()
  local ok, slot = pcall(VRFW.slots.active)
  if not ok or type(slot) ~= "number" or slot == 0 then return nil end
  local okl, locked = pcall(VRFW.slots.locked)
  if okl and locked == slot then return nil end
  local okr, reserved = pcall(VRFW.slots.reserved, slot)
  if okr and reserved then return nil end
  return slot
end

-- The slot's counters go to the match end; a slot that keeps none starts every counter at 0.
local function load_counters()
  local slot = usable_slot()
  local doc = slot and DOC:get(slot) or nil
  local counters = type(doc) == "table" and doc.counters or {}
  local ok, why = pcall(VRFW.match_pity.set, counters)
  if not ok then
    warn(string.format("slot %s: stored counters refused (%s): every counter starts at 0", tostring(slot), tostring(why)))
    pcall(VRFW.match_pity.set, {})
  end
  stored_seq = VRFW.match_pity.seq()
end

-- Before the game writes the slot: the counters a match end moved are staged with it.
local function store_counters()
  local seq = VRFW.match_pity.seq()
  if seq == stored_seq then return end
  local slot = usable_slot()
  if slot == nil then return end
  local doc = { version = FILE_VERSION, counters = VRFW.match_pity.counters() }
  local ok, why = DOC:put(doc, slot)
  if not ok then
    warn(string.format("slot %d: pity counters not kept (%s)", slot, tostring(why)))
    return
  end
  stored_seq = seq
  info(string.format("slot %d: pity counters kept", slot))
end

VRFW.on("save:slot_load", function()
  local ok, why = pcall(load_counters)
  if not ok then warn("slot load: " .. tostring(why)) end
  return nil
end)

VRFW.on("save:before", function()
  local ok, why = pcall(store_counters)
  if not ok then warn("save: " .. tostring(why)) end
  return nil
end)
