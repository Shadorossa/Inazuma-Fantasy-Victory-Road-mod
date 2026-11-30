-- lua_patch.scope: used

-- Album recruiting (option row BasicQOL.album_recruit, section Cheats): while the row is on, A on a player of the
-- player album the club does not have signs him for Friendship Points, and Start signs the marked ones together (X
-- marks). The price is the office's (a mod's entry in BasicQOL.album_prices) or options.toml [config.album_recruit];
-- the payment, the signing, the bank and the autosave are VRFW.recruit's, the same native path as the shop; the welcome
-- is BasicQOL.page.album_present. No effect without a save, in slot 1 (online stays vanilla), in a mode's own slot or
-- online. A player the club already has, at any rarity, is never signed again.
BasicQOL = BasicQOL or {}
BasicQOL.album_actions = BasicQOL.album_actions or {}
-- Mods that price players add functions (row, level) -> item id, count here; the first that answers a count is used.
BasicQOL.album_prices = BasicQOL.album_prices or {}

if BasicQOL.album_recruit == nil then
  local text_id = VRFW.crc32
  local C = VRFW.commands
  local K = {
    OPTION = "BasicQOL.album_recruit",
    CONFIG = "album_recruit.",
    ONLINE_SLOT = 1,
    TEXT = {
      GUIDE = text_id("BasicQOL.Album.RecruitGuide"),
      MARKED = text_id("BasicQOL.Album.RecruitMarked"),
      ASK = text_id("BasicQOL.Album.RecruitAsk"),
      POOR = text_id("BasicQOL.Album.RecruitPoor"),
      OWNED = text_id("BasicQOL.Album.RecruitOwned"),
      FULL = text_id("BasicQOL.Album.RecruitFull"),
      FAILED = text_id("BasicQOL.Album.RecruitFailed"),
      ASK_MANY = text_id("BasicQOL.Album.RecruitAskMany"),
      POOR_MANY = text_id("BasicQOL.Album.RecruitPoorMany"),
      FULL_MANY = text_id("BasicQOL.Album.RecruitFullMany"),
      FAILED_MANY = text_id("BasicQOL.Album.RecruitFailedMany"),
      PARTIAL = text_id("BasicQOL.Album.RecruitPartial"),
    },
  }

  -- Text `id` of the game's language with its "%s" / "%d" filled in order.
  local function say(id, ...)
    local text = VRFW.host.command(C.TEXT_GET, id)
    text = type(text) == "string" and text or ""
    local ok, filled = pcall(string.format, text, ...)
    return ok and filled or text
  end

  local function whole(number)
    return math.floor((tonumber(number) or 0) + 0.5)
  end

  -- Value `key` of options.toml [config.album_recruit].
  local function tunable(key)
    return VRFW.host.command(C.VRFW_CONFIG_GET, "BasicQOL", K.CONFIG .. key)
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

  -- The rarity the row's card joins and is saved at.
  local function sign_rarity(row)
    local rarity = tonumber(row.rarity) or -1
    return rarity >= 0 and rarity or VRFW.recruit.card_rarity(row.param)
  end

  -- The price of the row's card: {item, count}. The office's price a mod gives first, else the table
  -- [config.album_recruit]: rarity_price of the card's rarity (or default_price) + per_level x the join level; the
  -- count is the framework's price (VRFW.recruit.price: 0 while a free-prices row is on).
  local function price_of(row, level)
    for _, source in ipairs(BasicQOL.album_prices) do
      local ok, item, count = pcall(source, row, level)
      if ok and type(item) == "number" and type(count) == "number" and count >= 0 then
        return {item = item, count = VRFW.recruit.price(whole(count))}
      end
    end
    local base = tonumber(tunable("rarity_price." .. math.floor(sign_rarity(row)))) or tonumber(tunable("default_price")) or 0
    local count = base + (tonumber(tunable("per_level")) or 0) * level
    return {item = text_id(tostring(tunable("currency"))), count = VRFW.recruit.price(whole(count))}
  end

  local function balance(item)
    return whole(VRFW.recruit.items(item))
  end

  -- True when the row's player can be signed, or false, why ("owned", "bank_full"): one card per player, so any copy
  -- of the card in the club counts as owned.
  local function can_sign(row, rarity)
    if row.owned == true or VRFW.recruit.owned(row.param) > 0 then return false, "owned" end
    return VRFW.recruit.can_sign(row.param, rarity)
  end

  local action = {
    id = "BasicQOL.AlbumRecruit",
    guide = K.TEXT.GUIDE,
    multi_guide = K.TEXT.MARKED,
    On = function()
      return VRFW.recruit ~= nil and VRFW.host.command(C.VRFW_OPTION_GET, K.OPTION) == 1 and offline_save()
    end,
    -- The price at the right edge of each row the club does not have.
    RowExtras = function(rows)
      local extras, level = {}, join_level()
      local atlas, sprite = tunable("icon_atlas"), tunable("currency")
      if type(atlas) ~= "string" or type(sprite) ~= "string" then return extras end
      for k, row in ipairs(rows) do
        if row.owned ~= true and type(row.param) == "number" and row.param ~= 0 then
          local price = price_of(row, level)
          extras[k] = {text = string.format("x%d", price.count), count = price.count, atlas = atlas, sprite = sprite}
        end
      end
      return extras
    end,
    Run = function(row, page)
      local R = VRFW.recruit
      local name = tostring(row.name or "")
      if type(row.param) ~= "number" or row.param == 0 then return false end
      local rarity = sign_rarity(row)
      local can, why = can_sign(row, rarity)
      if not can then
        R.log("album recruit refused", row.param, rarity, tostring(why))
        VRFW.question.notice(say(why == "owned" and K.TEXT.OWNED or K.TEXT.FULL, name))
        return false
      end
      local level = join_level()
      local price = price_of(row, level)
      local have = balance(price.item)
      if have < price.count then
        VRFW.question.notice(say(K.TEXT.POOR, name, price.count, have))
        return false
      end
      if not VRFW.question.ask(say(K.TEXT.ASK, name, price.count, have)) then return false end
      local ok, err = R.recruit{param = row.param, level = level, rarity = rarity, price = price}
      R.log("album recruit", row.param, rarity, price.count, ok == true and "joined" or tostring(err))
      if ok == true then
        BasicQOL.page.album_present({{card = row.param, rarity = rarity}}, page)
        return true
      end
      if err == "price" then
        VRFW.question.notice(say(K.TEXT.POOR, name, price.count, balance(price.item)))
      else
        VRFW.question.notice(say(err == "bank_full" and K.TEXT.FULL or K.TEXT.FAILED, name))
      end
      return false
    end,
    -- How many rows can be marked now: the bank's free places, at most what one presentation shows.
    MarkLimit = function()
      local room, most = VRFW.recruit.bank_room(), VRFW.summon_presentation.MAX_PLAYERS
      return room ~= nil and math.min(room, most) or most
    end,
    Balance = function()
      return balance(text_id(tostring(tunable("currency"))))
    end,
    -- The marked rows signed together: one confirmation of the total, one payment, one presentation; answers whether
    -- any joined.
    RunMany = function(rows, page)
      local R = VRFW.recruit
      if #rows == 0 then return false end
      local level, cards, rarity_of, count_of, item, total = join_level(), {}, {}, {}, nil, 0
      for _, row in ipairs(rows) do
        local rarity = sign_rarity(row)
        if can_sign(row, rarity) then
          local price = price_of(row, level)
          if item ~= nil and price.item ~= item then
            R.log("album recruit of marked players: prices in two currencies", item, price.item)
            VRFW.question.notice(say(K.TEXT.FAILED_MANY))
            return false
          end
          item = price.item
          cards[#cards + 1], rarity_of[row.param], count_of[row.param] = row.param, rarity, price.count
          total = total + price.count
        end
      end
      local only_name = #rows == 1 and tostring(rows[1].name or "") or nil
      if #cards == 0 then
        VRFW.question.notice(only_name and say(K.TEXT.OWNED, only_name) or say(K.TEXT.FAILED_MANY))
        return false
      end
      local room = R.bank_room()
      if room ~= nil and room < #cards then
        VRFW.question.notice(only_name and say(K.TEXT.FULL, only_name) or say(K.TEXT.FULL_MANY, #cards, room))
        return false
      end
      local have = balance(item)
      if have < total then
        VRFW.question.notice(only_name and say(K.TEXT.POOR, only_name, total, have)
          or say(K.TEXT.POOR_MANY, #cards, total, have))
        return false
      end
      if not VRFW.question.ask(only_name and say(K.TEXT.ASK, only_name, total, have)
          or say(K.TEXT.ASK_MANY, #cards, total, have, have - total)) then
        return false
      end
      local signed, why = R.recruit_list{params = cards, level = level, rarity_of = rarity_of, count_of = count_of,
        price_each = {item = item}}
      R.log("album recruit of marked players", #rows, #signed, total, tostring(why))
      if #signed == 0 then
        if why == "price" then
          VRFW.question.notice(say(K.TEXT.POOR_MANY, #cards, total, balance(item)))
        elseif why == "bank_full" then
          VRFW.question.notice(say(K.TEXT.FULL_MANY, #cards, R.bank_room() or 0))
        else
          VRFW.question.notice(say(K.TEXT.FAILED_MANY))
        end
        return false
      end
      local players = {}
      for k, card in ipairs(signed) do players[k] = {card = card, rarity = rarity_of[card]} end
      BasicQOL.page.album_present(players, page, signed)
      if #signed < #rows then VRFW.question.notice(say(K.TEXT.PARTIAL, #signed, #rows)) end
      return true
    end,
  }
  BasicQOL.album_recruit = action

  -- First in the list: while the row is on it is the album's action, ahead of another album action a mod adds
  -- (BasicQOL.page.album_action takes the first action that is on).
  table.insert(BasicQOL.album_actions, 1, action)
end
