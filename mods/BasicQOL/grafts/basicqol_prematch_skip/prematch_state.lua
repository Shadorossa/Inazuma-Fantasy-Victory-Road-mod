-- BasicQOL pre-match X skip: the state every pre-match menu shares (parameter store keys), the black cover and the
-- direct jump (Features/Prematch/Scripts/prematch_skip.lua answers the commands). Included at the top of each file of this graft.
-- Each menu VM keeps the shared values it read (S.cache): S.set / S.delete send the menu event S.STATE_EVENT (key,
-- value) to the other VMs, so a Step that reads the state (event_menu's armed flag, the lineup's cover) asks the
-- parameter store only the first time, never every frame.
BasicQOL = BasicQOL or {}
BasicQOL.prematch_skip = BasicQOL.prematch_skip or {}
local S = BasicQOL.prematch_skip
S.MOD = "BasicQOL"
-- Parameter store keys: armed by a VS screen, X held, black cover asked, cover held natively, jump done.
S.ARMED = @crc:BasicQOL.prematch_skip_armed@
S.GO = @crc:BasicQOL.prematch_skip_go@
S.COVER = @crc:BasicQOL.prematch_skip_cover@
S.HOLD = @crc:BasicQOL.prematch_skip_hold@
S.JUMP = @crc:BasicQOL.prematch_skip_jump@
-- Set from the direct jump's lineup close until the kick-off guide: each kick-off step logs one «kick-off trail» line.
S.TRAIL = @crc:BasicQOL.prematch_skip_trail@
-- Bright fade (alpha, seconds[, fade layer]): the game's fade command; the cover uses layer 1, the game's own fades layer 0.
S.FADE = VRFW.commands.FADE
S.COVER_LAYER = 1
S.HOLD_CMD = @crc:CMND_BASICQOL_XSKIP_COVER@
S.JUMP_CMD = @crc:CMND_BASICQOL_XSKIP_JUMP@
-- The menu event of a changed shared value: (key, value), 0 = deleted.
S.STATE_EVENT = "BasicQOL.prematch_skip.state"

function S.log(...)
  S.logger = S.logger or VRFW.logger.new("BasicQOL prematch skip:")
  S.logger(...)
end

-- A tunable of options.toml [config.prematch_skip]; nil (logged once) when missing.
function S.config(key)
  S.values = S.values or {}
  if S.values[key] == nil then
    local v = VRFW.host.command(@crc:CMND_VRFW_CONFIG_GET@, S.MOD, "prematch_skip." .. key)
    if type(v) ~= "number" then
      S.log("options.toml [config.prematch_skip]", key, "missing: the skip is not armed")
      return nil
    end
    S.values[key] = v
  end
  return S.values[key]
end

-- Subscribes this VM to the shared values once (from a callback): from then on S.cache holds what it read and was told.
-- Until the subscription answers (VRFW.menu_event.LATER) every read asks the store.
function S.listen()
  if S.listen_asked then
    return
  end
  S.listen_asked = true
  local owner = string.format("BasicQOL.prematch_skip@%s", tostring(S))
  local ok, why = VRFW.menu_event.on(S.STATE_EVENT, 0, owner, function(key, value)
    if S.cache ~= nil then
      S.cache[key] = value
    end
  end, function()
    S.cache = {}
  end)
  if ok == true then
    S.cache = {}
  elseif why ~= VRFW.menu_event.LATER then
    S.log("state event not subscribed: this menu reads the shared state from the store")
  end
end

-- The menu closes: its subscription ends, so what it kept may go stale (a reopened state subscribes again).
VRFW.host.wrap_once("FinalizeMenu", "BasicQOL.prematch_skip.state", function(prev_finalize, ...)
  S.cache, S.listen_asked = nil, false
  return prev_finalize(...)
end, {create = true})

function S.get(key)
  S.listen()
  if S.cache ~= nil and S.cache[key] ~= nil then
    return S.cache[key]
  end
  local v = 0
  if VRFW.param.has(key) then
    local stored = VRFW.param.get(key)
    if type(stored) == "number" then
      v = stored
    end
  end
  if S.cache ~= nil then
    S.cache[key] = v
  end
  return v
end

