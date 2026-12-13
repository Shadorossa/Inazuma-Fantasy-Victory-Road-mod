-- the birthday cards: the framework's prebuilt table card_birthdays, published once at start
-- Player birthdays: the cards whose character has a birthday (the `birthday` field of his VRFW.Character [[edit]] block,
-- in any mod; the framework's prebuilt table card_birthdays), published once at start for the menus (Features/Birthdays/Patches/all/100_victoryroaddeluxe_player_birthdays.lua) and the match stats
-- (Features/Birthdays/player_birthdays.toml). Both tables are always published: the live-switch row «player_birthdays»
-- decides at every match setup whether the x2 stats act (the MatchStat's file `switch`), and the menus read the row for
-- the boosted player page and the «x2» badge. Nothing is saved.
local info, warn = VRFW.logger("VictoryRoadDeluxe.PlayerBirthdays")

local TABLE_DATES = "VictoryRoadDeluxe.BirthdayCards"            -- card -> month * 100 + day of his character's birthday
local TABLE_MULTIPLIER = "VictoryRoadDeluxe.BirthdayMultiplier"  -- card -> what his stats are multiplied by that day
local NEUTRAL_MULTIPLIER = 1        -- a multiplier that changes nothing: the default when the config has none
local HIGHEST_MULTIPLIER = 10

local function Publish()
  local multiplier = VRFW.config("player_birthdays.stat_multiplier", NEUTRAL_MULTIPLIER, NEUTRAL_MULTIPLIER, HIGHEST_MULTIPLIER)
  -- { card, month * 100 + day } of every card whose character declares a birthday: built in Rust (VRFW.prebuilt)
  local birthdays = VRFW.prebuilt("card_birthdays")
  local dates, multipliers = birthdays.cards, {}
  for i, pair in ipairs(dates) do
    multipliers[i] = { pair[1], multiplier }
  end
  VRFW.native.table_replace(TABLE_DATES, nil, dates)
  VRFW.native.table_replace(TABLE_MULTIPLIER, nil, multipliers)
  info(string.format("%d characters with a birthday, %d cards; stats x%s on the birthday while the row is on",
    birthdays.characters, #dates, tostring(multiplier)))
end

local ok, e = pcall(Publish)
if not ok then
  warn("birthdays not published: " .. tostring(e))
end
