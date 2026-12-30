-- vrfw: order = 910
-- VRFW's scripts of Modes Story: `order` keeps the framework's one dispatch order over all its script folders (the former
-- Framework/Scripts name order, docs/internal/scripts.md).
-- Story sequences (type VRFW.Story.Sequence, docs/framework/story-sequence.md): every active mod's sequences, read
-- once per session and checked; the menu part VRFW.story_sequence (Features/Story/Patches/all/088_story_sequence.lua) asks
-- for one by key (CMND_VRFW_STORY_SEQUENCE_GET) and plays its steps. The progress is not here: it is a per-slot save
-- value of the declaring mod, kept by the menu part.
VRFW.story_sequences = VRFW.story_sequences or {}
local Sequences = VRFW.story_sequences

local info, warn = VRFW.logger("VRFW.StorySequence")

local TYPE = "VRFW.Story.Sequence"
local ENTRY = "Sequence"
local KINDS = { talk = true, movie = true, match = true, reward = true }

local SEQUENCES = nil   -- key <mod>.<id> -> sequence, read once per session

-- `name` as a key of mod `mod`: kept when it already names a mod (`<mod>.<name>`)
local function own_key(mod, name)
  name = tostring(name or "")
  if name == "" or name:find(".", 1, true) then return name end
  return mod .. "." .. name
end

-- one step of a sequence as the player reads it, or nil and why (a bad step refuses the whole sequence: a story with
-- a hole must not be played)
local function step_of(mod, chain, record, n)
  local kind = tostring(record.kind or "")
  if not KINDS[kind] then return nil, string.format("step %d: kind `%s` (talk, movie, match or reward)", n, kind) end
  local step = { kind = kind }
  if kind == "talk" then
    if type(record.talk) ~= "string" or record.talk == "" then return nil, string.format("step %d: a talk step needs `talk`", n) end
    step.talk = own_key(mod, record.talk)
    return step
  end
  if kind == "movie" then
    if type(record.movie) ~= "string" or record.movie == "" then return nil, string.format("step %d: a movie step needs `movie`", n) end
    step.movie = record.movie
    return step
  end
  if chain == "" then return nil, string.format("step %d: a %s step needs the sequence's `chain`", n, kind) end
  if type(record.tile) ~= "string" or record.tile == "" then return nil, string.format("step %d: a %s step needs `tile`", n, kind) end
  step.tile = record.tile
  if kind == "match" then
    step.cleared_on_play = record.cleared_on_play == true
    step.level_sync = record.level_sync == true
    step.guests = {}
    for k, card in ipairs(type(record.guests) == "table" and record.guests or {}) do
      step.guests[k] = VRFW.ids.unsigned(card)
    end
  end
  return step
end

-- a sequence record as the player reads it, or nil and why
local function sequence_of(file, record)
  local mod = tostring(file.mod)
  if type(record.id) ~= "string" or record.id == "" then return nil, "a sequence needs `id`" end
  local chain = own_key(mod, record.chain)
  local seq = { key = mod .. "." .. record.id, mod = mod, chain = chain, friendly = tostring(record.friendly or ""),
                steps = {} }
  local has_match = false
  for n, r in ipairs(type(record.step) == "table" and record.step or {}) do
    local step, why = step_of(mod, chain, r, n)
    if step == nil then return nil, why end
    has_match = has_match or step.kind == "match"
    seq.steps[n] = step
  end
  if #seq.steps == 0 then return nil, "no [[add.step]]" end
  if has_match and seq.friendly == "" then return nil, "match steps need the sequence's `friendly`" end
  return seq
end

local function load_all()
  if SEQUENCES ~= nil then return SEQUENCES end
  SEQUENCES = {}
  local schema, why = VRFW.declarations.schema(TYPE)
  local ok, files = pcall(VRFW.files.declarations, TYPE)
  if not schema or not ok or type(files) ~= "table" then
    warn("the story sequences could not be read (" .. tostring(schema and files or why) .. "): none")
    return SEQUENCES
  end
  local count = 0
  for _, file in ipairs(files) do
    local where = string.format("mods/%s/%s", tostring(file.mod), tostring(file.file))
    for _, record in ipairs(VRFW.declarations.records(schema, file, ENTRY) or {}) do
      local seq, bad = sequence_of(file, record)
      if seq == nil then
        warn(string.format("%s: sequence %s: %s: left out", where, tostring(record.id), bad))
      elseif SEQUENCES[seq.key] ~= nil then
        warn(string.format("%s: sequence %s is declared twice: the first one is kept", where, seq.key))
      else
        SEQUENCES[seq.key] = seq
        count = count + 1
      end
    end
  end
  info(string.format("%d story sequence(s)", count))
  return SEQUENCES
end

--- Advanced: CMND_VRFW_STORY_SEQUENCE_GET(key): the sequence `<mod>.<id>` ({ key, mod, chain, friendly, steps =
--- { { kind, talk | movie | tile, cleared_on_play, guests, level_sync } } }), or nil and why.
function Sequences.by_key(key)
  local seq = load_all()[tostring(key or "")]
  if seq == nil then return nil, "no story sequence " .. tostring(key) end
  return seq
end
