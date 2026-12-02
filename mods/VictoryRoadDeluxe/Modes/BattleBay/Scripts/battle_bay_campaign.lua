-- Victory Road Deluxe, Battle Bay part: the Campaign start. When the Campaign's start button is decided, the seven rivals are
-- drawn from every unlocked team of the enjoy-mode team table (every page of the grid, not only the shown one): the first
-- rival goes into the grid for the game's own start, the other six into the session block right after it. The difficulty
-- window is skipped when an active mod owns the difficulty (CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_*).
VictoryRoadDeluxe = VictoryRoadDeluxe or {}

local Grid = require "lib/battle_bay/grid"
local Pool = require "lib/battle_bay/campaign_pool"

local info, warn = VRFW.logger("VictoryRoadDeluxe.BattleBayCampaign")

-- A fixed seed for the rival draw (0 = a new draw per Campaign).
local SEED = VRFW.config("campaign.seed", 0)
-- The game's difficulty window has four levels, index 0-3.
local DIFFICULTY_LEVELS = 4
-- The state keys of the mods that own the difficulty, in order: the first one set holds the index.
local DIFFICULTY_STATES = VRFW.config("difficulty.owner_states", {})

-- The grid prepared by the last Campaign start, put back after the game's own start ran.
local prepared = nil
-- The Campaign's grid the player last decided a team on (the difficulty start decides on it).
local campaign_grid = nil
-- The Campaign starts drawn this session (a word of each draw).
local draws = 0

