-- vrfw: order = 1025
-- Character effect triggers as data for menus: the effects an `eff_chr_trigger` trigger plays on a character and the
-- bone each hangs on (its row's position kind, `cmd_effect_config` CMD_EFF_POS_KIND_DEF), as the served tables give
-- them (a mod's [[VRFW.EffectCharacterTrigger]] rows included). Answered through CMND_VRFW_CHARA_TRIGGER_EFFECTS; a menu
-- plays them on its 3D model (docs/framework/transform-runtime.md §1.5).

VRFW.chara_trigger_effects = VRFW.chara_trigger_effects or {}

local info, warn = VRFW.logger("chara_trigger_effects")

-- eff_chr_trigger INFO rows (1-based columns): the effect (crc32 of its effect_define name), the position kind, the trigger.
local TRIGGER_ROWS = "EFFECT_CHR_TRIGGER_DEFINE_DEF_INFO"
local COL = { EFFECT = 1, POINT = 6, TRIGGER = 9 }
-- cmd_effect_config: a position kind's id row, then its INFO row (1-based column 3: crc32 of its bone).
local POS_KIND, POS_INFO = "CMD_EFF_POS_KIND_DEF", "CMD_EFF_POS_KIND_DEF_INFO"
local POS_COL_BONE = 3

local function u32(v)
  return math.floor(tonumber(v) or 0) % 4294967296
end

-- trigger -> its { effect, bone } pairs, every trigger of the served tables; nil until the index job ends
local EFFECTS = nil
-- the index is a job from the script's load (the table reads wait on a worker thread there): the first menu that
-- asks found it unread and paid the two reads and the walk in its command (88.8 ms, owner log 2026-12-07 03:18:48)
local INDEX_JOB = "chara_trigger_effects.index"

-- position kind -> bone crc, from cmd_effect_config (an empty table when unreadable)
local function read_bones()
  local bones = {}
  local key = VRFW.table_files.key(VRFW.table_files.CMD_EFFECT_CONFIG .. "_*")
  local ok, entries = pcall(VRFW.table.entries, key, { POS_KIND, POS_INFO }, true)
  if not ok or type(entries) ~= "table" then
    warn("cmd_effect_config not read: " .. tostring(entries))
    return bones
  end
  local at = nil
  for _, e in ipairs(entries) do
    if e.name == POS_KIND then
      at = u32(e[1])
    elseif at ~= nil then
      bones[at] = u32(e[POS_COL_BONE])
      at = nil
    end
  end
  return bones
end

-- The { effect, bone } pairs of every trigger in one walk of eff_chr_trigger, kept only when complete.
local function build_index()
  local bones = read_bones()
  VRFW.job.step()
  local index, triggers = {}, 0
  local key = VRFW.table_files.key(VRFW.table_files.EFF_CHR_TRIGGER .. "_*")
  local ok, rows = pcall(VRFW.table.raw, key, TRIGGER_ROWS, { COL.EFFECT, COL.POINT, COL.TRIGGER })
  if not ok or type(rows) ~= "table" then
    warn("eff_chr_trigger not read: " .. tostring(rows))
  else
    VRFW.job.step()
    for _, row in ipairs(rows) do
      local effect = u32(row[COL.EFFECT])
      if effect ~= 0 then
        local trigger = u32(row[COL.TRIGGER])
        local list = index[trigger]
        if list == nil then
          list = {}
          index[trigger] = list
          triggers = triggers + 1
        end
        list[#list + 1] = { effect = effect, bone = bones[u32(row[COL.POINT])] or 0 }
      end
    end
  end
  EFFECTS = index
  info(string.format("index: %d trigger(s)", triggers))
end

VRFW.job.start(INDEX_JOB, build_index)

-- The { effect, bone } pairs of trigger `trigger` (an empty list for an unknown one).
local function effects_of(trigger)
  if VRFW.job.running(INDEX_JOB) then VRFW.job.finish(INDEX_JOB) end
  if EFFECTS == nil then build_index() end
  return EFFECTS[trigger] or {}
end

--- CMND_VRFW_CHARA_TRIGGER_EFFECTS(trigger) -> n, then effect, bone for each: the effects (crc32 of their effect_define
--- names) the trigger plays on a character and the bone (crc32 of its name, 0 = the character's own place) each hangs on.
function VRFW.chara_trigger_effects.of(trigger)
  local list = effects_of(u32(trigger))
  local out = { #list }
  for _, e in ipairs(list) do
    out[#out + 1] = e.effect
    out[#out + 1] = e.bone
  end
  return table.unpack(out)
end
