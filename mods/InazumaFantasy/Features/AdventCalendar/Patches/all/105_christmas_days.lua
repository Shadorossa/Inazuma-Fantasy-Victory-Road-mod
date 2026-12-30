-- lua_patch.scope: used

-- Inazuma Fantasy: the days of the Christmas players of the advent calendar (options.toml [config.christmas_players]), and
-- their part of VRFW.album_locks (docs/framework/album.md): nobody signs one from the player album before his day (owner
-- 2026-12-26). The days turn at 00:00 UTC, as the calendar's.
InazumaFantasy = type(InazumaFantasy) == "table" and InazumaFantasy or {}
if InazumaFantasy.christmas_days == nil then
  local LOCKED = "InazumaFantasy.ChristmasPlayerLocked"
  local listed

  -- { name = the card's name, card = its number, day = "2026-12-24" } of every Christmas player, in the order of the days.
  local function players()
    if listed == nil then
      listed = {}
      for _, line in ipairs({ VRFW.host.config("InazumaFantasy", "christmas_players.days", "string") }) do
        local day, name = line:match("^(%S+) (%S+)$")
        if day ~= nil then
          listed[#listed + 1] = { name = name, card = VRFW.crc32(name), day = day }
        end
      end
    end
    return listed
  end

  -- Today as the days are written; nil when the game cannot tell.
  local function today()
    local _, _, label = VRFW.daily.period("day")
    return type(label) == "string" and label or nil
  end

  -- Why `card`, called `name`, cannot be signed yet; without a date of today he waits too.
  local function locked(card, name)
    for _, player in ipairs(players()) do
      if player.card == card then
        local now = today()
        if now ~= nil and now >= player.day then
          return nil
        end
        local year, month, day = player.day:match("^(%d+)-(%d+)-(%d+)$")
        return VRFW.text_fold.fill_template(VRFW.host.text(LOCKED), name, day, month, year)
      end
    end
    return nil
  end

  --- The days of the Christmas players: who they are and what day it is.
  InazumaFantasy.christmas_days = { players = players, today = today }
  VRFW.album_locks = VRFW.album_locks or {}
  table.insert(VRFW.album_locks, locked)
end
