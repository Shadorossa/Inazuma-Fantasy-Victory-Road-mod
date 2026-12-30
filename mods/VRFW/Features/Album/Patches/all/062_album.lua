-- lua_patch.scope: lazy
-- VRFW.album: the player album's actions (docs/framework/album.md). A mod's album screen asks VRFW.album.action for
-- what A / X / Start do on a row; mods add actions to the list VRFW.album_actions, album prices to VRFW.album_prices and
-- the players nobody can sign yet to VRFW.album_locks;
-- VRFW.album.recruit_action builds the usual action: a row's player signed for a price, the marked rows together.
if VRFW.album == nil then
  local Album = {}
  VRFW.album = Album

  -- The text `key` of the game's language with its {1}, {2}... filled with the values (numbers written whole).
  local function say(key, ...)
    local values = { ... }
    for i = 1, select("#", ...) do
      if type(values[i]) == "number" then values[i] = string.format("%d", math.floor(values[i])) end
    end
    return VRFW.text_fold.fill_template(VRFW.host.text(key), table.unpack(values, 1, select("#", ...)))
  end

  --- VRFW.album.whole(number): a count or price rounded to the nearest whole number (0 for a value that is no number).
  function Album.whole(number)
    return math.floor((tonumber(number) or 0) + 0.5)
  end
  local whole = Album.whole

  local function action_on(a, field, kind)
    if type(a) ~= "table" or type(a.On) ~= "function" or type(a[field]) ~= kind then return false end
    local ok, on = pcall(a.On)
    return ok and on == true
  end

  --- VRFW.album.action(field, kind): the album action that is on and has `field` of type `kind`: the first of the
  --- actions with `first = true`, else the first of the others, in the order VRFW.album_actions lists them; nil when none.
  function Album.action(field, kind)
    local actions = VRFW.album_actions or {}
    for _, a in ipairs(actions) do
      if a.first == true and action_on(a, field, kind) then return a end
    end
    for _, a in ipairs(actions) do
      if a.first ~= true and action_on(a, field, kind) then return a end
    end
    return nil
  end

  --- VRFW.album.prices(rows, level): the album price of `rows` at join level `level` that the first entry of
  --- VRFW.album_prices answers: { count per row }, in the currency of the action that charges it; false and the reason when that entry refuses or fails to price them (the signing is refused); nil when no entry
  --- answers.
  function Album.prices(rows, level)
    for _, source in ipairs(VRFW.album_prices or {}) do
      local ok, counts, why = pcall(source, rows, level)
      if not ok then return false, "an album price entry failed: " .. tostring(counts) end
      if type(counts) == "table" then return counts end
      if counts == false then return false, tostring(why) end
    end
    return nil
  end

  --- VRFW.album.locked(card, name): the sentence that says why the player of `card`, called `name`, cannot be signed from
  --- the album yet: the first answer of VRFW.album_locks; nil when he can. An entry that fails locks nobody and is logged.
  function Album.locked(card, name)
    for _, source in ipairs(VRFW.album_locks or {}) do
      local ok, why = pcall(source, card, tostring(name or ""))
      if ok and type(why) == "string" then return why end
      if not ok then VRFW.recruit.log("an album lock entry failed", tostring(why)) end
    end
    return nil
  end

  --- VRFW.album.present(players, page, signed): the summon welcome of the cards an album action signed ({card, rarity}
  --- list) inside the album page's hooks `page` (before_presentation / after_presentation); `signed` = the cards signed
  --- from the marks, when there were marks. Call: in an album action's Run / RunMany.
  function Album.present(players, page, signed)
    VRFW.summon_presentation.play({
      players = players,
      before = page.before_presentation,
      after = signed ~= nil and function() page.after_presentation(signed) end or page.after_presentation,
      restore_camera = true,
      fade_back = true,
    })
  end

  -- The rarity the row's card joins and is saved at.
  local function sign_rarity(row)
    local rarity = tonumber(row.rarity) or -1
    return rarity >= 0 and rarity or VRFW.recruit.card_rarity(row.param)
  end

  local function signable_row(row)
    return type(row) == "table" and type(row.param) == "number" and row.param ~= 0
  end

  --- VRFW.album.recruit_action(spec): an album action that signs the row's player for a price (A) and the marked rows
  --- together (X marks, Start signs: one confirmation, one payment, one presentation). The payment, the signing and the
  --- bank are VRFW.recruit's. `spec`:
  ---   id: the action's name; first: true to come before the actions without it;
  ---   texts: text keys { guide, marked, ask, poor, owned, full, failed, ask_many, poor_many, full_many, failed_many,
  ---     partial } (album.md lists their arguments);
  ---   on(): true while the action is offered; join_level(): the level the action asks a signing to join at (the
  ---     framework's join-level rule, VRFW.recruit.join_level, may raise it);
  ---   prices(rows, level): { count per row }, the currency's icon atlas, its sprite, its item id (nil = free); false
  ---     and the reason when no price can be made (the signing is refused and logged);
  ---   one_card_per_player(): optional, false while a copy of an owned player may be signed (default: never);
  ---   log: the log line's name.
  function Album.recruit_action(spec)
    local T = spec.texts
    local label = tostring(spec.log or spec.id)

    -- The level a signing joins at and is priced at: the action's level through the join-level rule of VRFW.recruit.sign.
    local function join_level()
      return VRFW.recruit.join_level(spec.join_level())
    end

    local function one_card()
      return spec.one_card_per_player == nil or spec.one_card_per_player() == true
    end

    -- True when the row's player can be signed, or false, why ("owned", "locked", "bank_full").
    local function can_sign(row, rarity)
      if one_card() and (row.owned == true or VRFW.recruit.owned(row.param) > 0) then return false, "owned" end
      if Album.locked(row.param) ~= nil then return false, "locked" end
      return VRFW.recruit.can_sign(row.param, rarity)
    end

    local function balance(item)
      return item ~= nil and whole(VRFW.recruit.items(item)) or 0
    end

    local action = {id = spec.id, first = spec.first == true, guide = VRFW.crc32(T.guide), multi_guide = VRFW.crc32(T.marked)}

    function action.On()
      return VRFW.recruit ~= nil and spec.on() == true
    end

    -- The price at the right edge of each row the club does not have and can sign, one price question per page.
    function action.RowExtras(rows)
      local priced, row_of = {}, {}
      for k, row in ipairs(rows) do
        if row.owned ~= true and signable_row(row) and Album.locked(row.param) == nil then
          priced[#priced + 1] = row
          row_of[#priced] = k
        end
      end
      if #priced == 0 then return {} end
      local counts, atlas, sprite = spec.prices(priced, join_level())
      if type(counts) ~= "table" or type(atlas) ~= "string" or type(sprite) ~= "string" then return {} end
      local extras = {}
      for i, k in ipairs(row_of) do
        local count = whole(counts[i])
        if count > 0 then
          extras[k] = {text = string.format("x%d", count), count = count, atlas = atlas, sprite = sprite}
        end
      end
      return extras
    end

    function action.Run(row, page)
      local R = VRFW.recruit
      if not signable_row(row) then return false end
      local name = tostring(row.name or "")
      local rarity = sign_rarity(row)
      local can, why = can_sign(row, rarity)
      if not can then
        R.log(label .. " refused", row.param, rarity, tostring(why))
        VRFW.question.notice(why == "locked" and Album.locked(row.param, name) or say(why == "owned" and T.owned or T.full, name))
        return false
      end
      local level = join_level()
      local counts, why_unpriced, _, item = spec.prices({row}, level)
      if counts == false then
        R.log(label .. " refused: no price", row.param, tostring(why_unpriced))
        VRFW.question.notice(say(T.failed, name))
        return false
      end
      local count = whole(type(counts) == "table" and counts[1] or 0)
      local price = item ~= nil and {item = item, count = count} or nil
      local have = balance(item)
      if have < count then
        VRFW.question.notice(say(T.poor, name, count, have))
        return false
      end
      if not VRFW.question.ask(say(T.ask, name, count, have)) then return false end
      local ok, err = R.recruit{param = row.param, level = level, rarity = rarity, price = price}
      R.log(label, row.param, rarity, level, count, ok == true and "joined" or tostring(err))
      if ok == true then
        Album.present({{card = row.param, rarity = rarity}}, page)
        return true
      end
      if err == "price" then
        VRFW.question.notice(say(T.poor, name, count, balance(item)))
      else
        VRFW.question.notice(say(err == "bank_full" and T.full or T.failed, name))
      end
      return false
    end

    -- How many rows can be marked now: the bank's free places, at most what one presentation shows.
    function action.MarkLimit()
      local room, most = VRFW.recruit.bank_room(), VRFW.summon_presentation.MAX_PLAYERS
      return room ~= nil and math.min(room, most) or most
    end

    function action.Balance()
      local _, _, _, item = spec.prices({}, join_level())
      return balance(item)
    end

    -- The marked rows signed together; rows that cannot be signed are left out. Answers whether any joined.
    function action.RunMany(rows, page)
      local R = VRFW.recruit
      if #rows == 0 then return false end
      local only_name = #rows == 1 and tostring(rows[1].name or "") or nil
      local level, signable, rarity_of = join_level(), {}, {}
      for _, row in ipairs(rows) do
        if signable_row(row) then
          local rarity = sign_rarity(row)
          if can_sign(row, rarity) then
            signable[#signable + 1], rarity_of[row.param] = row, rarity
          end
        end
      end
      if #signable == 0 then
        VRFW.question.notice(only_name and say(T.owned, only_name) or say(T.failed_many))
        return false
      end
      local counts, why_unpriced, _, item = spec.prices(signable, level)
      if counts == false then
        R.log(label .. " of marked players refused: no price", #signable, tostring(why_unpriced))
        VRFW.question.notice(only_name and say(T.failed, only_name) or say(T.failed_many))
        return false
      end
      local cards, count_of, total = {}, {}, 0
      for k, row in ipairs(signable) do
        cards[k] = row.param
        count_of[row.param] = whole(type(counts) == "table" and counts[k] or 0)
        total = total + count_of[row.param]
      end
      local room = R.bank_room()
      if room ~= nil and room < #cards then
        VRFW.question.notice(only_name and say(T.full, only_name) or say(T.full_many, #cards, room))
        return false
      end
      local have = balance(item)
      if have < total then
        VRFW.question.notice(only_name and say(T.poor, only_name, total, have) or say(T.poor_many, #cards, total, have))
        return false
      end
      if not VRFW.question.ask(only_name and say(T.ask, only_name, total, have)
          or say(T.ask_many, #cards, total, have, have - total)) then
        return false
      end
      local signed, why = R.recruit_list{params = cards, level = level, rarity_of = rarity_of, count_of = count_of,
        price_each = item ~= nil and {item = item} or nil}
      R.log(label .. " of marked players", #rows, #signed, total, tostring(why))
      if #signed == 0 then
        if why == "price" then
          VRFW.question.notice(say(T.poor_many, #cards, total, balance(item)))
        elseif why == "bank_full" then
          VRFW.question.notice(say(T.full_many, #cards, R.bank_room() or 0))
        else
          VRFW.question.notice(say(T.failed_many))
        end
        return false
      end
      local players = {}
      for k, card in ipairs(signed) do players[k] = {card = card, rarity = rarity_of[card]} end
      Album.present(players, page, signed)
      if #signed < #rows then VRFW.question.notice(say(T.partial, #signed, #rows)) end
      return true
    end

    return action
  end
end
