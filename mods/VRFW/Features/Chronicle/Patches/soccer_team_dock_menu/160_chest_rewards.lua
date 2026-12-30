-- «Plantilla de equipo» pays the chests a save opened before their reward changed and tells what the player received
-- (owner 2026-12-27, docs/framework/chain-board.md «Rewards of an opened chest that changed»). A mod's migration takes
-- the old paid marks out and sets the store key [config.chest_rewards] key; without it this file reads one saved value
-- per opening of the menu and no board. VRFW.chain.pay marks and gives each reward once, so a full bag or club waits
-- for the next visit (or the chest's own board) and nothing is given twice.
if VRFW.host ~= nil and VRFW.pending_notice ~= nil and VRFW.save ~= nil then
  local C = {
    IN_STORY = VRFW.commands.IN_STORY,
    TEXT = "vrfw_chain_chests_received",  -- {1} = the names of the rewards
  }

  -- One line of this part's log.
  local log = VRFW.logger.new("VRFW chest rewards")

  -- The framework's slot store, where the chain boards keep their paid marks too.
  local saved = VRFW.save.open(VRFW.save.FRAMEWORK)

  -- The value of [config.chest_rewards] `name`, of type `kind`; nil (logged once) when missing.
  local function config(name, kind)
    return VRFW.host.config_or_warn(VRFW.save.FRAMEWORK, "chest_rewards." .. name, kind)
  end

  -- Pays every opened and unpaid chest of every board; answers the names of the rewards given and how many chests wait.
  local function pay_all()
    local CH = VRFW.chain
    local names, waiting = {}, 0
    for i = 0, (tonumber((VRFW.host.command(CH.CMD.COUNT))) or 0) - 1 do
      local board = CH.board(i)
      for _, t in ipairs(board ~= nil and CH.unpaid(board) or {}) do
        local given, why = CH.pay(board, t)
        if given == nil or why ~= nil then
          waiting = waiting + 1
          log("waits:", board.key, board.tiles[t].id, why)
        end
        for _, reward in ipairs(given or {}) do
          local name = CH.reward_name(reward)
          if name == nil then
            log.warn("a reward has no name:", board.key, board.tiles[t].id, reward.kind, reward.id)
          else
            names[#names + 1] = reward.count > 1 and (name .. " ×" .. math.floor(reward.count)) or name
          end
        end
      end
    end
    return names, waiting
  end

  -- Shows `names` in OK windows of at most `per_window` names each.
  local function tell(text, names, per_window)
    for first = 1, #names, per_window do
      local page = table.pack(table.unpack(names, first, math.min(first + per_window - 1, #names)))
      VRFW.question.notice(VRFW.text_fold.fill_template(text, VRFW.question.list(page)))
    end
  end

  -- The waiting notice: 1, its text, the store key and the names per window; 0 when no migration made a chest due.
  local function pending()
    if VRFW.online_play() or VRFW.host.command(C.IN_STORY) == true then
      return 0
    end
    local key, per_window = config("key", "string"), config("names_per_window", "number")
    if key == nil or per_window == nil or saved.get(key, 0) == 0 then
      return 0
    end
    -- the text first: nothing is given that the player is not told about
    local text = VRFW.host.text(C.TEXT)
    if text == "" then
      log.warn("text", C.TEXT, "is missing: the chests are not paid here")
      return 0
    end
    return 1, text, key, math.max(1, math.floor(per_window))
  end

  VRFW.pending_notice.on_open("VRFW.chest_rewards", {
    pending = pending,
    take = function()
      return true
    end,
    open = function(_, text, key, per_window)
      -- cleared before the chests are paid: their automatic save carries it
      saved.set(key, 0)
      local names, waiting = pay_all()
      if waiting > 0 then
        saved.set(key, 1)
      end
      log("received", #names, "reward(s),", waiting, "chest(s) wait")
      if #names == 0 then
        return nil
      end
      return function() tell(text, names, per_window) end
    end,
    log = log,
  })
end
