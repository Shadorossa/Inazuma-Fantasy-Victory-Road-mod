-- Player birthdays: the cards whose character has a birthday (the `birthday` field of his VRFW.Character [[edit]] block,
-- in any mod), published once at start for the menus (Modes/Events/Birthdays/Patches/all/100_victoryroaddeluxe_player_birthdays.lua) and the match stats
-- (Features/player_birthdays.toml). The dates are always published; the stat multiplier only while the option row
-- «player_birthdays» is on: the x2 stats, the boosted player page and the «x2» badge all read it. Nothing is saved.
local info, warn = VRFW.logger("VictoryRoadDeluxe.PlayerBirthdays")

local OPTION = "player_birthdays"
local TABLE_DATES = "VictoryRoadDeluxe.BirthdayCards"            -- card -> month * 100 + day of his character's birthday
local TABLE_MULTIPLIER = "VictoryRoadDeluxe.BirthdayMultiplier"  -- card -> what his stats are multiplied by that day
local NEUTRAL_MULTIPLIER = 1        -- a multiplier that changes nothing: the default when the config has none
local HIGHEST_MULTIPLIER = 10
-- the only keys read from the character files: the framework hands over these, never the whole declarations
local BIRTHDAY_KEYS = { "edit.birthday", "edit.id", "edit.target" }

-- A declared date as the framework's month-day number (the form of VRFW.date.local_month_day); nil when it is no date.
local function MonthDay(birthday)
  if type(birthday) ~= "table" then
    return nil
  end
  local month, day = tonumber(birthday.month), tonumber(birthday.day)
  if month == nil or day == nil or month < 1 or day < 1 then
    return nil
  end
  return VRFW.time.month_day(math.floor(month), math.floor(day))
end

-- The declared birthdays: character id (crc32 of its game key) -> month * 100 + day.
local function DeclaredBirthdays()
  local out, count = {}, 0
  for _, file in ipairs(VRFW.files.declarations(VRFW.character.TYPE, BIRTHDAY_KEYS)) do
    local data = type(file.data) == "table" and file.data or {}
    for _, row in ipairs(type(data.edit) == "table" and data.edit or {}) do
      if row.birthday ~= nil then
        local key = row.id or row.target
        local date = MonthDay(row.birthday)
        if type(key) ~= "string" or key == "" or date == nil then
          warn(string.format("mods/%s/%s: birthday of %s left out: a character key and { month, day } expected",
            tostring(file.mod), tostring(file.file), tostring(key)))
        else
          local id = VRFW.crc32(key)
          if out[id] ~= nil and out[id] ~= date then
            warn(string.format("%s: two birthdays (%d, %d): the later one is kept", key, out[id], date))
          end
          if out[id] == nil then
            count = count + 1
          end
          out[id] = date
        end
      end
    end
  end
  return out, count
end

local function Publish()
  local boosted = (tonumber(VRFW.option(OPTION)) or 0) ~= 0
  local multiplier = VRFW.config("player_birthdays.stat_multiplier", NEUTRAL_MULTIPLIER, NEUTRAL_MULTIPLIER, HIGHEST_MULTIPLIER)
  local birthdays, characters = DeclaredBirthdays()
  local dates, multipliers = {}, {}
  for _, card in ipairs(VRFW.character.cards()) do
    local date = birthdays[card.base]
    if date ~= nil then
      dates[#dates + 1] = { card.id, date }
      if boosted then
        multipliers[#multipliers + 1] = { card.id, multiplier }
      end
    end
  end
  VRFW.native.table_replace(TABLE_DATES, nil, dates)
  VRFW.native.table_replace(TABLE_MULTIPLIER, nil, multipliers)
  info(string.format("%d characters with a birthday, %d cards; %s", characters, #dates,
    boosted and ("stats x" .. tostring(multiplier) .. " on the birthday") or "no stat boost (option off)"))
end

local ok, e = pcall(Publish)
if not ok then
  warn("birthdays not published: " .. tostring(e))
end
