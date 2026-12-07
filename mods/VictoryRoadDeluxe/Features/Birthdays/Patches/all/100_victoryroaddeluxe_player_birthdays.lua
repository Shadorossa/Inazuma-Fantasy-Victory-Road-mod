-- lua_patch.scope: every (registers a player badge provider at load)

-- Victory Road Deluxe, player birthdays: the «x2» birthday badge on the player cards (VRFW.player_badges) and the
-- boosted stats of the player page (host VictoryRoadDeluxe.page_stat_boost), from the native tables
-- Scripts/player_birthdays.lua publishes and the framework's local date, while the live-switch row «player_birthdays»
-- holds on (its value in force: the online host's in a room). Safe at load: no engine call.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.birthdays == nil then
  local Birthdays = {
    TABLE_DATES = "VictoryRoadDeluxe/VictoryRoadDeluxe.BirthdayCards",            -- card -> month * 100 + day
    TABLE_MULTIPLIER = "VictoryRoadDeluxe/VictoryRoadDeluxe.BirthdayMultiplier",  -- card -> stat multiplier
    BADGE_SPRITE = "victoryroaddeluxe_birthday_badge",   -- Features/Birthdays/Images, in the card atlas
    BADGE_ORDER = 100,
    OPTION = "VictoryRoadDeluxe.player_birthdays",       -- the row that switches the boost
  }
  --- Advanced: Namespace of Victory Road Deluxe's player birthdays (menu side).
  VictoryRoadDeluxe.birthdays = Birthdays

  local function IsId(v)
    return type(v) == "number" and v ~= 0
  end

  local function TableValue(name, card)
    local value = VRFW.host.command(VRFW.commands.VRFW_NATIVE_TABLE_GET, name, card)
    return type(value) == "number" and value or nil
  end

  -- card -> his birthday (month * 100 + day), false when he has none: the table is published once at start, so each
  -- card is asked once per menu script (a card list drew every card's badge with two commands, owner log 2026-12-06)
  local birthdays = {}

  local function BirthdayOf(card)
    local birthday = birthdays[card]
    if birthday == nil then
      birthday = TableValue(Birthdays.TABLE_DATES, card) or false
      birthdays[card] = birthday
    end
    return birthday or nil
  end

  --- Advanced: The multiplier of card `card` (chara param id) today; nil when today is not his birthday or the row is off.
  function Birthdays.multiplier(card)
    if not IsId(card) or type(VRFW.daily) ~= "table" or type(VRFW.daily.current) ~= "function" then
      return nil
    end
    local birthday = BirthdayOf(card)
    if birthday == nil then
      return nil
    end
    -- the PC's local month * 100 + day, kept from the daily feed (the game is not asked the date at each call)
    local today = VRFW.daily.current(VRFW.daily.LOCAL_MONTH_DAY)
    if today ~= birthday then
      return nil
    end
    -- the row is asked only for a card whose birthday is today
    if VRFW.host.command(VRFW.commands.VRFW_OPTION_GET, Birthdays.OPTION) ~= 1 then
      return nil
    end
    return TableValue(Birthdays.TABLE_MULTIPLIER, card)
  end

  --- Advanced: Host VictoryRoadDeluxe.page_stat_boost: the points a birthday adds to `value`, one stat of status
  --- handle `handle` (0 on any other day).
  function Birthdays.page_boost(handle, _index, value)
    if not IsId(handle) or type(value) ~= "number" or value <= 0 then
      return 0
    end
    local multiplier = Birthdays.multiplier(VRFW.player_badges.card_of(handle))
    if multiplier == nil then
      return 0
    end
    return math.max(0, math.floor(value * multiplier) - value)
  end

  VRFW.player_badge_providers = VRFW.player_badge_providers or {}
  table.insert(VRFW.player_badge_providers, {
    id = "VictoryRoadDeluxe.birthday",
    badge = {
      order = Birthdays.BADGE_ORDER,
      sprite = Birthdays.BADGE_SPRITE,
      has = function(card)
        return Birthdays.multiplier(card) ~= nil
      end,
    },
  })
end