-- A value changed here: kept, and told to the other menus when it differs from what this VM knew.
local function tell(key, v)
  S.listen()
  local known = S.cache ~= nil and S.cache[key] or nil
  if S.cache ~= nil then
    S.cache[key] = v
  end
  if known ~= v then
    VRFW.menu_event.emit(S.STATE_EVENT, key, v)
  end
end

function S.set(key, v)
  VRFW.param.clear(key)
  VRFW.param.set(key, v)
  tell(key, v)
end

function S.delete(key)
  if S.cache ~= nil and S.cache[key] == 0 then
    return
  end
  if VRFW.param.has(key) then
    VRFW.param.clear(key)
  end
  tell(key, 0)
end

function S.cover(seconds)
  VRFW.host.command(S.FADE, 1, seconds, S.COVER_LAYER)
end

local function hold_command(on)
  return VRFW.host.command(S.HOLD_CMD, on) == 1
end

-- Keeps layer 1 black through the game's own fades (the hook of Framework/Features/prematch.toml), once.
function S.hold()
  if S.get(S.HOLD) == 1 then
    return
  end
  if hold_command(1) then
    S.set(S.HOLD, 1)
    S.log("cover held")
  end
end

-- Lets layer 1 fade again; false when the release was not answered (asked again by the next caller).
function S.release()
  if S.get(S.HOLD) ~= 1 then
    hold_command(0)
    return true
  end
  if hold_command(0) then
    S.delete(S.HOLD)
    return true
  end
  S.log("cover release not answered: asked again later")
  return false
end

function S.jump(src)
  if VRFW.host.command(S.JUMP_CMD, 1) == 1 then
    S.set(S.JUMP, 1)
    S.log("direct jump", src)
    return true
  end
  return false
end

function S.jump_end()
  VRFW.host.command(S.JUMP_CMD, 0)
  S.delete(S.JUMP)
end

function S.uncover(seconds, src)
  if S.get(S.COVER) ~= 0 then
    if not S.release() then
      return false
    end
    S.delete(S.COVER)
    VRFW.host.command(S.FADE, 0, seconds, S.COVER_LAYER)
    S.log("cover lifted", src, seconds, "s")
  end
  return true
end

-- The kick-off trail after a direct jump: one log line per step and per menu VM (the steps from the lineup close to
-- the kick-off guide, so a log that stops names the last step reached).
function S.trail_start(src)
  S.set(S.TRAIL, 1)
  S.log("kick-off trail:", src)
end

-- The bright-fade layers now ("layer alpha 0 a, 1 a, ..."; 1 = black): logged on the trail steps where layer 0's owner
-- changes (the match HUD opens under the lineups' black; the kick-off state has faded it in by the kick-off guide).
function S.fade_layers()
  return tostring(VRFW.host.command(VRFW.commands.VRFW_MENU_SCENE_FADE_LAYERS))
end

function S.trail(step, with_fade)
  if S.get(S.TRAIL) ~= 1 then
    return
  end
  S.trailed = S.trailed or {}
  if S.trailed[step] then
    return
  end
  S.trailed[step] = true
  if with_fade then
    S.log("kick-off trail:", step, S.fade_layers())
  else
    S.log("kick-off trail:", step)
  end
end

function S.trail_end(step)
  if S.get(S.TRAIL) == 1 then
    S.log("kick-off trail:", step, "(end)", S.fade_layers())
    S.delete(S.TRAIL)
  end
end

-- A VS screen closes: the pre-match events and the lineups follow. Never online or for an observer.
function S.arm(src)
  if VRFW.online_play() then
    S.disarm(src .. " (online)")
    return
  end
  if S.config("cover_in_seconds") == nil then
    return
  end
  S.uncover(0, src .. " (stale)")
  S.delete(S.TRAIL)
  S.jump_end()
  S.delete(S.GO)
  S.set(S.ARMED, 1)
  S.log("armed", src)
end

-- The lineups, kick-off or half time: nothing pre-match is left.
function S.disarm(src)
  S.uncover(S.config("cover_in_seconds") or 0, src)
  if S.get(S.ARMED) ~= 0 or S.get(S.GO) ~= 0 then
    S.log("disarmed", src)
  end
  S.jump_end()
  S.delete(S.ARMED)
  S.delete(S.GO)
end
