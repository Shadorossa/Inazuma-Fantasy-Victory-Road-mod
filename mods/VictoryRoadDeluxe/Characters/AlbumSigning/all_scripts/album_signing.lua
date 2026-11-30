-- lua_patch.scope: every (wraps Step at load in the album)

-- The album signing: A on a player of Basic QOL's player album signs him for Friendship Points, Start signs the marked
-- ones together. The price is Scripts/album_price.lua's; the signing, the payment and the bank are VRFW.recruit's.
VictoryRoadDeluxe = type(VictoryRoadDeluxe) == "table" and VictoryRoadDeluxe or {}

if VictoryRoadDeluxe.album_signing == nil then
  local text_id = VRFW.ids.crc32
  local A = {
    TEXT_GET = VRFW.commands.TEXT_GET,
    PRICE = VRFW.commands.VICTORYROADDELUXE_ALBUM_PRICE,            -- (rarity, level, card) -> item id, count
    PRICES = VRFW.commands.VICTORYROADDELUXE_ALBUM_PRICES,          -- (level, "rarity:card,...") -> counts, icon atlas, sprite
    JOIN_LEVEL = VRFW.commands.VICTORYROADDELUXE_ALBUM_JOIN_LEVEL,  -- (team level) -> level
    SPIRITS_POLICY = VRFW.commands.VRFW_SPIRITS_POLICY,             -- () -> to_bank, hide_sections, one_card_per_player
    TEXT = {
      GUIDE = text_id("VictoryRoadDeluxe.album_guide"),
      RECRUIT_MARKED = text_id("VictoryRoadDeluxe.album_recruit_marked"),
      ASK = text_id("VictoryRoadDeluxe.album_ask_price"),
      POOR = text_id("VictoryRoadDeluxe.album_not_enough"),
      OWNED = text_id("VictoryRoadDeluxe.album_owned"),
      FULL = text_id("VictoryRoadDeluxe.album_full"),
      FAILED = text_id("VictoryRoadDeluxe.album_failed"),
      ASK_MANY = text_id("VictoryRoadDeluxe.album_ask_many"),
      POOR_MANY = text_id("VictoryRoadDeluxe.album_not_enough_many"),
      FULL_MANY = text_id("VictoryRoadDeluxe.album_full_many"),
      FAILED_MANY = text_id("VictoryRoadDeluxe.album_failed_many"),
      PARTIAL = text_id("VictoryRoadDeluxe.album_partial"),
    },
  }
  VictoryRoadDeluxe.album_signing = A

  -- Text `id` of the game's language with its "%s" / "%d" filled in order.
  local function say(id, ...)
    local text = VRFW.host.command(A.TEXT_GET, id)
    text = type(text) == "string" and text or ""
    local ok, filled = pcall(string.format, text, ...)
    return ok and filled or text
  end

  local function whole(number)
    return math.floor(tonumber(number) or 0)
  end

  -- The "rarity:card" of a row, as CMND_VICTORYROADDELUXE_ALBUM_PRICES reads it.
  local function price_key(row)
    return string.format("%.0f:%.0f", tonumber(row.rarity) or 0, row.param)
  end

  -- The rarity the row's card joins and is saved at.
  local function sign_rarity(row)
    local rarity = tonumber(row.rarity) or -1
    return rarity >= 0 and rarity or VRFW.recruit.card_rarity(row.param)
  end

  -- The level a signing joins at ([config.album] join_level, or the team's level with the row team_average_level on).
  local function join_level()
    return tonumber((VRFW.host.command(A.JOIN_LEVEL, VRFW.recruit.team_level()))) or 1
  end

  -- The album's currency and its balance; nil when signing is free.
  local function currency()
    local item = VRFW.host.command(A.PRICE, 0, VRFW.recruit.team_level(), 0)
    if type(item) ~= "number" then return nil end
    return item, VRFW.recruit.items(item)
  end

  -- True while the loaded save keeps one card per player: any copy of the card is the player.
  local function one_card_per_player()
    local _, _, one_card = VRFW.host.command(A.SPIRITS_POLICY)
    return one_card == true
  end

  -- True when the row's player can be signed, or false, why ("owned", "bank_full").
  local function can_sign(row, rarity)
    if one_card_per_player() and VRFW.recruit.owned(row.param) > 0 then
      return false, "owned"
    end
    return VRFW.recruit.can_sign(row.param, rarity)
  end

  -- The prices of `rows` in one command: { count per row }, the currency's icon atlas and sprite.
  local function prices(rows, level)
    local keys = {}
    for k, row in ipairs(rows) do keys[k] = price_key(row) end
    return VRFW.host.command(A.PRICES, level, table.concat(keys, ","))
  end

  A.action = {
    id = "VictoryRoadDeluxe.Recruit",
    guide = A.TEXT.GUIDE,
    multi_guide = A.TEXT.RECRUIT_MARKED,
    -- Offered in every save but a mode's own slot (VictoryRoadDeluxe.in_mode_slot, the Recruitment folders (`<kind>/Recruitment/`)).
    On = function()
      return VRFW.recruit ~= nil and not (VictoryRoadDeluxe.in_mode_slot ~= nil and VictoryRoadDeluxe.in_mode_slot())
    end,
    -- The price at the right edge of each row the club does not have, one command per page.
    RowExtras = function(rows)
      local priced, row_of = {}, {}
      for k, row in ipairs(rows) do
        if row.owned ~= true and type(row.param) == "number" and row.param ~= 0 then
          priced[#priced + 1] = row
          row_of[#priced] = k
        end
      end
      if #priced == 0 then return {} end
      local counts, atlas, sprite = prices(priced, join_level())
      if type(counts) ~= "table" then return nil end
      local extras = {}
      for i, k in ipairs(row_of) do
        local count = tonumber(counts[i])
        if count ~= nil and count > 0 and type(atlas) == "string" and type(sprite) == "string" then
          extras[k] = {text = string.format("x%.0f", count), count = count, atlas = atlas, sprite = sprite}
        end
      end
      return extras
    end,
    Run = function(row, page)
      local R = VRFW.recruit
      local name = tostring(row.name or "")
      if R == nil or type(row.param) ~= "number" or row.param == 0 then return false end
      local rarity = sign_rarity(row)
      local can, why = can_sign(row, rarity)
      if not can then
        R.log("album signing refused", row.param, rarity, tostring(why))
        VRFW.question.notice(say(why == "owned" and A.TEXT.OWNED or A.TEXT.FULL, name))
        return false
      end
      local level = join_level()
      local item, cost = VRFW.host.command(A.PRICE, tonumber(row.rarity) or 0, level, row.param)
      local price = (type(item) == "number" and type(cost) == "number" and cost > 0) and {item = item, count = cost} or nil
      local cost_shown = price ~= nil and whole(price.count) or 0
      local balance = price ~= nil and R.items(price.item) or 0
      if price ~= nil and balance < price.count then
        VRFW.question.notice(say(A.TEXT.POOR, name, cost_shown, whole(balance)))
        return false
      end
      if not VRFW.question.ask(say(A.TEXT.ASK, name, cost_shown, whole(balance))) then
        return false
      end
      local ok, err = R.recruit{param = row.param, level = level, rarity = rarity, price = price}
      R.log("album signing", row.param, level, cost_shown, ok == true and "joined" or tostring(err))
      if ok == true then
        BasicQOL.page.album_present({{card = row.param, rarity = rarity}}, page)
        return true
      end
      if err == "price" then
        VRFW.question.notice(say(A.TEXT.POOR, name, cost_shown, whole(R.items(price.item))))
      else
        VRFW.question.notice(say(err == "bank_full" and A.TEXT.FULL or A.TEXT.FAILED, name))
      end
      return false
    end,
    -- How many rows can be marked now: the bank's free places, at most what one presentation shows.
    MarkLimit = function()
      local room, most = VRFW.recruit.bank_room(), VRFW.summon_presentation.MAX_PLAYERS
      return room ~= nil and math.min(room, most) or most
    end,
    Balance = function()
      local _, balance = currency()
      return balance or 0
    end,
    -- The marked rows signed together: one confirmation, one payment, one presentation; answers whether any joined.
    RunMany = function(rows, page)
      local R = VRFW.recruit
      if R == nil or #rows == 0 then return false end
      local level, cards, rarity_of, count_of, total = join_level(), {}, {}, {}, 0
      local counts = prices(rows, level)
      for k, row in ipairs(rows) do
        cards[k], rarity_of[row.param] = row.param, sign_rarity(row)
        count_of[row.param] = type(counts) == "table" and tonumber(counts[k]) or 0
        total = total + count_of[row.param]
      end
      local item, balance = currency()
      balance = balance or 0
      local only_name = #rows == 1 and tostring(rows[1].name or "") or nil
      local room = R.bank_room()
      if room ~= nil and room < #rows then
        VRFW.question.notice(only_name and say(A.TEXT.FULL, only_name) or say(A.TEXT.FULL_MANY, #rows, room))
        return false
      end
      if item ~= nil and balance < total then
        VRFW.question.notice(only_name and say(A.TEXT.POOR, only_name, whole(total), whole(balance))
          or say(A.TEXT.POOR_MANY, #rows, whole(total), whole(balance)))
        return false
      end
      if not VRFW.question.ask(only_name and say(A.TEXT.ASK, only_name, whole(total), whole(balance))
          or say(A.TEXT.ASK_MANY, #rows, whole(total), whole(balance), whole(balance - total))) then
        return false
      end
      local signed, why = R.recruit_list{params = cards, level = level, rarity_of = rarity_of, count_of = count_of,
        price_each = item ~= nil and {item = item} or nil}
      R.log("album signing of marked players", #rows, #signed, total, tostring(why))
      if #signed == 0 then
        if why == "price" then
          VRFW.question.notice(say(A.TEXT.POOR_MANY, #rows, whole(total), whole(R.items(item))))
        elseif why == "bank_full" then
          VRFW.question.notice(say(A.TEXT.FULL_MANY, #rows, R.bank_room() or 0))
        else
          VRFW.question.notice(say(A.TEXT.FAILED_MANY))
        end
        return false
      end
      local players = {}
      for k, card in ipairs(signed) do
        players[k] = {card = card, rarity = rarity_of[card]}
      end
      BasicQOL.page.album_present(players, page, signed)
      if #signed < #rows then
        VRFW.question.notice(say(A.TEXT.PARTIAL, #signed, #rows))
      end
      return true
    end,
  }

  -- The album price of a row at `level` (Scripts/album_price.lua, the old recruitment office's values): item id, count.
  local function office_price(row, level)
    return VRFW.host.command(A.PRICE, tonumber(row.rarity) or 0, level, row.param)
  end

  -- Adds the action, and the price Basic QOL's album recruiting row charges, to Basic QOL's album once its list
  -- exists; answers whether they are listed.
  local function offer_action()
    local actions = type(BasicQOL) == "table" and BasicQOL.album_actions or nil
    if type(actions) ~= "table" then return false end
    actions[#actions + 1] = A.action
    BasicQOL.album_prices = BasicQOL.album_prices or {}
    table.insert(BasicQOL.album_prices, office_price)
    return true
  end

  -- Basic QOL's patch may load after this one: the first step of the menu offers the action then.
  if not offer_action() then
    local offered = false
    VRFW.host.wrap("Step", function(game_step)
      return function(...)
        offered = offered or offer_action()
        return game_step(...)
      end
    end, { id = "VictoryRoadDeluxe.album_signing.offer" })
  end
end
