-- Bank fill (test aid of docs/framework/capacity.md §5, [config.debug] bank_fill_slot): with the Player Bank of that save
-- slot open, copies of the club's own players join until the bank has no free place left. It writes the game in memory:
-- the slot must be a copy made for the test. Off (0): nothing runs.
if VRFW.host ~= nil and VRFW.host.script() ~= nil and VRFW.bank_fill == nil then
  local F = {
    SLOT = "debug.bank_fill_slot", -- the save slot to fill (0 = none)
    PER_STEP = 25,                 -- players added in one step of the menu
    LOG_EVERY = 1000,
    LEVEL = 1,
    ACTIVE_SLOT = VRFW.commands.VRFW_SLOT_ACTIVE,
    OWNER = "VRFW.bank_fill",
  }
  --- Internal: The bank fill of the test slot.
  VRFW.bank_fill = F
  local log = VRFW.logger.new("bank_fill")
  local R = VRFW.recruit
  local slot, params, added, done = nil, nil, 0, false

  local function add(n)
    for _ = 1, n do
      local param = params[added % #params + 1]
      local handle = VRFW.host.command(R.C.ADD_PARTY, param, F.LEVEL, false, false, 0, 0, false, false, false, R.TEAM_SET_BANK, 255, 255,
        R.card_rarity(param), true, true, false, R.SOURCE, false, false, 0)
      if type(handle) ~= "number" or handle == 0 then
        return false
      end
      added = added + 1
      if added % F.LOG_EVERY == 0 then
        log(added, "player(s) added, the last one", string.format("0x%08X", handle % 0x100000000))
      end
    end
    return true
  end

  local function step()
    if slot == nil then -- read at the first step: no Lua command answers while the menu's chunk loads
      slot = VRFW.host.config("VRFW", F.SLOT, "number")
      done = slot <= 0
      if done then
        return
      end
    end
    if params == nil then
      if VRFW.host.command(F.ACTIVE_SLOT) ~= slot then
        done = true
        log("off: the slot in play is not", slot)
        return
      end
      params = {}
      for _, player in ipairs(R.roster() or {}) do
        params[#params + 1] = player.param
      end
    end
    local free = VRFW.host.command(R.C.BANK_FREE)
    if type(free) ~= "number" or #params == 0 then
      done = true
      log("off: the club or its free places are not readable")
    elseif free <= 0 or not add(math.min(free, F.PER_STEP)) then
      done = true
      VRFW.host.command(R.C.AFTER_ADD)
      R.refresh()
      log("done:", added, "player(s) added,", free, "free place(s) before the last step; open the bank again to see them")
    end
  end

  VRFW.host.wrap("Step", function(game_step)
    return function(...)
      if not done then
        step()
      end
      return game_step(...)
    end
  end, { id = F.OWNER .. ".step" })
end
