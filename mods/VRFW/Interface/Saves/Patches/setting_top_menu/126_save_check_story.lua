-- Internal: VRFW > save check, story (docs/framework/save-check.md §3.1): when the selector's save 1 holds the finished
-- story, the save being played gets every flag of the finished story it lacks (the story-complete start's data,
-- VRFW.story.data(): flags, byte flags, story matches, obtained items, the phase, the story-finished flag last). Never
-- the story roster's players. Runs from the «Revisar errores» row only. No engine call at load time.

VRFW.save_check = VRFW.save_check or {}
local S = VRFW.save_check

--- Internal: command hashes of the story check.
S.STORY = {
  COPY_BEGIN = VRFW.commands.VRFW_STORY_COPY_BEGIN,      -- () -> ok, why, source slot, source saved phase
  END_ = VRFW.commands.VRFW_STORY_START_END,             -- () -> Steam requests dropped
  PHASE = VRFW.commands.VRFW_STORY_SET_PHASE,            -- (chapter, sub) -> old, new
  ITEM_GOT = VRFW.commands.VRFW_STORY_SET_ITEM_GOT,      -- (catalog) -> ok, changed
  GET_BIT = VRFW.commands.GET_GLOBAL_BIT_FLAG,
  SET_BIT = VRFW.commands.SET_GLOBAL_BIT_FLAG,
  GET_BYTE = VRFW.commands.GET_GLOBAL_BYTE_FLAG,
  SET_BYTE = VRFW.commands.SET_GLOBAL_BYTE_FLAG,
  GET_GAME = VRFW.commands.GET_SOCCER_GAME_CLEAR_FLAG,   -- (game, difficulty) -> won
  SET_GAME = VRFW.commands.SET_SOCCER_GAME_CLEAR_BIT_FLAG, -- (game, difficulty, on)
  -- the difficulty the story-complete start records a story match at (ss_title_apply.lua)
  STORY_DIFFICULTY = 1,
}

-- A global bit flag set to `on` when it differs; answers 1 when it changed.
local function bit_to(flag, on)
  local C = S.STORY
  if (VRFW.host.command(C.GET_BIT, flag) == true) == on then
    return 0
  end
  funcLuaCommand(C.SET_BIT, flag, on)
  return 1
end

-- The finished story's state on the save being played; answers how many values changed.
local function copy_finished(d)
  local C = S.STORY
  local n = 0
  for i = 1, #d.BITS - 1 do               -- the last entry (the story-finished flag) is set at the very end
    n = n + bit_to(d.BITS[i], true)
  end
  for _, h in ipairs(d.BITS_OFF or {}) do
    n = n + bit_to(h, false)
  end
  for _, b in ipairs(d.BYTES or {}) do
    if (tonumber(VRFW.host.command(C.GET_BYTE, b[1])) or 0) < b[2] then
      funcLuaCommand(C.SET_BYTE, b[1], b[2])
      n = n + 1
    end
  end
  for _, g in ipairs(d.GAMES or {}) do
    if VRFW.host.command(C.GET_GAME, g, C.STORY_DIFFICULTY) ~= true then
      funcLuaCommand(C.SET_GAME, g, C.STORY_DIFFICULTY, true)
      n = n + 1
    end
  end
  for _, catalog in ipairs(d.OBTAINED or {}) do
    local _, changed = VRFW.host.command(C.ITEM_GOT, catalog)
    if changed == true then
      n = n + 1
    end
  end
  local old, new = VRFW.host.command(C.PHASE, d.PHASE[1], d.PHASE[2])
  if type(new) == "number" and new ~= 0 and new ~= old then
    n = n + 1
  end
  S.log("story: phase", tostring(old), "->", tostring(new))
  return n + bit_to(d.BITS[#d.BITS], true)
end

--- Internal: the story check: answers { count, log }.
function S.story()
  local d = VRFW.story ~= nil and VRFW.story.data() or nil
  if d == nil then
    return {count = 0, log = "no story data (CMND_VRFW_STORY_START_DATA): nothing checked"}
  end
  local ok, why, source, phase = VRFW.host.command(S.STORY.COPY_BEGIN)
  if ok ~= true then
    local pending = why == "source_unfinished" and "; PENDING: the story of save " .. tostring(source)
      .. " is not finished (saved phase " .. tostring(phase) .. "): only a finished story is copied" or ""
    return {count = 0, log = "not copied (" .. tostring(why) .. ")" .. pending}
  end
  local done, n = pcall(copy_finished, d)
  local dropped = VRFW.host.command(S.STORY.END_)
  if not done then
    error(n, 0)
  end
  return {count = n, log = string.format("finished story of save %s (phase %s): %d value(s) set, Steam requests dropped %s",
    tostring(source), tostring(phase), n, tostring(dropped))}
end
