-- vrfw: order = 421
-- Keeper swap (docs/framework/keeper-swap.md): a team set whose field players wear the keeper look of its kit and whose
-- keepers wear the field look. The choice is kept per team set in the save; the card look run time
-- (crates/vrfw/game/scripts/src/scripts/native/card_look.rs) turns the keeper bit of the match models, the menu models,
-- the face icons and the substitution refresh for the players this script lists in one native table. The table is
-- written at a choice, a roster signal (the team set in use or its members changed), a slot load and a match start:
-- nothing is read per frame.

KeeperSwap = KeeperSwap or {}

local LookPlayers = require "lib/team_loadout/look_players"

local info, warn = VRFW.logger("keeper_swap")

-- the save document of the choices: { version, sets = { [team set] = true } }
local BLOB = "vrfw_keeper_swap.json"
local FILE_VERSION = 1

-- The native table the card look run time reads: the team set's players (lib/team_loadout/look_players) -> 1.
local TABLE = "KeeperSwap"

local ROSTER_SIGNAL = "script:signal:VRFW.team_roster"

local STORE = VRFW.save.doc.new(BLOB, {
  aside = false,
  pretty = true,
  log = "keeper swap",
  default = function() return { version = FILE_VERSION, sets = {} } end,
  decode = function(f)
    f.sets = type(f.sets) == "table" and f.sets or {}
    f.version = FILE_VERSION
    return f
  end,
})

-- the entries last written to the table, as text (an unchanged list is not written again)
local published = nil

local function set_key(set)
  return tostring(math.floor(set))
end

-- The players of the team set in use when it swaps (none otherwise) into the native table.
local function publish(why)
  local f = STORE:get()
  local set = LookPlayers.worn_set()
  local entries, words = {}, {}
  if type(f) == "table" and set >= 0 and f.sets[set_key(set)] == true then
    entries, words = LookPlayers.member_entries(set, 1)
    if entries == nil then
      warn(string.format("%s: the members of team set %d are not readable (%s): nobody swaps", why, set, tostring(words)))
      entries, words = {}, {}
    end
  end
  local text = set_key(set) .. ":" .. table.concat(words, ",")
  if #words == 0 then text = "" end
  if text == published then return end
  local ok, e = pcall(VRFW.native.table_replace, TABLE, nil, entries)
  if not ok then
    warn(string.format("%s: the swapped players were not written (%s)", why, tostring(e)))
    return
  end
  published = text
  info(string.format("%s: %s", why, #words > 0 and string.format("team set %d swaps %d player(s)", set, #words) or "nobody swaps"))
end

--- CMND_VRFW_KEEPER_SWAP (team set[, on]) -> true when the team set swaps the keeper and field looks; with `on` the
--- choice is set and saved first.
function KeeperSwap.Choice(set, on)
  if type(set) ~= "number" or set < 0 then return false end
  local f = STORE:get()
  if type(f) ~= "table" then return false end
  local key = set_key(set)
  if on ~= nil then
    local want = on == true or on == 1
    if (f.sets[key] == true) ~= want then
      f.sets[key] = want or nil
      local ok, where = STORE:put(f, nil, true)
      if ok then
        info(string.format("team set %s: keeper swap %s -> %s", key, tostring(want), tostring(where)))
      else
        warn(string.format("team set %s: keeper swap not saved (%s)", key, tostring(where)))
      end
      publish("choice")
    end
  end
  return f.sets[key] == true
end

VRFW.on(ROSTER_SIGNAL, function()
  publish("roster")
end)

-- A slot load only forgets the last list: the team loadout script (order 980, after this one) publishes the new slot's
-- worn team set at its own slot load and sends the roster signal, which writes the list.
VRFW.on("save:slot_load", function()
  published = nil
end)

VRFW.on("match:start_request", function()
  publish("match start")
end)
