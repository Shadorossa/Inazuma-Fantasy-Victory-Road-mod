-- The level-up banner: the move's own title reopened in the match, with the new level taken once by the title's script.

local S = require("hissatsu_levels/settings")

local _, _, err = VRFW.logger("VictoryRoadDeluxe.hissatsu_levels")

local M = {}

local OPEN_TELOP = "VictoryRoadDeluxe.OpenSkillTelop"
local ID_BUFFER, BUFFER_BYTES = "VictoryRoadDeluxe.id", 8

local pending = {}   -- { { skill, grade, at } } oldest first
local opens = true
local id_buffer = nil

-- drops the banners older than the banner time
local function prune(now)
  local keep = {}
  for _, p in ipairs(pending) do
    if now - p.at <= S.banner_ms then keep[#keep + 1] = p end
  end
  pending = keep
end

-- queues the banner of a move, replacing an older one of the same move
local function push(skill, grade)
  local now = VRFW.now_ms()
  prune(now)
  for i = #pending, 1, -1 do
    if pending[i].skill == skill then table.remove(pending, i) end
  end
  if #pending >= S.banner_queue then table.remove(pending, 1) end
  pending[#pending + 1] = { skill = skill, grade = grade, at = now }
end

--- The grade of the pending banner of move `skill`, taken once; nil when none waits.
function M.take(skill)
  prune(VRFW.now_ms())
  for i, p in ipairs(pending) do
    if p.skill == skill then
      table.remove(pending, i)
      return p.grade
    end
  end
  return nil
end

--- Opens the banner of move `skill` at `grade`; answers a log note.
function M.show(skill, grade)
  if not (S.banner and opens) then return "" end
  push(skill, grade)
  id_buffer = id_buffer or VRFW.memory.buffer(ID_BUFFER, BUFFER_BYTES)
  VRFW.memory.write("u32", id_buffer, skill)
  local ok, e = pcall(VRFW.call, OPEN_TELOP, id_buffer)
  if ok then return ", banner opened" end
  err("the move title did not open (" .. tostring(e) .. "): level-up banners off")
  opens = false
  return ", banner failed"
end

return M
