-- vrfw: order = 760
-- VRFW's scripts of Interface Saves: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- A mode slot (a reserved save slot with a root menu) never runs the retail first run (Features/Saves/root_menu_slots.toml).
VRFW.root_menu_slots = VRFW.root_menu_slots or {}
local RootMenuSlots = VRFW.root_menu_slots

-- the game_state key of the slot service: 1 while the active slot opens its owner's root menu
local ROOT_MENU_SLOT = "save.root_menu_slot"
-- the global bit flags the retail title reads to start its first run: «avatar created», «title tutorial seen»
local FIRST_RUN_FLAGS = { [2113473044] = true, [3351186562] = true }
-- the first-run step the filter answers as done (the team step)
local FIRST_RUN_TEAM_STEP = 1

local function in_mode_slot()
  return VRFW.state(ROOT_MENU_SLOT) == 1
end

function RootMenuSlots.FirstRunFlag(id)
  if not FIRST_RUN_FLAGS[VRFW.value.integer(id, nil)] or not in_mode_slot() then return false end
  return true, true
end

function RootMenuSlots.FirstRunStep(step)
  if VRFW.value.integer(step, nil) ~= FIRST_RUN_TEAM_STEP or not in_mode_slot() then return false end
  return true, false
end
