-- lua_patch.scope: used

-- Album recruiting (option row BasicQOL.album_recruit, section Cheats): while the row is on, A on a player of the
-- player album the club does not have signs him for Friendship Points, and Start signs the marked ones together (X
-- marks). A VRFW.album.recruit_action (docs/framework/album.md) listed first in VRFW.album_actions; the price is the
-- album price a mod gives (VRFW.album.prices) or options.toml [config.album_recruit]. No effect without a save, in slot 1
-- (online stays vanilla), in a mode's own slot or online. A player the club already has, at any rarity, is never signed
-- again.
BasicQOL = BasicQOL or {}

if BasicQOL.album_recruit == nil then
  local C = VRFW.commands
  local K = {
    OPTION = "BasicQOL.album_recruit",
    CONFIG = "album_recruit.",
    ONLINE_SLOT = 1,
  }

  -- Value `key` of options.toml [config.album_recruit].
  local function tunable(key)
    return VRFW.host.command(C.VRFW_CONFIG_GET, "BasicQOL", K.CONFIG .. key)
  end

  local function whole(number)
    return math.floor((tonumber(number) or 0) + 0.5)
  end

  -- True while the loaded save is one the cheat may write to: a save is loaded, it is not the online slot, and no
  -- mode owns it.
  local function offline_save()
    local slot = VRFW.host.command(C.VRFW_SLOT_ACTIVE)
    if type(slot) ~= "number" or slot <= K.ONLINE_SLOT then return false end
    if VRFW.host.command(C.VRFW_SLOT_RESERVED, slot) == true then return false end
    return not (VRFW.online_play ~= nil and VRFW.online_play())
  end

  -- The level a signed player joins at, [config.album_recruit] join_level.
  local function join_level()
    return math.max(1, whole(tunable("join_level") or 1))
  end

  -- The price of a row from [config.album_recruit]: rarity_price of the card's rarity (or default_price) + per_level x
  -- the join level, through the framework's price (VRFW.recruit.price: 0 while a free-prices row is on).
  local function table_price(row, level)
    local rarity = tonumber(row.rarity) or -1
    if rarity < 0 then rarity = VRFW.recruit.card_rarity(row.param) end
    local base = tonumber(tunable("rarity_price." .. math.floor(rarity))) or tonumber(tunable("default_price")) or 0
    return VRFW.recruit.price(whole(base + (tonumber(tunable("per_level")) or 0) * level))
  end

  -- The prices of `rows`: the album price a mod gives first, else the table of [config.album_recruit].
  local function prices(rows, level)
    local counts, atlas, sprite, item = VRFW.album.prices(rows, level)
    if counts ~= nil then return counts, atlas, sprite, item end
    counts = {}
    for k, row in ipairs(rows) do counts[k] = table_price(row, level) end
    local currency = tostring(tunable("currency"))
    return counts, tunable("icon_atlas"), currency, VRFW.crc32(currency)
  end

  BasicQOL.album_recruit = VRFW.album.recruit_action({
    id = "BasicQOL.AlbumRecruit",
    -- While the row is on it is the album's action, ahead of an album action a mod adds.
    first = true,
    texts = {
      guide = "BasicQOL.Album.RecruitGuide",
      marked = "BasicQOL.Album.RecruitMarked",
      ask = "BasicQOL.Album.RecruitAsk",
      poor = "BasicQOL.Album.RecruitPoor",
      owned = "BasicQOL.Album.RecruitOwned",
      full = "BasicQOL.Album.RecruitFull",
      failed = "BasicQOL.Album.RecruitFailed",
      ask_many = "BasicQOL.Album.RecruitAskMany",
      poor_many = "BasicQOL.Album.RecruitPoorMany",
      full_many = "BasicQOL.Album.RecruitFullMany",
      failed_many = "BasicQOL.Album.RecruitFailedMany",
      partial = "BasicQOL.Album.RecruitPartial",
    },
    on = function()
      return VRFW.host.command(C.VRFW_OPTION_GET, K.OPTION) == 1 and offline_save()
    end,
    join_level = join_level,
    prices = prices,
    log = "album recruit",
  })
  VRFW.album_actions = VRFW.album_actions or {}
  table.insert(VRFW.album_actions, BasicQOL.album_recruit)
end
