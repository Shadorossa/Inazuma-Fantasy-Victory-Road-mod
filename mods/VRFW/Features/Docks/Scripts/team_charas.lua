-- vrfw: order = 423
-- Team characters (docs/framework/outfits.md §4.5): the saved card of each character of the team set in use, in one
-- native table. A scene character (the main menu's team banner, a team photo, a menu scene's actors) names only its
-- character; the card look run time (crates/vrfw/game/scripts/src/scripts/native/card_look.rs `saved_player_of_chara`)
-- reads this table to dress it as that card (his worn outfit, else his card look) when the club holds several cards of
-- the character. The table is written at a roster signal (the team set in use or its members changed) and a slot load:
-- nothing is read per frame. Look only: no gameplay data.

local LookPlayers = require "lib/team_loadout/look_players"

local info, warn = VRFW.logger("team_charas")

-- The native table the card look run time reads: { 2, chara id } -> saved card handle.
local TABLE = "TeamCharas"

local ROSTER_SIGNAL = "script:signal:VRFW.team_roster"

-- the entries last written to the table, as text (an unchanged list is not written again)
local published = nil

-- The players of the team set in use by character into the native table (none without a team set in use).
local function publish(why)
  local set = LookPlayers.worn_set()
  local entries, words = {}, {}
  if set >= 0 then
    entries, words = LookPlayers.chara_entries(set)
    if entries == nil then
      warn(string.format("%s: the members of team set %d are not readable (%s): scene characters go by the club's only card of their character", why, set, tostring(words)))
      entries, words = {}, {}
    end
  end
  local text = #words > 0 and string.format("%d:%s", set, table.concat(words, ",")) or ""
  if text == published then return end
  local ok, e = pcall(VRFW.native.table_replace, TABLE, nil, entries)
  if not ok then
    warn(string.format("%s: the team characters were not written (%s)", why, tostring(e)))
    return
  end
  published = text
  info(string.format("%s: %s", why, #words > 0
    and string.format("team set %d: %d character(s) listed", set, #entries) or "no team set in use: none listed"))
end

VRFW.on(ROSTER_SIGNAL, function()
  publish("roster")
end)

-- A slot load only forgets the last list: the team loadout script (order 980, after this one) publishes the new slot's
-- worn team set at its own slot load and sends the roster signal, which writes the list.
VRFW.on("save:slot_load", function()
  published = nil
end)
