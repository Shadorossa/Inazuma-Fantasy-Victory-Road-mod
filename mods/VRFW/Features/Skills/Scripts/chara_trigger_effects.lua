-- vrfw: order = 1025
-- Character effect triggers as data for menus: the effects an `eff_chr_trigger` trigger plays on a character, as the
-- served tables give them (a mod's [[VRFW.EffectCharacterTrigger]] rows included). Answered through
-- CMND_VRFW_CHARA_TRIGGER_EFFECTS; a menu loads them before its 3D model wears the trigger (CMND_VRFW_MODEL_LOOK,
-- docs/framework/transform-runtime.md §1.5).

VRFW.chara_trigger_effects = VRFW.chara_trigger_effects or {}

local info, warn = VRFW.logger("chara_trigger_effects")

-- eff_chr_trigger INFO rows (1-based columns): the effect (crc32 of its effect_define name), the trigger.
local TRIGGER_ROWS = "EFFECT_CHR_TRIGGER_DEFINE_DEF_INFO"
local COL = { EFFECT = 1, TRIGGER = 9 }

local function u32(v)
  return math.floor(tonumber(v) or 0) % 4294967296
end

-- trigger -> its effects, every trigger of the served tables; nil until the index job ends
local EFFECTS = nil
-- the index is a job from the script's load (the table reads wait on a worker thread there): the first menu that
-- asks found it unread and paid the reads and the walk in its command (88.8 ms, owner log 2026-12-07 03:18:48)
local INDEX_JOB = "chara_trigger_effects.index"

-- The effects of every trigger in one walk of eff_chr_trigger, kept only when complete.
local function build_index()
  local index, triggers = {}, 0
  local key = VRFW.table_files.key(VRFW.table_files.EFF_CHR_TRIGGER .. "_*")
  local ok, rows = pcall(VRFW.table.raw, key, TRIGGER_ROWS, { COL.EFFECT, COL.TRIGGER })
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
        list[#list + 1] = effect
      end
    end
  end
  EFFECTS = index
  info(string.format("index: %d trigger(s)", triggers))
end

VRFW.job.start(INDEX_JOB, build_index)

-- The effects of trigger `trigger` (an empty list for an unknown one).
local function effects_of(trigger)
  if VRFW.job.running(INDEX_JOB) then VRFW.job.finish(INDEX_JOB) end
  if EFFECTS == nil then build_index() end
  return EFFECTS[trigger] or {}
end

--- CMND_VRFW_CHARA_TRIGGER_EFFECTS(trigger) -> n, then each effect (crc32 of its effect_define name) the trigger plays
--- on a character.
function VRFW.chara_trigger_effects.of(trigger)
  local list = effects_of(u32(trigger))
  return #list, table.unpack(list)
end
