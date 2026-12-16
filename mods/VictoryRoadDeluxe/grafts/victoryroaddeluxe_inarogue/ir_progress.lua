-- Slot 4 always behaves like a save with the story COMPLETED and the whole Chronicle UNLOCKED, whatever slot
local PG = {
  SET_BIT = @crc:CMND_SET_GLOBAL_BIT_FLAG@, GET_BIT = @crc:CMND_GET_GLOBAL_BIT_FLAG@, SET_BYTE = @crc:CMND_SET_GLOBAL_BYTE_FLAG@, GET_BYTE = @crc:CMND_GET_GLOBAL_BYTE_FLAG@,
  SET_GAME_CLEAR = @crc:CMND_SET_SOCCER_GAME_CLEAR_BIT_FLAG@,           -- CMND_SET_SOCCER_GAME_CLEAR_BIT_FLAG (game, difficulty, true)
  GET_GAME_CLEAR = @crc:CMND_GET_SOCCER_GAME_CLEAR_FLAG@,           -- CMND_GET_SOCCER_GAME_CLEAR_FLAG (game, difficulty)
  SET_CLEAR = @crc:CMND_SET_CHRONICLE_CLEAR_STATUS@, GET_CLEAR = @crc:CMND_GET_CHRONICLE_CLEAR_STATUS@,   -- CMND_{SET,GET}_CHRONICLE_CLEAR_STATUS (sfi[, bool], diff)
  SET_LOCK = @crc:CMND_SET_CHRONICLE_LOCK_STATUS@, GET_LOCK = @crc:CMND_GET_CHRONICLE_LOCK_STATUS@,     -- CMND_{SET,GET}_CHRONICLE_LOCK_STATUS (sfi[, bool], diff)
  DIFFS = {1, 2, 3, 4, 10, 11},         -- bits 1..6 of a Chronicle status byte
}

-- Reads the progress data.
local PROGRESS_DATA = @crc:CMND_VICTORYROADDELUXE_INAROGUE_RL_PROGRESS_DATA@   -- () -> STORY_EXTRA, CHRON_BITS, CHRON_BYTES, CHRON, HELP
local PROGRESS_TRIES = 30
local progress_data = nil

local function ProgressData()
  for _ = 1, PROGRESS_TRIES do
    if progress_data == nil then
      local d = Call(PROGRESS_DATA)
      if type(d) == "table" then
        progress_data = d
      end
    end
    local story = VRFW.story ~= nil and VRFW.story.data() or nil
    if story ~= nil and progress_data ~= nil then
      return story, progress_data
    end
    coroutine.yield()
  end
  Log("progress unlock: no data (story", VRFW.story ~= nil and VRFW.story.data() ~= nil, "own", progress_data ~= nil, ")")
  return nil
end

-- Game commands whose names are not known: (help page) -> true once seen; (help page): marks it seen.
IRM.HELP_IS_SEEN, IRM.HELP_MARK_SEEN = 745587751, 1732256399

-- Marks the help_list_config pages as seen (HELP_LIST_INFO, 269 ids = crc32("hlp_NNNN")).
function IRM.MarkHelpsSeen()
  local _, own = ProgressData()
  if own == nil then
    return 0
  end
  local HELP_IDS = own.HELP
  local n = 0
  for i, id in ipairs(HELP_IDS) do
    if Call(IRM.HELP_IS_SEEN, id) == false then
      Call(IRM.HELP_MARK_SEEN, id)
      n = n + 1
    end
    if i % 60 == 0 then
      coroutine.yield()
    end
  end
  if n > 0 then
    Log("retail help pages marked seen", n, "of", #HELP_IDS)
  end
  return n
end

function IRM.UnlockProgress()
  local S, D = ProgressData()
  if S == nil then
    return 0
  end
  local on, off = VRFW.story.complete_flags()
  local n = {story = 0, chron = 0, status = 0}
  local function bits(list, key)
    for i, h in ipairs(list) do
      if Call(PG.GET_BIT, h) ~= true then
        Call(PG.SET_BIT, h, true)
        n[key] = n[key] + 1
      end
      if i % 200 == 0 then
        coroutine.yield()
      end
    end
  end
  local function bytes(list, key)
    for _, b in ipairs(list) do
      if Int(Call(PG.GET_BYTE, b[1])) < b[2] then
        Call(PG.SET_BYTE, b[1], b[2])
        n[key] = n[key] + 1
      end
    end
  end
  -- Collects the matches won.
  local last = on[#on]
  local story = {}
  for i = 1, #on - 1 do
    story[i] = on[i]
  end
  for _, h in ipairs(D.STORY_EXTRA) do
    story[#story + 1] = h
  end
  bits(story, "story")
  for _, h in ipairs(off) do
    if Call(PG.GET_BIT, h) == true then
      Call(PG.SET_BIT, h, false)
      n.story = n.story + 1
    end
  end
  bytes(S.BYTES, "story")
  for _, g in ipairs(S.GAMES) do
    if Call(PG.GET_GAME_CLEAR, g, 1) ~= true then
      Call(PG.SET_GAME_CLEAR, g, 1, true)
      n.story = n.story + 1
    end
  end
  -- Collects the Chronicle bits.
  bits(D.CHRON_BITS, "chron")
  bytes(D.CHRON_BYTES, "chron")
  coroutine.yield()
  for k = 1, #D.CHRON, 2 do
    local sfi, m = D.CHRON[k], D.CHRON[k + 1]
    for bit = 1, 6 do
      local diff = PG.DIFFS[bit]
      if math.floor(m / 2 ^ bit) % 2 == 1 and Call(PG.GET_CLEAR, sfi, diff) ~= true then
        Call(PG.SET_CLEAR, sfi, true, diff)
        n.status = n.status + 1
      end
      if sfi > 0 and Call(PG.GET_LOCK, sfi, diff) == true then
        Call(PG.SET_LOCK, sfi, false, diff)
        n.status = n.status + 1
      end
    end
    if k % 100 == 99 then
      coroutine.yield()
    end
  end
  if Call(PG.GET_BIT, last) ~= true then
    Call(PG.SET_BIT, last, true)
    n.story = n.story + 1
  end
  local total = n.story + n.chron + n.status
  Log("story complete / Chronicle unlocked (data v" .. tostring(S.VERSION) .. "): written story", n.story, "chronicle flags",
      n.chron, "chronicle status bits", n.status, total == 0 and "(all already set)" or "")
  return total
end
