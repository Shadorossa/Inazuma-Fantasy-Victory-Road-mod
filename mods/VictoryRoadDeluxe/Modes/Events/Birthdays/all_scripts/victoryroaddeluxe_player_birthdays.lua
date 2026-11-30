-- lua_patch.scope: every (registers a player badge provider at load)

-- Victory Road Deluxe, player birthdays: the «x2» birthday badge on the player cards (VRFW.player_badges) and the
-- boosted stats of the player page (host VictoryRoadDeluxe.page_stat_boost), from the native tables
-- Scripts/player_birthdays.lua publishes and the framework's local date. Safe at load: no engine call.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}
if VictoryRoadDeluxe.birthdays == nil then
  local Birthdays = {
    TABLE_DATES = "VictoryRoadDeluxe/VictoryRoadDeluxe.BirthdayCards",            -- card -> month * 100 + day
    TABLE_MULTIPLIER = "VictoryRoadDeluxe/VictoryRoadDeluxe.BirthdayMultiplier",  -- card -> stat multiplier
    BADGE_SPRITE = "victoryroaddeluxe_birthday_badge",   -- Modes/Events/Birthdays/Images, in the card atlas
    BADGE_ORDER = 100,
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

  --- Advanced: The multiplier of card `card` (chara param id) today; nil when today is not his birthday.
  function Birthdays.multiplier(card)
    if not IsId(card) or type(VRFW.daily) ~= "table" or type(VRFW.daily.local_date) ~= "function" then
      return nil
    end
    local birthday = TableValue(Birthdays.TABLE_DATES, card)
    if birthday == nil then
      return nil
    end
    local _, _, _, today = VRFW.daily.local_date()
    if today ~= birthday then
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
