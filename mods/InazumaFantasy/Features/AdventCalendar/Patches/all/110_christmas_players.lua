-- lua_patch.scope: menus (adds its part to the visit of VRFW.obtained_menus, which runs on the menus VRFW's data lists)

-- Inazuma Fantasy: the Christmas players of the advent calendar. Each has his day (105_christmas_days.lua).
-- The calendar owes them (Patches/advent_calendar_menu/110_christmas_claim.lua); every one whose day has come and the club
-- does not hold is signed on the first menu where a signing is safe. With a full bank he stays owed.
InazumaFantasy = type(InazumaFantasy) == "table" and InazumaFantasy or {}
if InazumaFantasy.christmas_players == nil then
  local MOD = "InazumaFantasy"
  local FLAG = VRFW.crc32("InazumaFantasy.ChristmasPlayerOwed")
  local ONE, SEVERAL = "InazumaFantasy.ChristmasPlayerJoined", "InazumaFantasy.ChristmasPlayersJoined"
  local log = VRFW.logger.new("InazumaFantasy Christmas players")

  -- The players whose day is before today, or is today too with `today_too`.
  local function due(today_too)
    local today, players = InazumaFantasy.christmas_days.today(), {}
    if today == nil then
      return players
    end
    for _, player in ipairs(InazumaFantasy.christmas_days.players()) do
      if player.day < today or today_too and player.day == today then
        players[#players + 1] = player
      end
    end
    return players
  end

  -- Turns the flag on when a player's day has come: before today, or today too after a claim.
  local function owe(claimed)
    if #due(claimed) > 0 then
      VRFW.host.command(VRFW.commands.SET_GLOBAL_BIT_FLAG, FLAG, true)
    end
  end

  local function visit(notices)
    if VRFW.host.command(VRFW.commands.GET_GLOBAL_BIT_FLAG, FLAG) ~= true then
      return
    end
    local level = VRFW.host.config(MOD, "christmas_players.level", "number")
    local joined, waiting, last = 0, false, nil
    for _, player in ipairs(due(true)) do
      local name, card = player.name, player.card
      local free, why = VRFW.recruit.can_sign(card)
      if free then
        local signed, refused = VRFW.recruit.sign(card, level)
        free, why = signed ~= nil, refused
      end
      if free then
        joined, last = joined + 1, card
        log(name, "signed")
      elseif why ~= "owned" then
        waiting = true
        log(name, "stays owed:", tostring(why))
      end
    end
    if not waiting then
      VRFW.host.command(VRFW.commands.SET_GLOBAL_BIT_FLAG, FLAG, false)
    end
    if joined > 0 then
      local text = VRFW.host.text(SEVERAL)
      if joined == 1 then
        local name = VRFW.host.command(VRFW.commands.CHARA_NAME, VRFW.host.command(VRFW.commands.PARAM_TO_CHARA, last))
        text = VRFW.text_fold.fill_template(VRFW.host.text(ONE), name)
      end
      notices[#notices + 1] = { text = text }
    end
  end

  --- The Christmas players of the advent calendar: what the calendar owes, and their part of the menu visit.
  InazumaFantasy.christmas_players = { owe = owe, visit = visit }
  VRFW.obtained_menus.add("the Christmas players of the calendar", visit)
end
