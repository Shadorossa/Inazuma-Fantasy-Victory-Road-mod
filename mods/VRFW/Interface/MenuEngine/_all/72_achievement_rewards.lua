-- lua_patch.scope: used
-- achievement_engine: the ACHIEVEMENT REWARDS, UNLOCKS AND NOTICES (docs/framework/achievements.md §2b, §2c): the first step of a menu of VRFW's [config.recruit] obtained_menus turns on the global bit flags the earned achievements unlock, gives the items of every achievement earned and not paid yet in the save slot (once each), then one OK window names the achievements earned since the last notice and one tells how many rewards were given. Defines functions only: no engine call at load time.
if VRFW.achievement_rewards == nil and VRFW.recruit ~= nil then
  local M = {
    PENDING = VRFW.commands.VRFW_ACHIEVEMENT_REWARDS,    -- () -> { { key, item, count, name } }: earned, not paid
    PAID = VRFW.commands.VRFW_ACHIEVEMENT_REWARDED,      -- (key, item name): given, never again
    NEWS = VRFW.commands.VRFW_ACHIEVEMENT_NEWS,          -- () -> { { key, title } }: earned, notice not shown yet
    NOTICED = VRFW.commands.VRFW_ACHIEVEMENT_NOTICED,    -- (key): its notice was shown, never again
    UNLOCKS = VRFW.commands.VRFW_ACHIEVEMENT_UNLOCKS,    -- Returns the names of the flags that the earned achievements turn on.
    GET_FLAG = VRFW.commands.GET_GLOBAL_BIT_FLAG,        -- Takes a flag and returns whether the global bit flag is on.
    SET_FLAG = VRFW.commands.SET_GLOBAL_BIT_FLAG,        -- (flag, on): sets the global bit flag
    CONFIG_GET = VRFW.commands.VRFW_CONFIG_GET,          -- (mod, path) -> the values of VRFW's [config.recruit] obtained_menus
    TEXT_GET = VRFW.commands.TEXT_GET,
    IN_STORY = VRFW.recruit.C.IN_STORY,
    TEXT_PAID = "vrfw_achievement_rewards_paid",         -- {n} = the rewards given
    TEXT_EARNED_ONE = "vrfw_achievement_earned_one",     -- {title} = the achievement's name
    TEXT_EARNED_MANY = "vrfw_achievement_earned_many",   -- {n} = the achievements earned
  }
  --- Advanced: Namespace: the items achievements give, paid on a menu where a grant and the autosave are safe.
  VRFW.achievement_rewards = M

  local script = type(VRFW.patch) == "table" and VRFW.patch.script or nil
  local stem = type(script) == "string" and script:gsub("_%d+%.%d+%.%d+[%.%d]*$", "") or nil

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("achievement_rewards")
    logger(...)
  end

  -- Gives one pending reward: an item when the bag has room (VRFW.recruit.give), a player card when the bank has a free
  -- place (VRFW.recruit.sign at the reward's level; a card the club already holds counts as given). True = given.
  local function give(r)
    if r.card == nil then
      return VRFW.recruit.give(r.item, r.count)
    end
    local hdl, why = VRFW.recruit.sign(r.card, r.level)
    return hdl ~= nil or why == "owned"
  end

  --- Internal: Gives every reward the bag and the bank have room for; answers how many were given. Call: in a handler.
  function M.pay()
    local list = VRFW.host.command(M.PENDING)
    local given = 0
    for _, r in ipairs(type(list) == "table" and list or {}) do
      if give(r) then
        VRFW.host.command(M.PAID, r.key, r.name)
        given = given + 1
        log("given", r.key, r.name, r.count or ("level " .. tostring(r.level)))
      else
        log("no room now", r.key, r.name, r.count)   -- stays waiting for the next visit
      end
    end
    return given
  end

  --- Internal: Turns on every global bit flag an earned achievement unlocks that is still off; answers how many it turned
  --- on. Call: in a handler.
  function M.unlock()
    local turned, names = 0, VRFW.host.command(M.UNLOCKS)
    for _, name in ipairs(type(names) == "table" and names or {}) do
      local flag = VRFW.crc32(name)
      if VRFW.host.command(M.GET_FLAG, flag) ~= true then
        VRFW.host.command(M.SET_FLAG, flag, true)
        turned = turned + 1
        log("unlocked", name)
      end
    end
    return turned
  end

  -- The text of menu_text row `id` with `{name}` = value for each pair of `values`.
  local function text_of(id, values)
    local text = VRFW.host.command(M.TEXT_GET, VRFW.crc32(id))
    text = type(text) == "string" and text or ""
    for name, value in pairs(values) do
      text = text:gsub("{" .. name .. "}", function() return tostring(value) end)
    end
    return text
  end

  --- Internal: The notice of the achievements earned since the last one ({ { key, title } }): one window naming the
  --- achievement, or saying how many were earned; nil when none waits. Call: in a handler.
  function M.news_text(news)
    if type(news) ~= "table" or #news == 0 then return nil end
    if #news == 1 then
      return text_of(M.TEXT_EARNED_ONE, { title = text_of(news[1].title, {}) })
    end
    return text_of(M.TEXT_EARNED_MANY, { n = #news })
  end

  -- the menus of a loaded save where a grant and the autosave are safe: the same list as the overflow mailbox
  local function pays_here()
    for _, menu in ipairs({ VRFW.host.command(M.CONFIG_GET, "VRFW", "recruit.obtained_menus") }) do
      if menu == stem then
        return true
      end
    end
    return false
  end

  local checked, notice = false, nil
  -- the notice goes on after the game's step, whose results are passed on (no table per frame)
  local function after_step(...)
    if notice ~= nil then
      local ok, err = coroutine.resume(notice)
      if not ok then
        log(stem, "the notice failed:", tostring(err))
      end
      if not ok or coroutine.status(notice) == "dead" then
        notice = nil
      end
    end
    return ...
  end
  -- frame-calls: pays out once, at the first step of the menu (checked), then steps its notice while it is shown
  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not checked then
        checked = true
        if stem ~= nil and pays_here() and not VRFW.online_play() and VRFW.host.command(M.IN_STORY) ~= true then
          -- the payout first: its rewards list settles the slot's achievements the unlocks and the notice then read
          local ok, given = pcall(M.pay)
          if not ok then
            log(stem, "the payout failed:", tostring(given))
            given = 0
          end
          local unlocked, why = pcall(M.unlock)
          if not unlocked then
            log(stem, "the unlocks failed:", tostring(why))
          end
          local listed, news = pcall(VRFW.host.command, M.NEWS)
          news = listed and type(news) == "table" and news or {}
          local earned_text = M.news_text(news)
          local paid_text = given > 0 and text_of(M.TEXT_PAID, { n = given }) or nil
          if earned_text ~= nil or paid_text ~= nil then
            notice = coroutine.create(function()
              if earned_text ~= nil then
                VRFW.question.notice(earned_text)
                for _, n in ipairs(news) do VRFW.host.command(M.NOTICED, n.key) end
              end
              if paid_text ~= nil then VRFW.question.notice(paid_text) end
            end)
          end
        end
      end
      return after_step(game_step(...))
    end
  end, { id = "VRFW.achievement_rewards.visit" })
end
