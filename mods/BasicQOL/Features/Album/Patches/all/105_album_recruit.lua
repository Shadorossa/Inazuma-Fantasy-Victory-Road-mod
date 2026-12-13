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

  -- Value `key` of options.toml [config.album_recruit], of Lua type `kind` (an error names a missing or mistyped one).
  local function tunable(key, kind)
    return VRFW.host.config("BasicQOL", K.CONFIG .. key, kind)
  end

  -- The price of a rarity: its own rarity_price.<rarity> when the table lists that rarity, else default_price (the
  -- table lists only the rarities that cost something else, so a missing row is no missing setting). A listed row
  -- that is no number is an error naming it.
  local function rarity_price(rarity)
    local key = K.CONFIG .. "rarity_price." .. math.floor(rarity)
    local own = VRFW.host.config_optional("BasicQOL", key)
    if own == nil then return tunable("default_price", "number") end
    if type(own) ~= "number" then
      error("options.toml of BasicQOL: " .. key .. " must be a number, got " .. type(own))
    end
    return own
  end

  local function whole(number)
    return VRFW.album.whole(number)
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
    return math.max(1, whole(tunable("join_level", "number")))
  end

  -- The price of a row from [config.album_recruit]: rarity_price of the card's rarity (or default_price) + per_level x
  -- the join level, through the framework's price (VRFW.recruit.price: 0 while a free-prices row is on).
  local function table_price(row, level)
    local rarity = tonumber(row.rarity) or -1
    if rarity < 0 then rarity = VRFW.recruit.card_rarity(row.param) end
    local base = rarity_price(rarity)
    return VRFW.recruit.price(whole(base + tunable("per_level", "number") * level))
  end

  -- The prices of `rows`: `counts` a mod gave (VRFW.album.prices), else the table of [config.album_recruit]; always in
  -- the currency of [config.album_recruit], with its icon atlas.
  local function own_prices(rows, level, counts)
    if counts == nil then
      counts = {}
      for k, row in ipairs(rows) do counts[k] = table_price(row, level) end
    end
    local currency = tunable("currency", "string")
    return counts, tunable("icon_atlas", "string"), currency, VRFW.crc32(currency)
  end

  -- The prices of `rows` (own_prices); false and the reason when a mod refuses to price them or a setting of
  -- [config.album_recruit] is missing or wrong, so the signing is refused and logged instead of costing nothing.
  local function prices(rows, level)
    local given, why = VRFW.album.prices(rows, level)
    if given == false then return false, tostring(why) end
    local ok, counts, atlas, sprite, item = pcall(own_prices, rows, level, given)
    if not ok then return false, tostring(counts) end
    return counts, atlas, sprite, item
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
