-- vrfw: order = 22
-- The archetypes' rows of «Bonificaciones de equipo» (docs/framework/archetype.md §6): for a team with several, one row
-- of each stands before the team passives the game summed, and an odd count gets an empty cell, so the passives start
-- on a line of their own (the list has two columns). A row here is a passive effect no game data has, its value the
-- archetype's place (0: the empty cell); Patches/soccer_parameter_menu/300_archetype.lua draws it.

local Memory = VRFW.memory
local _, warn = VRFW.logger("archetype_rows")

local ROWS, ROWS_MISSING = VRFW.game.fields({ count = "TeamBonusRows.Count", rows = "TeamBonusRows.Rows",
  store = "TeamBonusRows.Store", dock = "TeamBonusRows.Dock", party = "TeamBonusRows.Party",
  side = "TeamBonusRows.Side", in_match = "TeamBonusRows.InMatch", effect = "TeamBonusRow.Effect",
  value = "TeamBonusRow.Value", highest = "TeamBonusRow.Highest" })
if ROWS == nil then warn("the game profile has no " .. tostring(ROWS_MISSING) .. ": no archetype rows") end

local EFFECT = VRFW.crc32("vrfw_archetype_row")    -- the rows' effect id, the menu patch's too
local ROW_SIZE, ROW_WORDS = 0x14, 5                -- TeamBonusRow
local CAPACITY = 256                               -- pointers and store rows of the list
local COLUMNS = 2

-- CmdTeamList / CmdMatchList answer how many archetypes the team plays with first
local function archetypes_of(list)
  local function byte(at) return Memory.read("u8", list + at) or 0 end
  if byte(ROWS.in_match) ~= 0 then return (VRFW.call_script("Archetype.CmdMatchList", byte(ROWS.side))) end
  return (VRFW.call_script("Archetype.CmdTeamList", byte(ROWS.dock), byte(ROWS.party)))
end

-- the pointers of the game's own rows (a list sorted again without a new build still holds ours)
local function game_rows(list)
  local count = Memory.read("u32", list + ROWS.count)
  if count == nil or count == 0 or count > CAPACITY then return count == 0 and {} or nil end
  local rows = {}
  for _, at in ipairs(Memory.read_array("ptr", list + ROWS.rows, count) or {}) do
    if Memory.read("u32", at + ROWS.effect) ~= EFFECT then rows[#rows + 1] = at end
  end
  return rows
end

VRFW.on("hook:VRFW.TeamBonusRows:post", function(ev)
  if ROWS == nil then return nil end
  local list = ev.args[1]
  local several = archetypes_of(list)
  if type(several) ~= "number" or several < 2 then return nil end
  local rows = game_rows(list)
  local cells = several + several % COLUMNS
  if rows == nil or #rows + cells > CAPACITY - cells then return nil end
  -- the store's last rows hold ours: the game takes its own from the first on
  local pointers = {}
  for i = 1, cells do
    local at = list + ROWS.store + (CAPACITY - i) * ROW_SIZE
    local place = i <= several and i or 0
    local empty = {}
    for word = 1, ROW_WORDS do empty[word] = 0 end
    if not (Memory.write_array("u32", at, empty) and Memory.write("u32", at + ROWS.effect, EFFECT)
        and Memory.write("f32", at + ROWS.value, place) and Memory.write("f32", at + ROWS.highest, place)) then
      warn(string.format("list 0x%X not writable: no archetype rows", list))
      return nil
    end
    pointers[i] = at
  end
  for _, at in ipairs(rows) do pointers[#pointers + 1] = at end
  if not (Memory.write_array("ptr", list + ROWS.rows, pointers) and Memory.write("u32", list + ROWS.count, #pointers)) then
    warn(string.format("list 0x%X not writable: no archetype rows", list))
  end
  return nil
end)
