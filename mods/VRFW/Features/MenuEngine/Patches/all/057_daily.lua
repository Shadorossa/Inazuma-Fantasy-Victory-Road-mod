-- lua_patch.scope: lazy
-- menu_engine: daily renewal (VRFW base service `VRFW.Daily`).
if VRFW.daily == nil then
  local D = {
    CMD = {
      PERIOD = VRFW.commands.VRFW_DAILY_PERIOD,    -- CMND_VRFW_DAILY_PERIOD (kind [, id]) -> id, secs, label, hours, minutes
      SEED = VRFW.commands.VRFW_DAILY_SEED,
      INT = VRFW.commands.VRFW_DAILY_INT,
      PICK = VRFW.commands.VRFW_DAILY_PICK,
      SAMPLE = VRFW.commands.VRFW_DAILY_SAMPLE,    -- CMND_VRFW_DAILY_SAMPLE (..., keys, k) -> "i,j,...", cursor
      SHUFFLE = VRFW.commands.VRFW_DAILY_SHUFFLE,   -- CMND_VRFW_DAILY_SHUFFLE (..., keys) -> "i,j,...", cursor
      WEIGHTED = VRFW.commands.VRFW_DAILY_WEIGHTED,
      SEEN = VRFW.commands.VRFW_DAILY_SEEN,       -- CMND_VRFW_DAILY_SEEN (key, kind) -> isNew, previous, current
      MARK_DONE = VRFW.commands.VRFW_DAILY_MARK_DONE,
      IS_DONE = VRFW.commands.VRFW_DAILY_IS_DONE,    -- CMND_VRFW_DAILY_IS_DONE (key, kind) -> done
      STREAK = VRFW.commands.VRFW_DAILY_STREAK,    -- CMND_VRFW_DAILY_STREAK (key, kind) -> streak, best, total
      STATUS = VRFW.commands.VRFW_DAILY_STATUS,
      ANNIVERSARY = VRFW.commands.VRFW_DAILY_ANNIVERSARY,  -- CMND_VRFW_DAILY_ANNIVERSARY (month, day, days [, today]) -> isActive, start, startLabel, next, nextLabel
      SCHEDULED = VRFW.commands.VRFW_DAILY_SCHEDULED,  -- CMND_VRFW_DAILY_SCHEDULED (rule, seed [, day]) -> isScheduled, weekDay, weekLabel, nextDay, nextLabel
      LOCAL_DATE = VRFW.commands.VRFW_DAILY_LOCAL_DATE,  -- CMND_VRFW_DAILY_LOCAL_DATE () -> year, month, day, month_day, day_id
    },
    KINDS = { day = true, week = true, month = true },
    LOCAL_DAY = "local_day",  -- the On kind of the PC's local date (not a renewal period)
    LOCAL_MONTH_DAY = "local_month_day",  -- the PC's local month * 100 + day (a birthday, an anniversary)
    handlers = {},            -- handlers[kind] = { { id, fn }, ... }
    last = {},                -- last[kind] = the current id of kind in this VM (VRFW.daily.current)
  }
  --- Internal: Namespace of the daily rival helpers.
  VRFW.daily = D

  local logger
  --- Internal: Logs text once through the daily logger.
  function D.log(text)
    logger = logger or VRFW.logger.new("VRFW daily")
    logger.once(text, text)
  end

  local function kind_of(k)
    if k == nil then
      return "day"
    end
    k = string.lower(tostring(k))
    if D.KINDS[k] then
      return k
    end
    return nil
  end

  --- Advanced: The current period of `kind`: index, seconds left, label, then the seconds left as whole hours and the minutes left over; nil for an unknown kind.
  function D.period(kind, id)
    local k = kind_of(kind)
    if k == nil then
      return nil
    end
    local i, secs, label, hours, minutes = VRFW.host.command(D.CMD.PERIOD, k, id)
    if type(i) ~= "number" or i < 0 and label == "" then
      return nil
    end
    return i, secs, label, hours, minutes
  end

  local G = {}
  G.__index = G

  --- Internal: A seeded generator for key and spec.Period; nil on a bad key or period.
  function D.rng(key, spec)
    spec = spec or {}
    local k = kind_of(spec.Period)
    if type(key) ~= "string" or k == nil then
      D.log("Rng: a key text and Period day / week / month expected")
      return nil
    end
    local id = spec.Id
    if id == nil then
      id = D.current(k)
    end
    if id == nil then
      return nil
    end
    return setmetatable({ key = key, period = k, version = spec.Version or 1, id = id, cursor = 0 }, G)
  end

  --- Internal: The period seed as hex, then its id; nil for an unknown period.
  function D.seed(key, spec)
    spec = spec or {}
    local k = kind_of(spec.Period)
    if k == nil then
      return nil
    end
    local hex, id = VRFW.host.command(D.CMD.SEED, key, k, spec.Version or 1, spec.Id)
    if hex == nil or hex == "" then
      return nil
    end
    return hex, id
  end

  -- the result of a draw command: value, new cursor (-1 = error, third value = why)
  local function advance(g, what, v, cursor, err)
    if type(cursor) ~= "number" or cursor < 0 then
      D.log(what .. " " .. g.key .. ": " .. tostring(err or "no answer (framework DLL missing?)"))
      return nil
    end
    g.cursor = cursor
    return v
  end

  --- A random integer in lo..hi.
  function G:int(lo, hi)
    local v, c, e = VRFW.host.command(D.CMD.INT, self.key, self.period, self.version, self.id, self.cursor, lo, hi)
    return advance(self, "Int", v, c, e)
  end

  local function key_text(item, key)
    local v = item
    if type(key) == "function" then
      v = key(item)
    elseif key ~= nil then
      v = type(item) == "table" and item[key] or nil
    end
    if type(v) == "number" then
      if v ~= math.floor(v) then
        return nil
      end
      return string.format("%.0f", v)
    elseif type(v) == "string" and not string.find(v, "\n", 1, true) then
      return v
    end
    return nil
  end

  local function keys_of(items, key, what)
    if type(items) ~= "table" then
      D.log(what .. ": an item list expected")
      return nil
    end
    local t = {}
    for i = 1, #items do
      local s = key_text(items[i], key)
      if s == nil then
        D.log(what .. ": item " .. i .. " has no integer / text key")
        return nil
      end
      t[i] = s
    end
    return table.concat(t, "\n")
  end

  local function indices(list)
    local t = {}
    for s in string.gmatch(list or "", "%d+") do
      t[#t + 1] = tonumber(s)
    end
    return t
  end

  --- A random element of items; answers element and index, nil on a bad list.
  function G:pick(items, key)
    local keys = keys_of(items, key, "Pick")
    if keys == nil then
      return nil
    end
    local i, c, e = VRFW.host.command(D.CMD.PICK, self.key, self.period, self.version, self.id, self.cursor, keys)
    i = advance(self, "Pick", i, c, e)
    if i == nil or i < 1 then
      return nil
    end
    return items[i], i
  end

  local function many(self, cmd, what, items, keys, ...)
    local list, c, e = VRFW.host.command(cmd, self.key, self.period, self.version, self.id, self.cursor, keys, ...)
    list = advance(self, what, list, c, e)
    if list == nil then
      return nil
    end
    local idx = indices(list)
    local out = {}
    for n = 1, #idx do
      out[n] = items[idx[n]]
    end
    return out, idx
  end

  --- n random elements of items; nil on a bad list.
  function G:sample(items, n, key)
    local keys = keys_of(items, key, "Sample")
    if keys == nil then
      return nil
    end
    return many(self, D.CMD.SAMPLE, "Sample", items, keys, n)
  end

  --- Items shuffled; nil on a bad list.
  function G:shuffle(items, key)
    local keys = keys_of(items, key, "Shuffle")
    if keys == nil then
      return nil
    end
    return many(self, D.CMD.SHUFFLE, "Shuffle", items, keys)
  end

  --- A weighted random element of items; answers element and index, nil on a bad list.
  function G:weighted(items, weight, key)
    local keys = keys_of(items, key, "Weighted")
    if keys == nil then
      return nil
    end
    local w = {}
    for i = 1, #items do
      local x = items[i]
      local v
      if type(weight) == "function" then
        v = weight(x)
      elseif type(x) == "table" then
        v = x[weight]
      end
      if type(v) ~= "number" or v < 0 or v ~= math.floor(v) then
        D.log("Weighted: item " .. i .. " has no integer weight >= 0")
        return nil
      end
      w[i] = string.format("%.0f", v)
    end
    local i, c, e = VRFW.host.command(D.CMD.WEIGHTED, self.key, self.period, self.version, self.id, self.cursor, keys, table.concat(w, "\n"))
    i = advance(self, "Weighted", i, c, e)
    if i == nil or i < 1 then
      return nil
    end
    return items[i], i
  end

  --- Internal: Whether `key` is new this period: is_new, previous period, current period.
  function D.seen(key, kind)
    local isNew, prev, cur = VRFW.host.command(D.CMD.SEEN, key, kind_of(kind) or "")
    return isNew == true, prev or -1, cur or -1
  end

  --- Internal: Marks `key` done this period; answers ok, streak, newly_done.
  function D.mark_done(key, kind)
    local ok, streak, newly = VRFW.host.command(D.CMD.MARK_DONE, key, kind_of(kind) or "")
    return ok == true, streak or 0, newly == true
  end

  --- Internal: True when `key` is done this period.
  function D.is_done(key, kind)
    return VRFW.host.command(D.CMD.IS_DONE, key, kind_of(kind) or "") == true
  end

  --- Internal: Streak of `key`: current, best, total.
  function D.streak(key, kind)
    local s, b, t = VRFW.host.command(D.CMD.STREAK, key, kind_of(kind) or "")
    return s or 0, b or 0, t or 0
  end

  --- Internal: Status of `key` as a table (done, streak, best, total, last, current, seconds).
  function D.status(key, kind)
    local done, s, b, t, last, cur, secs = VRFW.host.command(D.CMD.STATUS, key, kind_of(kind) or "")
    return {
      done = done == true, streak = s or 0, best = b or 0, total = t or 0, lastDone = last or -1, current = cur or -1,
      secondsUntilNext = secs or 0,
    }
  end

  --- Advanced: A date rule (docs/framework/scheduled-day.md) on UTC day `day` (nil = today): { today, week_day, week_label, next_day, next_label } (week_day = the scheduled day of the rule's period that holds `day`, §5); nil for an unknown rule.
  function D.scheduled(rule, seed, day)
    local today, week_day, week_label, next_day, next_label = VRFW.host.command(D.CMD.SCHEDULED, tostring(rule), tonumber(seed), day)
    if type(week_day) ~= "number" or week_day < 0 then
      return nil
    end
    return { today = today == true, week_day = week_day, week_label = week_label, next_day = next_day, next_label = next_label }
  end

  --- Advanced: The anniversary window of `month`-`day` lasting `days` UTC days, on day `today` (nil = today): { active, start, start_label, next, next_label }; nil for a date that does not exist.
  function D.anniversary(month, day, days, today)
    local active, start, start_label, next_start, next_label = VRFW.host.command(D.CMD.ANNIVERSARY, tonumber(month), tonumber(day), tonumber(days), today)
    if type(start) ~= "number" or start < 0 then
      return nil
    end
    return { active = active == true, start = start, start_label = start_label, next = next_start, next_label = next_label }
  end

  --- Advanced: The PC's local date in effect: year, month, day, month * 100 + day, then its local day id (the "local_day" id of VRFW.daily.current); nil before the engine answers.
  function D.local_date()
    local year, month, day, monthDay, dayId = VRFW.host.command(D.CMD.LOCAL_DATE)
    if type(year) ~= "number" or type(month) ~= "number" or type(day) ~= "number" then
      return nil
    end
    return year, month, day, monthDay, dayId
  end

  -- The daily feed (Rust `menu_feed::DAILY`, daily.md §5): its numbers are these kinds' ids, in this order. It reaches
  -- this VM at the frame after the subscription and again only when one of them changes (the UTC day turns, or the
  -- player's local date): the periods are never asked on a timer (owner rule 2026-11-29: no call loops).
  local FEED = "VRFW.feed:VRFW.daily"
  local FEED_KINDS = { "day", "week", "month", D.LOCAL_DAY, D.LOCAL_MONTH_DAY }
  local listening, deaf = false, false
  local waiting = false              -- subscribed only once the framework's commands answer (VRFW.menu_event.LATER)

  local function call(kind, h, id, old)
    local ok, err = pcall(h.fn, id, old, kind)
    if not ok then
      D.log("On " .. kind .. " handler " .. tostring(h.id or "?") .. " failed: " .. tostring(err))
    end
  end

  -- Keeps id `id` of `kind` and calls the kind's handlers when it replaced another one (the first id: only the ones
  -- that asked for it, VRFW.daily.on's `first`).
  local function keep(kind, id)
    local old = D.last[kind]
    D.last[kind] = id
    if old == id then
      return
    end
    local list = D.handlers[kind] or {}
    for i = 1, #list do
      if old ~= nil or list[i].first then
        call(kind, list[i], id, old)
      end
    end
  end

  -- The feed's numbers, one id per kind of FEED_KINDS.
  local function heard(...)
    for i = 1, #FEED_KINDS do
      local id = select(i, ...)
      if type(id) == "number" then
        keep(FEED_KINDS[i], id)
      end
    end
  end

  -- Subscribes this VM to the feed once; false when the feed can never reach it. The owner names this VM (a
  -- subscription replaces the one of the same owner in every VM, menu-event.md); bound to no menu (0), it lasts as long
  -- as this Lua state. In the title's first menus the framework's commands do not answer yet (VRFW.menu_event.LATER):
  -- the subscription is made at this VM's first frame after that, and the feed comes at the frame after it.
  local function listen()
    if not listening then
      listening = true
      local owner = "VRFW.daily@" .. tostring(VRFW.host.script()) .. "@" .. tostring(D):gsub("^table: ", "")
      local ok, why = false, nil
      if VRFW.menu_event ~= nil then
        ok, why = VRFW.menu_event.on(FEED, 0, owner, heard, function() waiting = false end)
      end
      if not ok and why == VRFW.menu_event.LATER then
        waiting = true
      elseif not ok then
        deaf = true
        D.log("the daily feed does not reach this script: VRFW.daily.current asks the game at each call")
      end
    end
    return not deaf
  end

  -- `kind` when it is one of the local date's.
  local function local_kind(kind)
    if kind == D.LOCAL_DAY or kind == D.LOCAL_MONTH_DAY then
      return kind
    end
    return nil
  end

  -- The game's answer for `kind` now: a period's id, or the local day's.
  local function asked(kind)
    if kind == D.LOCAL_DAY then
      return select(5, D.local_date())
    elseif kind == D.LOCAL_MONTH_DAY then
      return select(4, D.local_date())
    end
    return (D.period(kind))
  end

  --- Advanced: The id of the current period of `kind` ("day", "week", "month", "local_day": the PC's local date, or "local_month_day": its month * 100 + day), kept from the daily feed: the game is asked only at the first call of this VM, then the feed brings each change. Call only from OnInit, Step or another callback.
  function D.current(kind)
    local k = local_kind(kind) or kind_of(kind)
    if k == nil then
      return nil
    end
    if not listen() or waiting then
      return asked(k)                -- nothing kept while no feed comes (until the commands answer: nil anyway)
    end
    if D.last[k] == nil then
      local id = asked(k)
      if id ~= nil then
        keep(k, id)
      end
    end
    return D.last[k]
  end

  --- Internal: Calls fn(newId, oldId, kind) when the period of `kind` changes ("local_day" / "local_month_day": the PC's local date), told by the daily feed; with `first`, also once with the first id this VM knows (oldId nil; at once when it is known already). The same `id` replaces the handler. Answers true, or false, why. Call only from OnInit, Step or another callback.
  function D.on(kind, fn, id, first)
    local k = local_kind(kind) or kind_of(kind)
    if k == nil or type(fn) ~= "function" then
      return false, "a known period and a function expected"
    end
    if not listen() then
      return false, "the daily feed does not reach this script"
    end
    local list = D.handlers[k] or {}
    D.handlers[k] = list
    local h
    if id ~= nil then
      for i = 1, #list do
        if list[i].id == id then
          h = list[i]
          h.fn, h.first = fn, first == true
        end
      end
    end
    if h == nil then
      h = { id = id, fn = fn, first = first == true }
      list[#list + 1] = h
    end
    if h.first and D.last[k] ~= nil then
      call(k, h, D.last[k], nil)
    end
    return true
  end
end
