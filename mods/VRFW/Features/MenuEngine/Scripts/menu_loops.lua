-- vrfw: order = 540
-- Menu loops: the declared VRFW.Menu.Loop clips, one winner per aura move and per model (docs/framework/menu-loop.md).

--- Internal: The declared menu loops of the script VM, answered by CMND_VRFW_MENU_LOOP.
VRFW.menu_loops = VRFW.menu_loops or {}

local D = VRFW.declarations

local info, warn = VRFW.logger("menu_loops")

-- The [defaults.<name>] table that gives a declaration its missing clip and pack.
local DEFAULTS = "menu_loop"
-- The mark in `pack` replaced by the declaration's model.
local MODEL_MARK = "{model}"

local BY_AURA = {}   -- aura move id -> { clip = crc32, pack = game path } or { like = aura move id }
local BY_MODEL = {}  -- model character id -> { clip = crc32, pack = game path }

-- A declaration field as trimmed text; nil when it is not text or empty.
local function text_of(v)
  if type(v) ~= "string" then return nil end
  local s = VRFW.strings.trim(v)
  if s == "" then return nil end
  return s
end

-- The [defaults.menu_loop] table of mod `mod`, or an empty table.
local function mod_defaults(mod, cache)
  if cache[mod] == nil then
    local found = D.defaults(DEFAULTS, mod)[1]
    cache[mod] = found and found.data or {}
  end
  return cache[mod]
end

-- The clip name and pack path of declaration `d`, its mod's defaults filling what it leaves out; nil and the reason when one is missing.
local function loop_of(d, cache)
  local like = text_of(d.v.like)
  if like ~= nil then
    return { like = VRFW.ids.unsigned(D.id_of(like)) }
  end
  local defaults = mod_defaults(d.mod, cache)
  local clip = text_of(d.v.clip) or text_of(defaults.clip)
  local pack = text_of(d.v.pack) or text_of(defaults.pack)
  if clip == nil or pack == nil then
    return nil, "no `clip` or `pack` (nor in [defaults." .. DEFAULTS .. "])"
  end
  local model = text_of(d.v.model)
  local at = pack:find(MODEL_MARK, 1, true)
  while at ~= nil do
    if model == nil then
      return nil, "`pack` names " .. MODEL_MARK .. " but there is no `model`"
    end
    pack = pack:sub(1, at - 1) .. model .. pack:sub(at + #MODEL_MARK)
    at = pack:find(MODEL_MARK, at + #model, true)
  end
  return { clip = clip, pack = pack, model = model }
end

-- Puts `loop` of declaration `d` in `won` under `key` unless an earlier one with a higher priority holds it.
local function offer(won, key, name, loop, d, priority)
  local current = won[key]
  if current == nil or priority >= current.priority then
    if current ~= nil then
      warn(string.format("%s: %s was declared by %s: %s wins (priority %d >= %d)", d.key, name, current.key, d.key,
        priority, current.priority))
    end
    won[key] = { loop = loop, priority = priority, key = d.key, name = name }
  else
    warn(string.format("%s: %s stays declared by %s (priority %d > %d)", d.key, name, current.key, current.priority, priority))
  end
end

-- The winning declarations by aura move and by model: the higher `priority`, then the later declaration.
local function winners(decls)
  local auras, models, cache = {}, {}, {}
  for _, d in ipairs(decls) do
    local loop, why = loop_of(d, cache)
    local aura_names = type(d.v.auras) == "table" and d.v.auras or {}
    if loop == nil then
      warn(string.format("%s: %s: left out", d.key, why))
    elseif loop.model == nil and #aura_names == 0 then
      warn(string.format("%s: neither `model` nor `auras`: left out", d.key))
    else
      local priority = math.floor(tonumber(d.v.priority) or 0)
      if loop.model ~= nil then
        offer(models, VRFW.ids.unsigned(D.id_of(loop.model)), "model " .. loop.model, loop, d, priority)
      end
      for _, name in ipairs(aura_names) do
        offer(auras, VRFW.ids.unsigned(D.id_of(name)), "aura " .. tostring(name), loop, d, priority)
      end
    end
  end
  return auras, models
end

-- The answered form of a winning loop: the clip's crc32 and the pack path, or the aura move it plays the loop of.
local function answer(w)
  if w.loop.like ~= nil then
    return { like = w.loop.like }
  end
  return { clip = VRFW.crc32(w.loop.clip), pack = w.loop.pack }
end

local function start()
  local schema, why = D.schema("VRFW.Menu.Loop")
  if not schema then
    warn(why .. ": every model plays its retail stand clip in the menus")
    return
  end
  local auras, models = winners(D.load(schema, warn))
  local count = 0
  for id, w in pairs(auras) do
    BY_AURA[id] = answer(w)
    count = count + 1
  end
  for id, w in pairs(models) do
    BY_MODEL[id] = answer(w)
    count = count + 1
  end
  if count == 0 then
    info("off: no mod declares a menu loop")
  else
    info(string.format("on: %d aura moves and models have a menu loop", count))
  end
end

--- Internal: CMND_VRFW_MENU_LOOP(move, chara) -> the loop clip's crc32 and its pack path for aura move `move`, else for
--- model character `chara`; 0 when neither has one.
function VRFW.menu_loops.find(move, chara)
  local loop = BY_AURA[VRFW.ids.unsigned(move)] or BY_MODEL[VRFW.ids.unsigned(chara)]
  if loop ~= nil and loop.like ~= nil then
    local row = VRFW.auras.load() and VRFW.auras.row(loop.like)
    loop = BY_AURA[loop.like] or BY_MODEL[row and row.chara or 0]
  end
  if loop == nil then
    return 0
  end
  return loop.clip, loop.pack
end

start()
