-- vrfw: order = 570

ModelCard = ModelCard or {}

local info, warn = VRFW.logger("model_card")

local crc = VRFW.crc32

-- the defaults table of this mod's options file that holds the card settings
local CARD_DEFAULTS = "model_card"
local DEFAULTS = nil
local function defaults()
  if DEFAULTS == nil then
    local own = VRFW.declarations.defaults(CARD_DEFAULTS, VRFW.mod)
    DEFAULTS = own[#own] and own[#own].data or {}
    if not own[#own] then warn("[defaults." .. CARD_DEFAULTS .. "] not read: built-in defaults") end
  end
  return DEFAULTS
end

local function clips_config()
  local c = defaults().clips or {}
  return {
    base_pack = tostring(c.base_pack or "p010"),
    stand = tostring(c.stand or "p010:立ち1L"),
  }
end

-- the packs the game does not have (false), logged once
local HELD = {}

local function pack_path(set, pack)
  return string.format("common/chr/%s/%s_%s.g4pk", set, set, pack)
end

-- does the pack hold clip `name` (one name of its name tables, looked up natively: the pack's bytes never enter the VM)
local function held(path, name)
  if HELD[path] == false then return false end
  local has, why = VRFW.files.game_has_name(path, name)
  if has == nil then
    HELD[path] = false
    info(string.format("%s: not in the game (%s)", path, tostring(why)))
    return false
  end
  return has
end

local function split(text)
  local out = {}
  for item in string.gmatch(tostring(text or ""), "[^|]+") do
    local pack, name = string.match(item, "^%s*([%w_]+)%s*:%s*(.-)%s*$")
    if pack and name and name ~= "" then out[#out + 1] = { pack = pack, name = name } end
  end
  return out
end

local LOGGED = {}

-- (motion set, clips) -> the first clip the set holds
function ModelCard.Clip(set, clips)
  set = tostring(set or "")
  local cfg = clips_config()
  local list = split(clips)
  for _, s in ipairs(split(cfg.stand)) do list[#list + 1] = s end
  local camera = defaults().camera or {}
  local fit = defaults().fit or {}
  if set:match("^[%w_]+$") then
    for _, c in ipairs(list) do
      local path = pack_path(set, c.pack)
      if held(path, c.name) then
        local key = set .. "|" .. tostring(clips)
        if not LOGGED[key] then
          LOGGED[key] = true
          info(string.format("set %s: clip %s from %s", set, c.name, path))
        end
        return { clip = crc(c.name), name = c.name, pack = path, attach = c.pack ~= cfg.base_pack, camera = camera, fit = fit }
      end
    end
  end
  -- no motion set or none held: the stand clip of the base pack (the clip every menu model plays)
  local stand = split(cfg.stand)[1] or { pack = cfg.base_pack, name = "立ち1L" }
  if not LOGGED[set] then
    LOGGED[set] = true
    info(string.format("set %s: no listed clip held, the stand %s", set ~= "" and set or "(none)", stand.name))
  end
  return { clip = crc(stand.name), name = stand.name, pack = "", attach = false, camera = camera, fit = fit }
end

-- (model handle, pack path) -> true | false, why
function ModelCard.Pack(handle, path)
  local api = VRFW.map_npcs
  if not api or not api.attach_motion_pack then return false, "no VRFW.map_npcs.attach_motion_pack" end
  path = tostring(path or "")
  local ok, done, why = pcall(api.attach_motion_pack, tonumber(handle) or 0, path)
  if not ok or done == nil then
    local text = tostring(ok and why or done)
    warn(string.format("model 0x%08X: %s not loaded (%s)", (tonumber(handle) or 0) % 4294967296, path, text))
    return false, text
  end
  if done == true then
    info(string.format("model 0x%08X: %s loaded", (tonumber(handle) or 0) % 4294967296, path))
    return true, ""
  end
  return false, "the engine refused the pack"
end

-- (model handle, speed) -> true | false, why: every clip of the model plays at `speed` (1 = the clips' own speed)
function ModelCard.Speed(handle, speed)
  local api = VRFW.map_npcs
  if not api or not api.motion_speed then return false, "no VRFW.map_npcs.motion_speed" end
  local ok, done, why = pcall(api.motion_speed, tonumber(handle) or 0, tonumber(speed) or 0)
  if ok and done == true then return true, "" end
  local text = tostring(ok and why or done)
  warn(string.format("model 0x%08X: speed %s not set (%s)", (tonumber(handle) or 0) % 4294967296, tostring(speed), text))
  return false, text
end

-- (model handle, clip) -> how many replaced clips still faded out under `clip` (their fade ends at once) | nil, why
function ModelCard.Settle(handle, clip)
  local api = VRFW.map_npcs
  if not api or not api.settle_motion then return nil, "no VRFW.map_npcs.settle_motion" end
  local ok, fading, why = pcall(api.settle_motion, tonumber(handle) or 0, tonumber(clip) or 0)
  if ok and fading ~= nil then return fading, "" end
  local text = tostring(ok and why or fading)
  warn(string.format("model 0x%08X: replaced clips not ended (%s)", (tonumber(handle) or 0) % 4294967296, text))
  return nil, text
end
