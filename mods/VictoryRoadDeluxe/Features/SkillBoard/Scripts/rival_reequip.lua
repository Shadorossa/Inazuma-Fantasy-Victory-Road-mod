-- vrfw: budget = 5000000, memory_kb = 32768
-- The skill board's runtime: its commands and its skill set provider (skill_board.lua) and its rules library (lib/board_rules.lua).
-- The card moves book starts and holds every saved player in the one call that follows a save's load (thousands of players): the widest budget.
-- Its book of every saved player's card moves fills the default 8 MB with a 3500-player save (owner log 2026-11-26:
-- "script memory 8191 -> 4809 KB of 8192 KB" in a 105.6 ms menu:open:post in a match): every allocation at the limit runs
-- a full collection on the game thread. 32 MB keeps it under the limit with room for the largest saves.
-- The rival's re-equip in «Batalla legendaria» (docs/plans/difficulty-dml-design.md decision 22, build step 16): in
-- the free-match difficulty of hyper-trained rivals each rival's moves come from his own build on the skill board
-- (Rules.start_moves of his card at the match's level, the one source of a player's moves), never his card's list and
-- never the user's saved builds. Every other match keeps the team's moves; this script reads and logs only there.

local Rules = require "lib/board_rules"

local info = VRFW.logger("rival re-equip")
local u32, hex = VRFW.ids.unsigned, VRFW.ids.hex_text

-- The match of the re-equip (LegendaryAI options.toml [config.legendary_reequip]): the free-match difficulty number
-- and the engine's play mode of «Batalla legendaria».
local DIFFICULTY = VRFW.config("legendary_reequip.difficulty", 9)
local PLAY_MODE = VRFW.config("legendary_reequip.play_mode", 1)

-- The learned moves of a rival's build as a text list.
local function moves_text(list)
  local out = {}
  for _, move in ipairs(list) do out[#out + 1] = hex(u32(move)) end
  return table.concat(out, ", ")
end

-- The re-equip of one rival of card `card` at level `level`: his build's learned moves against his open slots.
local function reequip(card, level)
  local _, learned = Rules.start_moves(card, level)
  if not learned then return string.format("card %s: the build cannot be read (no learn list)", hex(card)) end
  local open = Rules.open_slots(card, level)
  if #learned <= open then
    return string.format("card %s Lv %d: his %d learned move(s) [%s] fit his %d open slot(s): every one stays equipped",
      hex(card), level, #learned, moves_text(learned), open)
  end
  return string.format("card %s Lv %d: %d learned move(s) [%s] for %d open slot(s): NOT re-equipped (no writer of a rival's match moves)",
    hex(card), level, #learned, moves_text(learned), open)
end

VRFW.on("match:start", function()
  -- only «Batalla legendaria» reads the board's rules (every other match start read them for nothing: 190 ms in the
  -- 2026-11-24 log's first free match)
  local rivals = VRFW.rival_players.applied()
  if not rivals or rivals.difficulty ~= DIFFICULTY or rivals.play_mode ~= PLAY_MODE then return nil end
  if not Rules.rules() then return nil end
  local level = math.floor(tonumber(rivals.level) or 0)
  for _, r in ipairs(rivals.cards) do
    info("Batalla legendaria: " .. reequip(u32(r.card), level))
  end
  return nil
end)
