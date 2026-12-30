-- lua_patch.scope: used
-- menu_engine: STAND-IN RIVALS (docs/framework/stand-in-rival.md): the free-match games whose rival slot team plays as a
-- drawn team. The script (Features/Docks/Scripts/stand_in_rivals.lua) puts the draw on the slot team at the match request, whatever
-- menu books it; the free-match list puts the slot team back, gives the reward of a beaten period and shows the guide
-- line (soccer_vs_cpu_list_menu/150_stand_in_rival.lua). Defines functions only: no engine call at load time.
if VRFW.stand_in_rival == nil then
  local C = {
    RULES = VRFW.commands.VRFW_STAND_IN_RIVALS,          -- () -> the declared rules
    PICK = VRFW.commands.VRFW_STAND_IN_RIVAL_PICK,       -- (key, period) -> the period's draw
    BYSTANDERS = VRFW.commands.VRFW_STAND_IN_RIVAL_BYSTANDERS,   -- (key, count) -> teams of the pool at random
    PAID = VRFW.commands.VRFW_STAND_IN_RIVAL_PAID,       -- (key, period) -> true: the reward is given
    RESTORE = VRFW.commands.VRFW_TEAM_STAND_IN_RESTORE,  -- (slot team) -> true, teams
  }

  local M = { rules_cache = nil }
  --- Advanced: Namespace: the stand-in rivals of the free-match list (rules, draws, rewards).
  VRFW.stand_in_rival = M

  local logger
  local function log(...)
    logger = logger or VRFW.logger.new("stand_in_rival")
    logger(...)
  end

  --- Internal: The declared rules (asked once per VM); {} when none. Call: in a handler.
  function M.rules()
    if M.rules_cache == nil then
      local list = VRFW.host.command(C.RULES)
      M.rules_cache = type(list) == "table" and list or {}
    end
    return M.rules_cache
  end

  --- Internal: The rule whose `field` (game, slot) is `id`, else nil. Call: in a handler.
  function M.rule_by(field, id)
    if type(id) ~= "number" then return nil end
    id = id % 4294967296
    for _, r in ipairs(M.rules()) do
      if r[field] == id then return r end
    end
    return nil
  end

  --- Internal: The rule's current period id, then the time left in it as seconds, whole hours and the minutes left over
  --- (0 and no time for a rule that never refreshes); nil when the period is not readable.
  function M.period(r)
    if r.refresh == nil then return 0, nil end
    local id, secs, _, hours, minutes = VRFW.daily.period(r.refresh)
    return id, secs, hours, minutes
  end

  --- Internal: The rule's draw for its current period (see CMND_VRFW_STAND_IN_RIVAL_PICK), and the period; nil when not readable. Call: in a handler.
  function M.pick(r)
    local period = M.period(r)
    if period == nil then return nil end
    local got = VRFW.host.command(C.PICK, r.key, period)
    if type(got) ~= "table" then
      log(r.key, "no answer for period", period)
      return nil
    end
    return got, period
  end

  --- Internal: The people a menu scene shows for team `team`, at most `most`, as VRFW.menu_scene_team_people answers them:
  --- for the slot team of a hide_players rule, a player each of as many teams of its pool, in their teams' kits, others at
  --- every call, so nothing tells who the rival is; nil for any other team. Call: in a handler.
  function M.bystanders(team, most)
    local r = M.rule_by("slot", team)
    if r == nil or r.hide_players ~= true then return nil end
    local people, seen = {}, {}
    for _, at in ipairs(VRFW.host.command(C.BYSTANDERS, r.key, most) or {}) do
      local players = VRFW.menu_scene_team_people(at.team, VRFW.team_slots().STARTER_COUNT)
      local text = #players > 0 and players[at.roll % #players + 1] or nil
      local body = text and text:match("^%d+")
      if body ~= nil and not seen[body] then
        seen[body] = true
        people[#people + 1] = text
      end
    end
    return people
  end

  --- Internal: Every slot team back to its own data (the stand-in of the match just played ends). Call: in a handler.
  function M.restore()
    for _, r in ipairs(M.rules()) do VRFW.host.command(C.RESTORE, r.slot) end
  end

  --- Internal: Gives the reward of every rule whose current period is beaten and not paid yet, once. Call: in a handler.
  function M.pay()
    for _, r in ipairs(M.rules()) do
      local got, period = nil, nil
      if (r.reward_count or 0) > 0 then got, period = M.pick(r) end
      if got and (got.reward_count or 0) > 0 and type(got.reward_item) == "number" then
        if VRFW.recruit.give(got.reward_item, got.reward_count) then
          VRFW.host.command(C.PAID, r.key, period)
          log(r.key, "period", period, "reward given:", got.reward_count)
        else
          log(r.key, "period", period, "reward not given now (bag full?), kept for the next visit")
        end
      end
    end
  end
end