-- `count` rivals from `pool` in a shuffled order, the pool repeated when it is smaller.
local function draw_rivals(pool, count, rng)
  local shuffled = {}
  for index, team in ipairs(pool) do
    shuffled[index] = team
  end
  rng:shuffle(shuffled)
  local rivals = {}
  for index = 0, count - 1 do
    rivals[#rivals + 1] = shuffled[index % #shuffled + 1]
  end
  return rivals
end

-- Writes the grid slots `grid` back into `menu`.
local function restore_grid(menu, grid)
  for index, saved in ipairs(grid) do
    local slot = Grid.slot(menu, index - 1)
    if slot then
      pcall(function()
        slot.Team = saved.team
        slot.Unlocked = saved.unlocked_byte
      end)
    end
  end
end

-- The generator of one Campaign draw for `player` on `menu`.
local function draw_rng(menu, player)
  draws = draws + 1
  if SEED ~= 0 then
    return VRFW.random("VictoryRoadDeluxe.BattleBayCampaign", { SEED, player })
  end
  -- a menu draw, not match play: the clock makes each Campaign differ
  local words = { menu, draws, player, VRFW.now_ms() }
  return VRFW.random("VictoryRoadDeluxe.BattleBayCampaign", words)
end

-- Puts the first rival into a slot beside the cursor and locks every other slot, so the game's own start draws it.
local function seat_first_rival(menu, cursor, rival)
  local carrier = cursor == 0 and 1 or 0
  for index = 0, Grid.SLOTS - 1 do
    local slot = index ~= cursor and Grid.slot(menu, index)
    if slot then
      pcall(function()
        if index == carrier then
          slot.Team = rival
          slot.Unlocked = 1
        else
          slot.Unlocked = 0
        end
      end)
    end
  end
end

-- The pre-phase of a decide of the Campaign's start button on `menu`: the draw, or nil (the game draws from the shown page).
local function prepare(menu, layer_pointer)
  if Grid.decided_layer(layer_pointer) ~= Grid.CAMPAIGN_START_BUTTON or not Grid.is_campaign(menu) then
    return nil
  end
  if Pool.tournament_armed() then
    return nil
  end
  local start, why = Pool.at_start(menu)
  if not start then
    warn(why .. ": the game's own Campaign draw")
    return nil
  end
  local cursor, grid, player, pool, counts = start.cursor, start.grid, start.player, start.pool, start.counts
  if #pool < Grid.RIVALS then
    warn("only " .. #pool .. " candidate(s): the seven matches repeat rivals")
  end
  local rivals = draw_rivals(pool, Grid.RIVALS, draw_rng(menu, player))
  seat_first_rival(menu, cursor, rivals[1])
  info(string.format("start, player %s (slot %d), pool %d teams of every page (%d enjoy rows; %d version(s) of the player's "
    .. "club left out; %d locked; rows without condition %d, %d under the unlock rule; conditioned unlocked %d / locked %d)",
    VRFW.ids.hex_text(player), cursor, #pool, counts.rows, counts.versions, counts.locked, counts.free, counts.rule, counts.holds,
    counts.fails))
  return { menu = menu, grid = grid, rivals = rivals, player = player, pool = #pool }
end

-- The post-phase: the grid back as it was and rivals 2-7 written after the game's own start wrote rival 1.
local function finish(draw)
  restore_grid(draw.menu, draw.grid)
  local session = Grid.session()
  local view = session and VRFW.memory.struct("BattleBaySession", session)
  if not view then
    warn("session block not readable: rivals 2-7 left as the game wrote them")
    return
  end
  local written = {}
  for index = 1, Grid.RIVALS do
    written[index] = VRFW.memory.read("u32", Grid.rival_address(session, index))
    if written[index] == nil then
      return
    end
  end
  local others_empty = true
  for index = 2, Grid.RIVALS do
    others_empty = others_empty and written[index] == 0
  end
  if view.Player ~= draw.player or written[1] ~= draw.rivals[1] or not others_empty then
    info(string.format("not started by this decide (player %s, rival 1 %s): nothing written", VRFW.ids.hex_text(view.Player or 0),
      VRFW.ids.hex_text(written[1])))
    return
  end
  local names = { VRFW.ids.hex_text(draw.rivals[1]) }
  for index = 2, Grid.RIVALS do
    VRFW.memory.write("u32", Grid.rival_address(session, index), draw.rivals[index])
    names[index] = VRFW.ids.hex_text(draw.rivals[index])
  end
  info(string.format("rivals (%d candidates): %s; match 1 request: game %s, difficulty %d", draw.pool, table.concat(names, ", "),
    VRFW.ids.hex_text(view.Game or 0), view.Difficulty or 0))
end

-- The pre-phase of every decide on the grid; an answer to the hook or nil.
local function decide_pre(menu, layer_pointer)
  if Grid.decided_layer(layer_pointer) == Grid.GRID_LAYER and Grid.is_campaign(menu) then
    campaign_grid = menu
  end
  if prepared and prepared.menu == menu then
    restore_grid(menu, prepared.grid)
  end
  prepared = nil
  local ok, draw = pcall(prepare, menu, layer_pointer)
  if not ok then
    warn("pre-phase failed (" .. tostring(draw) .. "): the game's own Campaign draw")
    return nil
  end
  prepared = draw
  return nil
end

-- The post-phase of a decide on `menu`.
local function decide_post(menu)
  local draw = prepared
  prepared = nil
  if not draw or draw.menu ~= menu then
    return nil
  end
  local ok, why = pcall(finish, draw)
  if not ok then
    warn("post-phase failed: " .. tostring(why))
    pcall(restore_grid, draw.menu, draw.grid)
  end
  return nil
end

VRFW.on("hook:BattleBayDecide", function(ev)
  return decide_pre(ev.args[1], ev.args[2])
end)

VRFW.on("hook:BattleBayDecide:post", function(ev)
  return decide_post(ev.args[1])
end)

-- Warned once per state key whose value is not a difficulty index.
local bad_difficulty = {}

-- The difficulty index an active mod owns, and its state key; nil when none does.
local function owned_difficulty()
  for _, key in ipairs(type(DIFFICULTY_STATES) == "table" and DIFFICULTY_STATES or {}) do
    local ok, value = pcall(VRFW.state.get, key)
    value = ok and tonumber(value) or nil
    if value ~= nil then
      value = math.floor(value)
      if value >= 0 and value < DIFFICULTY_LEVELS then
        return value, key
      end
      if not bad_difficulty[key] then
        bad_difficulty[key] = true
        warn(string.format("difficulty: state %s = %d is not a difficulty index (0-%d): ignored", key, value, DIFFICULTY_LEVELS - 1))
      end
    end
  end
  return nil
end

-- The difficulty owner last logged.
local difficulty_shown = nil

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_OWNED -> the owned difficulty index, -1 when the player picks it.
function VictoryRoadDeluxe.BattleBayOwnedDifficulty()
  local ok, index, key = pcall(owned_difficulty)
  if not ok then
    warn("difficulty: owner check failed: " .. tostring(index))
    return -1
  end
  local shown = index and (key .. "=" .. index) or "none"
  if shown ~= difficulty_shown then
    difficulty_shown = shown
    if index then
      info(string.format("difficulty: owned by state %s, index %d for every Battle Bay match, no difficulty asked", key, index))
    else
      info("difficulty: no mod owns it ([config.difficulty] owner_states): the player picks it")
    end
  end
  return index or -1
end

-- Starts the Campaign on the last decided Campaign grid without the difficulty window; true when started.
local function start_without_difficulty()
  local index = owned_difficulty()
  if index == nil then
    warn("difficulty start: no mod owns the difficulty: nothing started")
    return false
  end
  local menu = campaign_grid
  campaign_grid = nil
  if not menu or not Grid.is_campaign(menu) then
    warn("difficulty start: no Campaign grid decided: nothing started")
    return false
  end
  local button = VRFW.memory.buffer("battle_bay_campaign_start", 4)
  if not button or not VRFW.memory.write("u32", button, Grid.CAMPAIGN_START_BUTTON) then
    warn("difficulty start: button buffer not writable: nothing started")
    return false
  end
  -- the menu's own Decide: every script's BattleBayDecide handlers run (the Tournament's start among them), this one's too
  local ok, why = Grid.decide(menu, button, 0)
  if not ok then
    warn("difficulty start: the game's start failed: " .. tostring(why))
    return false
  end
  info("difficulty start: the Campaign started without the difficulty window, difficulty index " .. index)
  return true
end

-- CMND_VICTORYROADDELUXE_BATTLE_BAY_DIFFICULTY_START -> true when the Campaign started, false when nothing started.
function VictoryRoadDeluxe.BattleBayStartWithoutDifficulty()
  local ok, started = pcall(start_without_difficulty)
  if not ok then
    warn("difficulty start failed: " .. tostring(started))
    return false
  end
  return started == true
end
